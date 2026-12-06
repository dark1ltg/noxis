#!/bin/bash
# Stage a source tree and build .debs with dpkg-deb (no full debhelper required).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
VERSION="$(sed -n '1s/^[^(]*(\([^)]*\)).*/\1/p' "$ROOT/packaging/debian/changelog" 2>/dev/null || true)"
VERSION="${VERSION:-0.2.6}"
rm -rf "$DIST"
mkdir -p "$DIST"

stage_pkg() {
  local name="$1"
  local dest="$DIST/$name"
  mkdir -p "$dest/DEBIAN" "$dest/usr/share/doc/$name"
  install -m 0644 "$ROOT/packaging/debian/copyright" "$dest/usr/share/doc/$name/copyright"
  printf "Noxis package %s\n" "$name" > "$dest/usr/share/doc/$name/README"
}

write_conffiles() {
  local dest="$1"
  if [ -d "$dest/etc" ]; then
    (cd "$dest" && find etc -type f | LC_ALL=C sort | sed 's|^|/|') > "$dest/DEBIAN/conffiles"
    [ -s "$dest/DEBIAN/conffiles" ] || rm -f "$dest/DEBIAN/conffiles"
  fi
}

install_maint_script() {
  local src="$1"
  local dst="$2"
  install -m 0755 "$src" "$dst"
  sed -i '/^#DEBHELPER#$/d' "$dst"
}

# plasma-noxis-sideshell
stage_pkg plasma-noxis-sideshell
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids"
mkdir -p "$DIST/plasma-noxis-sideshell/usr/bin"
cp -a "$ROOT/plasmoids/org.noxis.sideshell" \
  "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/"
install -m 0755 "$ROOT/defaults/bin/noxis-cc-helpers.sh" \
  "$DIST/plasma-noxis-sideshell/usr/bin/noxis-cc-helpers"
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json"
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/contents/ui/main.qml"
cat > "$DIST/plasma-noxis-sideshell/DEBIAN/control" <<EOF
Package: plasma-noxis-sideshell
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace, plasma-nm, qml6-module-org-kde-plasma-plasma5support, qml6-module-org-kde-kirigami | qml-module-org-kde-kirigami2, qdbus-qt6, libkf6config-bin, libglib2.0-bin, python3
Recommends: pulseaudio-utils, network-manager, bluez, power-profiles-daemon
Breaks: noxis-look-and-feel (<< 0.2.6)
Replaces: noxis-look-and-feel (<< 0.2.6)
Description: Noxis Control Center side shell (Plasma plasmoid)
 Deepin-styled full-height right-edge slide-out Control Center with Quick Toggles and Advanced → System Settings.
EOF
write_conffiles "$DIST/plasma-noxis-sideshell"
dpkg-deb --root-owner-group --build "$DIST/plasma-noxis-sideshell" \
  "$DIST/plasma-noxis-sideshell_${VERSION}_all.deb"

# noxis-look-and-feel
stage_pkg noxis-look-and-feel
mkdir -p "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/noxis" "$DIST/noxis-look-and-feel/usr/bin"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/kwin/scripts"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/dbus-1/services"
mkdir -p "$DIST/noxis-look-and-feel/etc/xdg" "$DIST/noxis-look-and-feel/etc/xdg/autostart"
mkdir -p "$DIST/noxis-look-and-feel/etc/sddm.conf.d" "$DIST/noxis-look-and-feel/etc/skel/.config"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/applications"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/icons/hicolor/scalable/apps"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/icons/hicolor/scalable/places"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/pixmaps"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/plymouth/themes"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/konsole"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/sddm/themes/breeze"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/noxis/calamares-branding"
cp -a "$ROOT/look-and-feel/org.noxis.desktop" \
  "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel/"
cp -a "$ROOT/kwin/scripts/noxis-hotcorner" \
  "$DIST/noxis-look-and-feel/usr/share/kwin/scripts/"
install -m 0644 "$ROOT/kwin/kwinrc" "$DIST/noxis-look-and-feel/usr/share/noxis/kwinrc"
install -m 0644 "$ROOT/kwin/kwinrc" "$DIST/noxis-look-and-feel/etc/skel/.config/kwinrc"
install -m 0755 "$ROOT/kwin/noxis-hotcorner.sh" "$DIST/noxis-look-and-feel/usr/bin/noxis-hotcorner"
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-launch" "$DIST/noxis-look-and-feel/usr/bin/noxis-sideshell-launch"
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-dbus" "$DIST/noxis-look-and-feel/usr/bin/noxis-sideshell-dbus"
install -m 0755 "$ROOT/defaults/bin/noxis-installer-prompt" "$DIST/noxis-look-and-feel/usr/bin/noxis-installer-prompt"
install -m 0644 "$ROOT/defaults/dbus-1/services/org.noxis.SideShell.service" \
  "$DIST/noxis-look-and-feel/usr/share/dbus-1/services/org.noxis.SideShell.service"
install -m 0644 "$ROOT/defaults/kwin/pin-sideshell.js" "$DIST/noxis-look-and-feel/usr/share/noxis/pin-sideshell.js"
install -m 0644 "$ROOT/defaults/branding/noxis-logo.svg" "$DIST/noxis-look-and-feel/usr/share/noxis/noxis-logo.svg"
install -m 0644 "$ROOT/defaults/branding/noxis-logo-512.png" "$DIST/noxis-look-and-feel/usr/share/noxis/noxis-logo-512.png"
install -m 0644 "$ROOT/defaults/branding/noxis-logo-86.png" "$DIST/noxis-look-and-feel/usr/share/noxis/noxis-logo-86.png"
install -m 0644 "$ROOT/defaults/branding/noxis-start-here.svg" "$DIST/noxis-look-and-feel/usr/share/noxis/noxis-start-here.svg"
install -m 0644 "$ROOT/defaults/branding/noxis-login-bg.png" "$DIST/noxis-look-and-feel/usr/share/noxis/noxis-login-bg.png"
install -m 0644 "$ROOT/defaults/branding/noxis-logo.svg" "$DIST/noxis-look-and-feel/usr/share/icons/hicolor/scalable/apps/noxis-logo.svg"
install -m 0644 "$ROOT/defaults/branding/noxis-start-here.svg" "$DIST/noxis-look-and-feel/usr/share/icons/hicolor/scalable/places/start-here-noxis.svg"
install -m 0644 "$ROOT/defaults/branding/noxis-logo-512.png" "$DIST/noxis-look-and-feel/usr/share/pixmaps/noxis-logo.png"
cp -a "$ROOT/defaults/plymouth/noxis-logo" "$DIST/noxis-look-and-feel/usr/share/plymouth/themes/"
cp -a "$ROOT/defaults/plymouth/noxis-text" "$DIST/noxis-look-and-feel/usr/share/plymouth/themes/"
cp -a "$ROOT/defaults/calamares/branding/noxis/." "$DIST/noxis-look-and-feel/usr/share/noxis/calamares-branding/"
install -m 0644 "$ROOT/defaults/konsole/Noxis.profile" "$DIST/noxis-look-and-feel/usr/share/konsole/Noxis.profile"
install -m 0644 "$ROOT/defaults/sddm/theme.conf.user" "$DIST/noxis-look-and-feel/usr/share/sddm/themes/breeze/theme.conf.user"
install -m 0644 "$ROOT/defaults/xdg/kdeglobals" "$DIST/noxis-look-and-feel/usr/share/noxis/kdeglobals.in"
install -m 0644 "$ROOT/defaults/xdg/kcm-about-distrorc" "$DIST/noxis-look-and-feel/usr/share/noxis/kcm-about-distrorc.in"
install -m 0644 "$ROOT/defaults/xdg/kicker-extra-favoritesrc" "$DIST/noxis-look-and-feel/usr/share/noxis/kicker-extra-favoritesrc.in"
install -m 0644 \
  "$ROOT/defaults/xdg/plasmarc" \
  "$ROOT/defaults/xdg/kded5rc" \
  "$ROOT/defaults/xdg/plasma-welcomerc" \
  "$ROOT/defaults/xdg/kscreenlockerrc" \
  "$ROOT/defaults/xdg/ksplashrc" \
  "$ROOT/defaults/xdg/konsolerc" \
  "$DIST/noxis-look-and-feel/etc/xdg/"
install -m 0644 "$ROOT/defaults/sddm/30-noxis.conf" \
  "$DIST/noxis-look-and-feel/etc/sddm.conf.d/30-noxis.conf"
if compgen -G "$ROOT/defaults/autostart/*.desktop" > /dev/null; then
  install -m 0644 "$ROOT/defaults/autostart/"*.desktop "$DIST/noxis-look-and-feel/etc/xdg/autostart/"
fi
if compgen -G "$ROOT/defaults/applications/*.desktop" > /dev/null; then
  install -m 0644 "$ROOT/defaults/applications/"*.desktop "$DIST/noxis-look-and-feel/usr/share/applications/"
fi
install_maint_script "$ROOT/packaging/debian/noxis-look-and-feel.preinst" "$DIST/noxis-look-and-feel/DEBIAN/preinst"
install_maint_script "$ROOT/packaging/debian/noxis-look-and-feel.postinst" "$DIST/noxis-look-and-feel/DEBIAN/postinst"
install_maint_script "$ROOT/packaging/debian/noxis-look-and-feel.postrm" "$DIST/noxis-look-and-feel/DEBIAN/postrm"
cat > "$DIST/noxis-look-and-feel/DEBIAN/control" <<EOF
Package: noxis-look-and-feel
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-noxis-sideshell (>= ${VERSION}), plasma-workspace, breeze, breeze-icon-theme, fonts-ubuntu, python3-gi, qdbus-qt6, libkf6config-bin, libglib2.0-bin
Recommends: fonts-ubuntu-console
Description: Noxis Plasma Look-and-Feel defaults
 Breeze Dark, Ubuntu fonts, left panel, KWin chrome, hot corner script + D-Bus service.
EOF
write_conffiles "$DIST/noxis-look-and-feel"
dpkg-deb --root-owner-group --build "$DIST/noxis-look-and-feel" \
  "$DIST/noxis-look-and-feel_${VERSION}_all.deb"

# noxis-default-apps
stage_pkg noxis-default-apps
mkdir -p "$DIST/noxis-default-apps/etc/xdg" "$DIST/noxis-default-apps/usr/share/noxis/seed"
install -m 0644 "$ROOT/defaults/mime/mimeapps.list" "$DIST/noxis-default-apps/etc/xdg/mimeapps.list"
install -m 0644 "$ROOT/defaults/seed/"*.list "$DIST/noxis-default-apps/usr/share/noxis/seed/"
install_maint_script "$ROOT/packaging/debian/noxis-default-apps.postinst" "$DIST/noxis-default-apps/DEBIAN/postinst"
cat > "$DIST/noxis-default-apps/DEBIAN/control" <<EOF
Package: noxis-default-apps
Version: ${VERSION}
Section: metapackages
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace
Recommends: vlc, homebank, gdebi-core, calligra, kubuntu-restricted-extras, gstreamer1.0-libav, gstreamer1.0-plugins-ugly, gstreamer1.0-plugins-bad, vivaldi-stable
Description: Noxis default application MIME and seed policy
EOF
write_conffiles "$DIST/noxis-default-apps"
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
