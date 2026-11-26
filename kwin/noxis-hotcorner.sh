#!/bin/sh
# Single Control Center toggle for Noxis (panel Dialog first, then plasmawindowed).
# Used by the BR KWin hot-corner script and the applications menu / CLI.
set -e

toggle_panel() {
  SCRIPT='var panelsList = panels(); for (var i = 0; i < panelsList.length; ++i) { var widgets = panelsList[i].widgets(); for (var j = 0; j < widgets.length; ++j) { if (widgets[j].type === "org.noxis.sideshell") { widgets[j].expanded = !widgets[j].expanded; return "ok"; } } } return "missing";'
  out=""
  if command -v qdbus6 >/dev/null 2>&1; then
    out=$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" 2>/dev/null || true)
  fi
  if [ -z "$out" ] && command -v qdbus >/dev/null 2>&1; then
    out=$(qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" 2>/dev/null || true)
  fi
  case "$out" in
    *ok*) return 0 ;;
    *) return 1 ;;
  esac
}

# 1) Prefer the panel plasmoid → RightEdge Dialog (installed desktop UX).
if toggle_panel; then
  # If a leftover plasmawindowed shell is also open, close it so only one UI shows.
  if pgrep -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
    pkill -f '[p]lasmawindowed org.noxis.sideshell' 2>/dev/null || true
  fi
  exit 0
fi

# 2) No panel widget — toggle standalone plasmawindowed instance.
if pgrep -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
  pkill -f '[p]lasmawindowed org.noxis.sideshell' 2>/dev/null || true
  exit 0
fi

if command -v noxis-sideshell-launch >/dev/null 2>&1; then
  exec noxis-sideshell-launch
fi
exec plasmawindowed org.noxis.sideshell
