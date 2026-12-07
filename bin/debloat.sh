#!/usr/bin/env bash
# Cleans up an Android TV device by applying a profile (profiles/*.conf). ADB only, no third-party apps.
#
#   debloat.sh --list                  detected profile and state of every package
#   debloat.sh --dry-run               shows what it would do, without touching anything
#   debloat.sh                         applies
#   debloat.sh --verify                reboots and checks that nothing came back
#   debloat.sh --restore               puts back everything removed and the original Home (all levels)
#   debloat.sh --check                 checks all profiles, no device needed (for contributors)
#
# Options:
#   --profile <name>|auto              profile to use (default: auto, detected from model/manufacturer)
#   --level safe|recommended|advanced  how far to go (default: recommended)
#
# Apps are removed with "pm uninstall --user 0": they stay on the system partition and come back with
# --restore (or a factory reset). Log of what was removed: ~/.config/androidtv-remote/removed/
set -euo pipefail
. "$(dirname "$0")/_lib.sh"

usage() { sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

ACTION=apply PROFILE=auto LEVEL=recommended
while [ $# -gt 0 ]; do
  case "$1" in
    --list|--dry-run|--verify|--restore|--check) ACTION="${1#--}" ;;
    --profile) PROFILE="${2:?profile name}"; shift ;;
    --level) LEVEL="${2:?level}"; shift ;;
    -h|--help) usage ;;
    *) echo "unknown option: $1"; usage ;;
  esac
  shift
done

rank() { case "$1" in safe) echo 1 ;; recommended) echo 2 ;; advanced) echo 3 ;; *) die "invalid level: $1" ;; esac; }
MAX_RANK="$(rank "$LEVEL")"
trim() { sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }

# ---------------------------------------------------------------- profiles
# A profile's entries come BEFORE those of the included profile: removal order matters.
ALL_REMOVE=() ALL_PROTECT=() ALL_BG=() ALL_SETTINGS=() HOME_SET="" HOME_RESTORE="" PROFILE_CHAIN=""

# A profile is executed by bash: before loading it we check that it only contains assignments to the expected
# variables, strings without expansions and package names. Prints the invalid lines (empty = valid profile).
check_profile() {
  awk '
    BEGIN { split("PROFILE_NAME PROFILE_STATUS MATCH_FEATURE MATCH_MODEL MATCH_MANUFACTURER INCLUDE REMOVE PROTECT BG_LIMIT SETTINGS HOME_ACTIVITY RESTORE_HOME", v, " "); for (i in v) ok[v[i]] = 1 }
    {
      t = $0; bad = 0
      while (match(t, /"[^"]*"/)) {                    # double-quoted strings: no expansions ($x ${ $( ` \)
        if (substr(t, RSTART, RLENGTH) ~ /`|\\|\$[A-Za-z0-9_({!@#*?$-]/) bad = 1   # "^MODEL$" stays valid
        t = substr(t, 1, RSTART - 1) " " substr(t, RSTART + RLENGTH)
      }
      while (match(t, /\047[^\047]*\047/)) t = substr(t, 1, RSTART - 1) " " substr(t, RSTART + RLENGTH)  # single quotes: literal
      sub(/#.*/, "", t); gsub(/^[ \t]+|[ \t]+$/, "", t)
      if (t == "") { }
      else if (in_array && t ~ /^[A-Za-z0-9_. ]*\)?$/) { if (t ~ /\)$/) in_array = 0 }
      else if (!in_array && match(t, /^[A-Z_]+=/)) {
        name = substr(t, 1, RLENGTH - 1); rest = substr(t, RLENGTH + 1)
        if (!(name in ok)) bad = 1
        else if (rest ~ /^\(/) { if (rest !~ /^\([A-Za-z0-9_. ]*\)?$/) bad = 1; else if (rest !~ /\)$/) in_array = 1 }
        else if (rest != "") bad = 1
      } else bad = 1
      if (bad) print FILENAME ":" NR ": " $0
    }' "$1"
}

load_profile() {
  local file="$ROOT/profiles/$1.conf" inc l bad
  printf '%s' "$1" | grep -Eq '^[a-z0-9][a-z0-9-]*$' || die "invalid profile name: $1"
  [ -f "$file" ] || die "no such profile: $1 (see the profiles/ folder)"
  bad="$(check_profile "$file")"
  [ -z "$bad" ] || die "profile rejected: only assignments to the expected variables are allowed
$bad"
  REMOVE=() PROTECT=() BG_LIMIT=() SETTINGS=() HOME_ACTIVITY="" RESTORE_HOME="" INCLUDE=""
  # shellcheck disable=SC1090
  . "$file"
  inc="$INCLUDE"
  PROFILE_CHAIN="${PROFILE_CHAIN:+$PROFILE_CHAIN + }$1 ($PROFILE_STATUS)"
  # ${a[@]+"${a[@]}"}: expands empty arrays too under set -u (needed with macOS bash 3.2)
  for l in ${REMOVE[@]+"${REMOVE[@]}"}; do ALL_REMOVE+=("$l"); done
  for l in ${PROTECT[@]+"${PROTECT[@]}"}; do ALL_PROTECT+=("$l"); done
  for l in ${BG_LIMIT[@]+"${BG_LIMIT[@]}"}; do ALL_BG+=("$l"); done
  for l in ${SETTINGS[@]+"${SETTINGS[@]}"}; do ALL_SETTINGS+=("$l"); done
  [ -z "$HOME_SET" ] && HOME_SET="$HOME_ACTIVITY"
  [ -z "$HOME_RESTORE" ] && HOME_RESTORE="$RESTORE_HOME"
  if [ -n "$inc" ]; then load_profile "$inc"; fi
}

# Picks the profile: specific ones first (model/manufacturer), then generic ones (system feature).
detect_profile() {
  local model manuf features f m mf ft
  model="$(ash getprop ro.product.model)"; manuf="$(ash getprop ro.product.manufacturer)"
  features="$(ash pm list features)"
  for pass in specific generic; do
    for f in "$ROOT"/profiles/*.conf; do
      m="$(sed -n 's/^MATCH_MODEL="\(.*\)".*/\1/p' "$f")"
      mf="$(sed -n 's/^MATCH_MANUFACTURER="\(.*\)".*/\1/p' "$f")"
      ft="$(sed -n 's/^MATCH_FEATURE="\(.*\)".*/\1/p' "$f")"
      if [ "$pass" = specific ] && [ -n "$m" ]; then
        printf '%s' "$model" | grep -Eq "$m" && { [ -z "$mf" ] || printf '%s' "$manuf" | grep -Eq "$mf"; } \
          && { basename "$f" .conf; return; }
      elif [ "$pass" = generic ] && [ -z "$m" ] && [ -n "$ft" ]; then
        printf '%s\n' "$features" | grep -qx "feature:$ft" && { basename "$f" .conf; return; }
      fi
    done
  done
  die "no profile matches '$manuf $model'. Use --profile <name> or create a profile (docs/new-profile.md)"
}

protected() {
  local p
  for p in ${ALL_PROTECT[@]+"${ALL_PROTECT[@]}"}; do printf '%s' "$1" | grep -Eq "$p" && return 0; done
  return 1
}

# Checks the entries of a loadable profile. Prints the problems found (empty = all good).
# Separate function: macOS bash 3.2 does not parse a "case" inside $( ... ) correctly.
check_entries() {
  local e pkg lvl
  load_profile "$1" >/dev/null
  [ -n "${PROFILE_NAME:-}" ] || echo "PROFILE_NAME missing"
  case "${PROFILE_STATUS:-}" in verified|unverified) ;; *) echo "invalid PROFILE_STATUS" ;; esac
  for e in ${ALL_REMOVE[@]+"${ALL_REMOVE[@]}"}; do
    pkg="$(printf '%s' "$e" | cut -d'|' -f1 | trim)"
    lvl="$(printf '%s' "$e" | cut -d'|' -f2 | trim)"
    printf '%s' "$pkg" | grep -Eq '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$' || echo "invalid package: $e"
    case "$lvl" in safe|recommended|advanced) ;; *) echo "invalid level: $e" ;; esac
    [ -n "$(printf '%s' "$e" | cut -d'|' -f3- | trim)" ] || echo "description missing: $e"
    if protected "$pkg"; then echo "package both removed and protected: $pkg"; fi
  done
}

# Checks all profiles without a device: syntax, entries, levels, includes.
if [ "$ACTION" = check ]; then
  errors=0
  for f in "$ROOT"/profiles/*.conf; do
    name="$(basename "$f" .conf)"
    bad="$(check_profile "$f")"
    if [ -z "$bad" ]; then
      bad="$( (check_entries "$name") 2>&1)"   # in a subshell: keeps the global variables clean
    fi
    if [ -z "$bad" ]; then echo "  ok      $name"; else echo "  ERROR   $name"; printf '%s\n' "$bad" | sed 's/^/          /'; errors=$((errors + 1)); fi
  done
  [ "$errors" -eq 0 ] || die "$errors profile(s) with errors"
  exit 0
fi

# ---------------------------------------------------------------- start
adb_connect
MODEL="$(ash getprop ro.product.model)"
SERIAL="$(ash getprop ro.serialno)"
[ "$PROFILE" = auto ] && PROFILE="$(detect_profile)"
load_profile "$PROFILE"
STATE_DIR="${ATV_CONFIG_DIR:-$HOME/.config/androidtv-remote}/removed"
STATE="$STATE_DIR/${SERIAL:-$TV_IP}.txt"
INSTALLED="$(ash pm list packages | sed 's/^package://')"
is_installed() { printf '%s\n' "$INSTALLED" | grep -qx "$1"; }

echo "== $(ash getprop ro.product.manufacturer) $MODEL - Android $(ash getprop ro.build.version.release) ($S)"
echo "== profile: $PROFILE_CHAIN - level: $LEVEL"

# Entries to remove (package|level|description), filtered by level, without duplicates, in profile order.
targets() {
  local entry pkg lvl seen=" "
  for entry in ${ALL_REMOVE[@]+"${ALL_REMOVE[@]}"}; do
    pkg="$(printf '%s' "$entry" | cut -d'|' -f1 | trim)"
    lvl="$(printf '%s' "$entry" | cut -d'|' -f2 | trim)"
    case "$seen" in *" $pkg "*) continue ;; esac
    seen="$seen$pkg "
    [ "$(rank "$lvl")" -le "$MAX_RANK" ] || continue
    printf '%s|%s|%s\n' "$pkg" "$lvl" "$(printf '%s' "$entry" | cut -d'|' -f3- | trim)"
  done
}

case "$ACTION" in
  list)
    targets | while IFS='|' read -r pkg lvl desc; do
      if protected "$pkg"; then s="PROTECTED"; elif is_installed "$pkg"; then s="present"; else s="removed"; fi
      printf "  %-9s %-12s %-44s %s\n" "$s" "$lvl" "$pkg" "$desc"
    done
    ;;

  dry-run|apply)
    n=0
    while IFS='|' read -r pkg lvl desc; do
      is_installed "$pkg" || continue
      if protected "$pkg"; then echo "  SKIPPED (protected) $pkg"; continue; fi
      n=$((n + 1))
      if [ "$ACTION" = dry-run ]; then
        printf "  [dry-run] remove %-44s %s\n" "$pkg" "$desc"
      else
        printf "  %-44s %s\n" "$pkg" "$(ash pm uninstall --user 0 "$pkg")"
        mkdir -p "$STATE_DIR"; grep -qx "$pkg" "$STATE" 2>/dev/null || echo "$pkg" >>"$STATE"
      fi
    done < <(targets)
    if [ "$n" -eq 0 ]; then echo "  nothing to remove"; fi

    if [ -n "$HOME_SET" ]; then
      if is_installed "${HOME_SET%%/*}"; then
        [ "$ACTION" = apply ] && ash cmd package set-home-activity --user 0 "$HOME_SET" >/dev/null
        echo "  Home: $HOME_SET"
      else
        echo "  WARNING: the Home ${HOME_SET%%/*} is not installed (see README)"
      fi
    fi
    for p in ${ALL_BG[@]+"${ALL_BG[@]}"}; do
      is_installed "$p" || continue
      [ "$ACTION" = apply ] && ash cmd appops set "$p" RUN_ANY_IN_BACKGROUND ignore
      echo "  background activity off: $p"
    done
    for kv in ${ALL_SETTINGS[@]+"${ALL_SETTINGS[@]}"}; do
      # shellcheck disable=SC2086
      [ "$ACTION" = apply ] && ash settings put $kv
      echo "  setting: $kv"
    done
    if [ "$ACTION" = apply ]; then ash input keyevent KEYCODE_HOME; echo "Done. Recommended next: debloat.sh --verify"; fi
    ;;

  verify)
    # Notes what is missing before the reboot and checks what comes back after.
    absent="$(targets | cut -d'|' -f1 | while read -r pkg; do is_installed "$pkg" || echo "$pkg"; done)"
    echo "  rebooting..."
    a reboot; wait_boot; sleep 45
    INSTALLED="$(ash pm list packages | sed 's/^package://')"
    back=0
    for pkg in $absent; do
      if is_installed "$pkg"; then echo "  CAME BACK: $pkg"; back=$((back + 1)); fi
    done
    echo "  screen: $(ash dumpsys activity activities | grep -m1 mResumedActivity | grep -oE '[a-zA-Z0-9_.]+/[a-zA-Z0-9_.$]+' | head -1)"
    [ "$back" -eq 0 ] && echo "OK: nothing came back after the reboot" || die "$back package(s) came back: run debloat.sh again and investigate (logcat)"
    ;;

  restore)
    MAX_RANK=3  # restore puts everything back, whatever level was used to remove it
    pkgs="$( { [ -f "$STATE" ] && cat "$STATE"; targets | cut -d'|' -f1; } | awk '!seen[$0]++')"
    for pkg in $pkgs; do
      printf "  %-44s %s\n" "$pkg" "$(ash cmd package install-existing --user 0 "$pkg" 2>&1 | tail -1)"
    done
    for p in ${ALL_BG[@]+"${ALL_BG[@]}"}; do ash cmd appops set "$p" RUN_ANY_IN_BACKGROUND allow || true; done
    if [ -n "$HOME_RESTORE" ] && ash pm list packages | grep -qx "package:${HOME_RESTORE%%/*}"; then
      ash cmd package set-home-activity --user 0 "$HOME_RESTORE" >/dev/null && echo "  Home: $HOME_RESTORE"
    fi
    rm -f "$STATE"
    echo "Done. Apps downloaded from the Play Store must be reinstalled from the Play Store; settings are kept."
    ;;
esac
