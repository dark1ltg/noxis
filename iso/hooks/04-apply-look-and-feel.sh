#!/bin/bash
# Apply Noxis look-and-feel into /etc/skel (per-user), not global /etc/xdg/kwinrc.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

SKEL=/etc/skel/.config
install -d "$SKEL"

if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc "$SKEL/kwinrc"
elif [ -f "$ROOT/kwin/kwinrc" ]; then
  install -m 0644 "$ROOT/kwin/kwinrc" "$SKEL/kwinrc"
fi

# Do not override all sessions via /etc/xdg/kwinrc
rm -f /etc/xdg/kwinrc

# Override kubuntu-default-settings' BrowserApplication=firefox_firefox.desktop
# with Vivaldi when installed, falling back to an installed browser otherwise.
BROWSER_APP="vivaldi-stable.desktop"
if [ ! -f "/usr/share/applications/$BROWSER_APP" ]; then
  for candidate in firefox_firefox.desktop firefox.desktop org.mozilla.firefox.desktop org.kde.falkon.desktop; do
    if [ -f "/usr/share/applications/$candidate" ]; then
      BROWSER_APP="$candidate"
      break
    fi
  done
fi

cat > "$SKEL/kdeglobals" <<EOF
[General]
ColorScheme=BreezeDark
BrowserApplication=$BROWSER_APP
font=Ubuntu,10,-1,5,50,0,0,0,0,0
menuFont=Ubuntu,10,-1,5,50,0,0,0,0,0
smallestReadableFont=Ubuntu,8,-1,5,50,0,0,0,0,0
toolBarFont=Ubuntu,9,-1,5,50,0,0,0,0,0
fixed=Ubuntu Mono,10,-1,5,50,0,0,0,0,0

[KDE]
LookAndFeelPackage=org.noxis.desktop
DefaultDarkLookAndFeel=org.noxis.desktop
DefaultLightLookAndFeel=org.noxis.desktop

[Icons]
Theme=breeze-dark

[WM]
activeFont=Ubuntu Medium,10,-1,5,57,0,0,0,0,0
EOF

cat > "$SKEL/plasmarc" <<'EOF'
[Theme]
name=breeze-dark
EOF

# Mirror into /etc/xdg so XDG_CONFIG_DIRS resolves Noxis ahead of
# /usr/share/kubuntu-default-settings/kf5-settings even on config resets.
install -d /etc/xdg
install -m 0644 "$SKEL/kdeglobals" /etc/xdg/kdeglobals
install -m 0644 "$SKEL/plasmarc" /etc/xdg/plasmarc

# Override Kubuntu About This System metadata
cat > /etc/xdg/kcm-about-distrorc <<'EOF'
[General]
Name=Noxis
UseOSReleaseVersion=false
Version=26.04.1 LTS
Website=https://github.com/dark1ltg/noxis
EOF

# Do not duplicate /etc/xdg/mimeapps.list into /etc/skel/.config/mimeapps.list:
# XDG_CONFIG_DIRS puts /etc/xdg ahead of kubuntu-default-settings, so keeping
# the default in /etc/xdg lets future noxis-default-apps updates take effect.
rm -f "$SKEL/mimeapps.list"

# Hide Plasma Welcome under both historical autostart IDs.
install -d /etc/xdg/autostart "$SKEL/autostart"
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
