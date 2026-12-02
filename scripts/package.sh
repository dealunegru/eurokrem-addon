#!/usr/bin/env bash
# Build the upload zip for CurseForge by hand: dist/Eurokrem-<version>.zip holding one Eurokrem/ folder.
# Runs the gate first; refuses to package a failing build.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
bash scripts/check
version=$(sed -n 's/^## Version: *//p' Eurokrem/Eurokrem.toc | tr -d '\r')
mkdir -p dist
out="dist/Eurokrem-$version.zip"
rm -f "$out"
# forward-slash paths inside the zip (PowerShell 5.1's Compress-Archive writes backslashes)
python -I - "$out" <<'PY'
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as z:
    for root, _, files in os.walk("Eurokrem"):
        for f in sorted(files):
            path = os.path.join(root, f)
            z.write(path, path.replace(os.sep, "/"))
PY
echo "built $out"
