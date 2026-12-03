-- Headless fake of the WoW API the addon touches (copied from Guild Ledger, extended for EUROKREM).
--
--   local Stub = require("support.wowstub")
--   Stub.reset()                      -- fresh world: call before every test (before_each)
--   Stub.setRoster({ {name="Aria-Realm", rankIndex=2, level=60, online=false, lastOnline={0,0,20,0}} })
--
-- reset() rebuilds the whole fake from scratch and removes everything the previous run put in _G
-- (libraries, frames named by CreateFrame, slash commands, EurokremDB). Protected actions are
-- defined to raise "protected action called", so a test fails if any code calls one.
--
-- Fidelity notes (what a real client may do differently): GuildRoster and C_GuildInfo.GuildRoster
-- only log and never throttle or fire GUILD_ROSTER_UPDATE (tests fire it); note setters take effect
-- immediately instead of after a server round trip; frames show every method as a recorded no-op.

local Stub = {}

local realTime, realDate, realXpcall = os.time, os.date, xpcall

-- Mutable world. Mutated in place so closures created once always see the current state.
local S = {}

-- Names this module put in _G (top level), so reset() can remove them.
local installed = {}

local PROTECTED = { "GuildPromote", "GuildDemote", "GuildUninvite", "GuildInvite" }

local function protectedFn(name)
  return function()
    error("protected action called: " .. name, 2)
  end
end

local function install(name, value)
  _G[name] = value
  installed[name] = true
end

local function log(fn, ...)
  S.calls[#S.calls + 1] = { fn = fn, args = { ... }, n = select("#", ...), t = S.clock }
end

----------------------------------------------------------------------------------------------
-- Widgets
----------------------------------------------------------------------------------------------

local Widget = {}
Widget.__index = function(_, key)
  local method = rawget(Widget, key)
  if method then
    return method
  end
  if type(key) ~= "string" then
    return nil
  end
  -- Unknown method: a recorded no-op, with a few sane return values so UI code can run.
  return function(w, ...)
    w._calls[#w._calls + 1] = { key, ... }
    local prop = key:match("^Set(%u.*)$")
    if prop then
      w._props[prop] = { n = select("#", ...), ... }
      return nil
    end
    prop = key:match("^Get(%u.*)$")
    if prop then
      local v = w._props[prop]
      if v then
        return unpack(v, 1, v.n)
      end
      if key == "GetText" then
        return ""
      end
      if prop:match("^Num") or prop:match("Width$") or prop:match("Height$") or prop:match("Alpha$")
        or prop:match("Scale$") or prop:match("Value$") or prop:match("^Frame") then
        return 0
      end
      if prop:match("Texture$") or prop:match("FontString$") then
        return Stub.newWidget("Texture", nil, w)
      end
      return nil
    end
    if key:match("^Create") then
      local kind = key:gsub("^Create", "")
      return Stub.newWidget(kind, nil, w)
    end
    if key:match("^Is") or key:match("^Has") or key:match("^Can") then
      return false
    end
    return nil
  end
end

function Widget.RegisterEvent(self, event)
  self._events[event] = true
end

function Widget.UnregisterEvent(self, event)
  self._events[event] = nil
end

function Widget.UnregisterAllEvents(self)
  self._events = {}
end

function Widget.IsEventRegistered(self, event)
  return self._events[event] == true
end

function Widget.SetScript(self, kind, fn)
  self._scripts[kind] = fn
end

function Widget.GetScript(self, kind)
  return self._scripts[kind]
end

function Widget.HookScript(self, kind, fn)
  local old = self._scripts[kind]
  self._scripts[kind] = function(...)
    if old then
      old(...)
    end
    return fn(...)
  end
end

function Widget.Show(self)
  self._shown = true
  local fn = self._scripts.OnShow
  if fn then
    fn(self)
  end
end

function Widget.Hide(self)
  self._shown = false
  local fn = self._scripts.OnHide
  if fn then
    fn(self)
  end
end

function Widget.SetShown(self, shown)
  if shown then
    self:Show()
  else
    self:Hide()
  end
end

function Widget.IsShown(self)
  return self._shown
end

function Widget.IsVisible(self)
  return self._shown
end

function Widget.GetName(self)
  return self._name
end

function Widget.GetParent(self)
  return self._parent
end

function Widget.GetObjectType(self)
  return self._type
end

function Widget.SetText(self, text)
  self._props.Text = { n = 1, text }
end

function Widget.GetChecked(self)
  local v = self._props.Checked
  return v and v[1] or false
end

--- Times the widget's no-op method `name` was called.
function Widget.CallCount(self, name)
  local n = 0
  for _, c in ipairs(self._calls) do
    if c[1] == name then
      n = n + 1
    end
  end
  return n
end

function Stub.newWidget(kind, name, parent)
  local w = setmetatable({
    _type = kind or "Frame",
    _name = name,
    _parent = parent,
    _events = {},
    _scripts = {},
    _props = {},
    _calls = {},
    _shown = true,
  }, Widget)
  if name then
    _G[name] = w
    S.namedFrames[name] = true
  end
  S.frames[#S.frames + 1] = w
  return w
end

----------------------------------------------------------------------------------------------
-- Defaults
----------------------------------------------------------------------------------------------

local function defaultFlags(overrides)
  local flags = {}
  for i = 1, 20 do
    flags[i] = false
  end
  for k, v in pairs(overrides or {}) do
    flags[k] = v
  end
  return flags
end

local function defaultRanks()
  local all = {}
  for i = 1, 20 do
    all[i] = true
  end
  return {
    { name = "Guild Master", flags = defaultFlags(all) },
    { name = "Officer", flags = defaultFlags({ [10] = true, [11] = true, [12] = true }) },
    { name = "Member", flags = defaultFlags({ [10] = true }) },
    { name = "Initiate", flags = defaultFlags() },
  }
end

local function visibleRoster()
  local out = {}
  for _, m in ipairs(S.roster) do
    if S.showOffline or m.online then
      out[#out + 1] = m
    end
  end
  return out
end

local function normalizeMember(m)
  local rankIndex = m.rankIndex or 0
  local rankName = m.rankName
  if not rankName then
    local r = S.ranks[rankIndex + 1]
    rankName = r and r.name or ("Rank" .. rankIndex)
  end
  local online = m.online
  if online == nil then
    online = false
  end
  local lastOnline = m.lastOnline
  if lastOnline == nil and not online then
    lastOnline = { 0, 0, 1, 0 }
  end
  return {
    name = m.name,
    rankName = rankName,
    rankIndex = rankIndex,
    level = m.level or 60,
    class = m.class or "Warrior",
    classFile = m.classFile or "WARRIOR",
    zone = m.zone or "Orgrimmar",
    publicNote = m.publicNote or "",
    officerNote = m.officerNote or "",
    online = online,
    status = m.status or 0,
    achievementPoints = m.achievementPoints or 0,
    achievementRank = m.achievementRank or 0,
    isMobile = m.isMobile or false,
    canSoR = m.canSoR or false,
    repStanding = m.repStanding or 0,
    guid = m.guid or ("Player-1-" .. m.name),
    lastOnline = lastOnline,
  }
end

----------------------------------------------------------------------------------------------
-- Test controls
----------------------------------------------------------------------------------------------

--- Fresh world. Removes everything previous runs left in _G and reinstalls all fakes.
function Stub.reset()
  for name in pairs(installed) do
    _G[name] = nil
  end
  installed = {}
  for name in pairs(S.namedFrames or {}) do
    _G[name] = nil
  end
  for key in pairs(_G) do
    if type(key) == "string" and key:match("^SLASH_") then
      _G[key] = nil
    end
  end
  _G.LibStub = nil
  _G.ChatThrottleLib = nil
  _G.EurokremDB = nil
  _G.xpcall = realXpcall

  for k in pairs(S) do
    S[k] = nil
  end
  S.unix = 1700000000
  S.clock = 100000
  S.calls = {}
  S.frames = {}
  S.namedFrames = {}
  S.roster = {}
  S.showOffline = true
  S.guild = { name = "Test Guild", realm = "TestRealm" }
  S.player = "Tester"
  S.rankIndex = 1
  S.ranks = defaultRanks()
  S.raid = {}
  S.canEdit = true
  S.canView = true
  S.errors = {}
  S.addonVersion = "0.1.0"
  S.motd = ""

  Stub.outbox = {}
  Stub.prefixes = {}
  Stub.errors = S.errors
  Stub.install()
end

--- Seconds since epoch as the addon sees it (time()).
--- The Version field the addon's TOC reports (C_AddOns.GetAddOnMetadata).
function Stub.setAddonVersion(v)
  S.addonVersion = v
end

--- The current target: { name, level, class, classFile, faction, player = false for an NPC }, or nil.
function Stub.setTarget(t)
  S.target = t
end

function Stub.setShift(down)
  S.shift = down and true or false
end

function Stub.setMotd(text)
  S.motd = text
end

--- Trade skill window contents for the classic profession API: prof, rank, max, list of
--- { name, kind } ("header" rows are skipped by the addon).
function Stub.setTradeSkill(prof, rank, maxRank, rows)
  install("GetTradeSkillLine", function()
    return prof, rank, maxRank
  end)
  install("GetNumTradeSkills", function()
    return #rows
  end)
  install("GetTradeSkillInfo", function(i)
    local r = rows[i]
    if r then
      return r[1], r[2] or "easy"
    end
  end)
end

function Stub.setTime(t)
  S.clock = S.clock + (t - S.unix)
  S.unix = t
end

function Stub.advance(seconds)
  S.unix = S.unix + seconds
  S.clock = S.clock + seconds
end

function Stub.now()
  return S.unix
end

--- list entries: name (may carry "-Realm"), rankIndex (0 = GM), rankName, level, class, classFile,
--- zone, publicNote, officerNote, online, status, lastOnline = {years, months, days, hours}.
function Stub.setRoster(list)
  S.roster = {}
  for i, m in ipairs(list or {}) do
    S.roster[i] = normalizeMember(m)
  end
end

--- nil leaves the player guildless (IsInGuild false).
function Stub.setGuild(name, realm)
  if name then
    S.guild = { name = name, realm = realm or S.guild and S.guild.realm or "TestRealm" }
  else
    S.guild = nil
  end
end

--- The player's own name and rank index (0 = GM).
function Stub.setPlayer(name, rankIndex)
  S.player = name
  if rankIndex then
    S.rankIndex = rankIndex
  end
end

--- list of {name=, flags={[11]=true,...}}; rank index N in the roster is list[N+1].
function Stub.setRanks(list)
  S.ranks = {}
  for i, r in ipairs(list) do
    S.ranks[i] = { name = r.name, flags = defaultFlags(r.flags) }
  end
end

--- nil removes the function (feature detection); true/false sets its answer.
function Stub.setCanEditOfficerNote(v)
  S.canEdit = v
  _G.CanEditOfficerNote = nil
  if v ~= nil then
    _G.CanEditOfficerNote = function()
      return S.canEdit
    end
    installed.CanEditOfficerNote = true
  end
end

function Stub.setCanViewOfficerNote(v)
  S.canView = v
  _G.CanViewOfficerNote = nil
  if v ~= nil then
    _G.CanViewOfficerNote = function()
      return S.canView
    end
    installed.CanViewOfficerNote = true
  end
end

--- Set or remove (nil) any API by dotted name, e.g. Stub.setApi("C_GuildInfo.GuildRoster", nil).
function Stub.setApi(path, value)
  local parent, key = _G, path
  local head, tail = path:match("^([^.]+)%.(.+)$")
  if head then
    parent, key = _G[head], tail
    if not parent then
      parent = {}
      install(head, parent)
    end
  end
  parent[key] = value
  if not head then
    installed[key] = true
  end
end

--- Install C_GuildInfo.SetNote(guid, note, isPublic), logged, applied to the roster.
function Stub.enableSetNote()
  _G.C_GuildInfo.SetNote = function(guid, note, isPublic)
    log("C_GuildInfo.SetNote", guid, note, isPublic)
    for _, m in ipairs(S.roster) do
      if m.guid == guid then
        m[isPublic and "publicNote" or "officerNote"] = note
      end
    end
  end
end

--- Put the player in a raid. list entries: name, rank (0/1/2), subgroup, level, class, fileName, zone, online.
function Stub.setRaid(list)
  S.raid = {}
  for i, r in ipairs(list or {}) do
    S.raid[i] = {
      name = r.name,
      rank = r.rank or 0,
      subgroup = r.subgroup or 1,
      level = r.level or 60,
      class = r.class or "Warrior",
      fileName = r.fileName or "WARRIOR",
      zone = r.zone or "Molten Core",
      online = r.online ~= false,
      isDead = r.isDead or false,
    }
  end
end

--- Logged calls to the API named `fn` (e.g. "GuildRosterSetOfficerNote", "C_GuildInfo.GuildRoster").
function Stub.callsOf(fn)
  local out = {}
  for _, c in ipairs(S.calls) do
    if c.fn == fn then
      out[#out + 1] = c
    end
  end
  return out
end

function Stub.calls()
  return S.calls
end

function Stub.clearCalls()
  for i = #S.calls, 1, -1 do
    S.calls[i] = nil
  end
end

--- Every frame created so far (creation order).
function Stub.frames()
  return S.frames
end

--- Dispatch OnEvent(frame, event, ...) to every frame registered for `event`.
function Stub.fireEvent(event, ...)
  local frames = {}
  for i, f in ipairs(S.frames) do
    frames[i] = f
  end
  for _, f in ipairs(frames) do
    local fn = f._scripts.OnEvent
    if fn and f._events[event] then
      fn(f, event, ...)
    end
  end
end

--- Dispatch OnUpdate(frame, elapsed) to every shown frame with an OnUpdate script.
function Stub.fireOnUpdate(elapsed)
  local frames = {}
  for i, f in ipairs(S.frames) do
    frames[i] = f
  end
  for _, f in ipairs(frames) do
    local fn = f._scripts.OnUpdate
    if fn and f._shown then
      fn(f, elapsed)
    end
  end
end

--- Call one widget script by hand (OnClick, OnTextChanged, ...).
function Stub.fireScript(widget, kind, ...)
  local fn = widget._scripts[kind]
  if fn then
    return fn(widget, ...)
  end
end

--- Deliver an incoming addon message as the client would (CHAT_MSG_ADDON).
function Stub.deliverAddonMessage(prefix, msg, channel, sender)
  Stub.fireEvent("CHAT_MSG_ADDON", prefix, msg, channel, sender)
end

--- Run a typed slash command such as "/gl roster"; returns true when a handler ran.
function Stub.slash(line)
  local cmd, rest = line:match("^(%S+)%s*(.*)$")
  if not cmd then
    return false
  end
  cmd = cmd:lower()
  local list, hash = _G.SlashCmdList, _G.hash_SlashCmdList
  for key, handler in pairs(list) do
    local i = 1
    while _G["SLASH_" .. key .. i] do
      local alias = _G["SLASH_" .. key .. i]:lower()
      hash[alias:upper()] = key
      if alias == cmd then
        handler(rest)
        return true
      end
      i = i + 1
    end
  end
  return false
end

----------------------------------------------------------------------------------------------
-- The fake API
----------------------------------------------------------------------------------------------

local function strsplitFn(delim, str, pieces)
  if str == nil then
    return nil
  end
  local out, pos = {}, 1
  local chars = "[" .. delim:gsub("[%^%]%-%%]", "%%%0") .. "]"
  while not pieces or #out < pieces - 1 do
    local s = str:find(chars, pos)
    if not s then
      break
    end
    out[#out + 1] = str:sub(pos, s - 1)
    pos = s + 1
  end
  out[#out + 1] = str:sub(pos)
  return unpack(out)
end

local function strtrimFn(s, chars)
  chars = chars or " \t\r\n"
  local set = "[" .. chars:gsub("[%^%]%-%%]", "%%%0") .. "]"
  local a, b = 1, #s
  while a <= b and s:sub(a, a):find(set) do
    a = a + 1
  end
  while b >= a and s:sub(b, b):find(set) do
    b = b - 1
  end
  return s:sub(a, b)
end

function Stub.install()
  -- Lua helpers WoW adds as globals
  install("strsplit", strsplitFn)
  install("strtrim", strtrimFn)
  install("strjoin", function(delim, ...)
    return table.concat({ ... }, delim)
  end)
  install("wipe", function(t)
    for k in pairs(t) do
      t[k] = nil
    end
    return t
  end)
  install("tinsert", table.insert)
  install("tremove", table.remove)
  install("tContains", function(t, v)
    for _, x in pairs(t) do
      if x == v then
        return true
      end
    end
    return false
  end)
  install("format", string.format)
  install("strlen", string.len)
  install("strsub", string.sub)
  install("strfind", string.find)
  install("strmatch", string.match)
  install("strlower", string.lower)
  install("strupper", string.upper)
  install("strrep", string.rep)
  install("strbyte", string.byte)
  install("strchar", string.char)
  install("gsub", string.gsub)
  install("gmatch", string.gmatch)
  install("sort", table.sort)
  install("tconcat", table.concat)
  install("floor", math.floor)
  install("ceil", math.ceil)
  install("max", math.max)
  install("min", math.min)
  install("abs", math.abs)
  install("random", math.random)
  install("sqrt", math.sqrt)
  install("mod", math.fmod)
  install("date", function(fmt, t)
    return realDate(fmt, t or S.unix)
  end)
  install("time", function(tbl)
    if tbl then
      return realTime(tbl)
    end
    return S.unix
  end)
  install("GetTime", function()
    return S.clock
  end)
  install("GetServerTime", function()
    return S.unix
  end)
  install("GetFramerate", function()
    return 60
  end)
  install("geterrorhandler", function()
    return function(err)
      S.errors[#S.errors + 1] = tostring(err)
    end
  end)
  install("Ambiguate", function(name, context)
    if context == "none" or context == "short" then
      return (name:gsub("%-.*$", ""))
    end
    return name
  end)
  -- WoW's Lua passes extra arguments through xpcall; stock Lua 5.1 drops them.
  install("xpcall", function(f, handler, ...)
    local args = { n = select("#", ...), ... }
    return realXpcall(function()
      return f(unpack(args, 1, args.n))
    end, handler)
  end)
  install("securecallfunction", function(f, ...)
    return f(...)
  end)
  install("hooksecurefunc", function(a, b, c)
    local tbl, name, hook
    if type(a) == "string" then
      tbl, name, hook = _G, a, b
    else
      tbl, name, hook = a, b, c
    end
    local orig = tbl[name]
    if type(orig) ~= "function" then
      error("hooksecurefunc: no function " .. tostring(name), 2)
    end
    tbl[name] = function(...)
      local r = { orig(...) }
      hook(...)
      return unpack(r, 1, table.maxn(r))
    end
  end)
  install("Enum", {
    SendAddonMessageResult = {
      Success = 0,
      AddonMessageThrottle = 3,
      NotInGroup = 5,
      ChannelThrottle = 8,
      GeneralError = 9,
    },
  })

  -- slash commands
  install("SlashCmdList", {})
  install("hash_SlashCmdList", {})

  -- frames
  install("CreateFrame", function(kind, name, parent)
    return Stub.newWidget(kind, name, parent)
  end)
  install("UIParent", Stub.newWidget("Frame", nil, nil))
  install("CreateFont", function(name)
    return Stub.newWidget("Font", name, nil)
  end)
  install("IsShiftKeyDown", function()
    return S.shift or false
  end)
  install("STANDARD_TEXT_FONT", "Fonts\\FRIZQT__.TTF")

  -- player and guild identity
  install("IsInGuild", function()
    return S.guild ~= nil
  end)
  install("GetGuildInfo", function(unit)
    if unit ~= "player" or not S.guild then
      return nil
    end
    local rank = S.ranks[S.rankIndex + 1]
    return S.guild.name, rank and rank.name or "", S.rankIndex, S.guild.realm
  end)
  install("GetRealmName", function()
    return S.guild and S.guild.realm or "TestRealm"
  end)
  install("UnitName", function(unit)
    if unit == "player" then
      return S.player, nil
    end
    if unit == "target" and S.target then
      return S.target.name, nil
    end
    return nil
  end)
  install("UnitExists", function(unit)
    return unit == "player" or (unit == "target" and S.target ~= nil)
  end)
  install("UnitIsPlayer", function(unit)
    return unit == "player" or (unit == "target" and S.target ~= nil and S.target.player ~= false)
  end)
  install("UnitLevel", function(unit)
    return unit == "target" and S.target and S.target.level or 60
  end)
  install("UnitClass", function(unit)
    local t = unit == "target" and S.target or nil
    return t and t.class or "Mage", t and t.classFile or "MAGE"
  end)
  install("UnitFactionGroup", function(unit)
    if unit == "target" and S.target then
      return S.target.faction or "Horde"
    end
    return "Horde"
  end)

  -- roster
  install("GetNumGuildMembers", function()
    local v = visibleRoster()
    local online = 0
    for _, m in ipairs(v) do
      if m.online then
        online = online + 1
      end
    end
    return #v, online, online
  end)
  install("GetGuildRosterInfo", function(i)
    local m = visibleRoster()[i]
    if not m then
      return nil
    end
    local officerNote = m.officerNote
    if S.canView == false then
      officerNote = ""
    end
    return m.name, m.rankName, m.rankIndex, m.level, m.class, m.zone, m.publicNote, officerNote,
      m.online, m.status, m.classFile, m.achievementPoints, m.achievementRank, m.isMobile,
      m.canSoR, m.repStanding, m.guid
  end)
  install("GetGuildRosterLastOnline", function(i)
    local m = visibleRoster()[i]
    if not m or m.online or not m.lastOnline then
      return nil
    end
    local l = m.lastOnline
    return l[1], l[2], l[3], l[4]
  end)
  install("SetGuildRosterShowOffline", function(show)
    log("SetGuildRosterShowOffline", show)
    S.showOffline = show and true or false
  end)
  install("GetGuildRosterShowOffline", function()
    return S.showOffline
  end)
  install("GuildRoster", function()
    log("GuildRoster")
  end)
  install("GuildRosterSetOfficerNote", function(index, note)
    log("GuildRosterSetOfficerNote", index, note)
    local m = visibleRoster()[index]
    if m then
      m.officerNote = note
    end
  end)
  install("GuildRosterSetPublicNote", function(index, note)
    log("GuildRosterSetPublicNote", index, note)
    local m = visibleRoster()[index]
    if m then
      m.publicNote = note
    end
  end)
  Stub.setCanEditOfficerNote(true)
  Stub.setCanViewOfficerNote(true)

  -- ranks
  install("GuildControlGetNumRanks", function()
    return #S.ranks
  end)
  install("GuildControlGetRankName", function(i)
    local r = S.ranks[i]
    return r and r.name or nil
  end)
  install("GuildControlGetRankFlags", function(i)
    local r = S.ranks[i]
    if not r then
      return nil
    end
    return unpack(r.flags, 1, 20)
  end)

  install("C_GuildInfo", {
    GuildRoster = function()
      log("C_GuildInfo.GuildRoster")
    end,
    -- Retail-style: returns one table of the 20 flags.
    GuildControlGetRankFlags = function(i)
      local r = S.ranks[i]
      if not r then
        return nil
      end
      local copy = {}
      for k = 1, 20 do
        copy[k] = r.flags[k]
      end
      return copy
    end,
    Promote = protectedFn("C_GuildInfo.Promote"),
    Demote = protectedFn("C_GuildInfo.Demote"),
    Uninvite = protectedFn("C_GuildInfo.Uninvite"),
  })
  for _, name in ipairs(PROTECTED) do
    install(name, protectedFn(name))
  end

  -- raid
  install("IsInRaid", function()
    return #S.raid > 0
  end)
  install("GetNumGroupMembers", function()
    return #S.raid
  end)
  install("GetRaidRosterInfo", function(i)
    local r = S.raid[i]
    if not r then
      return nil
    end
    return r.name, r.rank, r.subgroup, r.level, r.class, r.fileName, r.zone, r.online, r.isDead
  end)

  -- addon comms
  local function send(fnName)
    return function(prefix, message, channel, target)
      if type(message) ~= "string" or #message > 255 then
        error("SendAddonMessage: message must be a string of at most 255 characters", 2)
      end
      if type(prefix) ~= "string" or #prefix > 16 then
        error("SendAddonMessage: prefix must be a string of at most 16 characters", 2)
      end
      log(fnName, prefix, message, channel, target)
      Stub.outbox[#Stub.outbox + 1] = { prefix = prefix, message = message, channel = channel, target = target }
      return 0
    end
  end
  install("C_ChatInfo", {
    RegisterAddonMessagePrefix = function(prefix)
      log("C_ChatInfo.RegisterAddonMessagePrefix", prefix)
      if type(prefix) ~= "string" or #prefix > 16 then
        return false
      end
      Stub.prefixes[prefix] = true
      return true
    end,
    SendAddonMessage = send("C_ChatInfo.SendAddonMessage"),
    SendAddonMessageLogged = send("C_ChatInfo.SendAddonMessageLogged"),
  })
  install("SendChatMessage", function(text, channel, lang, target)
    log("SendChatMessage", text, channel, lang, target)
  end)
  install("ChatFrame_OpenChat", function(text)
    log("ChatFrame_OpenChat", text)
  end)
  install("InviteUnit", function(name)
    log("InviteUnit", name)
  end)
  install("GetGuildRosterMOTD", function()
    return S.motd or ""
  end)
  install("ERR_GUILD_JOIN_S", "%s has joined the guild.")
  install("Minimap", Stub.newWidget("Frame", nil, nil))
  install("GetCursorPosition", function()
    return 0, 0
  end)
  install("C_AddOns", {
    GetAddOnMetadata = function(_, field)
      if field == "Version" then
        return S.addonVersion
      end
      return nil
    end,
  })
  install("BNSendGameData", function() end)
end

Stub.reset()

return Stub
