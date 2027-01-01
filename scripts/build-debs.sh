#!/bin/bash
# Stage a source tree and build .debs with dpkg-deb (no full debhelper required).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
VERSION="$(sed -n '1s/^[^(]*(\([^)]*\)).*/\1/p' "$ROOT/packaging/debian/changelog" 2>/dev/null || true)"
if [ -z "$VERSION" ]; then
  echo "ERROR: could not parse version from packaging/debian/changelog" >&2
  exit 1
fi
# Preserve dist/vendor (AppGrid/Meridian/Cinelerra); only clear staged package trees.
mkdir -p "$DIST"
find "$DIST" -mindepth 1 -maxdepth 1 ! -name vendor -exec rm -rf {} +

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
    # Exclude etc/skel — skel copies are templates, not conffiles, and must not
    # be mutated by another package's postinst (dpkg prompts / dirty state).
    (cd "$dest" && find etc -type f ! -path 'etc/skel/*' | LC_ALL=C sort | sed 's|^|/|') > "$dest/DEBIAN/conffiles"
    [ -s "$dest/DEBIAN/conffiles" ] || rm -f "$dest/DEBIAN/conffiles"
  fi
}

install_maint_script() {
  local src="$1"
  local dst="$2"
  install -m 0755 "$src" "$dst"
  sed -i '/^#DEBHELPER#$/d' "$dst"
}

# plasma-noxis-sideshell (plasmoid + remaining Night Light / appearance helpers)
stage_pkg plasma-noxis-sideshell
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids"
mkdir -p "$DIST/plasma-noxis-sideshell/usr/bin"
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/kwin/scripts"
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/dbus-1/services"
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/noxis"
mkdir -p "$DIST/plasma-noxis-sideshell/etc/xdg/autostart"
mkdir -p "$DIST/plasma-noxis-sideshell/usr/share/applications"
cp -a "$ROOT/plasmoids/org.noxis.sideshell" \
  "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/"
install -m 0755 "$ROOT/defaults/bin/noxis-cc-helpers.sh" \
  "$DIST/plasma-noxis-sideshell/usr/bin/noxis-cc-helpers"
install -m 0755 "$ROOT/kwin/noxis-hotcorner.sh" \
  "$DIST/plasma-noxis-sideshell/usr/bin/noxis-hotcorner"
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-launch" \
  "$DIST/plasma-noxis-sideshell/usr/bin/noxis-sideshell-launch"
install -m 0755 "$ROOT/defaults/bin/noxis-sideshell-dbus" \
  "$DIST/plasma-noxis-sideshell/usr/bin/noxis-sideshell-dbus"
install -m 0644 "$ROOT/defaults/dbus-1/services/org.noxis.SideShell.service" \
  "$DIST/plasma-noxis-sideshell/usr/share/dbus-1/services/org.noxis.SideShell.service"
install -m 0644 "$ROOT/defaults/kwin/pin-sideshell.js" \
  "$DIST/plasma-noxis-sideshell/usr/share/noxis/pin-sideshell.js"
cp -a "$ROOT/kwin/scripts/noxis-hotcorner" \
  "$DIST/plasma-noxis-sideshell/usr/share/kwin/scripts/"
install -m 0644 "$ROOT/defaults/autostart/noxis-sideshell-dbus.desktop" \
  "$DIST/plasma-noxis-sideshell/etc/xdg/autostart/noxis-sideshell-dbus.desktop"
install -m 0644 "$ROOT/defaults/applications/noxis-sideshell.desktop" \
  "$DIST/plasma-noxis-sideshell/usr/share/applications/noxis-sideshell.desktop"
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json"
test -f "$DIST/plasma-noxis-sideshell/usr/share/plasma/plasmoids/org.noxis.sideshell/contents/ui/main.qml"
test -x "$DIST/plasma-noxis-sideshell/usr/bin/noxis-hotcorner"
cat > "$DIST/plasma-noxis-sideshell/DEBIAN/control" <<EOF
Package: plasma-noxis-sideshell
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-workspace, plasma-nm, plasma-pa, bluedevil, qml6-module-org-kde-bluezqt, qml6-module-org-kde-plasma-plasma5support, qml6-module-org-kde-kirigami (>= 6.0.0), qml6-module-org-kde-networkmanager, qml6-module-qtquick-layouts, qml6-module-qtquick-window, qdbus-qt6, libkf6config-bin, libglib2.0-bin, python3, python3-gi, network-manager, bluez, powerdevil, systemsettings
Recommends: power-profiles-daemon, fonts-ubuntu-console
Breaks: noxis-look-and-feel (<< 0.2.14)
Replaces: noxis-look-and-feel (<< 0.2.14)
Description: Noxis Control Center side shell (Plasma plasmoid)
 Deepin-styled full-height right-edge slide-out Control Center with Quick Toggles and Advanced → System Settings.
 Sound, brightness, network, Bluetooth, power, and Do Not Disturb use Plasma QML applet backends. Night Light uses noxis-cc-helpers.
 Includes hot-corner toggle helpers (noxis-hotcorner, D-Bus service).
EOF
install_maint_script "$ROOT/packaging/debian/plasma-noxis-sideshell.preinst" "$DIST/plasma-noxis-sideshell/DEBIAN/preinst"
install_maint_script "$ROOT/packaging/debian/plasma-noxis-sideshell.postinst" "$DIST/plasma-noxis-sideshell/DEBIAN/postinst"
install_maint_script "$ROOT/packaging/debian/plasma-noxis-sideshell.postrm" "$DIST/plasma-noxis-sideshell/DEBIAN/postrm"
write_conffiles "$DIST/plasma-noxis-sideshell"
dpkg-deb --root-owner-group --build "$DIST/plasma-noxis-sideshell" \
  "$DIST/plasma-noxis-sideshell_${VERSION}_all.deb"

# noxis-look-and-feel
stage_pkg noxis-look-and-feel
mkdir -p "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/noxis" "$DIST/noxis-look-and-feel/usr/bin"
mkdir -p "$DIST/noxis-look-and-feel/etc/xdg"
mkdir -p "$DIST/noxis-look-and-feel/etc/sddm.conf.d" "$DIST/noxis-look-and-feel/etc/skel/.config"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/icons/hicolor/scalable/apps"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/icons/hicolor/scalable/places"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/pixmaps"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/plymouth/themes"
mkdir -p "$DIST/noxis-look-and-feel/usr/share/konsole"
# SDDM theme.conf.user ships under /usr/share/noxis/ (postinst copies into Breeze).
mkdir -p "$DIST/noxis-look-and-feel/usr/share/noxis/calamares-branding"
cp -a "$ROOT/look-and-feel/org.noxis.desktop" \
  "$DIST/noxis-look-and-feel/usr/share/plasma/look-and-feel/"
install -m 0644 "$ROOT/kwin/kwinrc" "$DIST/noxis-look-and-feel/usr/share/noxis/kwinrc"
install -m 0644 "$ROOT/kwin/kwinrc" "$DIST/noxis-look-and-feel/etc/skel/.config/kwinrc"
install -m 0755 "$ROOT/defaults/bin/noxis-installer-prompt" "$DIST/noxis-look-and-feel/usr/bin/noxis-installer-prompt"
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
# Ship under /usr/share/noxis (not breeze/) to avoid dpkg overwrite conflicts;
# postinst copies into the active Breeze SDDM theme when missing.
install -m 0644 "$ROOT/defaults/sddm/theme.conf.user" "$DIST/noxis-look-and-feel/usr/share/noxis/sddm-theme.conf.user"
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
mkdir -p "$DIST/noxis-look-and-feel/etc/xdg/autostart"
install -m 0644 "$ROOT/defaults/autostart/org.kde.plasma-welcome.desktop" \
  "$DIST/noxis-look-and-feel/etc/xdg/autostart/org.kde.plasma-welcome.desktop"
install -m 0644 "$ROOT/defaults/autostart/plasma-welcome.desktop" \
  "$DIST/noxis-look-and-feel/etc/xdg/autostart/plasma-welcome.desktop"
install_maint_script "$ROOT/packaging/debian/noxis-look-and-feel.preinst" "$DIST/noxis-look-and-feel/DEBIAN/preinst"
install_maint_script "$ROOT/packaging/debian/noxis-look-and-feel.postinst" "$DIST/noxis-look-and-feel/DEBIAN/postinst"
install_maint_script "$ROOT/packaging/debian/noxis-look-and-feel.postrm" "$DIST/noxis-look-and-feel/DEBIAN/postrm"
install -m 0644 "$ROOT/packaging/debian/noxis-look-and-feel.triggers" \
  "$DIST/noxis-look-and-feel/DEBIAN/triggers"
cat > "$DIST/noxis-look-and-feel/DEBIAN/control" <<EOF
Package: noxis-look-and-feel
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Maintainer: Noxis <noxis@localhost>
Depends: plasma-noxis-sideshell (>= ${VERSION}), plasma-workspace, breeze, breeze-icon-theme, fonts-ubuntu, qdbus-qt6, libkf6config-bin, libglib2.0-bin, python3-pyqt6, sddm-theme-breeze
Recommends: fonts-ubuntu-console
Description: Noxis Plasma Look-and-Feel defaults
 Breeze Dark, Ubuntu fonts, left panel layout, and KWin chrome. Side Shell toggle helpers ship in plasma-noxis-sideshell.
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
