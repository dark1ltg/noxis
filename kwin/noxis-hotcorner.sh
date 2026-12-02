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
mkdir -p "$CMDDIR"

# Debounce duplicate hot-corner / dual-klauncher invocations (~1s).
now=$(date +%s)
if [ -f "$LOCKFILE" ]; then
  age=$((now - $(stat -c %Y "$LOCKFILE" 2>/dev/null || echo 0)))
  if [ "$age" -lt 1 ]; then
    exit 0
  fi
fi
echo "$now" > "$LOCKFILE"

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
