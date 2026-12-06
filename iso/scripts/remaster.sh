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

# Always rebuild Noxis .debs and fetch/build vendor .debs (AppGrid, Meridian, Cinelerra-GG)
log "Building fresh Noxis .debs & vendor .debs"
if [ -n "${SUDO_USER:-}" ] && id "${SUDO_USER}" >/dev/null 2>&1; then
  sudo -u "${SUDO_USER}" "$ROOT/scripts/build-debs.sh"
  sudo -u "${SUDO_USER}" "$ROOT/scripts/build-vendor-debs.sh"
else
  "$ROOT/scripts/build-debs.sh"
  "$ROOT/scripts/build-vendor-debs.sh"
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
  chmod -R u+w "$EXTRACT"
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
  unmount_edit_tree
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

# Stage Noxis assets + debs + vendor debs into chroot
STAGE="$EDIT/tmp/noxis-stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/dist" "$STAGE/vendor" "$STAGE/repo"
cp -a "$ROOT/dist"/*.deb "$STAGE/dist/"
cp -a "$ROOT/dist/vendor"/*.deb "$STAGE/vendor/"
cp -a "$ROOT/iso" "$ROOT/defaults" "$ROOT/plasmoids" "$ROOT/look-and-feel" "$ROOT/kwin" "$ROOT/scripts" "$STAGE/repo/"
ln -sfn /tmp/noxis-stage/repo "$EDIT/tmp/noxis-repo"

log "Installing Noxis packages inside chroot"
cat > "$STAGE/chroot-run.sh" <<'CHROOT'
#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"

# Back up live ISO cdrom apt sources before temporarily disabling them so
# Calamares (before_bootloader_context.conf & shellprocess_rmcdrom.conf) still
# finds /etc/apt/sources.list.d/cdrom.sources on disk installs.
APT_BACKUP=/tmp/noxis-apt-backup
rm -rf "$APT_BACKUP"
mkdir -p "$APT_BACKUP/sources.list.d"
shopt -s nullglob
for f in /etc/apt/sources.list.d/*cdrom*; do
  cp -a "$f" "$APT_BACKUP/sources.list.d/"
  rm -f "$f"
done
if [ -f /etc/apt/sources.list ]; then
  cp -a /etc/apt/sources.list "$APT_BACKUP/sources.list"
  sed -i 's/^deb cdrom:/# deb cdrom:/' /etc/apt/sources.list || true
fi
for f in /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
  if grep -q 'file:/cdrom' "$f" 2>/dev/null; then
    cp -a "$f" "$APT_BACKUP/sources.list.d/"
    sed -i '/file:\/cdrom/d' "$f" || true
  fi
done
shopt -u nullglob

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
  tmp_key="${KEYRING}.tmp"
  rm -f "$tmp_key"
  curl -fsSL https://repo.vivaldi.com/archive/linux_signing_key.pub | gpg --dearmor -o "$tmp_key"
  test -s "$tmp_key"
  chmod 0644 "$tmp_key"
  mv -f "$tmp_key" "$KEYRING"
fi
ARCH="$(dpkg --print-architecture 2>/dev/null || echo amd64)"
case "$ARCH" in
  amd64) ;;
  *)
    echo "ERROR: Vivaldi archive only publishes amd64 (host arch=$ARCH)" >&2
    exit 12
    ;;
esac
echo "deb [signed-by=$KEYRING arch=${ARCH}] https://repo.vivaldi.com/archive/deb/ stable main" \
  > /etc/apt/sources.list.d/vivaldi-archive.list
apt-get update
apt-get install -y vivaldi-stable
test -f /usr/share/applications/vivaldi-stable.desktop
# Prefer Vivaldi's own postinst-managed source/keyring (keeps cron key rotation
# working) and drop our bootstrap source to avoid Signed-By conflicts.
has_native_vivaldi_src=0
for f in /etc/apt/sources.list.d/*; do
  [ -f "$f" ] || continue
  case "$f" in /etc/apt/sources.list.d/vivaldi-archive.list) continue ;; esac
  if grep -q 'repo.vivaldi.com' "$f" 2>/dev/null; then
    has_native_vivaldi_src=1
    break
  fi
done
if [ "$has_native_vivaldi_src" -eq 1 ]; then
  rm -f /etc/apt/sources.list.d/vivaldi-archive.list "$KEYRING"
fi
apt-get update

# Local Noxis debs — MUST succeed (no || true)
shopt -s nullglob
debs=(/tmp/noxis-stage/dist/*.deb)
shopt -u nullglob
if [ ${#debs[@]} -eq 0 ]; then
  echo "ERROR: no Noxis .debs staged in /tmp/noxis-stage/dist" >&2
  exit 10
fi
apt-get install -y "${debs[@]}"
apt-get -f install -y

# Required plasmoid and Plasma 6 hot-corner D-Bus service must exist
test -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json
test -d /usr/share/plasma/look-and-feel/org.noxis.desktop
test -x /usr/bin/noxis-hotcorner
test -x /usr/bin/noxis-cc-helpers
test -x /usr/bin/noxis-sideshell-dbus
test -x /usr/bin/noxis-sideshell-launch
test -f /usr/share/noxis/pin-sideshell.js
test -f /usr/share/dbus-1/services/org.noxis.SideShell.service
test -f /usr/share/kwin/scripts/noxis-hotcorner/metadata.json
test -f /usr/share/kwin/scripts/noxis-hotcorner/contents/code/main.js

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

# Seed packages: fail hard on required core apps, warn only on optional codecs.
# Install plasma-discover with --no-install-recommends so it never pulls
# plasma-discover-backend-snap / snapd back in.
while IFS= read -r line || [ -n "$line" ]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  case "$line" in
    noxis-*|plasma-noxis-*|vivaldi-stable) continue ;;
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
done < "$REPO/defaults/seed/install.list"

# Install vendored native .debs: AppGrid (no-install-recommends so Flatpak stays
# optional per AppGrid's design), Meridian (local mood-map music player), and
# Cinelerra-GG 5.1 Infinity (stable multi-window video editor).
shopt -s nullglob
appgrid_debs=(/tmp/noxis-stage/vendor/appgrid_*.deb)
meridian_debs=(/tmp/noxis-stage/vendor/meridian_*.deb)
cin_debs=(/tmp/noxis-stage/vendor/cinelerra-gg_*.deb)
shopt -u nullglob
if [ ${#appgrid_debs[@]} -eq 0 ] || [ ${#meridian_debs[@]} -eq 0 ] || [ ${#cin_debs[@]} -eq 0 ]; then
  echo "ERROR: missing required vendor .deb in /tmp/noxis-stage/vendor (appgrid/meridian/cinelerra-gg)" >&2
  exit 13
fi
apt-get install -y --no-install-recommends "${appgrid_debs[@]}"
apt-get install -y "${meridian_debs[@]}" "${cin_debs[@]}"
apt-get -f install -y

# Verify AppGrid, Meridian, Cinelerra-GG, and Noxis services/prompt are present
test -x /usr/bin/appgrid
test -x /usr/bin/meridian
test -x /usr/bin/cin
test -f /usr/share/applications/cinelerra.desktop
test -x /usr/bin/noxis-installer-prompt
test -f /etc/xdg/autostart/noxis-sideshell-dbus.desktop
python3 -c 'import appgrid'
PYTHONPATH=/usr/share/meridian python3 -c 'import meridian'

# Fail remaster if any package is half-configured / unpack failures remain
# AFTER both local debs, purges, and seed installs have completed.
audit="$(dpkg --audit 2>&1 || true)"
if [ -n "$audit" ]; then
  echo "ERROR: dpkg audit reported issues:" >&2
  echo "$audit" >&2
  exit 11
fi
broken="$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 !~ /^(ii|hi|ri|ni)/ {print}' || true)"
if [ -n "$broken" ]; then
  echo "ERROR: packages not in a clean installed state:" >&2
  echo "$broken" >&2
  exit 12
fi

# Re-assert Vivaldi & sideshell present, and Snap / Firefox / Haruna truly absent
test -f /usr/share/applications/vivaldi-stable.desktop
test -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json
for forbidden in snapd plasma-discover-backend-snap firefox haruna elisa; do
  if dpkg-query -W -f='${Status}\n' "$forbidden" 2>/dev/null | grep -q 'install ok installed'; then
    echo "ERROR: forbidden package still installed: $forbidden" >&2
    exit 13
  fi
done

# Sanitize Calamares installer modules so disk installs don't offer Kubuntu's
# Snap/LibreOffice pkgselect page, don't pull LibreOffice back in, and don't
# remove okular or run snap-seed-glue-emb against deleted /var/lib/snapd/seed.
if [ -f /etc/calamares/modules/packages.conf ]; then
  sed -i -E '/libreoffice-(help|l10n)-/d' /etc/calamares/modules/packages.conf
fi
if [ -f /etc/calamares/settings.conf ]; then
  sed -i -E '/^[[:space:]]*-[[:space:]]+(pkgselect|contextualprocess@pkgselect_action|contextualprocess@pkgselect_snap_action)[[:space:]]*$/d' /etc/calamares/settings.conf
fi
if [ -f /etc/calamares/modules/pkgselect_snap_context.conf ]; then
  cat > /etc/calamares/modules/pkgselect_snap_context.conf <<'EOF'
---
dontChroot: true
timeout: 30
EOF
fi
if [ -f /etc/calamares/modules/pkgselect_context.conf ]; then
  sed -i -E 's/[[:space:]]+(okular|libreoffice\*|elisa|haruna|snapd)([[:space:]"]|$)/\2/g; s/[[:space:]]+(okular|libreoffice\*|elisa|haruna|snapd)([[:space:]"]|$)/\2/g' /etc/calamares/modules/pkgselect_context.conf
fi

# Complete Calamares Noxis branding (logos, welcome banner, dark palette, 7 feature slides)
if [ -d /etc/calamares ] && [ -d /usr/share/noxis/calamares-branding ]; then
  rm -rf /etc/calamares/branding/noxis
  mkdir -p /etc/calamares/branding/noxis
  cp -a /usr/share/noxis/calamares-branding/. /etc/calamares/branding/noxis/
  if [ -f /etc/calamares/settings.conf ]; then
    sed -i -E 's/^branding:[[:space:]]*.*/branding: noxis/' /etc/calamares/settings.conf
  fi
  if [ -f /etc/calamares/modules/welcome.conf ]; then
    sed -i \
      -e '/^showDonateUrl:/d' \
      -e 's/^showReleaseNotesUrl:[[:space:]]*true/showReleaseNotesUrl:    false/' \
      /etc/calamares/modules/welcome.conf
  fi
  if [ -f /etc/calamares/modules/partition.conf ]; then
    sed -i -e 's/kubuntu_boot/noxis_boot/g' -e 's/kubuntu_2604/noxis_2604/g' /etc/calamares/modules/partition.conf
  fi
  if [ -f /etc/calamares/modules/oemid.conf ]; then
    sed -i -e 's/kubuntu-/noxis-/g' /etc/calamares/modules/oemid.conf
  fi
  if [ -f /etc/calamares/modules/automirror.conf ]; then
    sed -i -e 's/^distribution:[[:space:]]*.*/distribution: Noxis/' /etc/calamares/modules/automirror.conf
  fi
fi

# Update Calamares launchers to use Vivaldi + live user noxis + Noxis OEM welcome
if [ -f /usr/bin/calamares-launch-normal ]; then
  sed -i \
    -e "s|sudo -H -u kubuntu firefox|sudo -H -u \${SUDO_USER:-noxis} vivaldi-stable|g" \
    /usr/bin/calamares-launch-normal
fi
if [ -f /usr/bin/calamares-launch-oem ]; then
  sed -i \
    -e "s|sudo -H -u kubuntu firefox|sudo -H -u \${SUDO_USER:-noxis} vivaldi-stable|g" \
    -e 's|/etc/calamares/branding/kubuntu/|/etc/calamares/branding/noxis/|g' \
    /usr/bin/calamares-launch-oem
fi

# Brand Calamares desktop launchers cleanly (no leftover localized Kubuntu text)
if [ -f /usr/share/applications/kubuntu-calamares.desktop ]; then
  cat > /usr/share/applications/kubuntu-calamares.desktop <<'EOF'
[Desktop Entry]
Type=Application
Version=1.0
Name=Install Noxis 26.04 LTS
GenericName=Noxis System Installer
Comment=Install Noxis 26.04.1 LTS onto your computer
Exec=/bin/sh -c '/usr/bin/xhost +si:localuser:root >/dev/null 2>&1; exec sudo env DISPLAY="${DISPLAY:-:0}" XAUTHORITY="$XAUTHORITY" QT_QPA_PLATFORM=xcb QT_QPA_PLATFORMTHEME=kde /usr/bin/calamares-launch-normal'
Icon=noxis-logo
Terminal=false
Categories=Qt;System;
Keywords=calamares;system;installer;noxis;
StartupNotify=true
EOF
fi
if [ -f /usr/share/applications/calamares.desktop ]; then
  cat > /usr/share/applications/calamares.desktop <<'EOF'
[Desktop Entry]
Type=Application
Version=1.0
Name=Install Noxis 26.04 LTS
GenericName=Noxis System Installer
Comment=Install Noxis 26.04.1 LTS onto your computer
Exec=/bin/sh -c '/usr/bin/xhost +si:localuser:root >/dev/null 2>&1; exec sudo env DISPLAY="${DISPLAY:-:0}" XAUTHORITY="$XAUTHORITY" QT_QPA_PLATFORM=xcb QT_QPA_PLATFORMTHEME=kde /usr/bin/calamares-launch-normal'
Icon=noxis-logo
Terminal=false
Categories=Qt;System;
Keywords=calamares;system;installer;noxis;
StartupNotify=true
EOF
fi
if [ -f /usr/share/applications/calamares-launch-oem.desktop ]; then
  sed -i \
    -e 's/Kubuntu/Noxis/g' \
    -e 's/^Icon=.*/Icon=noxis-logo/' \
    /usr/share/applications/calamares-launch-oem.desktop
fi

# Allow sudo-rs to pass display/Qt env vars when launching Calamares
cat > /etc/sudoers.d/noxis-calamares <<'EOF'
Defaults env_keep += "DISPLAY XAUTHORITY QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME"
EOF
chmod 0440 /etc/sudoers.d/noxis-calamares

# Replace Kubuntu live welcome prompt ("Try or Install Kubuntu") with Noxis prompt
# Use --exit-with-session so kwin_wayland cleanly exits when the prompt closes
# and hands off immediately to startplasma-wayland.
if [ -x /usr/bin/noxis-installer-prompt ]; then
  if [ -f /usr/libexec/start-kubuntu-live-env ]; then
    sed -i \
      -e 's/Starts the Kubuntu Live Environment/Starts the Noxis Live Environment/g' \
      -e 's|kwin_wayland --xwayland --no-lockscreen kubuntu-installer-prompt|kwin_wayland --xwayland --no-lockscreen --exit-with-session="/usr/bin/noxis-installer-prompt"|g' \
      -e 's|kwin_wayland --xwayland --no-lockscreen /usr/bin/calamares-launch-oem|kwin_wayland --xwayland --no-lockscreen --exit-with-session="/usr/bin/calamares-launch-oem"|g' \
      /usr/libexec/start-kubuntu-live-env
  fi
  if [ -f /usr/share/wayland-sessions/kubuntu-live-environment.desktop ]; then
    sed -i -e 's/Kubuntu/Noxis/g' /usr/share/wayland-sessions/kubuntu-live-environment.desktop
  fi
fi

# Fix live language switcher for live user 'noxis' and skip LibreOffice langpacks
if [ -f /usr/libexec/change-system-language ]; then
  sed -i \
    -e '/libreoffice-l10n-/d' \
    -e 's|/home/kubuntu/.config/kxkbrc|/home/${SUDO_USER:-noxis}/.config/kxkbrc|g' \
    -e 's|chown kubuntu:kubuntu|chown "${SUDO_USER:-noxis}:${SUDO_USER:-noxis}"|g' \
    /usr/libexec/change-system-language
fi

# Remove Kubuntu/Kfocus desktop shortcuts, hide web-shortcut launchers, and drop
# Plasma Welcome's Kubuntu page
rm -f /etc/skel/Desktop/org.kubuntu.web.home.desktop /etc/skel/Desktop/org.kfocus.web.howtos.desktop
for hide_desktop in \
  /usr/share/applications/org.kubuntu.web.home.desktop \
  /usr/share/applications/org.kfocus.web.howtos.desktop \
  /usr/share/applications/org.kubuntu.restore-desktop-links.desktop; do
  if [ -f "$hide_desktop" ]; then
    grep -q '^NoDisplay=' "$hide_desktop" || echo 'NoDisplay=true' >> "$hide_desktop"
    sed -i 's/^NoDisplay=.*/NoDisplay=true/' "$hide_desktop"
  fi
done
if [ -f /usr/share/applications/org.kubuntu.driver-manager.desktop ]; then
  sed -i 's/Kubuntu Driver Manager;kubuntu-driver-manager/Noxis Driver Manager;driver-manager/g' \
    /usr/share/applications/org.kubuntu.driver-manager.desktop
fi
rm -f /usr/share/plasma/plasma-welcome/extra-pages/01-Kubuntu.qml

# Replace Kubuntu avatar, pixmaps, start-here icons, and kf5-settings fallbacks
if [ -f /usr/share/noxis/noxis-logo-512.png ]; then
  install -m 0644 /usr/share/noxis/noxis-logo-512.png /etc/skel/.face
  ln -sf .face /etc/skel/.face.icon
  install -m 0644 /usr/share/noxis/noxis-logo-512.png /usr/share/pixmaps/noxis-logo.png
  if [ -f /usr/share/pixmaps/kubuntu-logo.png ]; then
    install -m 0644 /usr/share/noxis/noxis-logo-512.png /usr/share/pixmaps/kubuntu-logo.png
  fi
fi
if [ -f /usr/share/noxis/noxis-start-here.svg ]; then
  for target in \
    /usr/share/icons/breeze/places/16/start-here-kubuntu.svg \
    /usr/share/icons/breeze-dark/places/16/start-here-kubuntu.svg \
    /usr/share/icons/hicolor/scalable/places/start-here-kubuntu.svg; do
    if [ -f "$target" ]; then
      install -m 0644 /usr/share/noxis/noxis-start-here.svg "$target"
    fi
  done
  for targetz in \
    /usr/share/icons/breeze/places/16/start-here-kubuntu.svgz \
    /usr/share/icons/breeze-dark/places/16/start-here-kubuntu.svgz \
    /usr/share/icons/hicolor/scalable/places/start-here-kubuntu.svgz; do
    if [ -f "$targetz" ]; then
      gzip -nc /usr/share/noxis/noxis-start-here.svg > "$targetz"
      chmod 0644 "$targetz"
    fi
  done
fi
if [ -d /usr/share/kubuntu-default-settings/kf5-settings ]; then
  for cfg in kcm-about-distrorc plasmarc kscreenlockerrc ksplashrc konsolerc; do
    if [ -f "/etc/xdg/$cfg" ]; then
      install -m 0644 "/etc/xdg/$cfg" "/usr/share/kubuntu-default-settings/kf5-settings/$cfg"
    fi
  done
fi
for icondir in /usr/share/icons/hicolor /usr/share/icons/breeze /usr/share/icons/breeze-dark; do
  if [ -d "$icondir" ] && command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -q "$icondir" || true
  fi
done

# Look-and-feel / skel — mirror package-installed Noxis XDG defaults into
# /etc/skel/.config and any pre-existing live casper user, without writing
# global /etc/xdg/kwinrc or duplicating /etc/xdg/mimeapps.list into skel.
install -d /etc/skel/.config /etc/skel/.config/autostart
if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc /etc/skel/.config/kwinrc
fi
for cfg in kdeglobals plasmarc kded5rc plasma-welcomerc kscreenlockerrc ksplashrc konsolerc; do
  if [ -f "/etc/xdg/$cfg" ]; then
    install -m 0644 "/etc/xdg/$cfg" "/etc/skel/.config/$cfg"
  fi
done
rm -f /etc/skel/.config/mimeapps.list /etc/xdg/kwinrc

for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/skel/.config/autostart/$welcome"
done

for liveuser in noxis kubuntu ubuntu; do
  if id "$liveuser" >/dev/null 2>&1; then
    home=$(getent passwd "$liveuser" | cut -d: -f6)
    if [ -n "$home" ] && [ -d "$home" ]; then
      install -d -o "$liveuser" -g "$liveuser" "$home/.config" "$home/.config/autostart"
      for cfg in kwinrc kdeglobals plasmarc kded5rc plasma-welcomerc kscreenlockerrc ksplashrc konsolerc; do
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

# OS identity & live casper config (preserve ID=ubuntu & resolute codename so
# apt, third-party repos, and Calamares automirror remain 100% compatible)
cat > /usr/lib/os-release <<'EOF'
PRETTY_NAME="Noxis 26.04.1 LTS"
NAME="Noxis"
VERSION_ID="26.04"
VERSION="26.04.1 LTS (Resolute Raccoon)"
VERSION_CODENAME=resolute
ID=ubuntu
ID_LIKE=debian
HOME_URL="https://github.com/dark1ltg/noxis"
SUPPORT_URL="https://github.com/dark1ltg/noxis/issues"
BUG_REPORT_URL="https://github.com/dark1ltg/noxis/issues"
UBUNTU_CODENAME=resolute
LOGO=noxis-logo
EOF
ln -sf ../usr/lib/os-release /etc/os-release

if [ -f /etc/lsb-release ]; then
  sed -i 's/^DISTRIB_DESCRIPTION=.*/DISTRIB_DESCRIPTION="Noxis 26.04.1 LTS"/' /etc/lsb-release
fi

cat > /etc/casper.conf <<'EOF'
export USERNAME="noxis"
export USERFULLNAME="Noxis Live User"
export HOST="noxis"
# Keep BUILD_SYSTEM="Ubuntu" — casper-helpers only sets MP_QUIET="-q" for
# Debian/Ubuntu, and casper's `modprobe "${MP_QUIET}" -b overlay` fails if
# MP_QUIET is empty.
export BUILD_SYSTEM="Ubuntu"
export FLAVOUR="Noxis"
EOF

mkdir -p /etc/noxis
echo "Noxis 26.04.1 LTS" > /etc/noxis/issue
printf 'Noxis 26.04.1 LTS \\n \\l\n' > /etc/issue
printf 'Noxis 26.04.1 LTS\n' > /etc/issue.net

# Ensure Noxis Plymouth boot splash is active and baked into both the disk
# initramfs (/boot/initrd.img-*) and the live ISO casper initrd (which MUST
# be built with CASPER_GENERATE_UUID=1 so conf/conf.d/default-boot-to-casper.conf
# sets BOOT=casper and conf/uuid.conf matches .disk/casper-uuid-generic).
update-alternatives --set default.plymouth /usr/share/plymouth/themes/noxis-logo/noxis-logo.plymouth
update-alternatives --set text.plymouth /usr/share/plymouth/themes/noxis-text/noxis-text.plymouth
update-initramfs -u -k all

# Prefer the kernel that matches the live casper vmlinuz; fall back to newest.
KVER=""
if [ -e /boot/vmlinuz ]; then
  KVER="$(basename "$(readlink -f /boot/vmlinuz)" | sed 's/^vmlinuz-//')"
fi
if [ -z "$KVER" ] || [ ! -d "/lib/modules/$KVER" ]; then
  KVER="$(ls -1 /lib/modules | sort -V | tail -n 1)"
fi
test -n "$KVER"
test -d "/lib/modules/$KVER"
test -f "/boot/vmlinuz-$KVER"
# Stage matching vmlinuz for the host remaster to copy onto the ISO.
cp -a "/boot/vmlinuz-$KVER" /tmp/noxis-casper-vmlinuz
rm -f /tmp/noxis-casper-initrd /tmp/noxis-casper-uuid
CASPER_GENERATE_UUID=1 mkinitramfs -o /tmp/noxis-casper-initrd "$KVER"

# Verify the live casper initrd has BOOT=casper, uuid.conf, and Noxis Plymouth
INITRD_LIST="$(lsinitramfs /tmp/noxis-casper-initrd)"
grep -q '^conf/conf.d/default-boot-to-casper.conf$' <<< "$INITRD_LIST"
grep -q '^conf/uuid.conf$' <<< "$INITRD_LIST"
grep -q 'plymouth/themes/noxis-logo/noxis-logo.plymouth$' <<< "$INITRD_LIST"
grep -q 'plymouth/themes/noxis-text/noxis-text.plymouth$' <<< "$INITRD_LIST"

rm -rf /tmp/noxis-initrd-extract && mkdir -p /tmp/noxis-initrd-extract
unmkinitramfs /tmp/noxis-casper-initrd /tmp/noxis-initrd-extract
UUID_SRC=/tmp/noxis-initrd-extract/conf/uuid.conf
[ -f /tmp/noxis-initrd-extract/main/conf/uuid.conf ] && UUID_SRC=/tmp/noxis-initrd-extract/main/conf/uuid.conf
cp -f "$UUID_SRC" /tmp/noxis-casper-uuid
rm -rf /tmp/noxis-initrd-extract
test -s /tmp/noxis-casper-uuid

# Restore live ISO cdrom apt sources for Calamares before leaving chroot
shopt -s nullglob
for f in "$APT_BACKUP/sources.list.d"/*; do
  cp -a "$f" /etc/apt/sources.list.d/
done
shopt -u nullglob
if [ -f "$APT_BACKUP/sources.list" ]; then
  cp -a "$APT_BACKUP/sources.list" /etc/apt/sources.list
fi
rm -rf "$APT_BACKUP"

# Cleanup for smaller squashfs
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/noxis-stage /tmp/noxis-repo
rm -f /etc/resolv.conf
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf 2>/dev/null || true
CHROOT
chmod 0755 "$STAGE/chroot-run.sh"
chroot "$EDIT" /bin/bash /tmp/noxis-stage/chroot-run.sh </dev/null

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

log "Updating ISO live casper/initrd+vmlinuz and .disk/casper-uuid with CASPER_GENERATE_UUID=1 build"
if [ ! -s "$EDIT/tmp/noxis-casper-initrd" ] || [ ! -s "$EDIT/tmp/noxis-casper-uuid" ]; then
  echo "ERROR: rebuilt live casper initrd or uuid missing in $EDIT/tmp" >&2
  exit 15
fi
if [ ! -s "$EDIT/tmp/noxis-casper-vmlinuz" ]; then
  echo "ERROR: matching casper vmlinuz missing in $EDIT/tmp" >&2
  exit 15
fi
mv -f "$EDIT/tmp/noxis-casper-initrd" "$EXTRACT/casper/initrd"
mv -f "$EDIT/tmp/noxis-casper-vmlinuz" "$EXTRACT/casper/vmlinuz"
CASPER_UUID="$(cat "$EDIT/tmp/noxis-casper-uuid")"
rm -f "$EDIT/tmp/noxis-casper-uuid"
shopt -s nullglob
uuid_files=("$EXTRACT"/.disk/casper-uuid-*)
shopt -u nullglob
if [ ${#uuid_files[@]} -eq 0 ]; then
  uuid_files=("$EXTRACT/.disk/casper-uuid-generic")
fi
for uf in "${uuid_files[@]}"; do
  printf '%s\n' "$CASPER_UUID" > "$uf"
done
log "Live casper/initrd UUID synced to .disk/: $CASPER_UUID"

log "Branding ISO bootloader and disk metadata"
for cfg in "$EXTRACT/boot/grub/grub.cfg" "$EXTRACT/boot/grub/loopback.cfg"; do
  if [ -f "$cfg" ]; then
    sed -i \
      -e 's/Try or Install Kubuntu/Try or Install Noxis/g' \
      -e 's/Kubuntu (safe graphics)/Noxis (safe graphics)/g' \
      -e 's/OEM install (for manufacturers)/Noxis OEM install (for manufacturers)/g' \
      -e 's/Kubuntu/Noxis/g' \
      "$cfg"
  fi
done
if [ -f "$EXTRACT/.disk/info" ]; then
  sed -i -e 's/^Kubuntu/Noxis/' "$EXTRACT/.disk/info"
fi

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

VOLID="NOXIS_26_04_1"
log "Writing hybrid ISO from source boot layout → $OUT_ISO"
rm -f "$OUT_ISO"
if ! python3 "$XORRISO_HELPER" "$ISO_IN" "$OUT_ISO" "$VOLID" "$EXTRACT" \
  2>"$WORKDIR/xorriso-build.log"; then
  echo "ERROR: xorriso ISO build failed; last 40 lines of $WORKDIR/xorriso-build.log:" >&2
  tail -n 40 "$WORKDIR/xorriso-build.log" >&2 || true
  exit 20
fi

ls -lh "$OUT_ISO"
sha256sum "$OUT_ISO" | tee "$OUT_ISO.sha256"
log "Done: $OUT_ISO"
