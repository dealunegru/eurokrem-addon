local _, ns = ...
local C, U, Store = ns.C, ns.U, ns.Store

-- Guild info, one record (id "info") that only officers write: rules, the welcome whisper, the
-- boost price cap and the Discord invite. Also spots "X has joined the guild." so one officer can
-- send the welcome.
local Info = {}
ns.Info = Info

Info.ID = "info"

--- The current info fields, defaults filled in.
function Info.Get(gdb, now)
  local r = Store.Get(gdb, Info.ID, now)
  return {
    rules = r and r.rules or C.DEFAULT_RULES,
    welcome = r and r.welcome or C.DEFAULT_WELCOME,
    priceCap = r and r.priceCap or C.DEFAULT_PRICE_CAP,
    discord = (r and r.discord and r.discord ~= "") and r.discord or C.DEFAULT_DISCORD,
    by = r and r.by or nil,
    t = r and r.t or nil,
  }
end

--- A new info record from the edited fields. Nil, why when a value is not valid.
function Info.Make(by, f, gdb, now)
  local cap = tonumber(f.priceCap)
  if not cap or cap < 0 or cap > C.MAX_PRICE then
    return nil, format("Price cap must be 0 to %d", C.MAX_PRICE)
  end
  local welcome = U.Clean(f.welcome, 200)
  local _, subs = welcome:gsub("%%", "")
  local _, names = welcome:gsub("%%s", "")
  if subs ~= names or names > 1 then
    return nil, "Welcome text may hold one %s (the new member's name) and no other %"
  end
  local old = Store.Get(gdb, Info.ID, now)
  local discord = f.discord
  if discord == nil then
    discord = old and old.discord or nil -- a save that does not touch the link keeps it
  end
  local rec = Store.New("info", by, { rules = U.Clean(f.rules, 230), welcome = welcome, priceCap = math.floor(cap),
    discord = discord and U.Clean(discord, 60) or nil }, now, Info.ID)
  if old then
    rec.t = math.max(now, old.t + 1)
    rec.by = old.by -- the id keeps its first owner; the officer check is on the sender
    rec.editedBy = by
  end
  return rec
end

--- The welcome whisper for `name`.
function Info.WelcomeText(info, name)
  local text = info.welcome
  if text:find("%%s") then
    return (text:gsub("%%s", (name:gsub("%%", ""))))
  end
  return text
end

--- A Lua pattern for the "%s has joined the guild." system message, with one capture.
function Info.JoinPattern()
  local fmt = _G.ERR_GUILD_JOIN_S or "%s has joined the guild."
  local escaped = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  return "^" .. escaped:gsub("%%s", "(.+)") .. "$"
end

--- The name in a join message, or nil.
function Info.JoinedName(msg)
  if type(msg) ~= "string" then
    return nil
  end
  return U.Short(msg:match(Info.JoinPattern()))
end
