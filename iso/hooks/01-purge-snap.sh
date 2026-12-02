#!/bin/bash
# Purge Snap stack and replaced default apps from a Kubuntu chroot.
# Safe to re-run. Does not install hold/block packages (no Mint-style apt pins).
# IMPORTANT: run 02-vivaldi-repo.sh BEFORE this so Firefox is not removed first.
set -euo pipefail
LIST="$(cd "$(dirname "$0")/../.." && pwd)/defaults/seed/purge.list"

export DEBIAN_FRONTEND=noninteractive

if [ ! -f /usr/share/applications/vivaldi-stable.desktop ]; then
  echo "ERROR: Vivaldi not installed — run 02-vivaldi-repo.sh before purging Firefox" >&2
  exit 1
fi

systemctl stop snapd.socket snapd.service 2>/dev/null || true
systemctl disable snapd.socket snapd.service 2>/dev/null || true

# Only pass currently-installed packages so a package absent from the archive
# (e.g. appimagelauncher) never aborts the entire apt-get purge invocation.
pkgs=()
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  if dpkg-query -W -f='${Status}\n' "$line" 2>/dev/null | grep -q 'install ok installed'; then
    pkgs+=("$line")
  fi
done < "$LIST"

if [ "${#pkgs[@]}" -gt 0 ]; then
  apt-get purge -y "${pkgs[@]}"
  apt-get autoremove -y --purge || true
fi

rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true

echo "01-purge-snap: done"
