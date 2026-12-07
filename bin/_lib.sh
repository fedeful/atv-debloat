# Funzioni comuni agli script (da includere con: . "$(dirname "$0")/_lib.sh")
# Configurazione: variabile TV_IP, oppure file .tv.env nella radice della repo (escluso da git), es.:
#   TV_IP=192.168.1.50

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
[ -z "${TV_IP:-}" ] && [ -f "$ROOT/.tv.env" ] && . "$ROOT/.tv.env"

die() { echo "Errore: $*" >&2; exit 1; }

require_tv_ip() {
  [ -n "${TV_IP:-}" ] || die "indirizzo del box mancante: usa TV_IP=<ip> oppure crea .tv.env (vedi README)"
  S="$TV_IP:5555"
}

# Collega ADB via rete e verifica l'autorizzazione.
adb_connect() {
  require_tv_ip
  command -v adb >/dev/null || die "adb non trovato (brew install --cask android-platform-tools)"
  adb connect "$S" >/dev/null 2>&1
  case "$(adb -s "$S" get-state 2>/dev/null)" in
    device) ;;
    unauthorized) die "il box chiede l'autorizzazione: sul TV accetta 'Consenti sempre da questo computer'" ;;
    *) die "box $S non raggiungibile. Sul TV: Opzioni sviluppatore > Debug USB = attivo (vedi README)" ;;
  esac
}

a() { adb -s "$S" "$@"; }
ash() { adb -s "$S" shell "$@" | tr -d '\r'; }

# Attende la fine dell'avvio dopo un riavvio.
wait_boot() {
  sleep 30
  for _ in $(seq 1 30); do
    adb connect "$S" >/dev/null 2>&1
    [ "$(ash getprop sys.boot_completed 2>/dev/null)" = "1" ] && return 0
    sleep 5
  done
  die "il box non ha finito l'avvio entro 3 minuti"
}
