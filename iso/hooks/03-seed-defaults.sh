#!/bin/bash
# Install Noxis seed packages from defaults/seed/install.list
# Expects local Noxis .debs already installed. Pre-accepts restricted-extras EULAs.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LIST="$ROOT/defaults/seed/install.list"
export DEBIAN_FRONTEND=noninteractive

echo 'ti-lucid-msttcorefonts msttcorefonts/accepted-mscorefonts-eula select true' | debconf-set-selections
echo 'ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true' | debconf-set-selections
echo 'kubuntu-restricted-addons kubuntu-restricted-addons/accept-eula boolean true' | debconf-set-selections 2>/dev/null || true

apt-get update

if ls "$ROOT/dist"/plasma-noxis-sideshell_*.deb >/dev/null 2>&1; then
  apt-get install -y "$ROOT/dist"/plasma-noxis-sideshell_*.deb \
    "$ROOT/dist"/noxis-look-and-feel_*.deb \
    "$ROOT/dist"/noxis-default-apps_*.deb \
    "$ROOT/dist"/noxis-desktop_*.deb
fi

if [ ! -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json ]; then
  echo "ERROR: plasma-noxis-sideshell not installed" >&2
  exit 1
fi

# Vendor debs (AppGrid / Meridian / Cinelerra) live under dist/vendor/.
# Fail hard when present paths are broken; skip quietly when the vendor tree is empty
# (Cubic/local remasters without vendored apps).
shopt -s nullglob
vendor_debs=(
  "$ROOT/dist/vendor"/cinelerra-gg_*.deb
  "$ROOT/dist/vendor"/appgrid_*.deb
  "$ROOT/dist/vendor"/meridian_*.deb
)
shopt -u nullglob
if [ ${#vendor_debs[@]} -gt 0 ]; then
  # Match remaster: AppGrid especially should not pull recommends.
  apt-get install -y --no-install-recommends "${vendor_debs[@]}"
fi

# Install seed packages individually: fail on core apps, warn only on optional codecs.
# Skip vivaldi-stable here — remaster installs it from a dedicated repo (hook 02).
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  case "$line" in
    noxis-*|plasma-noxis-*) continue ;;
    vivaldi-stable) continue ;;
    plasma-discover)
      apt-get install -y --no-install-recommends "$line"
      continue
      ;;
    kubuntu-restricted-extras|gstreamer1.0-*)
      apt-get install -y "$line" || echo "WARN: optional codec package skipped: $line" >&2
      continue
      ;;
  esac
  apt-get install -y "$line"
done < "$LIST"

if [ -d "$ROOT/defaults/vendor/debs" ]; then
  shopt -s nullglob
  extra=( "$ROOT/defaults/vendor/debs"/*.deb )
  shopt -u nullglob
  if [ ${#extra[@]} -gt 0 ]; then
    apt-get install -y --no-install-recommends "${extra[@]}"
  fi
fi

echo "03-seed-defaults: done"
