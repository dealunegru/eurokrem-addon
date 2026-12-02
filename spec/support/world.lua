-- One player's game: a fresh stub world, the whole TOC loaded, login events fired.
-- Two worlds made one after the other share nothing but what the test carries between them
-- (their EurokremDB tables and the addon messages in Stub.outbox).
--
--   local World = require("support.world")
--   local w = World.new("Krembot", { rankIndex = 0 })
--   w.ns.App.Commit(rec); local msgs = World.drain()
--   local w2 = World.new("Bianca"); World.deliver(msgs, "Krembot")
local Stub = require("support.wowstub")
local Addon = require("support.addon")

local World = {}

World.NOW = 1700000000
World.GUILD = "EUROKREM"
World.REALM = "Daedralord"
World.KEY = World.GUILD .. "-" .. World.REALM

-- name, rank index, class file, level
World.MEMBERS = {
  { "Krembot", 0, "PALADIN", 60 }, { "Daedrus", 1, "PRIEST", 60 }, { "Bianca", 2, "DRUID", 60 },
  { "Vladutz", 3, "MAGE", 44 }, { "Lumi", 4, "PRIEST", 19 }, { "Gheorghe", 4, "HUNTER", 33 },
}
local RANKS = { "Guild Master", "Officer", "Veteran", "Member", "Initiate" }

local realWipe = rawget(table, "wipe")

function World.restore()
  rawset(table, "wipe", realWipe)
  _G.UISpecialFrames = nil
end

--- opts: db (EurokremDB to start from), t (time), online (set of names, default everyone), version.
function World.new(player, opts)
  opts = opts or {}
  rawset(table, "wipe", realWipe or function(tbl)
    for k in pairs(tbl) do
      tbl[k] = nil
    end
    return tbl
  end)
  Stub.reset()
  Stub.setTime(opts.t or World.NOW)
  Stub.setGuild(World.GUILD, World.REALM)
  local ranks, rankIndex = {}, 4
  for i, name in ipairs(RANKS) do
    ranks[i] = { name = name, flags = {} }
  end
  Stub.setRanks(ranks)
  local list = {}
  for _, m in ipairs(World.MEMBERS) do
    if m[1] == player then
      rankIndex = m[2]
    end
    list[#list + 1] = {
      name = m[1] .. "-" .. World.REALM, rankIndex = m[2], rankName = RANKS[m[2] + 1], classFile = m[3], level = m[4],
      online = opts.online == nil or opts.online[m[1]] or false,
    }
  end
  Stub.setRoster(list)
  Stub.setPlayer(player, rankIndex)
  if opts.version then
    Stub.setAddonVersion(opts.version)
  end
  _G.UISpecialFrames = {}
  _G.EurokremDB = opts.db
  local ns = Addon.load(Addon.tocFiles())
  Stub.fireEvent("ADDON_LOADED", "Eurokrem")
  Stub.fireEvent("PLAYER_LOGIN")
  Stub.fireEvent("GUILD_ROSTER_UPDATE")
  return { ns = ns, db = _G.EurokremDB, gdb = _G.EurokremDB.guilds[World.KEY], name = player }
end

--- Run timers and the chat throttle for `seconds` of game time.
function World.pump(seconds)
  for _ = 1, seconds or 20 do
    Stub.advance(1)
    Stub.fireOnUpdate(1)
  end
end

--- Everything sent so far (after pumping), emptied from the outbox.
function World.drain(seconds)
  World.pump(seconds)
  local out = {}
  for _, m in ipairs(Stub.outbox) do
    out[#out + 1] = m
  end
  for i = #Stub.outbox, 1, -1 do
    Stub.outbox[i] = nil
  end
  return out
end

--- Hand messages sent by `from` to the current world, as the client would.
function World.deliver(msgs, from)
  for _, m in ipairs(msgs) do
    Stub.deliverAddonMessage(m.prefix, m.message, m.channel, from .. "-" .. World.REALM)
  end
end

return World
