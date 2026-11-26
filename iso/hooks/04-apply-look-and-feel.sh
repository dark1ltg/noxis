#!/bin/bash
# Apply Noxis look-and-feel and KWin defaults into /etc/skel and system XDG.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

install -d /etc/xdg
if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc /etc/xdg/kwinrc
elif [ -f "$ROOT/kwin/kwinrc" ]; then
  install -m 0644 "$ROOT/kwin/kwinrc" /etc/xdg/kwinrc
fi

# Skel Plasma config so first login gets Noxis
SKEL=/etc/skel/.config
install -d "$SKEL"
cat > "$SKEL/kdeglobals" <<'EOF'
[General]
ColorScheme=BreezeDark
font=Ubuntu,10,-1,5,50,0,0,0,0,0
menuFont=Ubuntu,10,-1,5,50,0,0,0,0,0
smallestReadableFont=Ubuntu,8,-1,5,50,0,0,0,0,0
toolBarFont=Ubuntu,9,-1,5,50,0,0,0,0,0
fixed=Ubuntu Mono,10,-1,5,50,0,0,0,0,0

[KDE]
LookAndFeelPackage=org.noxis.desktop

[Icons]
Theme=breeze-dark

[WM]
activeFont=Ubuntu Medium,10,-1,5,57,0,0,0,0,0
EOF

if [ -f /etc/xdg/kwinrc ]; then
  install -m 0644 /etc/xdg/kwinrc "$SKEL/kwinrc"
fi

# Prefer Noxis look-and-feel for new users via plasmarc
cat > "$SKEL/plasmarc" <<'EOF'
[Theme]
name=breeze-dark
EOF

# Ensure KWin script for BR hot corner is enabled for new sessions
if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc "$SKEL/kwinrc"
elif [ -f "$ROOT/kwin/kwinrc" ]; then
  install -m 0644 "$ROOT/kwin/kwinrc" "$SKEL/kwinrc"
fi
if [ -d /usr/share/kwin/scripts/noxis-hotcorner ] || [ -d "$ROOT/kwin/scripts/noxis-hotcorner" ]; then
  :
fi

# Ensure mimeapps for skel
if [ -f /etc/xdg/mimeapps.list ]; then
  install -d /etc/skel/.config
  install -m 0644 /etc/xdg/mimeapps.list /etc/skel/.config/mimeapps.list
fi

# Hot-corner helper in PATH (package installs /usr/bin/noxis-hotcorner)
if [ -x /usr/bin/noxis-hotcorner ] || [ -x "$ROOT/kwin/noxis-hotcorner.sh" ]; then
  :
fi

echo "04-apply-look-and-feel: done"
