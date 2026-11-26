#!/bin/bash
# Install Noxis seed packages from defaults/seed/install.list
# Expects local Noxis .debs already installed or available via apt.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LIST="$ROOT/defaults/seed/install.list"
export DEBIAN_FRONTEND=noninteractive

# Prefer local dist/ debs when present
if ls "$ROOT/dist"/plasma-noxis-sideshell_*.deb >/dev/null 2>&1; then
  apt-get install -y "$ROOT/dist"/plasma-noxis-sideshell_*.deb \
    "$ROOT/dist"/noxis-look-and-feel_*.deb \
    "$ROOT/dist"/noxis-default-apps_*.deb \
    "$ROOT/dist"/noxis-desktop_*.deb || true
fi

# Cinelerra GG if built
if ls "$ROOT/dist"/cinelerra-gg_*.deb >/dev/null 2>&1; then
  apt-get install -y "$ROOT/dist"/cinelerra-gg_*.deb || true
fi

pkgs=()
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  # Skip Noxis metapackages if already handled as local debs
  case "$line" in
    noxis-*|plasma-noxis-*) continue ;;
  esac
  pkgs+=("$line")
done < "$LIST"

apt-get update
if [ "${#pkgs[@]}" -gt 0 ]; then
  apt-get install -y "${pkgs[@]}" || {
    echo "WARN: some seed packages missing from archive; continuing." >&2
  }
fi

# Drop AppGrid / Meridian placeholders if vendored later
if [ -d "$ROOT/defaults/vendor/debs" ]; then
  apt-get install -y "$ROOT/defaults/vendor/debs"/*.deb || true
fi

echo "03-seed-defaults: done"
