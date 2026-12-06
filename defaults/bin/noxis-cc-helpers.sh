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
  elif command -v qdbus >/dev/null 2>&1; then
    echo qdbus
  else
    echo "qdbus6/qdbus not found" >&2
    return 1
  fi
}

case "$cmd" in
  wallpaper-color)
    color="${1:?color}"
    if [[ ! "$color" =~ ^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$ ]]; then
      echo "Invalid hex color: $color" >&2
      exit 2
    fi
    # Prefer desktopsForActivity (Plasma API); d.activity is a QStringList and
    # String(d.activity)!==act skips wrongly on multi-activity desktops.
    js="var act=''; try{act=String(currentActivity());}catch(e){} var ds=[]; try{if(act) ds=desktopsForActivity(act); else ds=desktops();}catch(e2){ds=desktops();} for(var i=0;i<ds.length;++i){var d=ds[i]; d.wallpaperPlugin='org.kde.color'; d.currentConfigGroup=['Wallpaper','org.kde.color','General']; d.writeConfig('Color','${color}');}"
    "$(qdbus_bin)" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js"
    ;;
  wallpaper-default)
    js="var act=''; try{act=String(currentActivity());}catch(e){} var ds=[]; try{if(act) ds=desktopsForActivity(act); else ds=desktops();}catch(e2){ds=desktops();} for(var i=0;i<ds.length;++i){var d=ds[i]; d.wallpaperPlugin='org.kde.image'; d.currentConfigGroup=['Wallpaper','org.kde.image','General']; d.writeConfig('Image','file:///usr/share/wallpapers/Next/');}"
    "$(qdbus_bin)" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js"
    ;;
  wallpaper-status)
    # Prefer desktopsForActivity like the Look-and-Feel layout script.
    js="var out=''; var act=''; try{act=String(currentActivity());}catch(e){} var ds=[]; try{if(act) ds=desktopsForActivity(act); else ds=desktops();}catch(e2){ds=desktops();} for(var i=0;i<ds.length;++i){var d=ds[i]; if(d.wallpaperPlugin==='org.kde.color'){d.currentConfigGroup=['Wallpaper','org.kde.color','General']; out=d.readConfig('Color',''); break;} d.currentConfigGroup=['Wallpaper','org.kde.image','General']; var img=String(d.readConfig('Image','')); if(img.indexOf('/Next')!==-1 || img===''){out='default'; break;} if(img){out=img; break;}} if(!out){var all=desktops(); for(var j=0;j<all.length;++j){var d2=all[j]; if(d2.wallpaperPlugin==='org.kde.color'){d2.currentConfigGroup=['Wallpaper','org.kde.color','General']; out=d2.readConfig('Color',''); break;} d2.currentConfigGroup=['Wallpaper','org.kde.image','General']; var img2=String(d2.readConfig('Image','')); if(img2.indexOf('/Next')!==-1 || img2===''){out='default'; break;} if(img2){out=img2; break;}}} print(out);"
    "$(qdbus_bin)" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$js" 2>/dev/null | head -n1 || true
    ;;
  theme-mode)
    scheme="${1:?scheme}"
    if [[ ! "$scheme" =~ ^[A-Za-z0-9_.-]+$ ]]; then
      echo "Invalid color scheme: $scheme" >&2
      exit 2
    fi
    if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
      plasma-apply-colorscheme "$scheme" || {
        echo "plasma-apply-colorscheme failed for $scheme" >&2
        exit 1
      }
    else
      kwrite --file kdeglobals --group General --key ColorScheme "$scheme" || {
        echo "kwrite ColorScheme failed for $scheme" >&2
        exit 1
      }
    fi
    case "$scheme" in
      *Dark*|*dark*) icon_theme="breeze-dark" ;;
      *)             icon_theme="breeze" ;;
    esac
    kwrite --file kdeglobals --group Icons --key Theme "$icon_theme" || true
    if command -v gdbus >/dev/null 2>&1; then
      gdbus emit --session --object-path /KIconLoader \
        --signal org.kde.KIconLoader.iconChanged 0 >/dev/null 2>&1 || true
    fi
    # Do not force Plasma desktop theme to "default" — that wiped custom themes.
    ;;
  night-light)
    enabled="${1:?true|false}"
    # org.kde.KWin.NightLight's `enabled` D-Bus property is read-only in KWin 6;
    # toggle via kwinrc [NightColor] Active + KWin.reconfigure.
    # Default Mode is DarkLight (scheduled); a daytime toggle would look "on"
    # with no warm filter. Force Constant so Active immediately applies night
    # temperature while the user has Night Light enabled from Side Shell.
    # Remember prior Mode so disable can restore scheduled DarkLight.
    if [ "$enabled" = "true" ]; then
      prev="$(kread --file kwinrc --group NightColor --key Mode --default 1 2>/dev/null || echo 1)"
      kwrite --file kwinrc --group NightColor --key NoxisPrevMode --type int "$prev" || true
      # 0 == NightLightMode::Constant in nightlightsettings.kcfg — set Mode before
      # Active so a Mode failure cannot leave Active=true with the wrong mode.
      if ! kwrite --file kwinrc --group NightColor --key Mode --type int 0; then
        echo "Failed to set Night Light Mode=Constant" >&2
        exit 1
      fi
      if ! kwrite --file kwinrc --group NightColor --key Active --type bool true; then
        # Revert Mode so we do not leave Constant without Active.
        kwrite --file kwinrc --group NightColor --key Mode --type int "$prev" || true
        kwrite --file kwinrc --group NightColor --key NoxisPrevMode --delete || true
        echo "Failed to set Night Light Active=true" >&2
        exit 1
      fi
    else
      kwrite --file kwinrc --group NightColor --key Active --type bool false
      prev="$(kread --file kwinrc --group NightColor --key NoxisPrevMode --default 1 2>/dev/null || echo 1)"
      kwrite --file kwinrc --group NightColor --key Mode --type int "$prev" || true
      kwrite --file kwinrc --group NightColor --key NoxisPrevMode --delete || true
    fi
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
    # Match explicit boolean variants from gdbus, not any substring "true".
    case "$live" in
      *"(true)"*|*"<true>"*|*"true,)"*|*"boolean true"*) echo on ;;
      *"(false)"*|*"<false>"*|*"false,)"*|*"boolean false"*) echo off ;;
      *)
        v="$(kread --file kwinrc --group NightColor --key Active --default false 2>/dev/null || echo false)"
        if [ "$v" = "true" ]; then echo on; else echo off; fi
        ;;
    esac
    ;;
  dnd-on)
    # Plasma 6 NotificationManager::DoNotDisturbSettings reads [DoNotDisturb] Until
    # via KCoreConfigSkeleton::ItemDateTime, which expects KF6 comma-separated UTC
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
dt_utc = None
parts = [p.strip() for p in raw.split(",")]
if len(parts) >= 6:
    try:
        nums = [int(float(p)) for p in parts[:6]]
        dt_utc = datetime.datetime(
            nums[0], nums[1], nums[2], nums[3], nums[4], nums[5],
            tzinfo=datetime.timezone.utc,
        )
    except ValueError:
        dt_utc = None
if dt_utc is None:
    try:
        parsed = datetime.datetime.fromisoformat(raw.replace("Z", "+00:00"))
        if parsed.tzinfo is None:
            dt_utc = parsed.replace(tzinfo=datetime.timezone.utc)
        else:
            dt_utc = parsed.astimezone(datetime.timezone.utc)
    except ValueError:
        dt_utc = None

now_utc = datetime.datetime.now(datetime.timezone.utc)
print("on" if (dt_utc is not None and dt_utc > now_utc) else "off")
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
    out=""
    ac_seen=0
    ac_connected=0
    for dev in /sys/class/power_supply/*; do
      [ -d "$dev" ] || continue
      ptype="$(cat "$dev/type" 2>/dev/null || true)"
      case "$ptype" in
        Battery)
          scope="$(cat "$dev/scope" 2>/dev/null || echo System)"
          [ "$scope" = "Device" ] && continue
          name="$(basename "$dev")"
          st="$(cat "$dev/status" 2>/dev/null || echo Unknown)"
          cap="$(cat "$dev/capacity" 2>/dev/null || echo "?")"
          out+="${name}: ${st} ${cap}%"$'\n'
          ;;
        Mains|USB|USB_DCP|USB_CDP|USB_ACA|USB_C|USB_PD|USB_PD_DRP)
          val="$(cat "$dev/online" 2>/dev/null || true)"
          if [ -n "$val" ]; then
            ac_seen=1
            [ "$val" = "1" ] && ac_connected=1
          fi
          ;;
      esac
    done
    if [ "$ac_seen" -eq 1 ]; then
      if [ "$ac_connected" -eq 1 ]; then
        out+="AC: Connected"
      else
        out+="AC: Disconnected"
      fi
    elif [ -z "$out" ]; then
      out="Desktop / no battery detected"
    fi
    printf '%s\n' "${out%$'\n'}"
    ;;
  mic-source)
    # Resolve a real capture source (skip sink monitors). Prints the source name.
    s="$(pactl get-default-source 2>/dev/null || true)"
    case "$s" in
      *.monitor|"")
        s="$(pactl list short sources 2>/dev/null | awk '$2 !~ /\.monitor$/ {print $2; exit}' || true)"
        ;;
    esac
    if [ -z "$s" ]; then
      echo "No capture source" >&2
      exit 1
    fi
    printf '%s\n' "$s"
    ;;
  mic-get-volume)
    s="$("$0" mic-source)" || exit 1
    LC_ALL=C pactl get-source-volume "$s"
    ;;
  mic-get-mute)
    s="$("$0" mic-source)" || exit 1
    LC_ALL=C pactl get-source-mute "$s"
    ;;
  mic-set-volume)
    vol="${1:?percent}"
    s="$("$0" mic-source)" || exit 1
    LC_ALL=C pactl set-source-volume "$s" "${vol}%"
    ;;
  mic-set-mute)
    state="${1:?0|1}"
    s="$("$0" mic-source)" || exit 1
    LC_ALL=C pactl set-source-mute "$s" "$state"
    ;;
  *)
    echo "Usage: $0 {wallpaper-color|wallpaper-default|wallpaper-status|theme-mode|night-light|night-light-status|dnd-on|dnd-off|dnd-status|colorscheme-status|power-status|mic-source|mic-get-volume|mic-get-mute|mic-set-volume|mic-set-mute} ..." >&2
    exit 2
    ;;
esac
