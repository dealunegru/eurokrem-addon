# Vendored libraries

Source: https://github.com/WoWUIDev/Ace3, tag `Release-r1403`
(commit d295b12f8b889a30e86e0e901c5494df4b149c49, committed 2026-08-12), copied on 2026-11-25.
Files are unmodified copies of these folders from the tag:

- `LibStub/`
- `CallbackHandler-1.0/`
- `AceComm-3.0/` (includes `ChatThrottleLib.lua`)
- `AceSerializer-3.0/`

Licence: Ace3 "Style BSD" (BSD 3-clause plus a no-standalone-redistribution clause), in `LICENSE.txt`
beside this file. The tag carries no separate licence file inside any of the four library folders, so
`LICENSE.txt` is the only one. Embedding in an MIT addon is allowed; redistributing Ace3 standalone is not.

`../embeds.xml` loads them in dependency order: LibStub, CallbackHandler-1.0, AceComm-3.0, AceSerializer-3.0.
