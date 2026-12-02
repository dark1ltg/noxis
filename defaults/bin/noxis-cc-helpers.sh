#!/bin/bash
# Small helpers for Control Center actions (avoid nested quoting in QML).
set -euo pipefail

cmd="${1:-}"
shift || true

case "$cmd" in
  wallpaper-color)
    color="${1:?color}"
    js="var d=desktops()[0]; if(d){d.wallpaperPlugin='org.kde.color';d.currentConfigGroup=['Wallpaper','org.kde.color','General'];d.writeConfig('Color','${color}');}"
    if command -v qdbus6 >/dev/null 2>&1; then
      qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js"
    else
      qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js"
    fi
    ;;
  night-light)
    enabled="${1:?true|false}"
    if dbus-send --session --type=method_call \
        --dest=org.kde.KWin.NightLight /org/kde/KWin/NightLight \
        org.freedesktop.DBus.Properties.Set \
        string:org.kde.KWin.NightLight string:enabled "variant:boolean:$enabled" 2>/dev/null; then
      exit 0
    fi
    kwriteconfig6 --file kwinrc --group NightColor --key Active "$enabled" 2>/dev/null || \
      kwriteconfig5 --file kwinrc --group NightColor --key Active "$enabled" 2>/dev/null || true
    if command -v qdbus6 >/dev/null 2>&1; then
      qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
    else
      qdbus org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
    fi
    ;;
  dnd-on)
    # Notifications.Inhibit is tied to the caller's D-Bus connection and drops
    # when this short-lived process exits; use the persistent setting instead.
    if command -v kwriteconfig6 >/dev/null 2>&1; then KW=kwriteconfig6; else KW=kwriteconfig5; fi
    "$KW" --file plasmanotifyrc --group DoNotDisturb --key NotificationsInhibitedUntil "2099-01-01T00:00:00"
    echo 1
    ;;
  dnd-off)
    if command -v kwriteconfig6 >/dev/null 2>&1; then KW=kwriteconfig6; else KW=kwriteconfig5; fi
    "$KW" --file plasmanotifyrc --group DoNotDisturb --key NotificationsInhibitedUntil --delete
    echo 0
    ;;
  dnd-status)
    if command -v kreadconfig6 >/dev/null 2>&1; then KR=kreadconfig6; else KR=kreadconfig5; fi
    v="$("$KR" --file plasmanotifyrc --group DoNotDisturb --key NotificationsInhibitedUntil 2>/dev/null || true)"
    if [ -n "$v" ]; then echo on; else echo off; fi
    ;;
  *)
    echo "Usage: $0 {wallpaper-color|night-light|dnd-on|dnd-off|dnd-status} ..." >&2
    exit 2
    ;;
esac
