#!/usr/bin/env bash
# Ripulisce un dispositivo Android TV applicando un profilo (profiles/*.conf). Solo ADB, niente app di terzi.
#
#   debloat.sh --list                  profilo riconosciuto e stato di ogni pacchetto
#   debloat.sh --dry-run               mostra cosa farebbe, senza toccare niente
#   debloat.sh                         applica
#   debloat.sh --verify                riavvia e controlla che non sia ricomparso niente
#   debloat.sh --restore               rimette tutto cio' che e' stato tolto e la Home originale (tutti i livelli)
#   debloat.sh --check                 controlla tutti i profili, senza dispositivo (per chi contribuisce)
#
# Opzioni:
#   --profile <nome>|auto              profilo da usare (default: auto, riconosciuto da modello/produttore)
#   --level sicuro|consigliato|avanzato  fin dove arrivare (default: consigliato)
#
# Le app vengono tolte con "pm uninstall --user 0": restano nella partizione di sistema e si rimettono con
# --restore (o con un reset di fabbrica). Registro di cio' che e' stato tolto: ~/.config/androidtv-remote/removed/
set -euo pipefail
. "$(dirname "$0")/_lib.sh"

usage() { sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

ACTION=apply PROFILE=auto LEVEL=consigliato
while [ $# -gt 0 ]; do
  case "$1" in
    --list|--dry-run|--verify|--restore|--check) ACTION="${1#--}" ;;
    --profile) PROFILE="${2:?nome profilo}"; shift ;;
    --level) LEVEL="${2:?livello}"; shift ;;
    -h|--help) usage ;;
    *) echo "opzione sconosciuta: $1"; usage ;;
  esac
  shift
done

rank() { case "$1" in sicuro) echo 1 ;; consigliato) echo 2 ;; avanzato) echo 3 ;; *) die "livello non valido: $1" ;; esac; }
MAX_RANK="$(rank "$LEVEL")"
trim() { sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }

# ---------------------------------------------------------------- profili
# Le voci del profilo vengono PRIMA di quelle del profilo incluso: l'ordine di rimozione conta.
ALL_REMOVE=() ALL_PROTECT=() ALL_BG=() ALL_SETTINGS=() HOME_SET="" HOME_RESTORE="" PROFILE_CHAIN=""

# Un profilo viene eseguito da bash: prima di caricarlo si controlla che contenga solo assegnazioni delle variabili
# previste, stringhe senza espansioni e nomi di pacchetto. Stampa le righe non valide (vuoto = profilo valido).
check_profile() {
  awk '
    BEGIN { split("PROFILE_NAME PROFILE_STATUS MATCH_FEATURE MATCH_MODEL MATCH_MANUFACTURER INCLUDE REMOVE PROTECT BG_LIMIT SETTINGS HOME_ACTIVITY RESTORE_HOME", v, " "); for (i in v) ok[v[i]] = 1 }
    {
      t = $0; bad = 0
      while (match(t, /"[^"]*"/)) {                    # stringhe tra virgolette: niente espansioni ($x ${ $( ` \)
        if (substr(t, RSTART, RLENGTH) ~ /`|\\|\$[A-Za-z0-9_({!@#*?$-]/) bad = 1   # "^MODELLO$" resta valido
        t = substr(t, 1, RSTART - 1) " " substr(t, RSTART + RLENGTH)
      }
      while (match(t, /\047[^\047]*\047/)) t = substr(t, 1, RSTART - 1) " " substr(t, RSTART + RLENGTH)  # apici: letterali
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
  printf '%s' "$1" | grep -Eq '^[a-z0-9][a-z0-9-]*$' || die "nome di profilo non valido: $1"
  [ -f "$file" ] || die "profilo inesistente: $1 (vedi cartella profiles/)"
  bad="$(check_profile "$file")"
  [ -z "$bad" ] || die "profilo rifiutato: sono ammesse solo assegnazioni delle variabili previste
$bad"
  REMOVE=() PROTECT=() BG_LIMIT=() SETTINGS=() HOME_ACTIVITY="" RESTORE_HOME="" INCLUDE=""
  # shellcheck disable=SC1090
  . "$file"
  inc="$INCLUDE"
  PROFILE_CHAIN="${PROFILE_CHAIN:+$PROFILE_CHAIN + }$1 ($PROFILE_STATUS)"
  # ${a[@]+"${a[@]}"}: espande anche gli array vuoti con set -u (necessario con la bash 3.2 di macOS)
  for l in ${REMOVE[@]+"${REMOVE[@]}"}; do ALL_REMOVE+=("$l"); done
  for l in ${PROTECT[@]+"${PROTECT[@]}"}; do ALL_PROTECT+=("$l"); done
  for l in ${BG_LIMIT[@]+"${BG_LIMIT[@]}"}; do ALL_BG+=("$l"); done
  for l in ${SETTINGS[@]+"${SETTINGS[@]}"}; do ALL_SETTINGS+=("$l"); done
  [ -z "$HOME_SET" ] && HOME_SET="$HOME_ACTIVITY"
  [ -z "$HOME_RESTORE" ] && HOME_RESTORE="$RESTORE_HOME"
  if [ -n "$inc" ]; then load_profile "$inc"; fi
}

# Sceglie il profilo: prima quelli specifici (modello/produttore), poi quelli generici (funzione del sistema).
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
  die "nessun profilo adatto a '$manuf $model'. Usa --profile <nome> o crea un profilo (docs/nuovo-profilo.md)"
}

protected() {
  local p
  for p in ${ALL_PROTECT[@]+"${ALL_PROTECT[@]}"}; do printf '%s' "$1" | grep -Eq "$p" && return 0; done
  return 1
}

# Controlla le voci di un profilo gia' caricabile. Stampa i problemi trovati (vuoto = tutto a posto).
# Funzione separata: la bash 3.2 di macOS non interpreta bene un "case" dentro $( ... ).
check_entries() {
  local e pkg lvl
  load_profile "$1" >/dev/null
  [ -n "${PROFILE_NAME:-}" ] || echo "manca PROFILE_NAME"
  case "${PROFILE_STATUS:-}" in verificato|"da verificare") ;; *) echo "PROFILE_STATUS non valido" ;; esac
  for e in ${ALL_REMOVE[@]+"${ALL_REMOVE[@]}"}; do
    pkg="$(printf '%s' "$e" | cut -d'|' -f1 | trim)"
    lvl="$(printf '%s' "$e" | cut -d'|' -f2 | trim)"
    printf '%s' "$pkg" | grep -Eq '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$' || echo "pacchetto non valido: $e"
    case "$lvl" in sicuro|consigliato|avanzato) ;; *) echo "livello non valido: $e" ;; esac
    [ -n "$(printf '%s' "$e" | cut -d'|' -f3- | trim)" ] || echo "manca la descrizione: $e"
    if protected "$pkg"; then echo "pacchetto sia da togliere sia protetto: $pkg"; fi
  done
}

# Controllo di tutti i profili senza dispositivo: sintassi, voci, livelli, inclusioni.
if [ "$ACTION" = check ]; then
  errors=0
  for f in "$ROOT"/profiles/*.conf; do
    name="$(basename "$f" .conf)"
    bad="$(check_profile "$f")"
    if [ -z "$bad" ]; then
      bad="$( (check_entries "$name") 2>&1)"   # in una sottoshell: non sporca le variabili globali
    fi
    if [ -z "$bad" ]; then echo "  ok      $name"; else echo "  ERRORE  $name"; printf '%s\n' "$bad" | sed 's/^/          /'; errors=$((errors + 1)); fi
  done
  [ "$errors" -eq 0 ] || die "$errors profili con errori"
  exit 0
fi

# ---------------------------------------------------------------- avvio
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
echo "== profilo: $PROFILE_CHAIN - livello: $LEVEL"

# Voci da togliere (pacchetto|livello|descrizione), filtrate per livello, senza duplicati, nell'ordine del profilo.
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
      if protected "$pkg"; then s="PROTETTO"; elif is_installed "$pkg"; then s="presente"; else s="tolto"; fi
      printf "  %-9s %-12s %-44s %s\n" "$s" "$lvl" "$pkg" "$desc"
    done
    ;;

  dry-run|apply)
    n=0
    while IFS='|' read -r pkg lvl desc; do
      is_installed "$pkg" || continue
      if protected "$pkg"; then echo "  SALTATO (protetto) $pkg"; continue; fi
      n=$((n + 1))
      if [ "$ACTION" = dry-run ]; then
        printf "  [prova] togli %-44s %s\n" "$pkg" "$desc"
      else
        printf "  %-44s %s\n" "$pkg" "$(ash pm uninstall --user 0 "$pkg")"
        mkdir -p "$STATE_DIR"; grep -qx "$pkg" "$STATE" 2>/dev/null || echo "$pkg" >>"$STATE"
      fi
    done < <(targets)
    if [ "$n" -eq 0 ]; then echo "  niente da togliere"; fi

    if [ -n "$HOME_SET" ]; then
      if is_installed "${HOME_SET%%/*}"; then
        [ "$ACTION" = apply ] && ash cmd package set-home-activity --user 0 "$HOME_SET" >/dev/null
        echo "  Home: $HOME_SET"
      else
        echo "  ATTENZIONE: la Home ${HOME_SET%%/*} non e' installata (vedi README)"
      fi
    fi
    for p in ${ALL_BG[@]+"${ALL_BG[@]}"}; do
      is_installed "$p" || continue
      [ "$ACTION" = apply ] && ash cmd appops set "$p" RUN_ANY_IN_BACKGROUND ignore
      echo "  senza attivita' in background: $p"
    done
    for kv in ${ALL_SETTINGS[@]+"${ALL_SETTINGS[@]}"}; do
      # shellcheck disable=SC2086
      [ "$ACTION" = apply ] && ash settings put $kv
      echo "  impostazione: $kv"
    done
    if [ "$ACTION" = apply ]; then ash input keyevent KEYCODE_HOME; echo "Fatto. Consigliato: debloat.sh --verify"; fi
    ;;

  verify)
    # Annota cio' che manca prima del riavvio e controlla cosa ricompare dopo.
    absent="$(targets | cut -d'|' -f1 | while read -r pkg; do is_installed "$pkg" || echo "$pkg"; done)"
    echo "  riavvio in corso..."
    a reboot; wait_boot; sleep 45
    INSTALLED="$(ash pm list packages | sed 's/^package://')"
    back=0
    for pkg in $absent; do
      if is_installed "$pkg"; then echo "  RICOMPARSO: $pkg"; back=$((back + 1)); fi
    done
    echo "  schermo: $(ash dumpsys activity activities | grep -m1 mResumedActivity | grep -oE '[a-zA-Z0-9_.]+/[a-zA-Z0-9_.$]+' | head -1)"
    [ "$back" -eq 0 ] && echo "OK: niente e' ricomparso dopo il riavvio" || die "$back pacchetti ricomparsi: rilancia debloat.sh e indaga (logcat)"
    ;;

  restore)
    MAX_RANK=3  # il ripristino rimette tutto, qualunque livello sia stato usato per togliere
    pkgs="$( { [ -f "$STATE" ] && cat "$STATE"; targets | cut -d'|' -f1; } | awk '!seen[$0]++')"
    for pkg in $pkgs; do
      printf "  %-44s %s\n" "$pkg" "$(ash cmd package install-existing --user 0 "$pkg" 2>&1 | tail -1)"
    done
    for p in ${ALL_BG[@]+"${ALL_BG[@]}"}; do ash cmd appops set "$p" RUN_ANY_IN_BACKGROUND allow || true; done
    if [ -n "$HOME_RESTORE" ] && ash pm list packages | grep -qx "package:${HOME_RESTORE%%/*}"; then
      ash cmd package set-home-activity --user 0 "$HOME_RESTORE" >/dev/null && echo "  Home: $HOME_RESTORE"
    fi
    rm -f "$STATE"
    echo "Fatto. Le app scaricate dal Play Store vanno reinstallate dal Play Store; le impostazioni restano."
    ;;
esac
