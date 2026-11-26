#!/bin/bash
# Add Vivaldi APT repository (official) and install vivaldi-stable.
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
  > /etc/apt/sources.list.d/vivaldi.list

apt-get update
apt-get install -y vivaldi-stable || {
  echo "WARN: vivaldi-stable install failed (network/repo). Continue without it." >&2
  exit 0
}

echo "02-vivaldi-repo: done"
