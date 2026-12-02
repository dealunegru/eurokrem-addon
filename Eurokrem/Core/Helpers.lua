local _, ns = ...
local C, U, Store = ns.C, ns.U, ns.Store

-- Helpers: members say what they help with and that they are available ("avail", one per player,
-- an hour at a time); anyone can ask for help ("help"), which pings the matching helpers.
local Helpers = {}
ns.Helpers = Helpers

local function validRole(role)
  return tContains(C.ROLES, role)
end

--- The ticked roles as a sorted list, unknown ones dropped.
function Helpers.RoleList(set)
  local out = {}
  for _, r in ipairs(C.ROLES) do
    if set[r] then
      out[#out + 1] = r
    end
  end
  return out
end

--- This player is available for `minutes` with the roles in `set`. Nil, why when no role is ticked.
function Helpers.SetAvailable(by, set, minutes, now, level, zone)
  local roles = Helpers.RoleList(set)
  if #roles == 0 then
    return nil, "Tick at least one thing you help with"
  end
  return Store.New("avail", by, { roles = roles, level = level, zone = U.Clean(zone, 40), exp = now + (minutes or 60) * 60 },
    now, "avail:" .. by)
end

function Helpers.MyAvail(gdb, by, now)
  return Store.Get(gdb, "avail:" .. by, now)
end

--- Available helpers, online ones first (isOnline(name) decides), then by name.
function Helpers.Available(gdb, now, isOnline)
  local list = Store.List(gdb, "avail", now)
  table.sort(list, function(a, b)
    local oa, ob = isOnline(a.by), isOnline(b.by)
    if oa ~= ob then
      return oa
    end
    return a.by < b.by
  end)
  return list
end

function Helpers.NewHelp(by, topic, text, now)
  if not validRole(topic) then
    return nil, "Pick what kind of help"
  end
  text = U.Clean(text)
  if text == "" then
    return nil, "Say what you need"
  end
  return Store.New("help", by, { topic = topic, text = text }, now)
end

function Helpers.Requests(gdb, now)
  local list = Store.List(gdb, "help", now)
  table.sort(list, function(a, b)
    return a.t > b.t
  end)
  return list
end

--- Should this help request ping me? Only when I am available for its topic and did not ask myself.
function Helpers.ShouldPing(help, myAvail, me)
  if not myAvail or help.by == me then
    return false
  end
  return tContains(myAvail.roles, help.topic)
end
