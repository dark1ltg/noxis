#!/usr/bin/env bash
# Build/prepare vendored native .deb packages for Noxis:
#   - appgrid  (dark1ltg/AppGrid v1.0.0 — repacked to fix nested appgrid.svg dir & root ownership)
#   - meridian (dark1ltg/Meridian v1.3.6 — packaged natively against Ubuntu 26.04 PySide6/FFmpeg)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/dist/vendor"
FORCE=0
if [ "${1:-}" = "--force" ]; then
  FORCE=1
fi
mkdir -p "$OUT"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# --- 1. AppGrid v1.0.0 (dark1ltg/AppGrid) ---
APPGRID_VER="1.0.0-1"
APPGRID_URL="https://github.com/dark1ltg/AppGrid/releases/download/v1.0.0/appgrid_${APPGRID_VER}_all.deb"
APPGRID_SHA="4559d468c09f087bed40d205ea48af4d77000d932a0116a5ac3705c16d04e66e"
APPGRID_OUT="$OUT/appgrid_${APPGRID_VER}_all.deb"

if [ "$FORCE" -eq 1 ] || [ ! -s "$APPGRID_OUT" ]; then
  echo "Fetching AppGrid ${APPGRID_VER}..."
  curl -fsSL "$APPGRID_URL" -o "$WORK/appgrid-upstream.deb"
  echo "${APPGRID_SHA}  $WORK/appgrid-upstream.deb" | sha256sum -c -
  mkdir -p "$WORK/appgrid-pkg"
  dpkg-deb -R "$WORK/appgrid-upstream.deb" "$WORK/appgrid-pkg"
  # Turning Flatpak on in AppGrid Settings installs flatpak (polkit password
  # prompt) and adds Flathub; upstream v1.0.0 only works if flatpak is present.
  for patch_file in "$ROOT"/defaults/vendor/appgrid/patches/*.patch; do
    patch -p1 --no-backup-if-mismatch -d "$WORK/appgrid-pkg/usr/lib/python3/dist-packages" < "$patch_file"
  done
  find "$WORK/appgrid-pkg" -name __pycache__ -type d -prune -exec rm -rf {} +
  # Fix upstream dh_install nested icon dir (appgrid.svg/appgrid.svg -> appgrid.svg)
  ICON_DIR="$WORK/appgrid-pkg/usr/share/icons/hicolor/scalable/apps/appgrid.svg"
  if [ -d "$ICON_DIR" ] && [ -f "$ICON_DIR/appgrid.svg" ]; then
    mv "$ICON_DIR/appgrid.svg" "$WORK/appgrid-icon.svg"
    rmdir "$ICON_DIR"
    install -m 0644 "$WORK/appgrid-icon.svg" "$ICON_DIR"
  fi
  chmod 0755 "$WORK/appgrid-pkg/DEBIAN/postinst" "$WORK/appgrid-pkg/DEBIAN/prerm" 2>/dev/null || true
  dpkg-deb --build --root-owner-group "$WORK/appgrid-pkg" "$APPGRID_OUT"
fi

# --- 2. Meridian v1.3.6 (dark1ltg/Meridian) ---
MERIDIAN_VER="1.3.6"
MERIDIAN_DEB_VER="${MERIDIAN_VER}-1"
MERIDIAN_URL="https://github.com/dark1ltg/Meridian/archive/refs/tags/v${MERIDIAN_VER}.tar.gz"
MERIDIAN_OUT="$OUT/meridian_${MERIDIAN_DEB_VER}_all.deb"

if [ "$FORCE" -eq 1 ] || [ ! -s "$MERIDIAN_OUT" ]; then
  echo "Fetching & packaging Meridian ${MERIDIAN_VER}..."
  mkdir -p "$WORK/meridian-src"
  curl -fsSL "$MERIDIAN_URL" | tar -xz -C "$WORK/meridian-src" --strip-components=1

  MPKG="$WORK/meridian-pkg"
  install -d \
    "$MPKG/DEBIAN" \
    "$MPKG/usr/bin" \
    "$MPKG/usr/share/meridian" \
    "$MPKG/usr/share/applications" \
    "$MPKG/usr/share/icons/hicolor/scalable/apps" \
    "$MPKG/usr/share/icons/hicolor/256x256/apps" \
    "$MPKG/usr/share/metainfo" \
    "$MPKG/usr/share/doc/meridian"

  cp -a "$WORK/meridian-src/meridian" "$MPKG/usr/share/meridian/"
  install -m 0755 "$WORK/meridian-src/meridian_app.py" "$MPKG/usr/share/meridian/meridian_app.py"
  cp -a "$WORK/meridian-src/resources" "$MPKG/usr/share/meridian/"
  find "$MPKG/usr/share/meridian" -name '__pycache__' -type d -exec rm -rf {} +

  cat > "$MPKG/usr/bin/meridian" <<'EOF'
#!/usr/bin/env sh
exec python3 /usr/share/meridian/meridian_app.py "$@"
EOF
  chmod 0755 "$MPKG/usr/bin/meridian"
  ln -sf meridian "$MPKG/usr/bin/Meridian"

  cat > "$MPKG/usr/share/applications/meridian.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Version=1.5
Name=Meridian
GenericName=Music Player
Comment=Offline mood-map music player with a context-aware listen queue
Exec=meridian
Icon=meridian
Terminal=false
StartupNotify=true
StartupWMClass=Meridian
Categories=AudioVideo;Audio;Player;
Keywords=music;audio;player;mood;map;queue;library;playlist;
EOF

  install -m 0644 "$WORK/meridian-src/resources/meridian.svg" \
    "$MPKG/usr/share/icons/hicolor/scalable/apps/meridian.svg"
  install -m 0644 "$WORK/meridian-src/resources/meridian.png" \
    "$MPKG/usr/share/icons/hicolor/256x256/apps/meridian.png"
  if compgen -G "$WORK/meridian-src/resources/metainfo/*.xml" > /dev/null; then
    install -m 0644 "$WORK/meridian-src/resources/metainfo/"*.xml "$MPKG/usr/share/metainfo/"
  fi
  for doc in LICENSE COPYING COPYRIGHT.txt THIRD_PARTY_NOTICES.txt; do
    if [ -f "$WORK/meridian-src/$doc" ]; then
      install -m 0644 "$WORK/meridian-src/$doc" "$MPKG/usr/share/doc/meridian/$doc"
    fi
  done

  cat > "$MPKG/DEBIAN/control" <<EOF
Package: meridian
Version: ${MERIDIAN_DEB_VER}
Architecture: all
Maintainer: Noxis <noxis@localhost>
Section: sound
Priority: optional
Homepage: https://github.com/dark1ltg/Meridian
Depends: python3, python3-pyside6.qtcore, python3-pyside6.qtgui, python3-pyside6.qtwidgets, python3-pyside6.qtmultimedia, python3-pyside6.qtopenglwidgets, python3-mutagen, python3-numpy, ffmpeg, hicolor-icon-theme
Recommends: python3-aubio
Description: Offline mood-map music player with a context-aware listen queue
 Meridian charts your local music library as stars on a mood map
 (Shadow to Glow, Still to Kinetic) and builds a context-aware listen queue.
 No accounts, no streaming — your music stays on your disk.
EOF

  cat > "$MPKG/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v py3compile >/dev/null 2>&1; then
  py3compile /usr/share/meridian >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -q /usr/share/icons/hicolor 2>/dev/null || true
fi
exit 0
EOF
  chmod 0755 "$MPKG/DEBIAN/postinst"

  cat > "$MPKG/DEBIAN/prerm" <<'EOF'
#!/bin/sh
set -e
if command -v py3clean >/dev/null 2>&1; then
  py3clean /usr/share/meridian >/dev/null 2>&1 || true
fi
exit 0
EOF
  chmod 0755 "$MPKG/DEBIAN/prerm"

  dpkg-deb --build --root-owner-group "$MPKG" "$MERIDIAN_OUT"
fi

# --- 3. Cinelerra-GG 5.1 Infinity native Ubuntu 26.04 .deb ---
# Repackaged from the official stable Cinelerra-GG 5.1 Infinity build (classic
# 4-window layout: Program, Compositor, Viewer, Resources) rather than the
# single-window Qt6 alpha. Only the minimal legacy .so files absent from
# Ubuntu 26.04 (OpenEXR 2.3, jbig, GTK2 for lv2ui) are shipped in
# /usr/lib/cinelerra-gg/lib, resolved via the binary's built-in $ORIGIN/../lib
# RUNPATH so no LD_LIBRARY_PATH leaks to child processes.
# cinelerra.desktop sets StartupWMClass=Cinelerra so KWin resolves
# desktopFileName="cinelerra" on all 4 windows and Plasma groups them into a
# single application tile (like multi-window GIMP).
CIN_VER="5.1.20261031-1"
CIN_APPIMAGE_URL="https://download.cinelerra-gg.org/download.php?file=images%2FCinGG-20261031-x86_64.AppImage"
CIN_APPIMAGE_SHA="527097b5982d5b43097ed21c005bd90b1169b0683cb67ef3e836459642d770a1"
CIN_OUT="$OUT/cinelerra-gg_${CIN_VER}_amd64.deb"

rm -f "$OUT"/cin-qt6_*.deb
if [ "$FORCE" -eq 1 ] || [ ! -s "$CIN_OUT" ]; then
  echo "Building Cinelerra-GG ${CIN_VER} (native Ubuntu 26.04 .deb)..."
  if [ -s /tmp/cin-hunt/CinGG-20261031-x86_64.AppImage ]; then
    cp /tmp/cin-hunt/CinGG-20261031-x86_64.AppImage "$WORK/CinGG.AppImage"
  else
    curl -fsSL "$CIN_APPIMAGE_URL" -o "$WORK/CinGG.AppImage"
  fi
  echo "${CIN_APPIMAGE_SHA}  $WORK/CinGG.AppImage" | sha256sum -c -
  chmod +x "$WORK/CinGG.AppImage"
  mkdir -p "$WORK/cin-extract"
  (cd "$WORK/cin-extract" && "$WORK/CinGG.AppImage" --appimage-extract >/dev/null)
  CINSQ="$WORK/cin-extract/squashfs-root"

  CPKG="$WORK/cinelerra-pkg"
  mkdir -p "$CPKG/DEBIAN" \
           "$CPKG/usr/lib/cinelerra-gg/bin" \
           "$CPKG/usr/lib/cinelerra-gg/lib" \
           "$CPKG/usr/bin" \
           "$CPKG/usr/share/applications" \
           "$CPKG/usr/share/icons/hicolor/scalable/apps"

  cp -a "$CINSQ/usr/bin/"* "$CPKG/usr/lib/cinelerra-gg/bin/"
  # Remove stray nested desktop dir inside bin/ from upstream AppDir
  rm -rf "$CPKG/usr/lib/cinelerra-gg/bin/applications"

  # Bundle only the legacy shared libraries not shipped in Ubuntu 26.04
  for lib in \
    libIlmImf-2_3.so.24 \
    libHalf.so.24 \
    libIex-2_3.so.24 \
    libIexMath-2_3.so.24 \
    libIlmThread-2_3.so.24 \
    libImath-2_3.so.24 \
    libjbig.so.2.1 \
    libgtk-x11-2.0.so.0 \
    libgdk-x11-2.0.so.0 \
    libatk-1.0.so.0; do
    cp -a "$CINSQ/usr/lib/$lib" "$CPKG/usr/lib/cinelerra-gg/lib/"
  done

  ln -sfn ../lib/cinelerra-gg/bin/cin "$CPKG/usr/bin/cin"
  ln -sfn ../lib/cinelerra-gg/bin/bdwrite "$CPKG/usr/bin/bdwrite"

  cp -a "$CINSQ/usr/share/icons/hicolor/scalable/apps/cin.svg" \
        "$CPKG/usr/share/icons/hicolor/scalable/apps/cin.svg"
  ln -sfn cin.svg "$CPKG/usr/share/icons/hicolor/scalable/apps/cinelerra.svg"

  cat > "$CPKG/usr/share/applications/cinelerra.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Cinelerra-GG
GenericName=Video Editor
Comment=Multi-window professional video editor and compositor
Exec=/usr/bin/cin %F
Icon=cin
Terminal=false
Categories=AudioVideo;Video;AudioVideoEditing;
StartupWMClass=Cinelerra
EOF

  cat > "$CPKG/DEBIAN/control" <<EOF
Package: cinelerra-gg
Version: ${CIN_VER}
Section: video
Priority: optional
Architecture: amd64
Conflicts: cin-qt6, cin
Replaces: cin-qt6, cin
Provides: cin
Depends: libx11-6, libxext6, libxinerama1, libxfixes3, libxft2, libxv1, libgl1, libglu1-mesa | libglu1, libasound2t64, libpulse0, libva2, libva-drm2, libva-x11-2, libvdpau1, libgif7, libusb-1.0-0, libnuma1, libfontconfig1, libfreetype6, libpng16-16t64, libbz2-1.0, liblzma5, zlib1g
Maintainer: Noxis Linux <noxis@local>
Homepage: https://www.cinelerra-gg.org/
Description: Cinelerra-GG Infinity multi-window video editor
 Stable Cinelerra-GG 5.1 Infinity packaged as a native Ubuntu 26.04 .deb
 with classic 4-window workspace (Program, Compositor, Viewer, Resources)
 grouped under a single Plasma application tile via StartupWMClass=Cinelerra.
EOF

  cat > "$CPKG/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications 2>/dev/null || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -q /usr/share/icons/hicolor 2>/dev/null || true
fi
exit 0
EOF
  chmod 0755 "$CPKG/DEBIAN/postinst"

  dpkg-deb --build --root-owner-group "$CPKG" "$CIN_OUT"
fi

ls -lh "$OUT"/*.deb
