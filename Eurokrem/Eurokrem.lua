local ADDON_NAME, ns = ...
local C, U, UI = ns.C, ns.U, ns.UI
local Store, Roster, Comm = ns.Store, ns.Roster, ns.Comm

-- Entry point: events, slash commands, and the actions the window calls (App.*).

local App = { helloSent = false }
ns.App = App

local function say(msg)
  App.lastMessage = msg
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd04dEUROKREM:|r " .. msg)
  else
    print("EUROKREM: " .. msg)
  end
end
App.Say = say

----------------------------------------------------------------------------------------------
-- Guild data
----------------------------------------------------------------------------------------------

function App.GuildKey()
  if not (IsInGuild and IsInGuild()) then
    return nil
  end
  local name = GetGuildInfo and GetGuildInfo("player")
  if not name then
    return nil
  end
  return name .. "-" .. (GetRealmName and GetRealmName() or "")
end

--- The current guild's data, or nil when not in a guild (or the saved data is not loaded yet).
function App.Gdb()
  local key = App.GuildKey()
  if not key or type(EurokremDB) ~= "table" then
    return nil
  end
  return ns.DB.Guild(EurokremDB, key)
end

local function isOnline(name)
  return name == U.Me() or Roster.IsOnline(name)
end

--- Everything a tab paints from.
function App.Ctx()
  local gdb = App.Gdb()
  local now = U.Now()
  local me = U.Me()
  local ctx = {
    inGuild = gdb ~= nil,
    gdb = gdb or ns.DB.Guild({}, "none"),
    now = now,
    me = me,
    guildName = GetGuildInfo and GetGuildInfo("player") or nil,
    officer = Roster.IsOfficer(me),
    online = Roster.online,
    version = App.version,
    isOnline = isOnline,
    member = Roster.Get,
  }
  ctx.info = ns.Info.Get(ctx.gdb, now)
  local users = 1
  for name in pairs(ctx.gdb.versions) do
    if name ~= me and Roster.IsMember(name) then
      users = users + 1
    end
  end
  ctx.addonUsers = gdb and users or 0
  local newest, who = ns.Version.Newest(ctx.gdb, App.version)
  if who and U.VersionCmp(newest, App.version) > 0 then
    ctx.newest, ctx.newestWho = newest, who
  end
  return ctx
end

----------------------------------------------------------------------------------------------
-- Actions the window calls
----------------------------------------------------------------------------------------------

--- Keep a record we made and share it. Returns ok, err.
function App.Commit(rec)
  local gdb = App.Gdb()
  if not gdb then
    return false, "Not in a guild"
  end
  local old = gdb.records[rec.id]
  if old and old.t >= rec.t then
    rec.t = old.t + 1 -- a second edit in the same second must still win everywhere
  end
  if not Store.Put(gdb, rec, U.Now()) then
    return false, "Could not save that"
  end
  Comm.Put({ rec })
  return true
end

App.pending = {} -- id -> { old record, timer }: removals not yet shared, so Undo stays local

--- Delete a record (ours, or anyone's for an officer) and share the deletion. Returns ok, err.
--- With `delay` (seconds) the deletion stays on this client that long before it is shared, and
--- App.Undo(id) can still put the record back without anyone else noticing.
function App.Remove(rec, delay)
  local gdb = App.Gdb()
  if not gdb then
    return false, "Not in a guild"
  end
  local me = U.Me()
  if rec.by ~= me and not Roster.IsOfficer(me) then
    return false, "Only the owner or an officer can remove that"
  end
  local old = gdb.records[rec.id]
  local tomb = Store.Delete(gdb, rec.id, U.Now(), me)
  if not tomb then
    return false, "Already gone"
  end
  if delay and delay > 0 then
    local id = rec.id
    App.pending[id] = {
      old = old,
      timer = U.After(delay, function()
        App.pending[id] = nil
        Comm.Put({ tomb })
      end),
    }
  else
    Comm.Put({ tomb })
  end
  return true
end

--- Put back a record removed less than its delay ago. Returns true when it was still pending.
function App.Undo(id)
  local p = App.pending[id]
  if not p then
    return false
  end
  U.Cancel(p.timer)
  App.pending[id] = nil
  local gdb = App.Gdb()
  if gdb then
    gdb.records[id] = p.old
  end
  App.MarkDirty()
  return true
end

--- Open a whisper to `name` in the chat box, with optional text ready to send.
function App.Whisper(name, text)
  local line = "/w " .. name .. " " .. (text or "")
  if ChatFrame_OpenChat then
    ChatFrame_OpenChat(line)
  end
  return true
end

--- Invite `name` to the party (from a click). Returns ok, message.
function App.Invite(name)
  if C_PartyInfo and C_PartyInfo.InviteUnit then
    C_PartyInfo.InviteUnit(name)
  elseif InviteUnit then
    InviteUnit(name)
  else
    return false, "This client has no party invite call"
  end
  return true, "Invited " .. name
end

--- Post the run's line in guild chat, at most once per C.ANNOUNCE_COOLDOWN. Returns ok, message.
function App.AnnounceOffer(offer)
  local gdb = App.Gdb()
  if not gdb then
    return false, "Not in a guild"
  end
  local now = U.Now()
  local wait = ns.Boosts.AnnounceWait(gdb.mine, now)
  if wait > 0 then
    return false, format("You can announce again in %d s", wait)
  end
  SendChatMessage(ns.Boosts.AnnounceText(offer, now), "GUILD")
  gdb.mine.lastAnnounce = now
  return true, "Announced in guild chat"
end

----------------------------------------------------------------------------------------------
-- Incoming records and versions
----------------------------------------------------------------------------------------------

--- New records from another guildie: ping me for help I offer and for asks on my runs.
function App.OnRecords(records)
  local gdb = App.Gdb()
  if not gdb then
    return
  end
  local now, me = U.Now(), U.Me()
  local avail = ns.Helpers.MyAvail(gdb, me, now)
  for _, r in ipairs(records) do
    if not r.del then
      if r.kind == "help" and EurokremDB.settings.notifyHelp and ns.Helpers.ShouldPing(r, avail, me) then
        say(format("%s needs help (%s): %s  |cff9cc2ff/ekr helpers|r", r.by, r.topic, r.text))
        if PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then
          PlaySound(SOUNDKIT.TELL_MESSAGE)
        end
      elseif r.kind == "ask" then
        local offer = Store.Get(gdb, r.offer, now)
        if offer and offer.by == me then
          say(format("%s asked for a spot on your %s run. Invite them from /ekr > Boosts > My runs.", r.by, offer.dungeon))
        end
      end
    end
  end
  App.MarkDirty()
end

function App.OnVersion(name, v)
  local gdb = App.Gdb()
  if not gdb then
    return
  end
  local had = ns.Version.Newest(gdb, App.version)
  ns.Version.Seen(gdb, name, v, U.Now())
  if U.VersionCmp(v, App.version) > 0 and U.VersionCmp(v, had) > 0 then
    say(format("Version %s is out (you have %s). Update with the CurseForge app.", v, App.version))
  end
end

-- Repaint shortly after messages arrive, not once per message.
local dirty
function App.MarkDirty()
  if not dirty then
    dirty = U.After(0.5, function()
      dirty = nil
      UI.Refresh()
    end)
  end
end

----------------------------------------------------------------------------------------------
-- Professions
----------------------------------------------------------------------------------------------

--- Read the open profession window and share it when it changed.
function App.ScanProfession(which)
  local gdb = App.Gdb()
  if not gdb then
    return false
  end
  local C2 = ns.Crafters
  local scan
  if which == "craft" then
    scan = C2.ScanCraftClassic()
  else
    scan = C2.ScanModern() or C2.ScanTradeClassic()
  end
  local norm = C2.Normalize(scan)
  if not norm then
    return false
  end
  local me, now = U.Me(), U.Now()
  local rec = C2.Record(me, norm, gdb.records["craft:" .. me .. ":" .. norm.prof], now)
  if not rec then
    return false
  end
  App.Commit(rec)
  say(format("Shared your %d %s recipes with the guild.", #rec.recipes, rec.prof))
  UI.Refresh()
  return true
end

----------------------------------------------------------------------------------------------
-- Welcome whisper
----------------------------------------------------------------------------------------------

function App.OnSystemMessage(msg)
  local name = ns.Info.JoinedName(msg)
  if not name then
    return
  end
  Roster.Request(U.Now())
  if not (EurokremDB.settings.welcome and Roster.IsOfficer(U.Me())) then
    return
  end
  -- wait a moment so only the first officer to see it sends; the others hear "W" and stay quiet
  U.After(1 + math.random() * 3, function()
    local gdb = App.Gdb()
    if not gdb or Comm.welcomed[name] then
      return
    end
    Comm.Welcomed(name)
    SendChatMessage(ns.Info.WelcomeText(ns.Info.Get(gdb, U.Now()), name), "WHISPER", nil, name)
  end)
end

----------------------------------------------------------------------------------------------
-- Events
----------------------------------------------------------------------------------------------

function App.OnShow()
  Roster.Request(U.Now())
end

function App.Hello()
  local gdb = App.Gdb()
  if gdb and Comm.Hello(gdb, U.Now()) then
    App.helloSent = true
    return true
  end
  return false
end

--- Say hello once per session, `delay` seconds from now, unless one is already on its way.
function App.ScheduleHello(delay)
  if App.helloSent or App.helloTimer then
    return
  end
  App.helloTimer = U.After(delay, function()
    App.helloTimer = nil
    if not App.helloSent then
      App.Hello()
    end
  end)
end

local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON_NAME then
    return
  end
  EurokremDB = ns.DB.Init(EurokremDB)
  App.version = ns.Version.Mine()
  Comm.version = App.version
end

function handlers.PLAYER_LOGIN()
  Comm.Init({
    gdb = App.Gdb,
    onRecords = App.OnRecords,
    onVersion = App.OnVersion,
  })
  UI.CreateMinimapButton(EurokremDB.settings)
  Roster.Request(U.Now())
  App.ScheduleHello(C.HELLO_DELAY)
  -- prune expired records now and then, and keep "in 25 min" labels current
  local function prune()
    local gdb = App.Gdb()
    if gdb then
      Store.Prune(gdb, U.Now())
    end
    UI.Refresh()
    U.After(C.PRUNE_EVERY, prune)
  end
  prune()
end

function handlers.GUILD_ROSTER_UPDATE()
  if Roster.Read() and App.Gdb() then
    -- joined a guild, or the roster came after the login hello found no guild
    App.ScheduleHello(2)
  end
  App.MarkDirty()
end

function handlers.PLAYER_GUILD_UPDATE(unit)
  if unit == nil or unit == "player" then
    Roster.Request(U.Now())
    App.MarkDirty()
  end
end

-- Profession windows: scan a second after they open or change (recipe data can arrive late).
-- Nothing is sent when the recipes did not change.
local scanTimer
local function scanSoon(which)
  U.Cancel(scanTimer)
  scanTimer = U.After(1, function()
    scanTimer = nil
    App.ScanProfession(which)
  end)
end

function handlers.TRADE_SKILL_SHOW()
  scanSoon("trade")
end
handlers.TRADE_SKILL_UPDATE = handlers.TRADE_SKILL_SHOW
handlers.TRADE_SKILL_LIST_UPDATE = handlers.TRADE_SKILL_SHOW

function handlers.CRAFT_SHOW()
  scanSoon("craft")
end
handlers.CRAFT_UPDATE = handlers.CRAFT_SHOW

function handlers.CHAT_MSG_SYSTEM(msg)
  App.OnSystemMessage(msg)
end

--- Store only what is ours to keep: drop expired records before the file is written.
function handlers.PLAYER_LOGOUT()
  if type(EurokremDB) == "table" and type(EurokremDB.guilds) == "table" then
    local now = U.Now()
    for _, gdb in pairs(EurokremDB.guilds) do
      if type(gdb) == "table" and type(gdb.records) == "table" then
        Store.Prune(gdb, now)
      end
    end
  end
end

-- Classic and modern clients have different profession events; registering one the client does
-- not know raises an error, so each registration is tried on its own.
local events = CreateFrame("Frame")
for event in pairs(handlers) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
  handlers[event](...)
end)
App.handlers = handlers

----------------------------------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------------------------------

local HELP = {
  "/ekr - open or close the window",
  "/ekr boosts | helpers | crafters | events | guild | recruit - open on that tab",
  "/ekr sync - ask the guild for anything you missed",
  "/ekr version - which version you run and the newest seen",
  "/ekr help - this list",
}

function App.Slash(msg)
  local word = (msg or ""):match("^%s*(%S*)"):lower()
  if word == "" or word == "toggle" then
    UI.Toggle()
  elseif UI.tabDefs[word] then
    UI.Create():Show()
    UI.SelectTab(word)
  elseif word == "sync" then
    if App.Hello() then
      say("Asked the guild for anything you missed.")
    else
      say("Not in a guild, nothing to sync.")
    end
  elseif word == "version" then
    local gdb = App.Gdb()
    local newest = gdb and ns.Version.Newest(gdb, App.version) or App.version
    say(format("You run %s. Newest seen in the guild: %s.", App.version or "?", newest))
  else
    if word ~= "help" then
      say("Unknown command: " .. word)
    end
    for _, line in ipairs(HELP) do
      say(line)
    end
  end
end

_G.SLASH_EUROKREM1 = "/ekr"
_G.SLASH_EUROKREM2 = "/eurokrem"
SlashCmdList["EUROKREM"] = App.Slash

-- Key binding (Bindings.xml): Options > Key Bindings > AddOns > EUROKREM
_G.BINDING_NAME_EUROKREM_TOGGLE = "Open or close the EUROKREM window"
function _G.EurokremToggle()
  UI.Toggle()
end
