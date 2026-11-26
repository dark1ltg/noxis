#!/bin/bash
# Build Cinelerra GG Infinity from source into a .deb for Ubuntu 26.04.
# Requires build deps; run on a resolute/26.04 host or chroot.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORKDIR="${NOXIS_CIN_WORKDIR:-$ROOT/defaults/vendor/cinelerra/build}"
PREFIX_ROOT="$WORKDIR/pkg"
VERSION="${NOXIS_CIN_VERSION:-20261031}"

mkdir -p "$WORKDIR"
cd "$WORKDIR"

if [ ! -d cinelerra-gg ]; then
  echo "Clone Cinelerra GG sources (git) into $WORKDIR/cinelerra-gg"
  echo "Example: git clone --depth 1 https://git.cinelerra-gg.org/goodguy/cinelerra.git cinelerra-gg"
  echo "Then re-run this script."
  exit 1
fi

cd cinelerra-gg
# Typical autotools/cmake flow varies by release — document exact steps after first successful build.
if [ -x ./configure ]; then
  ./configure --prefix=/usr
  make -j"$(nproc)"
  rm -rf "$PREFIX_ROOT"
  make DESTDIR="$PREFIX_ROOT" install
else
  echo "Configure script not found; follow Cinelerra GG build docs for this tree."
  exit 1
fi

mkdir -p "$PREFIX_ROOT/DEBIAN"
cat > "$PREFIX_ROOT/DEBIAN/control" <<EOF
Package: cinelerra-gg
Version: ${VERSION}-noxis1
Section: video
Priority: optional
Architecture: amd64
Maintainer: Noxis <noxis@localhost>
Description: Cinelerra GG Infinity (Noxis-built .deb)
 Video editor built from source for the Noxis remix. Not an AppImage.
EOF

dpkg-deb --build "$PREFIX_ROOT" "$ROOT/dist/cinelerra-gg_${VERSION}-noxis1_amd64.deb"
echo "Wrote $ROOT/dist/cinelerra-gg_${VERSION}-noxis1_amd64.deb"
