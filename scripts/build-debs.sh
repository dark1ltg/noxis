#!/bin/bash
# Stage a source tree and build .debs with dpkg-deb (no full debhelper required).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
VERSION="$(sed -n '1s/^[^(]*(\([^)]*\)).*/\1/p' "$ROOT/packaging/debian/changelog" 2>/dev/null || true)"
VERSION="${VERSION:-0.2.3}"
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
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json"
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/contents/ui/main.qml"
cat > "$DIST/plasma-noxis-sideshell/DEBIAN/control" <<EOF
Package: plasma-noxis-sideshell
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace, qml6-module-org-kde-plasma-plasma5support, qml6-module-org-kde-kirigami | qml-module-org-kde-kirigami2
Description: Noxis Control Center side shell (Plasma plasmoid)
 Deepin-styled full-height right-edge slide-out Control Center with Quick Toggles and Advanced → System Settings.
EOF
dpkg-deb --root-owner-group --build "$DIST/plasma-noxis-sideshell" \
  "$DIST/plasma-noxis-sideshell_${VERSION}_all.deb"

# noxis-look-and-feel
stage_pkg noxis-look-and-feel
mkdir -p "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/noxis" "$DIST/noxis-look-and-feel/usr/bin"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/kwin/scripts"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/dbus-1/services"
cp -a "$ROOT/look-and-feel/org.noxis.desktop" \
  "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel/"
cp -a "$ROOT/kwin/scripts/noxis-hotcorner" \
  "$DIST/noxis-look-and-feel/usr/share/kwin/scripts/"
install -m 0644 "$ROOT/kwin/kwinrc" "$DIST/noxis-look-and-feel/usr/share/noxis/kwinrc"
install -m 0755 "$ROOT/kwin/noxis-hotcorner.sh" "$DIST/noxis-look-and-feel/usr/bin/noxis-hotcorner"
install -m 0755 "$ROOT/defaults/bin/noxis-cc-helpers.sh" "$DIST/noxis-look-and-feel/usr/bin/noxis-cc-helpers"
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-launch" "$DIST/noxis-look-and-feel/usr/bin/noxis-sideshell-launch"
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-dbus" "$DIST/noxis-look-and-feel/usr/bin/noxis-sideshell-dbus"
install -m 0644 "$ROOT/defaults/dbus-1/services/org.noxis.SideShell.service" \
  "$DIST/noxis-look-and-feel/usr/share/dbus-1/services/org.noxis.SideShell.service"
install -m 0644 "$ROOT/defaults/kwin/pin-sideshell.js" "$DIST/noxis-look-and-feel/usr/share/noxis/pin-sideshell.js"
mkdir -p "$DIST/noxis-look-and-feel/etc/xdg"
mkdir -p "$DIST/noxis-look-and-feel/etc/xdg/autostart"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/applications"
install -m 0644 "$ROOT/defaults/xdg/kdeglobals" "$ROOT/defaults/xdg/plasmarc" \
  "$DIST/noxis-look-and-feel/etc/xdg/"
if compgen -G "$ROOT/defaults/autostart/*.desktop" > /dev/null; then
  install -m 0644 "$ROOT/defaults/autostart/"*.desktop "$DIST/noxis-look-and-feel/etc/xdg/autostart/"
fi
if compgen -G "$ROOT/defaults/applications/*.desktop" > /dev/null; then
  install -m 0644 "$ROOT/defaults/applications/"*.desktop "$DIST/noxis-look-and-feel/usr/share/applications/"
fi
install -m 0755 "$ROOT/packaging/debian/noxis-look-and-feel.postinst" \
  "$DIST/noxis-look-and-feel/DEBIAN/postinst"
sed -i '/^#DEBHELPER#$/d' "$DIST/noxis-look-and-feel/DEBIAN/postinst"
cat > "$DIST/noxis-look-and-feel/DEBIAN/control" <<EOF
Package: noxis-look-and-feel
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-noxis-sideshell (>= ${VERSION}), breeze, breeze-icon-theme, fonts-ubuntu, python3-gi
Recommends: fonts-ubuntu-console
Description: Noxis Plasma Look-and-Feel defaults
 Breeze Dark, Ubuntu fonts, left panel, KWin chrome, hot corner script + D-Bus service.
EOF
dpkg-deb --root-owner-group --build "$DIST/noxis-look-and-feel" \
  "$DIST/noxis-look-and-feel_${VERSION}_all.deb"

# noxis-default-apps
stage_pkg noxis-default-apps
mkdir -p "$DIST/noxis-default-apps/etc/xdg" "$DIST/noxis-default-apps/usr/share/noxis/seed"
install -m 0644 "$ROOT/defaults/mime/mimeapps.list" "$DIST/noxis-default-apps/etc/xdg/mimeapps.list"
install -m 0644 "$ROOT/defaults/seed/"*.list "$DIST/noxis-default-apps/usr/share/noxis/seed/"
install -m 0755 "$ROOT/packaging/debian/noxis-default-apps.postinst" \
  "$DIST/noxis-default-apps/DEBIAN/postinst"
sed -i '/^#DEBHELPER#$/d' "$DIST/noxis-default-apps/DEBIAN/postinst"
cat > "$DIST/noxis-default-apps/DEBIAN/control" <<EOF
Package: noxis-default-apps
Version: ${VERSION}
Section: metapackages
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace
Recommends: vlc, homebank, gdebi, calligra, kubuntu-restricted-extras, vivaldi-stable
Description: Noxis default application MIME and seed policy
EOF
dpkg-deb --root-owner-group --build "$DIST/noxis-default-apps" \
  "$DIST/noxis-default-apps_${VERSION}_all.deb"

# noxis-desktop metapackage
stage_pkg noxis-desktop
mkdir -p "$DIST/noxis-desktop/usr/share/doc/noxis-desktop"
install -m 0644 "$ROOT/README.md" "$DIST/noxis-desktop/usr/share/doc/noxis-desktop/"
cat > "$DIST/noxis-desktop/DEBIAN/control" <<EOF
Package: noxis-desktop
Version: ${VERSION}
Section: metapackages
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-noxis-sideshell (>= ${VERSION}), noxis-look-and-feel (>= ${VERSION}), noxis-default-apps (>= ${VERSION}), plasma-desktop, plasma-workspace
Description: Noxis desktop metapackage
EOF
dpkg-deb --root-owner-group --build "$DIST/noxis-desktop" \
  "$DIST/noxis-desktop_${VERSION}_all.deb"

echo "Built packages in $DIST:"
ls -la "$DIST"/*.deb
