# Publishing on CurseForge

Plater, Details and Questie already ship WoW Forever builds on CurseForge, so Forever addons are accepted there. Whether CurseForge lists "Forever" as its own game version, or under another flavour, is something to check while creating the project.

## One-time setup (needs your CurseForge account)

1. Sign in at https://authors.curseforge.com and choose *Create Project* > World of Warcraft > Addon.
2. Name: EUROKREM. Summary: "Boosts, helpers, crafters and events for the <EUROKREM> guild." Category: Guild. Licence: MIT.
3. Description: paste the feature list from `README.md` and add screenshots from in-game.
4. Pick public or unlisted. Unlisted keeps it out of search, so only people with the link find it. Either way, the CurseForge app installs and updates it.
5. Once the project exists, add its id to the TOC as `## X-Curse-Project-ID: <id>`.

## Each release

1. Raise `## Version:` in `Eurokrem/Eurokrem.toc` (for example 0.1.0 to 0.2.0) and add a section to `CHANGELOG.md`. The version is what the in-game update banner compares, so every release must raise it.
2. `bash scripts/package.sh` runs the gate and builds `dist/Eurokrem-<version>.zip`.
3. On the project page, choose *Upload File*, pick the zip, set the game version to the Forever version (16001), and paste the changelog section. Choose Release, not Beta, so the app offers it to everyone.

## Later: automatic releases

`.pkgmeta` is ready for the BigWigs packager. Push the repository to GitHub, add a `CF_API_KEY` secret, and use the `BigWigsMods/packager` action on tags. Each `git tag v0.2.0 && git push --tags` then uploads by itself. Until there is a GitHub remote, the manual upload above is enough.
