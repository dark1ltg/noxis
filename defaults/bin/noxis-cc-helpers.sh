#!/bin/bash
# Small helpers for Control Center actions (avoid nested quoting in QML).
set -euo pipefail

cmd="${1:-}"
shift || true

kwrite() {
  if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --notify "$@"
  elif command -v kwriteconfig5 >/dev/null 2>&1; then
    kwriteconfig5 "$@"
  else
    return 1
  fi
}

kread() {
  if command -v kreadconfig6 >/dev/null 2>&1; then
    kreadconfig6 "$@"
  elif command -v kreadconfig5 >/dev/null 2>&1; then
    kreadconfig5 "$@"
  else
    return 1
  fi
}

qdbus_bin() {
  if command -v qdbus6 >/dev/null 2>&1; then
    echo qdbus6
  else
    echo qdbus
  fi
}

case "$cmd" in
  wallpaper-color)
    color="${1:?color}"
    if [[ ! "$color" =~ ^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$ ]]; then
      echo "Invalid hex color: $color" >&2
      exit 2
    fi
    js="var ds=desktops(); for(var i=0;i<ds.length;++i){var d=ds[i]; d.wallpaperPlugin='org.kde.color'; d.currentConfigGroup=['Wallpaper','org.kde.color','General']; d.writeConfig('Color','${color}');}"
    "$(qdbus_bin)" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js"
    ;;
  night-light)
    enabled="${1:?true|false}"
    # org.kde.KWin.NightLight's `enabled` D-Bus property is read-only in KWin 6;
    # toggle via kwinrc [NightColor] Active + KWin.reconfigure.
    kwrite --file kwinrc --group NightColor --key Active --type bool "$enabled"
    "$(qdbus_bin)" org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
    ;;
  night-light-status)
    # Prefer live KWin 6 D-Bus read-only property; fall back to kwinrc.
    live=""
    if command -v gdbus >/dev/null 2>&1; then
      live="$(gdbus call --session --dest org.kde.KWin.NightLight \
        --object-path /org/kde/KWin/NightLight \
        --method org.freedesktop.DBus.Properties.Get \
        org.kde.KWin.NightLight enabled 2>/dev/null || true)"
    fi
    if [[ "$live" == *true* ]]; then
      echo on
    elif [[ "$live" == *false* ]]; then
      echo off
    else
      v="$(kread --file kwinrc --group NightColor --key Active --default false 2>/dev/null || echo false)"
      if [ "$v" = "true" ]; then echo on; else echo off; fi
    fi
    ;;
  dnd-on)
    # Plasma 6 NotificationManager::DoNotDisturbSettings reads [DoNotDisturb] Until
    # via KCoreConfigSkeleton::ItemDateTime, which expects KF6 comma-separated
    # YYYY,M,D,H,M,S (libKF6ConfigCore does not parse ISO-8601 strings).
    kwrite --file plasmanotifyrc --group DoNotDisturb --key Until "2099,1,1,0,0,0"
    echo 1
    ;;
  dnd-off)
    kwrite --file plasmanotifyrc --group DoNotDisturb --key Until --delete
    echo 0
    ;;
  dnd-status)
    v="$(kread --file plasmanotifyrc --group DoNotDisturb --key Until 2>/dev/null || true)"
    if [ -z "$v" ]; then
      echo off
    elif command -v python3 >/dev/null 2>&1; then
      python3 - "$v" <<'PY'
import datetime, sys

raw = sys.argv[1].strip()
dt = None
parts = [p.strip() for p in raw.split(",")]
if len(parts) >= 6:
    try:
        nums = [int(float(p)) for p in parts[:6]]
        dt = datetime.datetime(nums[0], nums[1], nums[2], nums[3], nums[4], nums[5])
    except ValueError:
        dt = None
if dt is None:
    try:
        dt = datetime.datetime.fromisoformat(raw.replace("Z", "+00:00"))
        if dt.tzinfo is not None:
            dt = dt.astimezone().replace(tzinfo=None)
    except ValueError:
        dt = None

print("on" if (dt is not None and dt > datetime.datetime.now()) else "off")
PY
    else
      echo on
    fi
    ;;
  colorscheme-status)
    kread --file kdeglobals --group General --key ColorScheme --default BreezeDark 2>/dev/null || echo BreezeDark
    ;;
  power-status)
    shopt -s nullglob
    bats=(/sys/class/power_supply/BAT*)
    out=""
    for b in "${bats[@]}"; do
      name="$(basename "$b")"
      st="$(cat "$b/status" 2>/dev/null || echo Unknown)"
      cap="$(cat "$b/capacity" 2>/dev/null || echo "?")"
      out+="${name}: ${st} ${cap}%"$'\n'
    done
    acs=(/sys/class/power_supply/A*/online /sys/class/power_supply/Mains*/online)
    ac_state=""
    for a in "${acs[@]}"; do
      val="$(cat "$a" 2>/dev/null || true)"
      if [ -n "$val" ]; then
        if [ "$val" = "1" ]; then ac_state="Connected"; else ac_state="Disconnected"; fi
        break
      fi
    done
    if [ -n "$ac_state" ]; then
      out+="AC: ${ac_state}"
    elif [ -z "$out" ]; then
      out="Desktop / no battery detected"
    fi
    printf '%s\n' "${out%$'\n'}"
    ;;
  *)
    echo "Usage: $0 {wallpaper-color|night-light|night-light-status|dnd-on|dnd-off|dnd-status|colorscheme-status|power-status} ..." >&2
    exit 2
    ;;
esac
