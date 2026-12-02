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

# --- 3. Cinelerra-GG Qt6 native Ubuntu 26.04 .deb ---
CIN_VER="6.0~qt6alpha.20261015-1"
CIN_URL="https://download.cinelerra-gg.org/files/qt6-alpha/cin-qt6_${CIN_VER}_ubuntu_amd64.deb"
CIN_SHA="256e9cdca242b7140350ec52291a3eafa5b972d8f372ea51f366bf8c0bac8730"
CIN_OUT="$OUT/cin-qt6_${CIN_VER}_ubuntu_amd64.deb"

if [ "$FORCE" -eq 1 ] || [ ! -s "$CIN_OUT" ]; then
  echo "Fetching Cinelerra-GG ${CIN_VER} (native Ubuntu 26.04 Qt6 .deb)..."
  curl -fsSL "$CIN_URL" -o "$WORK/cin-qt6.deb"
  echo "${CIN_SHA}  $WORK/cin-qt6.deb" | sha256sum -c -
  mv -f "$WORK/cin-qt6.deb" "$CIN_OUT"
fi

ls -lh "$OUT"/*.deb
