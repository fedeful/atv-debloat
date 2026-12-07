#!/usr/bin/env bash
# Controls an Android TV box over ADB: keys, apps, text, and reading/tapping the screen without seeing it.
# Needs only adb. Configuration: TV_IP or .tv.env (see README).
#
#   tv.sh status                 model, Android version, foreground app
#   tv.sh key HOME DOWN OK ...   keys (HOME BACK OK UP DOWN LEFT RIGHT POWER SLEEP WAKEUP VOL_UP VOL_DOWN MUTE
#                                SETTINGS PLAY PAUSE) or any KEYCODE_xxx / number
#   tv.sh open <package>         opens an app (e.g. com.google.android.youtube.tv)
#   tv.sh url <link>             opens a link (e.g. https://www.youtube.com)
#   tv.sh activity <comp|action> opens a screen: package/.Activity or an Android action
#   tv.sh type "text"            types text into the focused field
#   tv.sh screen                 lists the text visible on screen
#   tv.sh toggles                lists switches/checkboxes and their state
#   tv.sh tap "Text"             taps the element with that text
#   tv.sh find "Text"            scrolls down until the text appears, then taps it
#   tv.sh shot [file.png]        screenshot (copy-protected apps come out black)
#   tv.sh apps                   lists user-installed apps
#   tv.sh reboot                 reboots and waits for boot to complete
set -euo pipefail
. "$(dirname "$0")/_lib.sh"

keycode() {
  local k
  k="$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')"  # compatible with macOS bash 3.2
  case "$k" in
    OK|ENTER|CENTER) echo KEYCODE_DPAD_CENTER ;;
    UP|DOWN|LEFT|RIGHT) echo "KEYCODE_DPAD_$k" ;;
    VOL_UP) echo KEYCODE_VOLUME_UP ;;
    VOL_DOWN) echo KEYCODE_VOLUME_DOWN ;;
    MUTE) echo KEYCODE_VOLUME_MUTE ;;
    PLAY|PAUSE) echo KEYCODE_MEDIA_PLAY_PAUSE ;;
    KEYCODE_*|[0-9]*) echo "$k" ;;
    *) echo "KEYCODE_$k" ;;
  esac
}

# One line per UI node (uiautomator dump).
ui_nodes() {
  ash uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  ash cat /sdcard/ui.xml | tr '>' '\n' | grep '<node' || true
}

unescape() { sed -e 's/&amp;/\&/g' -e "s/&apos;/'/g" -e 's/&quot;/"/g' -e 's/&lt;/</g' -e 's/&gt;/>/g'; }

# Taps the first node whose text or content-desc is exactly $1. Returns 1 if not found.
tap_label() {
  local line nums
  line="$(ui_nodes | unescape | grep -F -e "text=\"$1\"" -e "content-desc=\"$1\"" | head -1)"
  [ -n "$line" ] || return 1
  nums="$(printf '%s' "$line" | grep -oE 'bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' | grep -oE '[0-9]+' | tr '\n' ' ')"
  read -r x1 y1 x2 y2 <<<"$nums"
  ash input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))
  sleep 1.5
}

cmd="${1:-}"; shift || true
adb_connect

case "$cmd" in
  status)
    echo "box:    $(ash getprop ro.product.model) - Android $(ash getprop ro.build.version.release)"
    echo "patch:  $(ash getprop ro.build.version.security_patch)"
    echo "screen: $(ash dumpsys activity activities | grep -m1 mResumedActivity | grep -oE '[a-zA-Z0-9_.]+/[a-zA-Z0-9_.$]+' | head -1)"
    ;;
  key)
    [ $# -gt 0 ] || die "give at least one key"
    for k in "$@"; do ash input keyevent "$(keycode "$k")"; sleep 0.3; done
    ;;
  open)
    ash monkey -p "${1:?package}" -c android.intent.category.LEANBACK_LAUNCHER 1 >/dev/null 2>&1
    ;;
  url)
    # single quotes: the box shell would split links containing ; & ?
    ash am start -a android.intent.action.VIEW -d "'${1:?link}'" >/dev/null
    ;;
  activity)
    case "${1:?component or action}" in
      */*) ash am start -n "$1" >/dev/null ;;
      *)   ash am start -a "$1" >/dev/null ;;
    esac
    sleep 2
    ;;
  type)
    ash input text "$(printf '%s' "${1:?text}" | sed 's/ /%s/g')"
    ;;
  screen)
    ui_nodes | grep -oE ' (text|content-desc)="[^"]+"' | sed -E 's/^ (text|content-desc)="//; s/"$//' | unescape
    ;;
  toggles)
    ui_nodes | unescape | awk '
      match($0, / text="[^"]+"/) { last = substr($0, RSTART + 7, RLENGTH - 8) }
      / checkable="true"/ { state = ($0 ~ / checked="true"/) ? "ON " : "off"; print state "  " last }'
    ;;
  tap)
    tap_label "${1:?text}" || die "not found on screen: $1"
    ;;
  find)
    for _ in $(seq 1 15); do
      tap_label "${1:?text}" && exit 0
      ash input keyevent KEYCODE_DPAD_DOWN; sleep 0.4
    done
    die "not found: $1"
    ;;
  shot)
    out="${1:-screen-$(date +%Y%m%d-%H%M%S).png}"
    a exec-out screencap -p >"$out" && echo "$out"
    ;;
  apps)
    ash pm list packages -3 | sed 's/^package://' | sort
    ;;
  reboot)
    a reboot; wait_boot; echo "rebooted"
    ;;
  *)
    sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 1
    ;;
esac
