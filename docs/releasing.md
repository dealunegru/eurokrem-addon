# Releasing a new version

Players get the addon from GitHub Releases: https://github.com/dealunegru/eurokrem-addon/releases. Each release holds one zip with a single `Eurokrem` folder, ready to drop into `Interface\AddOns`. Pushing a version tag publishes it by itself (`.github/workflows/release.yml`).

## Steps

1. Raise `## Version:` in `Eurokrem/Eurokrem.toc` (for example 0.3.0 to 0.4.0). The in-game update banner compares this number, so every release must raise it.
2. Add a `## 0.4.0 (date)` section at the top of `CHANGELOG.md`. It becomes the release notes.
3. `bash scripts/package.sh` runs the gate (lint, tests, toc) and builds the zip locally. Do not release a failing build.
4. Commit, tag and push:
   ```
   git commit -am "EUROKREM 0.4.0: <what changed>"
   git tag -a v0.4.0 -m "EUROKREM 0.4.0"
   git push origin main v0.4.0
   ```
5. In a minute the release appears under Releases. The workflow refuses to publish if the tag and the TOC version differ.
6. Announce it in Discord `#addon-announcements` with the link to the release.

## What is not in the public repository

`branding/source` and `branding/out` (the Grok artwork and the Discord-ready cut-outs) stay on the maintainer's PC: the banner art shows the official Horde emblem. `branding/build.py`, which rebuilds the cut-outs, is in the repository.
