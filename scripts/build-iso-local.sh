#!/bin/bash
# Build a Noxis ISO on your own machine (Debian/Ubuntu host, needs sudo + ~25 GB free).
# Usage: ./scripts/build-iso-local.sh [workdir]   (default: ./iso-build)
# Result: <workdir>/noxis-26.04.1-amd64.iso (+ .sha256)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORKDIR="${1:-$ROOT/iso-build}"
WORKDIR="$(mkdir -p "$WORKDIR" && cd "$WORKDIR" && pwd)"
BASE_URL="https://cdimage.ubuntu.com/kubuntu/releases/26.04.1/release"
ISO_NAME="kubuntu-26.04.1-desktop-amd64.iso"
SRC_ISO="$WORKDIR/$ISO_NAME"

need() { command -v "$1" >/dev/null 2>&1; }

if ! need xorriso || ! need mksquashfs || ! need unsquashfs || ! need curl || ! need python3; then
  echo "Installing build tools (sudo)…"
  sudo apt-get update
  sudo apt-get install -y xorriso squashfs-tools curl gnupg python3
fi

if [ ! -f "$SRC_ISO" ]; then
  echo "Downloading $ISO_NAME …"
  curl -fL -C - -o "$SRC_ISO" "$BASE_URL/$ISO_NAME"
fi

echo "Verifying checksum…"
expected="$(curl -fsSL "$BASE_URL/SHA256SUMS" | awk -v n="*$ISO_NAME" '$2 == n || $2 == "'"$ISO_NAME"'" {print $1}')"
actual="$(sha256sum "$SRC_ISO" | cut -d' ' -f1)"
if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
  echo "ERROR: checksum mismatch for $SRC_ISO (expected '$expected', got '$actual')" >&2
  exit 1
fi

"$ROOT/scripts/build-debs.sh"
sudo "$ROOT/iso/scripts/remaster.sh" "$SRC_ISO" "$WORKDIR"

echo
echo "Done: $WORKDIR/noxis-26.04.1-amd64.iso"
echo "Write to USB:  sudo dd if=$WORKDIR/noxis-26.04.1-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync"
echo "Or test in QEMU: qemu-system-x86_64 -m 4096 -enable-kvm -cdrom $WORKDIR/noxis-26.04.1-amd64.iso"
