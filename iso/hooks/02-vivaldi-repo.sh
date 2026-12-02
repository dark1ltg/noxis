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
  curl -fsSL https://repo.vivaldi.com/archive/linux_signing_key.pub \
    | gpg --dearmor -o "$KEYRING"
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
  if grep -q 'repo.vivaldi.com' "$f" 2>/dev/null; then
    rm -f "$f"
  fi
done
apt-get update

echo "02-vivaldi-repo: done"
