# EUROKREM

Horde guild addon for &lt;EUROKREM&gt; on WoW Forever (Interface 16001).

**Download:** [latest release](https://github.com/dealunegru/eurokrem-addon/releases/latest). Take `Eurokrem-<version>.zip` under Assets, not "Source code", and extract it into `World of Warcraft\_forever_\Interface\AddOns`. Details are in `docs/install.md`.

One window (`/ekr` or the minimap crest), six tabs:

- **Boosts**: boosters post runs (dungeon, levels, spots, guild price, start). Guildies click *Ask spot*; the booster invites them from *My runs*. Lowbies post boost requests. Optional one-line announcement in /g, at most once every 5 minutes.
- **Helpers**: members tick what they help with (quests, dungeons, crafting, summons, new players, gold advice) and list themselves for an hour. Help requests ping only the matching helpers.
- **Crafters**: guild-wide recipe search. Each crafter's recipes are shared when they open their profession window.
- **Events**: guild runs with Tank / Healer / DPS sign-ups and tentative, as a list or a four-week calendar, planned up to four weeks ahead.
- **Guild**: message of the day, rules, welcome whisper, boost price cap and Discord link (officers edit), members and the addon version each runs.
- **Recruit**: the recruitment ad with a 15-minute cooldown, the Discord link to copy, and your own list of players met, with the whisper and the `/ginvite` line to copy.

Everything syncs over the guild addon channel. A player logging in says what they have and one guildie sends what they missed. When a guildie runs a newer version, a banner says to update.

Status: first build, tested only against the fake WoW API in `spec/`. The final check is `/reload` on a real Forever client: see `docs/in-game-checks.md`.

## Layout

```
Eurokrem/             the addon folder (what goes into Interface/AddOns)
  Eurokrem.toc        Interface 16001 (WoW Forever)
  embeds.xml, Libs/   vendored LibStub, CallbackHandler, AceComm (+ChatThrottleLib), AceSerializer
  Constants.lua       fixed values and the list of unverified facts
  Core/               Util, DB, Store (records + merge), Roster, Boosts, Helpers, Crafters, Events, Info, Version, Comm
  UI/                 Widgets, MainFrame, one file per tab, Minimap
  Eurokrem.lua        events, slash commands, App actions
scripts/check         the gate: lint, test, toc
scripts/install.sh    copy Eurokrem/ into the AddOns folder next to this repository
scripts/package.sh    gate, then dist/Eurokrem-<version>.zip
spec/                 busted specs; spec/support/ holds the fake WoW API, the loader and a two-player world
docs/                 mockup, install, in-game checks, releasing, CurseForge
branding/build.py     turns the artwork into Discord-ready files (the artwork itself stays local)
.github/workflows/    release.yml: a pushed vX.Y.Z tag publishes the zip as a GitHub Release
```

Built the same way as Guild Ledger (same widget kit, same stub, same gate), so the two look like a pair.

## How sync works

Every shared item is a record `{ id, kind, by, t, exp, ... }` in one table (`Core/Store.lua`). The newer stamp wins, deletions are tombstones, and every kind expires on its own (runs 3 h after start, help requests 2 h, crafts 60 days...). Only a record's owner may change it; officers (rank index 0 or 1) may also delete anything and own the guild info. Messages from people not on the guild roster are ignored.

Ops on the `EUROKREM` prefix: `H` hello with a manifest of ids and stamps, `R` the reply with what the hello's sender lacks (one guildie answers after a random 1 to 4 s wait), `Q` a whispered list of ids we lack, `P` new or changed records, `W` "I sent the welcome whisper".

Trust: anyone in the guild can still craft a fake message, because addon messages carry no signature. The checks stop mistakes and casual mischief, not a determined guildie.

## The gate

```
bash scripts/check            # lint, test, toc
bash scripts/check test       # one step
```

Tools come from `$LUA_BIN` (default `E:/tools/lua51/bin`), set up as in Guild Ledger's README.

## Licence

MIT, see `LICENSE`. The vendored Ace3 libraries keep their own licence: `Eurokrem/Libs/README.md`.
