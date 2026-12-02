#!/bin/sh
# Unified Control Center toggle for Noxis.
# Speaks to the panel plasmoid via a runtime command file (Plasma 6-safe).
# The plasmoid deletes the file once it has consumed the command; if nothing
# consumes it within a generous window, fall back to plasmawindowed.
set -e

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
CMDDIR="$RUNTIME/noxis"
CMDFILE="$CMDDIR/sideshell.cmd"
LOCKFILE="$CMDDIR/sideshell.lock"
FLOCKFILE="$CMDDIR/sideshell.flock"
mkdir -p "$CMDDIR"

# Millisecond timestamp compatible with both GNU date and uutils date (Ubuntu 26.04).
now_ms() {
  raw="$(date +%s.%N 2>/dev/null || date +%s)"
  sec="${raw%%.*}"
  if [ "$raw" != "$sec" ]; then
    frac="${raw#*.}"
    case "$frac" in
      [0-9]*)
        ms3="$(printf '%.3s' "${frac}000")"
        printf '%s%s\n' "$sec" "$ms3"
        return
        ;;
    esac
  fi
  printf '%s000\n' "$sec"
}

# Atomic 300ms debounce so rapid double-fires don't bounce while intentional clicks pass.
check_debounce() {
  now="$(now_ms)"
  last=0
  if [ -f "$LOCKFILE" ]; then
    last="$(cat "$LOCKFILE" 2>/dev/null || echo 0)"
  fi
  case "$last" in
    ''|*[!0-9]*) last=0 ;;
  esac
  if [ "$((now - last))" -lt 300 ] && [ "$now" -ge "$last" ]; then
    return 1
  fi
  printf '%s\n' "$now" > "$LOCKFILE"
  return 0
}

if command -v flock >/dev/null 2>&1; then
  exec 9>"$FLOCKFILE"
  flock -w 1 9 || exit 0
  check_debounce || exit 0
  flock -u 9
else
  check_debounce || exit 0
fi

close_windowed() {
  if pgrep -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
    pkill -f '[p]lasmawindowed org.noxis.sideshell' 2>/dev/null || true
    return 0
  fi
  return 1
}

# A standalone window is open: close it and do not also toggle the panel.
if close_windowed; then
  exit 0
fi

printf 'toggle\n' > "$CMDFILE"

# Plasmoid polls ~2x/sec; allow up to ~3s for slow sessions before falling back.
i=0
while [ "$i" -lt 30 ]; do
  if [ ! -f "$CMDFILE" ]; then
    exit 0
  fi
  sleep 0.1
  i=$((i + 1))
done

rm -f "$CMDFILE"

if command -v noxis-sideshell-launch >/dev/null 2>&1; then
  exec noxis-sideshell-launch
fi
exec plasmawindowed org.noxis.sideshell
