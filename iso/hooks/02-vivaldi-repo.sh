#!/bin/bash
# Add Vivaldi APT repository (official) and install vivaldi-stable.
# Must succeed before Firefox is purged so MIME defaults stay valid.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

if ! command -v curl >/dev/null 2>&1; then
  apt-get update
  apt-get install -y curl ca-certificates gnupg
fi

KEYRING=/usr/share/keyrings/vivaldi-archive-keyring.gpg
if [ ! -f "$KEYRING" ]; then
  tmp_key="${KEYRING}.tmp"
  rm -f "$tmp_key"
  curl -fsSL https://repo.vivaldi.com/archive/linux_signing_key.pub \
    | gpg --dearmor -o "$tmp_key"
  test -s "$tmp_key"
  chmod 0644 "$tmp_key"
  mv -f "$tmp_key" "$KEYRING"
fi

ARCH="$(dpkg --print-architecture 2>/dev/null || echo amd64)"
case "$ARCH" in
  amd64) ;;
  *)
    echo "02-vivaldi-repo: Vivaldi archive only publishes amd64 (host arch=$ARCH); skipping" >&2
    exit 0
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

echo "02-vivaldi-repo: done"
