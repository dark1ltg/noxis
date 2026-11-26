#!/bin/sh
# Manual/CLI toggle for the Noxis side shell (panel button / debugging).
# BR hot corner is handled by the KWin script kwin/scripts/noxis-hotcorner.
# Toggling `expanded` is bridged in main.qml to the RightEdge slide-out Dialog.
set -e
SCRIPT='var panelsList = panels(); for (var i = 0; i < panelsList.length; ++i) { var widgets = panelsList[i].widgets(); for (var j = 0; j < widgets.length; ++j) { if (widgets[j].type === "org.noxis.sideshell") { widgets[j].expanded = !widgets[j].expanded; quit(); } } }'

if command -v qdbus6 >/dev/null 2>&1; then
  qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" 2>/dev/null && exit 0
fi
if command -v qdbus >/dev/null 2>&1; then
  qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SCRIPT" 2>/dev/null && exit 0
fi
exec systemsettings 2>/dev/null || true
