#!/usr/bin/env bash
# Copy the addon folder into this client's AddOns folder (the repository sits inside it), so
# /reload in game picks up the latest build. Usage: bash scripts/install.sh [AddOns folder]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
dest="${1:-..}"
if [ ! -d "$dest" ]; then
  echo "no such folder: $dest" >&2
  exit 1
fi
rm -rf "$dest/Eurokrem"
cp -r Eurokrem "$dest/Eurokrem"
echo "installed into $dest/Eurokrem"
