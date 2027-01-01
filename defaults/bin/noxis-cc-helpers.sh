#!/bin/bash
# Remaining Control Center helpers: Night Light, wallpaper, theme, and colorscheme.
# Sound, Bluetooth, Power, and Do Not Disturb use Plasma QML backends in the plasmoid.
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
  colorscheme-status)
    kread --file kdeglobals --group General --key ColorScheme --default BreezeDark 2>/dev/null || echo BreezeDark
    ;;
  *)
    echo "Usage: $0 {wallpaper-color|wallpaper-default|wallpaper-status|theme-mode|night-light|night-light-status|colorscheme-status} ..." >&2
    exit 2
    ;;
esac
