#!/bin/sh
# Bottom-right hot corner: toggle Noxis side shell via DBus / qdbus if available.
# Fallback: launch systemsettings if plasmoid IPC is unavailable.
set -e
if command -v qdbus >/dev/null 2>&1; then
  # Prefer activating the plasmoid expansion if exposed; otherwise open System Settings.
  qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
    'var all = panels(); for (var i in all) { var applets = all[i].widgets(); for (var j in applets) { if (applets[j].type === "org.noxis.sideshell") { applets[j].expanded = !applets[j].expanded; } } }' \
    2>/dev/null && exit 0
fi
exec systemsettings 2>/dev/null || true
