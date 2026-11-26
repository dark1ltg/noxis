#!/bin/sh
# Toggle the Noxis side shell (panel Dialog and/or plasmawindowed instance).
# BR hot corner is handled by the KWin script kwin/scripts/noxis-hotcorner.
set -e

# If a standalone plasmawindowed shell is open, close it (toggle off).
if pgrep -f 'plasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
  pkill -f 'plasmawindowed org.noxis.sideshell' 2>/dev/null || true
  exit 0
fi

# Otherwise toggle the panel plasmoid's expanded→Dialog bridge.
SCRIPT='var panelsList = panels(); for (var i = 0; i < panelsList.length; ++i) { var widgets = panelsList[i].widgets(); for (var j = 0; j < widgets.length; ++j) { if (widgets[j].type === "org.noxis.sideshell") { widgets[j].expanded = !widgets[j].expanded; return; } } }'

if command -v qdbus6 >/dev/null 2>&1; then
  if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" 2>/dev/null; then
    exit 0
  fi
fi
if command -v qdbus >/dev/null 2>&1; then
  if qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" 2>/dev/null; then
    exit 0
  fi
fi

# No panel widget found — launch the standalone shell (pinned by KWin script).
if command -v noxis-sideshell-launch >/dev/null 2>&1; then
  exec noxis-sideshell-launch
fi
exec plasmawindowed org.noxis.sideshell
