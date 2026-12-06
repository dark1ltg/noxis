#!/bin/bash
# Apply Noxis look-and-feel into /etc/skel (per-user), not global /etc/xdg/kwinrc.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

SKEL=/etc/skel/.config
install -d "$SKEL" "$SKEL/autostart"

if [ -f /usr/share/noxis/kwinrc ]; then
  install -m 0644 /usr/share/noxis/kwinrc "$SKEL/kwinrc"
elif [ -f "$ROOT/kwin/kwinrc" ]; then
  install -m 0644 "$ROOT/kwin/kwinrc" "$SKEL/kwinrc"
fi

# Do not override all sessions via /etc/xdg/kwinrc
rm -f /etc/xdg/kwinrc

# Ensure /etc/xdg defaults are present when invoked outside .deb install.
# Diverted files (kicker-extra-favoritesrc, kcm-about-distrorc, kdeglobals) must
# come from /usr/share/noxis/*.in templates — never write raw defaults into /etc/xdg.
install -d /etc/xdg /etc/xdg/autostart /etc/sddm.conf.d
for cfg in plasmarc kded5rc plasma-welcomerc kscreenlockerrc ksplashrc konsolerc; do
  if [ ! -f "/etc/xdg/$cfg" ] && [ -f "$ROOT/defaults/xdg/$cfg" ]; then
    install -m 0644 "$ROOT/defaults/xdg/$cfg" "/etc/xdg/$cfg"
  fi
done
# Ensure the same dpkg-divert as noxis-look-and-feel.preinst so hook-only
# Cubic runs do not overwrite Kubuntu originals without a .kubuntu backup.
for f in /etc/xdg/kcm-about-distrorc /etc/xdg/kicker-extra-favoritesrc; do
  dpkg-divert --package noxis-look-and-feel --add --rename \
    --divert "${f}.kubuntu" "$f" 2>/dev/null || true
done

for name in kcm-about-distrorc kicker-extra-favoritesrc; do
  tmpl="/usr/share/noxis/${name}.in"
  [ -f "$tmpl" ] || tmpl="$ROOT/defaults/xdg/$name"
  dst="/etc/xdg/$name"
  if [ -f "$tmpl" ] && { [ ! -e "$dst" ] || head -n1 "$dst" 2>/dev/null | grep -q '^# Managed by noxis-look-and-feel$'; }; then
    {
      echo "# Managed by noxis-look-and-feel"
      cat "$tmpl"
    } > "${dst}.noxis.tmp"
    chmod 0644 "${dst}.noxis.tmp"
    mv -f "${dst}.noxis.tmp" "$dst"
  fi
done
if [ ! -f /etc/sddm.conf.d/30-noxis.conf ] && [ -f "$ROOT/defaults/sddm/30-noxis.conf" ]; then
  install -m 0644 "$ROOT/defaults/sddm/30-noxis.conf" /etc/sddm.conf.d/30-noxis.conf
fi

tmpl_kde="/usr/share/noxis/kdeglobals.in"
[ -f "$tmpl_kde" ] || tmpl_kde="$ROOT/defaults/xdg/kdeglobals"
if [ -f "$tmpl_kde" ] && { [ ! -e /etc/xdg/kdeglobals ] || head -n1 /etc/xdg/kdeglobals 2>/dev/null | grep -q '^# Managed by noxis-look-and-feel$'; }; then
  BROWSER_APP="vivaldi-stable.desktop"
  if [ ! -f "/usr/share/applications/$BROWSER_APP" ]; then
    for candidate in firefox_firefox.desktop firefox.desktop org.mozilla.firefox.desktop org.kde.falkon.desktop; do
      if [ -f "/usr/share/applications/$candidate" ] || [ -f "/var/lib/snapd/desktop/applications/$candidate" ]; then
        BROWSER_APP="$candidate"
        break
      fi
    done
  fi
  {
    echo "# Managed by noxis-look-and-feel"
    sed "s/^BrowserApplication=vivaldi-stable\\.desktop$/BrowserApplication=${BROWSER_APP}/" "$tmpl_kde"
  } > /etc/xdg/kdeglobals.noxis.tmp
  chmod 0644 /etc/xdg/kdeglobals.noxis.tmp
  mv -f /etc/xdg/kdeglobals.noxis.tmp /etc/xdg/kdeglobals
fi

# Mirror /etc/xdg defaults into /etc/skel/.config
for cfg in kdeglobals plasmarc kded5rc plasma-welcomerc kscreenlockerrc ksplashrc konsolerc; do
  if [ -f "/etc/xdg/$cfg" ]; then
    install -m 0644 "/etc/xdg/$cfg" "$SKEL/$cfg"
  fi
done

# Do not duplicate /etc/xdg/mimeapps.list into /etc/skel/.config/mimeapps.list:
# XDG_CONFIG_DIRS puts /etc/xdg ahead of kubuntu-default-settings, so keeping
# the default in /etc/xdg lets future noxis-default-apps updates take effect.
rm -f "$SKEL/mimeapps.list"

# Hide Plasma Welcome under both historical autostart IDs.
for welcome in plasma-welcome.desktop org.kde.plasma-welcome.desktop; do
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "/etc/xdg/autostart/$welcome"
  printf '%s\n' '[Desktop Entry]' 'Hidden=true' > "$SKEL/autostart/$welcome"
done

# Plasmoid required by org.noxis.desktop layout
if [ ! -f /usr/share/plasma/plasmoids/org.noxis.sideshell/metadata.json ]; then
  echo "ERROR: org.noxis.sideshell missing; install plasma-noxis-sideshell first" >&2
  exit 1
fi

echo "04-apply-look-and-feel: done"
