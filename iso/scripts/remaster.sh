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

# Always rebuild Noxis .debs from the current source tree so stale dist/*.deb
# packages from an earlier run are never shipped.
log "Building fresh Noxis .debs"
if [ -n "${SUDO_USER:-}" ] && id "${SUDO_USER}" >/dev/null 2>&1; then
  sudo -u "${SUDO_USER}" "$ROOT/scripts/build-debs.sh"
else
  "$ROOT/scripts/build-debs.sh"
fi

# Safe teardown of any leftover chroot mounts under $EDIT (e.g. after SIGKILL).
unmount_edit_tree() {
  [ -d "$EDIT" ] || return 0
  local m
  while IFS= read -r m; do
    [ -n "$m" ] && umount -l "$m" 2>/dev/null || true
  done < <(awk -v p="$EDIT/" 'index($2, p) == 1 { print $2 }' /proc/self/mounts | sort -r)
  if awk -v p="$EDIT/" 'index($2, p) == 1 { f=1 } END { exit !f }' /proc/self/mounts; then
    echo "ERROR: mounts still present under $EDIT; refusing to rm -rf" >&2
    exit 4
  fi
}

# Workdir is tied to the source ISO: a different ISO must never reuse
# extract/ or filesystem.squashfs.orig from a previous run.
ORIG_SQUASH="$WORKDIR/filesystem.squashfs.orig"
STAMP_FILE="$WORKDIR/source-iso.stamp"
ISO_STAMP="$(stat -c '%s:%Y' "$ISO_IN"):$(head -c 4194304 "$ISO_IN" | sha256sum | cut -d' ' -f1)"
if [ ! -f "$STAMP_FILE" ] || [ "$(cat "$STAMP_FILE")" != "$ISO_STAMP" ]; then
  log "Source ISO changed (or first run) — resetting extract/ and pristine squashfs"
  unmount_edit_tree
  rm -rf --one-file-system "$EXTRACT" "$ORIG_SQUASH" "$EDIT" "$WORKDIR/orig-extract"
  printf '%s' "$ISO_STAMP" > "$STAMP_FILE"
fi

# Extract ISO if needed (no iso9660 mount required)
if [ ! -f "$EXTRACT/casper/filesystem.squashfs" ]; then
  log "Extracting ISO → $EXTRACT"
  rm -rf --one-file-system "$EXTRACT"
  mkdir -p "$EXTRACT"
  xorriso -osirrox on -indev "$ISO_IN" -extract / "$EXTRACT"
fi

# Preserve the pristine squashfs from the *source ISO* (not a prior remaster
# output), then always rebuild $EDIT from it so new .debs are never skipped.
if [ ! -f "$ORIG_SQUASH" ]; then
  log "Extracting pristine squashfs from source ISO → $ORIG_SQUASH"
  rm -rf --one-file-system "$WORKDIR/orig-extract"
  mkdir -p "$WORKDIR/orig-extract"
  xorriso -osirrox on -indev "$ISO_IN" -extract /casper/filesystem.squashfs "$WORKDIR/orig-extract/casper-filesystem.squashfs"
  if [ -f "$WORKDIR/orig-extract/casper-filesystem.squashfs" ]; then
    mv -f "$WORKDIR/orig-extract/casper-filesystem.squashfs" "$ORIG_SQUASH"
  else
    echo "ERROR: could not extract pristine filesystem.squashfs from $ISO_IN" >&2
    exit 5
  fi
  rm -rf --one-file-system "$WORKDIR/orig-extract"
fi

log "Rebuilding edit tree from pristine squashfs (never reuse stale \$EDIT)"
unmount_edit_tree
rm -rf --one-file-system "$EDIT"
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
mkdir -p "$EDIT/run"
mount -t tmpfs tmpfs "$EDIT/run"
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
  > /etc/apt/sources.list.d/vivaldi-archive.list
apt-get update
apt-get install -y vivaldi-stable
test -f /usr/share/applications/vivaldi-stable.desktop
# Vivaldi's postinst may add its own source — keep exactly one to avoid Signed-By conflicts.
for f in /etc/apt/sources.list.d/*; do
  [ -f "$f" ] || continue
  case "$f" in /etc/apt/sources.list.d/vivaldi-archive.list) continue ;; esac
  if grep -q 'repo.vivaldi.com' "$f" 2>/dev/null; then rm -f "$f"; fi
done
apt-get update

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

# Required plasmoid and Plasma 6 hot-corner D-Bus service must exist
test -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json
test -d /usr/share/plasma/look-and-feel/org.noxis.desktop
test -x /usr/bin/noxis-hotcorner
test -x /usr/bin/noxis-cc-helpers
test -x /usr/bin/noxis-sideshell-dbus
test -f /usr/share/dbus-1/services/org.noxis.SideShell.service

REPO=/tmp/noxis-stage/repo

# Purge Snap stack + replaced apps (Firefox safe: Vivaldi already installed).
# Pass all currently-installed targets together so apt doesn't swap e.g.
# libreoffice-core -> libreoffice-core-nogui mid-loop.
purge_pkgs=()
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  if dpkg-query -W -f='${Status}\n' "$line" 2>/dev/null | grep -q 'install ok installed'; then
    purge_pkgs+=("$line")
  fi
done < "$REPO/defaults/seed/purge.list"
if [ "${#purge_pkgs[@]}" -gt 0 ]; then
  apt-get purge -y "${purge_pkgs[@]}"
fi
apt-get autoremove -y --purge || true
rm -rf /snap /var/snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true

# Seed packages one-by-one so a missing optional name does not abort.
# Install plasma-discover with --no-install-recommends so it never pulls
# plasma-discover-backend-snap / snapd back in.
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  case "$line" in
    noxis-*|plasma-noxis-*|vivaldi-stable) continue ;;
    plasma-discover)
      apt-get install -y --no-install-recommends "$line" || echo "WARN: seed skipped $line" >&2
      continue
      ;;
  esac
  apt-get install -y "$line" || echo "WARN: seed skipped $line" >&2
done < "$REPO/defaults/seed/install.list"

# Re-assert Vivaldi & sideshell present, and Snap / Firefox truly absent
test -f /usr/share/applications/vivaldi-stable.desktop
test -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json
for forbidden in snapd plasma-discover-backend-snap firefox; do
  if dpkg-query -W -f='${Status}\n' "$forbidden" 2>/dev/null | grep -q 'install ok installed'; then
    echo "ERROR: forbidden package still installed: $forbidden" >&2
    exit 13
  fi
done

# Sanitize Calamares installer modules so disk installs don't pull LibreOffice
# back in, run snap-seed-glue-emb against deleted /var/lib/snapd/seed, or
# remove okular / fail on already-purged packages in Minimal mode.
if [ -f /etc/calamares/modules/packages.conf ]; then
  sed -i -E '/libreoffice-(help|l10n)-/d' /etc/calamares/modules/packages.conf
fi
if [ -f /etc/calamares/settings.conf ]; then
  sed -i '/contextualprocess@pkgselect_snap_action/d' /etc/calamares/settings.conf
fi
if [ -f /etc/calamares/modules/pkgselect_snap_context.conf ]; then
  cat > /etc/calamares/modules/pkgselect_snap_context.conf <<'EOF'
---
dontChroot: true
timeout: 30
EOF
fi
if [ -f /etc/calamares/modules/pkgselect_context.conf ]; then
  sed -i -E 's/[[:space:]]+(okular|libreoffice\*|elisa|snapd)([[:space:]"]|$)/\2/g; s/[[:space:]]+(okular|libreoffice\*|elisa|snapd)([[:space:]"]|$)/\2/g' /etc/calamares/modules/pkgselect_context.conf
fi

# Look-and-feel / skel — do NOT write global /etc/xdg/kwinrc (session-wide chrome).
# Defaults come from the Look-and-Feel package + per-user skel.
# Leave mimeapps.list in /etc/xdg (not /etc/skel) so future noxis-default-apps
# updates are not shadowed by a static per-user copy.
install -d /etc/skel/.config
if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc /etc/skel/.config/kwinrc
fi
rm -f /etc/skel/.config/mimeapps.list
# Remove any previously remastered global kwinrc override
rm -f /etc/xdg/kwinrc

# Hide Plasma Welcome under both historical autostart IDs (package + force).
install -d /etc/xdg/autostart /etc/skel/.config/autostart
for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/xdg/autostart/$welcome"
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/skel/.config/autostart/$welcome"
done

# Override kubuntu-default-settings' BrowserApplication=firefox_firefox.desktop
# so KDE/Qt apps open links in Vivaldi instead of purged Firefox.
BROWSER_APP="vivaldi-stable.desktop"
if [ ! -f "/usr/share/applications/$BROWSER_APP" ]; then
  for candidate in firefox_firefox.desktop firefox.desktop org.mozilla.firefox.desktop org.kde.falkon.desktop; do
    if [ -f "/usr/share/applications/$candidate" ]; then
      BROWSER_APP="$candidate"
      break
    fi
  done
fi

cat > /etc/skel/.config/kdeglobals <<EOF
[General]
ColorScheme=BreezeDark
BrowserApplication=$BROWSER_APP
font=Ubuntu,10,-1,5,50,0,0,0,0,0
menuFont=Ubuntu,10,-1,5,50,0,0,0,0,0
smallestReadableFont=Ubuntu,8,-1,5,50,0,0,0,0,0
toolBarFont=Ubuntu,9,-1,5,50,0,0,0,0,0
fixed=Ubuntu Mono,10,-1,5,50,0,0,0,0,0

[KDE]
LookAndFeelPackage=org.noxis.desktop
DefaultDarkLookAndFeel=org.noxis.desktop
DefaultLightLookAndFeel=org.noxis.desktop

[Icons]
Theme=breeze-dark

[WM]
activeFont=Ubuntu Medium,10,-1,5,57,0,0,0,0,0
EOF

cat > /etc/skel/.config/plasmarc <<'EOF'
[Theme]
name=breeze-dark
EOF

# Mirror into /etc/xdg so XDG_CONFIG_DIRS resolves Noxis ahead of
# /usr/share/kubuntu-default-settings/kf5-settings even on config resets.
install -d /etc/xdg
install -m 0644 /etc/skel/.config/kdeglobals /etc/xdg/kdeglobals
install -m 0644 /etc/skel/.config/plasmarc /etc/xdg/plasmarc

# Override Kubuntu About This System metadata
cat > /etc/xdg/kcm-about-distrorc <<'EOF'
[General]
Name=Noxis
UseOSReleaseVersion=false
Version=26.04.1 LTS
Website=https://github.com/dark1ltg/noxis
EOF

# Live casper user (kubuntu/ubuntu) may already exist — seed full skel config
# there too so first boot never misses kdeglobals, plasmarc, mimeapps, or kwinrc.
for liveuser in kubuntu ubuntu; do
  if id "$liveuser" >/dev/null 2>&1; then
    home=$(getent passwd "$liveuser" | cut -d: -f6)
    if [ -n "$home" ] && [ -d "$home" ]; then
      install -d -o "$liveuser" -g "$liveuser" "$home/.config" "$home/.config/autostart"
      for cfg in kwinrc kdeglobals plasmarc; do
        if [ -f "/etc/skel/.config/$cfg" ]; then
          install -m 0644 -o "$liveuser" -g "$liveuser" "/etc/skel/.config/$cfg" "$home/.config/$cfg"
        fi
      done
      rm -f "$home/.config/mimeapps.list"
      for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
        printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "$home/.config/autostart/$welcome"
        chown "$liveuser:$liveuser" "$home/.config/autostart/$welcome"
      done
    fi
  fi
done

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

log "Refreshing casper manifests to match the remastered rootfs"
INSTALLED_NAMES="$WORKDIR/installed-packages.txt"
chroot "$EDIT" dpkg-query -W -f='${Package}\n' | sort -u > "$INSTALLED_NAMES"
chroot "$EDIT" dpkg-query -W -f='${Package}\t${Version}\n' > "$EXTRACT/casper/filesystem.manifest"
for rm_manifest in "$EXTRACT"/casper/filesystem.manifest-remove "$EXTRACT"/casper/filesystem.manifest-minimal-remove; do
  [ -f "$rm_manifest" ] || continue
  grep -Fxf "$INSTALLED_NAMES" "$rm_manifest" > "$rm_manifest.new" || true
  mv -f "$rm_manifest.new" "$rm_manifest"
done

cleanup_chroot
trap - EXIT

log "Rebuilding filesystem.squashfs"
rm -f "$EXTRACT/casper/filesystem.squashfs"
# Keep /boot inside filesystem.squashfs (matches upstream Kubuntu squashfs and
# ensures Calamares disk installs have /boot, config-*, System.map-*, grub/*).
mksquashfs "$EDIT" "$EXTRACT/casper/filesystem.squashfs" \
  -comp xz -noappend -no-progress

printf '%s' "$(du -sx --block-size=1 "$EDIT" | cut -f1)" > "$EXTRACT/casper/filesystem.size"

log "Updating md5sum.txt"
(
  cd "$EXTRACT"
  find . -type f ! -name 'md5sum.txt' ! -path '*/boot.catalog' -print0 | xargs -0 md5sum > md5sum.txt
)

VOLID="Noxis 26.04.1 LTS amd64"
log "Writing hybrid ISO from source boot layout → $OUT_ISO"
rm -f "$OUT_ISO"
python3 "$XORRISO_HELPER" "$ISO_IN" "$OUT_ISO" "$VOLID" "$EXTRACT" \
  2>"$WORKDIR/xorriso-build.log"

ls -lh "$OUT_ISO"
sha256sum "$OUT_ISO" | tee "$OUT_ISO.sha256"
log "Done: $OUT_ISO"
