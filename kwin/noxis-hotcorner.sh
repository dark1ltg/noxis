#!/bin/sh
# Unified Control Center toggle for Noxis.
# Speaks to the panel plasmoid via a runtime command file (Plasma 6-safe),
# and falls back to plasmawindowed when no panel applet is listening.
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

printf 'toggle\n' > "$CMDFILE"

# Best-effort legacy expanded nudge (ignored if unsupported).
SCRIPT='var panelsList = panels(); for (var i = 0; i < panelsList.length; ++i) { var widgets = panelsList[i].widgets(); for (var j = 0; j < widgets.length; ++j) { if (widgets[j].type === "org.noxis.sideshell") { try { widgets[j].expanded = true; } catch (e) {} return; } } }'
if command -v qdbus6 >/dev/null 2>&1; then
  qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" >/dev/null 2>&1 || true
elif command -v qdbus >/dev/null 2>&1; then
  qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" >/dev/null 2>&1 || true
fi

sleep 0.4
if [ ! -f "$CMDFILE" ]; then
  close_windowed || true
  exit 0
fi

rm -f "$CMDFILE"
if close_windowed; then
  exit 0
fi

if command -v noxis-sideshell-launch >/dev/null 2>&1; then
  exec noxis-sideshell-launch
fi
exec plasmawindowed org.noxis.sideshell
