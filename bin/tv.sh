#!/usr/bin/env bash
# Comanda il box Android TV via ADB: tasti, app, testo, e lettura/tocco dello schermo senza vederlo.
# Richiede solo adb. Configurazione: TV_IP o .tv.env (vedi README).
#
#   tv.sh status                 modello, Android, app in primo piano
#   tv.sh key HOME DOWN OK ...   tasti (HOME BACK OK UP DOWN LEFT RIGHT POWER SLEEP WAKEUP VOL_UP VOL_DOWN MUTE
#                                SETTINGS PLAY PAUSE) oppure qualunque KEYCODE_xxx / numero
#   tv.sh open <pacchetto>       apre un'app (es. com.google.android.youtube.tv)
#   tv.sh url <link>             apre un link (es. https://www.youtube.com)
#   tv.sh activity <comp|azione> apre una schermata: pacchetto/.Activity oppure un'azione Android
#   tv.sh type "testo"           scrive testo nel campo selezionato
#   tv.sh screen                 elenca i testi visibili sullo schermo
#   tv.sh toggles                elenca interruttori/caselle e il loro stato
#   tv.sh tap "Testo"            tocca l'elemento con quel testo
#   tv.sh find "Testo"           scorre in giu' finche' trova il testo, poi lo tocca
#   tv.sh shot [file.png]        foto dello schermo (le app protette da anti-copia escono nere)
#   tv.sh apps                   elenca le app installate dall'utente
#   tv.sh reboot                 riavvia e attende la fine dell'avvio
set -euo pipefail
. "$(dirname "$0")/_lib.sh"

keycode() {
  local k
  k="$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')"  # compatibile con bash 3.2 di macOS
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

# Una riga per nodo dell'interfaccia (dump di uiautomator).
ui_nodes() {
  ash uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  ash cat /sdcard/ui.xml | tr '>' '\n' | grep '<node' || true
}

unescape() { sed -e 's/&amp;/\&/g' -e "s/&apos;/'/g" -e 's/&quot;/"/g' -e 's/&lt;/</g' -e 's/&gt;/>/g'; }

# Tocca il primo nodo il cui text o content-desc e' esattamente $1. Ritorna 1 se non trovato.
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
    echo "box:     $(ash getprop ro.product.model) - Android $(ash getprop ro.build.version.release)"
    echo "patch:   $(ash getprop ro.build.version.security_patch)"
    echo "schermo: $(ash dumpsys activity activities | grep -m1 mResumedActivity | grep -oE '[a-zA-Z0-9_.]+/[a-zA-Z0-9_.$]+' | head -1)"
    ;;
  key)
    [ $# -gt 0 ] || die "indica almeno un tasto"
    for k in "$@"; do ash input keyevent "$(keycode "$k")"; sleep 0.3; done
    ;;
  open)
    ash monkey -p "${1:?pacchetto}" -c android.intent.category.LEANBACK_LAUNCHER 1 >/dev/null 2>&1
    ;;
  url)
    # apici: la shell del box spezzerebbe i link che contengono ; & ?
    ash am start -a android.intent.action.VIEW -d "'${1:?link}'" >/dev/null
    ;;
  activity)
    case "${1:?componente o azione}" in
      */*) ash am start -n "$1" >/dev/null ;;
      *)   ash am start -a "$1" >/dev/null ;;
    esac
    sleep 2
    ;;
  type)
    ash input text "$(printf '%s' "${1:?testo}" | sed 's/ /%s/g')"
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
    tap_label "${1:?testo}" || die "non trovato sullo schermo: $1"
    ;;
  find)
    for _ in $(seq 1 15); do
      tap_label "${1:?testo}" && exit 0
      ash input keyevent KEYCODE_DPAD_DOWN; sleep 0.4
    done
    die "non trovato: $1"
    ;;
  shot)
    out="${1:-schermo-$(date +%Y%m%d-%H%M%S).png}"
    a exec-out screencap -p >"$out" && echo "$out"
    ;;
  apps)
    ash pm list packages -3 | sed 's/^package://' | sort
    ;;
  reboot)
    a reboot; wait_boot; echo "riavviato"
    ;;
  *)
    sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 1
    ;;
esac
