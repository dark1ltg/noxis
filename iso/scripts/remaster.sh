#!/bin/bash
# Unattended Noxis remaster from a Kubuntu desktop ISO.
# Usage: sudo ./iso/scripts/remaster.sh /path/to/kubuntu-26.04*.iso [/path/to/workdir]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ISO_IN="${1:-}"
WORKDIR="${2:-/agent/iso-build}"
OUT_ISO="${NOXIS_OUT_ISO:-$WORKDIR/noxis-26.04.1-amd64.iso}"

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo $0 <kubuntu.iso> [workdir]" >&2
  exit 1
fi
if [ -z "$ISO_IN" ] || [ ! -f "$ISO_IN" ]; then
  echo "Usage: $0 /path/to/kubuntu-desktop-amd64.iso [workdir]" >&2
  exit 2
fi

export DEBIAN_FRONTEND=noninteractive
mkdir -p "$WORKDIR"
EXTRACT="$WORKDIR/extract"
EDIT="$WORKDIR/edit"
LOG="$WORKDIR/remaster.log"

log() { echo "[noxis-remaster] $*" | tee -a "$LOG"; }

# Build Noxis .debs if missing
if ! ls "$ROOT/dist"/plasma-noxis-sideshell_*.deb >/dev/null 2>&1; then
  log "Building Noxis .debs"
  sudo -u "${SUDO_USER:-ubuntu}" "$ROOT/scripts/build-debs.sh" || "$ROOT/scripts/build-debs.sh"
fi

# Extract ISO if needed (no iso9660 mount required)
if [ ! -f "$EXTRACT/casper/filesystem.squashfs" ]; then
  log "Extracting ISO → $EXTRACT"
  rm -rf "$EXTRACT"
  mkdir -p "$EXTRACT"
  xorriso -osirrox on -indev "$ISO_IN" -extract / "$EXTRACT"
fi

# Unsquash rootfs
if [ ! -d "$EDIT/etc" ]; then
  log "Unsquashing filesystem.squashfs → $EDIT"
  rm -rf "$EDIT"
  unsquashfs -d "$EDIT" "$EXTRACT/casper/filesystem.squashfs"
fi

cleanup_chroot() {
  umount "$EDIT/proc" 2>/dev/null || true
  umount "$EDIT/sys" 2>/dev/null || true
  umount "$EDIT/dev/pts" 2>/dev/null || true
  umount "$EDIT/dev" 2>/dev/null || true
  umount "$EDIT/run" 2>/dev/null || true
}
trap cleanup_chroot EXIT

log "Preparing chroot mounts"
mount --bind /proc "$EDIT/proc"
mount --bind /sys "$EDIT/sys"
mount --bind /dev "$EDIT/dev"
mount --bind /dev/pts "$EDIT/dev/pts" || true
mount --bind /run "$EDIT/run" || true
# Live images often have resolv.conf as a dangling symlink into /run
rm -f "$EDIT/etc/resolv.conf"
cp /etc/resolv.conf "$EDIT/etc/resolv.conf"

# Stage Noxis assets + debs into chroot
STAGE="$EDIT/tmp/noxis-stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/dist" "$STAGE/repo"
cp -a "$ROOT/dist"/*.deb "$STAGE/dist/" 2>/dev/null || true
cp -a "$ROOT/iso" "$ROOT/defaults" "$ROOT/plasmoids" "$ROOT/look-and-feel" "$ROOT/kwin" "$ROOT/scripts" "$STAGE/repo/"
# Point hooks at staged tree
ln -sfn /tmp/noxis-stage/repo "$EDIT/tmp/noxis-repo"

log "Installing Noxis packages inside chroot"
chroot "$EDIT" /bin/bash -e <<'CHROOT'
export DEBIAN_FRONTEND=noninteractive
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"

# Live ISO apt often pins file:/cdrom — disable so network mirrors work in chroot
sed -i 's/^deb cdrom:/# deb cdrom:/' /etc/apt/sources.list 2>/dev/null || true
rm -f /etc/apt/sources.list.d/cdrom*.list /etc/apt/sources.list.d/*cdrom* 2>/dev/null || true
find /etc/apt -type f \( -name '*.list' -o -name '*.sources' \) -print0 2>/dev/null \
  | xargs -0 sed -i '/file:\/cdrom/d' 2>/dev/null || true

apt-get update || true

# Local Noxis debs first
shopt -s nullglob
debs=(/tmp/noxis-stage/dist/*.deb)
if [ ${#debs[@]} -gt 0 ]; then
  apt-get install -y "${debs[@]}" || dpkg -i "${debs[@]}" || true
  apt-get -f install -y || true
fi

# Purge / seed / look-and-feel using staged hooks (paths rewritten)
REPO=/tmp/noxis-stage/repo
# Inline purge from list (hooks assume repo relative paths)
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  apt-get purge -y "$line" 2>/dev/null || true
done < "$REPO/defaults/seed/purge.list"
apt-get autoremove -y --purge || true
rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true

# Seed packages one-by-one so a missing name does not abort the rest
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  case "$line" in
    noxis-*|plasma-noxis-*|vivaldi-stable) continue ;;
  esac
  apt-get install -y "$line" || echo "WARN: seed skipped $line" >&2
done < "$REPO/defaults/seed/install.list"

# Vivaldi official repo (best-effort)
if command -v curl >/dev/null 2>&1 || apt-get install -y curl ca-certificates gnupg; then
  KEYRING=/usr/share/keyrings/vivaldi-archive-keyring.gpg
  if [ ! -f "$KEYRING" ]; then
    curl -fsSL https://repo.vivaldi.com/archive/linux_signing_key.pub | gpg --dearmor -o "$KEYRING" || true
  fi
  if [ -f "$KEYRING" ]; then
    echo "deb [signed-by=$KEYRING arch=amd64] https://repo.vivaldi.com/archive/deb/ stable main" \
      > /etc/apt/sources.list.d/vivaldi.list
    apt-get update || true
    apt-get install -y vivaldi-stable || true
  fi
fi

# Look-and-feel / skel
install -d /etc/xdg /etc/skel/.config
if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc /etc/xdg/kwinrc
  install -m 0644 /usr/share/noxis/kwinrc /etc/skel/.config/kwinrc
fi
if [ -f /etc/xdg/mimeapps.list ]; then
  install -m 0644 /etc/xdg/mimeapps.list /etc/skel/.config/mimeapps.list
fi
cat > /etc/skel/.config/kdeglobals <<'EOF'
[General]
ColorScheme=BreezeDark
font=Ubuntu,10,-1,5,50,0,0,0,0,0
menuFont=Ubuntu,10,-1,5,50,0,0,0,0,0
smallestReadableFont=Ubuntu,8,-1,5,50,0,0,0,0,0
toolBarFont=Ubuntu,9,-1,5,50,0,0,0,0,0
fixed=Ubuntu Mono,10,-1,5,50,0,0,0,0,0

[KDE]
LookAndFeelPackage=org.noxis.desktop

[Icons]
Theme=breeze-dark

[WM]
activeFont=Ubuntu Medium,10,-1,5,57,0,0,0,0,0
EOF

# Branding crumbs
mkdir -p /etc/noxis
echo "Noxis 26.04.1" > /etc/noxis/issue
printf 'Noxis 26.04.1 LTS \\n \\l\n' > /etc/issue
printf 'Noxis 26.04.1 LTS\n' > /etc/issue.net

# Cleanup for smaller squashfs
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/noxis-stage /tmp/noxis-repo
rm -f /etc/resolv.conf
# restore typical live resolv stub if missing
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf 2>/dev/null || true
CHROOT

cleanup_chroot
trap - EXIT

log "Rebuilding filesystem.squashfs"
rm -f "$EXTRACT/casper/filesystem.squashfs"
# Match common Ubuntu settings; xz is slow but smaller
mksquashfs "$EDIT" "$EXTRACT/casper/filesystem.squashfs" \
  -comp xz -e boot -noappend -no-progress

printf '%s' "$(du -sx --block-size=1 "$EDIT" | cut -f1)" > "$EXTRACT/casper/filesystem.size"

log "Updating md5sum.txt"
(
  cd "$EXTRACT"
  find . -type f -print0 | xargs -0 md5sum | grep -v 'boot.catalog' | grep -v './md5sum.txt' > md5sum.txt
)

# Volume label — reuse Kubuntu boot recipe with Noxis volume id
VOLID="Noxis 26.04.1 LTS amd64"
log "Writing hybrid ISO → $OUT_ISO"
rm -f "$OUT_ISO"

# Exact boot layout from: xorriso -indev <src> -report_system_area as_mkisofs
# EFI partition interval is absolute blocks on the *source* ISO.
xorriso -as mkisofs \
  -r -V "$VOLID" \
  -o "$OUT_ISO" \
  -J -joliet-long \
  -l \
  --grub2-mbr --interval:local_fs:0s-15s:zero_mbrpt,zero_gpt:"$ISO_IN" \
  --protective-msdos-label \
  -partition_cyl_align off \
  -partition_offset 16 \
  --mbr-force-bootable \
  -append_partition 2 28732ac11ff8d211ba4b00a0c93ec93b \
      --interval:local_fs:9897224d-9907519d::"$ISO_IN" \
  -appended_part_as_gpt \
  -iso_mbr_part_type a2a0d0ebe5b9334487c068b6b72699c7 \
  -c boot.catalog \
  -b boot/grub/i386-pc/eltorito.img \
  -no-emul-boot \
  -boot-load-size 4 \
  -boot-info-table \
  --grub2-boot-info \
  -eltorito-alt-boot \
  -e '--interval:appended_partition_2_start_2474306s_size_10296d:all::' \
  -no-emul-boot \
  -boot-load-size 10296 \
  "$EXTRACT" 2>"$WORKDIR/xorriso-build.log"

ls -lh "$OUT_ISO"
sha256sum "$OUT_ISO" | tee "$OUT_ISO.sha256"
log "Done: $OUT_ISO"
