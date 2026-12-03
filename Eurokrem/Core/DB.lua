local _, ns = ...
local C = ns.C

-- SavedVariables shape:
--   EurokremDB = { version, settings, guilds = { [guildKey] = gdb } }
--   gdb = { records = { [id] = record }, versions = { [name] = { v, t } }, mine = { roles, lastAnnounce } }
local DB = {}
ns.DB = DB

local function ensureTable(t, key)
  if type(t[key]) ~= "table" then
    t[key] = {}
  end
  return t[key]
end

--- Make `sv` a valid EurokremDB: nil-safe, fills defaults, keeps every unknown field.
function DB.Init(sv)
  if type(sv) ~= "table" then
    sv = {}
  end
  if sv.version == nil then
    sv.version = C.DB_VERSION
  end
  local s = ensureTable(sv, "settings")
  if s.minimapAngle == nil then
    s.minimapAngle = 200
  end
  if s.showMinimap == nil then
    s.showMinimap = true
  end
  if s.notifyHelp == nil then
    s.notifyHelp = true
  end
  if s.welcome == nil then
    s.welcome = false -- officers opt in to sending the welcome whisper
  end
  if C.TEXT_SIZES[s.textSize] == nil then
    s.textSize = C.DEFAULT_TEXT_SIZE
  end
  if type(s.scale) ~= "number" or s.scale < C.SCALE_MIN or s.scale > C.SCALE_MAX then
    s.scale = 1
  end
  -- s.pos = { point, relativePoint, x, y } once the window has been moved
  ensureTable(sv, "guilds")
  return sv
end

--- One guild's data, created (or completed) on first use.
function DB.Guild(sv, guildKey)
  sv = DB.Init(sv)
  local g = sv.guilds[guildKey]
  if type(g) ~= "table" then
    g = {}
    sv.guilds[guildKey] = g
  end
  ensureTable(g, "records")
  ensureTable(g, "versions")
  local mine = ensureTable(g, "mine")
  ensureTable(mine, "roles")
  ensureTable(mine, "prospects") -- Recruit tab: players met, this player's own list
  return g
end
