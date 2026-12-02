# Install EUROKREM

## From CurseForge (guildies)

Once the project is up (see `curseforge.md`): search "EUROKREM" in the CurseForge app with the WoW Forever install selected, or open the project link the officers share, and click Install. The CurseForge app also handles updates. When the blue banner in the addon says a newer version is out, update there and `/reload`.

## By hand

Copy the `Eurokrem` folder (the one holding `Eurokrem.toc`, not the whole repository) into:

```
World of Warcraft\_forever_\Interface\AddOns\Eurokrem
```

From this repository: `bash scripts/install.sh` does that copy (the repository sits inside the AddOns folder).

The TOC is `## Interface: 16001`. If the character-select AddOns list says "out of date" after a client patch, tick "Load out of date AddOns" until a new build raises the number.

Data (`EurokremDB`) lives in `WTF\Account\<account>\SavedVariables\Eurokrem.lua` and survives updates. Most of it also comes back from guildies on the next login.
