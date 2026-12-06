#!/bin/bash
# Validate inputs and print/run the Cubic-oriented remaster checklist.
# Full unattended squashfs rewrite requires root + a Kubuntu 26.04 ISO.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ISO_PATH="${1:-}"

echo "=== Noxis remaster stub ==="
echo "Repo: $ROOT"

if [ -z "$ISO_PATH" ]; then
  echo "Usage: $0 /path/to/kubuntu-26.04-desktop-amd64.iso"
  echo
  echo "This environment may not have a Kubuntu ISO. Build Noxis .debs first:"
  echo "  make package"
  echo "Then remaster with Cubic using iso/README.md and iso/hooks/."
  exit 2
fi

if [ ! -f "$ISO_PATH" ]; then
  echo "ERROR: ISO not found: $ISO_PATH" >&2
  exit 1
fi

echo "ISO: $ISO_PATH ($(du -h "$ISO_PATH" | awk '{print $1}'))"

if ! ls "$ROOT/dist"/*.deb >/dev/null 2>&1; then
  echo "Building Noxis .debs…"
  "$ROOT/scripts/build-debs.sh"
fi

echo
echo "Ready for Cubic / manual remaster:"
echo "  1. Open Cubic with $ISO_PATH"
echo "  2. Copy $ROOT/dist/*.deb into the chroot"
echo "  3. Run hooks in order (Vivaldi before snap purge):"
for h in 02-vivaldi-repo.sh 01-purge-snap.sh 03-seed-defaults.sh 04-apply-look-and-feel.sh 05-live-identity.sh; do
  echo "       bash $ROOT/iso/hooks/$h"
done
echo "  4. Produce noxis-26.04-amd64.iso"
echo
echo "Automated squashfs extract/rebuild is not run here (needs root + live session)."
exit 0
