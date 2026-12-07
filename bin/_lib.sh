# shellcheck shell=bash
# Shared helpers for the scripts (include with: . "$(dirname "$0")/_lib.sh")
# Configuration: TV_IP variable, or a .tv.env file in the repo root (ignored by git), e.g.:
#   TV_IP=192.168.1.50

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
[ -z "${TV_IP:-}" ] && [ -f "$ROOT/.tv.env" ] && . "$ROOT/.tv.env"

die() { echo "Error: $*" >&2; exit 1; }

require_tv_ip() {
  [ -n "${TV_IP:-}" ] || die "box address missing: set TV_IP=<ip> or create .tv.env (see README)"
  S="$TV_IP:5555"
}

# Connects ADB over the network and checks authorization.
adb_connect() {
  require_tv_ip
  command -v adb >/dev/null || die "adb not found (brew install --cask android-platform-tools)"
  adb connect "$S" >/dev/null 2>&1
  case "$(adb -s "$S" get-state 2>/dev/null)" in
    device) ;;
    unauthorized) die "the box is asking for authorization: on the TV accept 'Always allow from this computer'" ;;
    *) die "box $S not reachable. On the TV: Developer options > USB debugging = on (see README)" ;;
  esac
}

a() { adb -s "$S" "$@"; }
ash() { adb -s "$S" shell "$@" | tr -d '\r'; }

# Waits for boot to complete after a reboot.
wait_boot() {
  sleep 30
  for _ in $(seq 1 30); do
    adb connect "$S" >/dev/null 2>&1
    [ "$(ash getprop sys.boot_completed 2>/dev/null)" = "1" ] && return 0
    sleep 5
  done
  die "the box did not finish booting within 3 minutes"
}
