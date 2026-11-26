#!/bin/bash
# Stage a source tree and build .debs with dpkg-deb (no full debhelper required).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
rm -rf "$DIST"
mkdir -p "$DIST"

stage_pkg() {
  local name="$1"
  local dest="$DIST/$name"
  mkdir -p "$dest/DEBIAN" "$dest/usr/share/doc/$name"
  echo "$name" > "$dest/usr/share/doc/$name/copyright"
  printf "Noxis package %s\n" "$name" > "$dest/usr/share/doc/$name/README"
}

# plasma-noxis-sideshell
stage_pkg plasma-noxis-sideshell
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids"
cp -a "$ROOT/plasmoids/org.noxis.sideshell" \
  "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/"
# Fail the package build if the plasmoid is incomplete
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json"
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/contents/ui/main.qml"
cat > "$DIST/plasma-noxis-sideshell/DEBIAN/control" <<EOF
Package: plasma-noxis-sideshell
Version: 0.1.9
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace
Description: Noxis Control Center side shell (Plasma plasmoid)
 Deepin-styled full-height right-edge slide-out with Raven Home and Advanced → System Settings.
EOF
dpkg-deb --build "$DIST/plasma-noxis-sideshell" "$DIST/plasma-noxis-sideshell_0.1.9_all.deb"

# noxis-look-and-feel
stage_pkg noxis-look-and-feel
mkdir -p "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/noxis" "$DIST/noxis-look-and-feel/usr/bin"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/kwin/scripts"
cp -a "$ROOT/look-and-feel/org.noxis.desktop" \
  "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel/"
cp -a "$ROOT/kwin/scripts/noxis-hotcorner" \
  "$DIST/noxis-look-and-feel/usr/share/kwin/scripts/"
install -m 0644 "$ROOT/kwin/kwinrc" "$DIST/noxis-look-and-feel/usr/share/noxis/kwinrc"
install -m 0755 "$ROOT/kwin/noxis-hotcorner.sh" "$DIST/noxis-look-and-feel/usr/bin/noxis-hotcorner"
mkdir -p "$DIST/noxis-look-and-feel/etc/xdg/autostart"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/applications"
if compgen -G "$ROOT/defaults/autostart/*.desktop" > /dev/null; then
  install -m 0644 "$ROOT/defaults/autostart/"*.desktop "$DIST/noxis-look-and-feel/etc/xdg/autostart/"
fi
if compgen -G "$ROOT/defaults/applications/*.desktop" > /dev/null; then
  install -m 0644 "$ROOT/defaults/applications/"*.desktop "$DIST/noxis-look-and-feel/usr/share/applications/"
fi
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-launch" "$DIST/noxis-look-and-feel/usr/bin/noxis-sideshell-launch"
install -m 0644 "$ROOT/defaults/kwin/pin-sideshell.js" "$DIST/noxis-look-and-feel/usr/share/noxis/pin-sideshell.js"
# postinst: refuse to configure without the panel plasmoid
cat > "$DIST/noxis-look-and-feel/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ ! -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json ]; then
  echo "plasma-noxis-sideshell is required for org.noxis.desktop layout" >&2
  exit 1
fi
# Drop legacy global kwinrc override from older Noxis remasters
if [ -f /etc/xdg/kwinrc ] && grep -q 'noxis-hotcornerEnabled' /etc/xdg/kwinrc 2>/dev/null; then
  rm -f /etc/xdg/kwinrc
fi
exit 0
EOF
chmod 0755 "$DIST/noxis-look-and-feel/DEBIAN/postinst"
cat > "$DIST/noxis-look-and-feel/DEBIAN/control" <<EOF
Package: noxis-look-and-feel
Version: 0.1.5
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-noxis-sideshell (= 0.1.9), breeze, fonts-ubuntu
Recommends: fonts-ubuntu-console
Description: Noxis Plasma Look-and-Feel defaults
 Breeze Dark, Ubuntu fonts, left panel, KWin chrome, hot corner script.
EOF
dpkg-deb --build "$DIST/noxis-look-and-feel" "$DIST/noxis-look-and-feel_0.1.5_all.deb"

# noxis-default-apps — soft Depends so a missing seed app cannot brick the metapackage
stage_pkg noxis-default-apps
mkdir -p "$DIST/noxis-default-apps/etc/xdg" "$DIST/noxis-default-apps/usr/share/noxis/seed"
install -m 0644 "$ROOT/defaults/mime/mimeapps.list" "$DIST/noxis-default-apps/etc/xdg/mimeapps.list"
install -m 0644 "$ROOT/defaults/seed/"*.list "$DIST/noxis-default-apps/usr/share/noxis/seed/"
cat > "$DIST/noxis-default-apps/DEBIAN/control" <<EOF
Package: noxis-default-apps
Version: 0.1.4
Section: metapackages
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace
Recommends: vlc, homebank, gdebi, calligra, kubuntu-restricted-extras, vivaldi-stable
Description: Noxis default application MIME and seed policy
EOF
dpkg-deb --build "$DIST/noxis-default-apps" "$DIST/noxis-default-apps_0.1.4_all.deb"

# noxis-desktop metapackage
stage_pkg noxis-desktop
mkdir -p "$DIST/noxis-desktop/usr/share/doc/noxis-desktop"
install -m 0644 "$ROOT/README.md" "$DIST/noxis-desktop/usr/share/doc/noxis-desktop/"
cat > "$DIST/noxis-desktop/DEBIAN/control" <<EOF
Package: noxis-desktop
Version: 0.1.5
Section: metapackages
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-noxis-sideshell (= 0.1.9), noxis-look-and-feel (= 0.1.5), noxis-default-apps (= 0.1.4)
Description: Noxis desktop metapackage
EOF
dpkg-deb --build "$DIST/noxis-desktop" "$DIST/noxis-desktop_0.1.5_all.deb"

echo "Built packages in $DIST:"
ls -la "$DIST"/*.deb
