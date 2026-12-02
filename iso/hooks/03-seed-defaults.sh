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

if ls "$ROOT/dist"/cinelerra-gg_*.deb >/dev/null 2>&1; then
  apt-get install -y "$ROOT/dist"/cinelerra-gg_*.deb || true
fi

pkgs=()
norec_pkgs=()
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  case "$line" in
    noxis-*|plasma-noxis-*) continue ;;
    plasma-discover) norec_pkgs+=("$line"); continue ;;
  esac
  pkgs+=("$line")
done < "$LIST"

if [ "${#pkgs[@]}" -gt 0 ]; then
  apt-get install -y "${pkgs[@]}" || {
    echo "WARN: some seed packages missing from archive; continuing." >&2
  }
fi
if [ "${#norec_pkgs[@]}" -gt 0 ]; then
  apt-get install -y --no-install-recommends "${norec_pkgs[@]}" || {
    echo "WARN: some no-recommends seed packages missing from archive; continuing." >&2
  }
fi

if [ -d "$ROOT/defaults/vendor/debs" ]; then
  apt-get install -y "$ROOT/defaults/vendor/debs"/*.deb || true
fi

echo "03-seed-defaults: done"
