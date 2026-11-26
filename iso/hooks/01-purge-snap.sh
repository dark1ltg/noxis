#!/bin/bash
# Purge Snap stack and replaced default apps from a Kubuntu chroot.
# Safe to re-run. Does not install hold/block packages (no Mint-style apt pins).
set -euo pipefail
LIST="$(cd "$(dirname "$0")/../.." && pwd)/defaults/seed/purge.list"

export DEBIAN_FRONTEND=noninteractive

# Stop snapd early if present so purge succeeds.
systemctl stop snapd.socket snapd.service 2>/dev/null || true
systemctl disable snapd.socket snapd.service 2>/dev/null || true

pkgs=()
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  pkgs+=("$line")
done < "$LIST"

if [ "${#pkgs[@]}" -gt 0 ]; then
  apt-get purge -y "${pkgs[@]}" || true
  apt-get autoremove -y --purge || true
fi

# Remove leftover snap mounts/dirs if any
rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true

echo "01-purge-snap: done"
