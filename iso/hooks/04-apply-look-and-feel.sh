#!/bin/bash
# Apply Noxis look-and-feel into /etc/skel (per-user), not global /etc/xdg/kwinrc.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

SKEL=/etc/skel/.config
install -d "$SKEL" "$SKEL/autostart"

if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc "$SKEL/kwinrc"
elif [ -f "$ROOT/kwin/kwinrc" ]; then
  install -m 0644 "$ROOT/kwin/kwinrc" "$SKEL/kwinrc"
fi

# Do not override all sessions via /etc/xdg/kwinrc
rm -f /etc/xdg/kwinrc

# Ensure /etc/xdg defaults are present when invoked outside .deb install
install -d /etc/xdg /etc/xdg/autostart /etc/sddm.conf.d
for cfg in plasmarc kded5rc plasma-welcomerc kicker-extra-favoritesrc kcm-about-distrorc kscreenlockerrc ksplashrc konsolerc; do
  if [ ! -f "/etc/xdg/$cfg" ] && [ -f "$ROOT/defaults/xdg/$cfg" ]; then
    install -m 0644 "$ROOT/defaults/xdg/$cfg" "/etc/xdg/$cfg"
  fi
done
if [ ! -f /etc/sddm.conf.d/30-noxis.conf ] && [ -f "$ROOT/defaults/sddm/30-noxis.conf" ]; then
  install -m 0644 "$ROOT/defaults/sddm/30-noxis.conf" /etc/sddm.conf.d/30-noxis.conf
fi

if [ ! -f /etc/xdg/kdeglobals ] && [ -f "$ROOT/defaults/xdg/kdeglobals" ]; then
  BROWSER_APP="vivaldi-stable.desktop"
  if [ ! -f "/usr/share/applications/$BROWSER_APP" ]; then
    for candidate in firefox_firefox.desktop firefox.desktop org.mozilla.firefox.desktop org.kde.falkon.desktop; do
      if [ -f "/usr/share/applications/$candidate" ] || [ -f "/var/lib/snapd/desktop/applications/$candidate" ]; then
        BROWSER_APP="$candidate"
        break
      fi
    done
  fi
  sed "s/^BrowserApplication=vivaldi-stable\\.desktop$/BrowserApplication=${BROWSER_APP}/" \
    "$ROOT/defaults/xdg/kdeglobals" > /etc/xdg/kdeglobals
  chmod 0644 /etc/xdg/kdeglobals
fi

# Mirror /etc/xdg defaults into /etc/skel/.config
for cfg in kdeglobals plasmarc kded5rc plasma-welcomerc kscreenlockerrc ksplashrc konsolerc; do
  if [ -f "/etc/xdg/$cfg" ]; then
    install -m 0644 "/etc/xdg/$cfg" "$SKEL/$cfg"
  fi
done

# Do not duplicate /etc/xdg/mimeapps.list into /etc/skel/.config/mimeapps.list:
# XDG_CONFIG_DIRS puts /etc/xdg ahead of kubuntu-default-settings, so keeping
# the default in /etc/xdg lets future noxis-default-apps updates take effect.
rm -f "$SKEL/mimeapps.list"

# Hide Plasma Welcome under both historical autostart IDs.
for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/xdg/autostart/$welcome"
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "$SKEL/autostart/$welcome"
done

# Plasmoid required by org.noxis.desktop layout
if [ ! -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json ]; then
  echo "ERROR: org.noxis.sideshell missing; install plasma-noxis-sideshell first" >&2
  exit 1
fi

echo "04-apply-look-and-feel: done"
