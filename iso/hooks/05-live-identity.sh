#!/bin/bash
# Live session identity + Noxis installer prompt + Calamares branding for Cubic.
# Mirrors the remaster.sh live-identity / prompt / Calamares blocks so Cubic
# builds do not keep stock Kubuntu Try/Install chrome.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

# Replace Kubuntu live welcome prompt with Noxis prompt.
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

# Fix live language switcher for live user 'noxis'.
if [ -f /usr/libexec/change-system-language ]; then
  sed -i \
    -e '/libreoffice-l10n-/d' \
    -e 's|/home/kubuntu/.config/kxkbrc|/home/${SUDO_USER:-noxis}/.config/kxkbrc|g' \
    -e 's|chown kubuntu:kubuntu|chown "${SUDO_USER:-noxis}:${SUDO_USER:-noxis}"|g' \
    /usr/libexec/change-system-language
fi

# OS identity & live casper config (preserve ID=ubuntu & resolute codename).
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

# Calamares branding + sanitize (subset of remaster.sh).
if [ -f /etc/calamares/modules/packages.conf ]; then
  sed -i -E '/libreoffice-(help|l10n)-/d' /etc/calamares/modules/packages.conf
fi
if [ -f /etc/calamares/settings.conf ]; then
  sed -i -E '/^[[:space:]]*-[[:space:]]+(pkgselect|contextualprocess@pkgselect_action|contextualprocess@pkgselect_snap_action)[[:space:]]*$/d' /etc/calamares/settings.conf
fi
if [ -d /etc/calamares ] && [ -d /usr/share/noxis/calamares-branding ]; then
  rm -rf /etc/calamares/branding/noxis
  mkdir -p /etc/calamares/branding/noxis
  cp -a /usr/share/noxis/calamares-branding/. /etc/calamares/branding/noxis/
  if [ -f /etc/calamares/settings.conf ]; then
    sed -i -E 's/^branding:[[:space:]]*.*/branding: noxis/' /etc/calamares/settings.conf
  fi
  if [ -f /etc/calamares/modules/welcome.conf ]; then
    # Match remaster: drop Kubuntu donate URL and disable release-notes link,
    # then rebrand remaining Kubuntu strings.
    sed -i \
      -e '/^showDonateUrl:/d' \
      -e 's/^showReleaseNotesUrl:[[:space:]]*true/showReleaseNotesUrl:    false/' \
      -e 's/Kubuntu/Noxis/g' \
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
elif [ -d "$ROOT/defaults/calamares/branding/noxis" ] && [ -d /etc/calamares ]; then
  rm -rf /etc/calamares/branding/noxis
  mkdir -p /etc/calamares/branding/noxis
  cp -a "$ROOT/defaults/calamares/branding/noxis/." /etc/calamares/branding/noxis/
  if [ -f /etc/calamares/settings.conf ]; then
    sed -i -E 's/^branding:[[:space:]]*.*/branding: noxis/' /etc/calamares/settings.conf
  fi
fi

# Update Calamares launchers to use Vivaldi + live user noxis + Noxis branding
# (Firefox is purged by hook 01 — leave stock BROWSER=firefox and paths break).
if [ -f /usr/bin/calamares-launch-normal ]; then
  sed -i \
    -e "s|sudo -H -u kubuntu firefox|sudo -H -u \${SUDO_USER:-noxis} vivaldi-stable|g" \
    -e 's|/etc/calamares/branding/kubuntu/|/etc/calamares/branding/noxis/|g' \
    /usr/bin/calamares-launch-normal || true
fi
if [ -f /usr/bin/calamares-launch-oem ]; then
  sed -i \
    -e "s|sudo -H -u kubuntu firefox|sudo -H -u \${SUDO_USER:-noxis} vivaldi-stable|g" \
    -e 's|/etc/calamares/branding/kubuntu/|/etc/calamares/branding/noxis/|g' \
    /usr/bin/calamares-launch-oem || true
fi

# Brand Calamares desktop launchers (match remaster.sh).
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
    /usr/share/applications/calamares-launch-oem.desktop || true
fi

cat > /etc/sudoers.d/noxis-calamares <<'EOF'
Defaults env_keep += "DISPLAY XAUTHORITY QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME"
EOF
chmod 0440 /etc/sudoers.d/noxis-calamares

# Hide Kubuntu/Kfocus web shortcuts (match remaster.sh).
rm -f /etc/skel/Desktop/org.kubuntu.web.home.desktop \
  /etc/skel/Desktop/org.kfocus.web.howtos.desktop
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
    /usr/share/applications/org.kubuntu.driver-manager.desktop || true
fi
rm -f /usr/share/plasma/plasma-welcome/extra-pages/01-Kubuntu.qml

echo "05-live-identity: done"
