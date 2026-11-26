#!/bin/bash
# Unattended Noxis remaster from a Kubuntu desktop ISO.
# Usage: sudo ./iso/scripts/remaster.sh /path/to/kubuntu-26.04*.iso [/path/to/workdir]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ISO_IN="${1:-}"
WORKDIR="${2:-/agent/iso-build}"
OUT_ISO="${NOXIS_OUT_ISO:-$WORKDIR/noxis-26.04.1-amd64.iso}"
XORRISO_HELPER="$ROOT/iso/scripts/xorriso-from-source.py"

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo $0 <kubuntu.iso> [workdir]" >&2
  exit 1
fi
if [ -z "$ISO_IN" ] || [ ! -f "$ISO_IN" ]; then
  echo "Usage: $0 /path/to/kubuntu-desktop-amd64.iso [workdir]" >&2
  exit 2
fi
if [ ! -f "$XORRISO_HELPER" ]; then
  echo "Missing $XORRISO_HELPER" >&2
  exit 3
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

# Preserve the pristine squashfs from the *source ISO* (not a prior remaster
# output), then always rebuild $EDIT from it so new .debs are never skipped.
ORIG_SQUASH="$WORKDIR/filesystem.squashfs.orig"
if [ ! -f "$ORIG_SQUASH" ]; then
  log "Extracting pristine squashfs from source ISO → $ORIG_SQUASH"
  rm -rf "$WORKDIR/orig-extract"
  mkdir -p "$WORKDIR/orig-extract"
  xorriso -osirrox on -indev "$ISO_IN" -extract /casper/filesystem.squashfs "$WORKDIR/orig-extract/"
  # xorriso may write casper/filesystem.squashfs under the target dir
  if [ -f "$WORKDIR/orig-extract/casper/filesystem.squashfs" ]; then
    mv -f "$WORKDIR/orig-extract/casper/filesystem.squashfs" "$ORIG_SQUASH"
  elif [ -f "$WORKDIR/orig-extract/filesystem.squashfs" ]; then
    mv -f "$WORKDIR/orig-extract/filesystem.squashfs" "$ORIG_SQUASH"
  else
    # Fallback: copy from extract tree only if it still matches first ISO extract
    cp -f "$EXTRACT/casper/filesystem.squashfs" "$ORIG_SQUASH"
  fi
  rm -rf "$WORKDIR/orig-extract"
fi

log "Rebuilding edit tree from pristine squashfs (never reuse stale \$EDIT)"
rm -rf "$EDIT"
unsquashfs -d "$EDIT" "$ORIG_SQUASH"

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
cp -a "$ROOT/dist"/*.deb "$STAGE/dist/"
cp -a "$ROOT/iso" "$ROOT/defaults" "$ROOT/plasmoids" "$ROOT/look-and-feel" "$ROOT/kwin" "$ROOT/scripts" "$STAGE/repo/"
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

apt-get update

# Pre-accept restricted extras / EULA prompts (noninteractive remaster)
echo 'ti-lucid-msttcorefonts msttcorefonts/accepted-mscorefonts-eula select true' | debconf-set-selections
echo 'ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true' | debconf-set-selections
echo 'kubuntu-restricted-addons kubuntu-restricted-addons/accept-eula boolean true' | debconf-set-selections 2>/dev/null || true

# --- Vivaldi BEFORE Firefox purge so MIME never points at a missing browser ---
if ! command -v curl >/dev/null 2>&1; then
  apt-get install -y curl ca-certificates gnupg
fi
KEYRING=/usr/share/keyrings/vivaldi-archive-keyring.gpg
if [ ! -f "$KEYRING" ]; then
  curl -fsSL https://repo.vivaldi.com/archive/linux_signing_key.pub | gpg --dearmor -o "$KEYRING"
fi
echo "deb [signed-by=$KEYRING arch=amd64] https://repo.vivaldi.com/archive/deb/ stable main" \
  > /etc/apt/sources.list.d/vivaldi.list
apt-get update
apt-get install -y vivaldi-stable
test -f /usr/share/applications/vivaldi-stable.desktop

# Local Noxis debs — MUST succeed (no || true)
shopt -s nullglob
debs=(/tmp/noxis-stage/dist/*.deb)
if [ ${#debs[@]} -eq 0 ]; then
  echo "ERROR: no Noxis .debs staged in /tmp/noxis-stage/dist" >&2
  exit 10
fi
apt-get install -y "${debs[@]}"
apt-get -f install -y
# Fail remaster if any package is half-configured / unpack failures remain
audit="$(dpkg --audit 2>&1 || true)"
if [ -n "$audit" ]; then
  echo "ERROR: dpkg audit reported issues:" >&2
  echo "$audit" >&2
  exit 11
fi
# Fail on packages not in a clean installed state (ii/hi/ri/ni).
broken="$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 !~ /^(ii|hi|ri|ni)/ {print}' || true)"
if [ -n "$broken" ]; then
  echo "ERROR: packages not in a clean installed state:" >&2
  echo "$broken" >&2
  exit 12
fi

# Required plasmoid must exist for the Look-and-Feel panel layout
test -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json
test -d /usr/share/plasma/look-and-feel/org.noxis.desktop
test -x /usr/bin/noxis-hotcorner

REPO=/tmp/noxis-stage/repo

# Purge Snap stack + replaced apps (Firefox safe: Vivaldi already installed)
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  apt-get purge -y "$line" 2>/dev/null || true
done < "$REPO/defaults/seed/purge.list"
apt-get autoremove -y --purge || true
rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true

# Seed packages one-by-one so a missing optional name does not abort
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  case "$line" in
    noxis-*|plasma-noxis-*|vivaldi-stable) continue ;;
  esac
  apt-get install -y "$line" || echo "WARN: seed skipped $line" >&2
done < "$REPO/defaults/seed/install.list"

# Re-assert Vivaldi still present after purge/autoremove
test -f /usr/share/applications/vivaldi-stable.desktop
test -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json

# Look-and-feel / skel — do NOT write global /etc/xdg/kwinrc (session-wide chrome).
# Defaults come from the Look-and-Feel package + per-user skel.
install -d /etc/skel/.config
if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc /etc/skel/.config/kwinrc
fi
if [ -f /etc/xdg/mimeapps.list ]; then
  install -m 0644 /etc/xdg/mimeapps.list /etc/skel/.config/mimeapps.list
fi
# Remove any previously remastered global kwinrc override
rm -f /etc/xdg/kwinrc

# Hide Plasma Welcome under both historical autostart IDs (package + force).
install -d /etc/xdg/autostart /etc/skel/.config/autostart
for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/xdg/autostart/$welcome"
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/skel/.config/autostart/$welcome"
done

# Live casper user (kubuntu/ubuntu) may already exist — seed LaF there too
# so first boot does not miss skel-only kwinrc / Welcome hides.
for liveuser in kubuntu ubuntu; do
  if id "$liveuser" >/dev/null 2>&1; then
    home=$(getent passwd "$liveuser" | cut -d: -f6)
    if [ -n "$home" ] && [ -d "$home" ]; then
      install -d -o "$liveuser" -g "$liveuser" "$home/.config" "$home/.config/autostart"
      if [ -f /usr/share/noxis/kwinrc ]; then
        install -m 0644 -o "$liveuser" -g "$liveuser" /usr/share/noxis/kwinrc "$home/.config/kwinrc"
      fi
      for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
        printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "$home/.config/autostart/$welcome"
        chown "$liveuser:$liveuser" "$home/.config/autostart/$welcome"
      done
    fi
  fi
done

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

cat > /etc/skel/.config/plasmarc <<'EOF'
[Theme]
name=breeze-dark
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
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf 2>/dev/null || true
CHROOT

cleanup_chroot
trap - EXIT

log "Rebuilding filesystem.squashfs"
rm -f "$EXTRACT/casper/filesystem.squashfs"
mksquashfs "$EDIT" "$EXTRACT/casper/filesystem.squashfs" \
  -comp xz -e boot -noappend -no-progress

printf '%s' "$(du -sx --block-size=1 "$EDIT" | cut -f1)" > "$EXTRACT/casper/filesystem.size"

log "Updating md5sum.txt"
(
  cd "$EXTRACT"
  find . -type f -print0 | xargs -0 md5sum | grep -v 'boot.catalog' | grep -v './md5sum.txt' > md5sum.txt
)

VOLID="Noxis 26.04.1 LTS amd64"
log "Writing hybrid ISO from source boot layout → $OUT_ISO"
rm -f "$OUT_ISO"
python3 "$XORRISO_HELPER" "$ISO_IN" "$OUT_ISO" "$VOLID" "$EXTRACT" \
  2>"$WORKDIR/xorriso-build.log"

ls -lh "$OUT_ISO"
sha256sum "$OUT_ISO" | tee "$OUT_ISO.sha256"
log "Done: $OUT_ISO"
