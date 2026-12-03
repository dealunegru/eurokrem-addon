local _, ns = ...
local C, U, Store = ns.C, ns.U, ns.Store

-- Guild events ("event") and sign-ups ("signup", one per player and event, as Tank, Healer or DPS).
local Events = {}
ns.Events = Events

--- f: title, start (stamp), size (5/10/20/40), note. Returns the record, or nil and why.
function Events.New(by, f, now)
  local title = U.Clean(f.title, 60)
  if title == "" then
    return nil, "Give the event a name"
  end
  if type(f.start) ~= "number" or f.start < now - C.HOUR then
    return nil, "Start time is in the past"
  end
  if f.start >= U.DayStart(now, C.EVENT_DAYS) then
    return nil, format("Events can be planned up to %d weeks ahead", C.EVENT_DAYS / 7)
  end
  if not tContains(C.EVENT_SIZES, f.size) then
    return nil, "Pick a group size"
  end
  return Store.New("event", by, { title = title, start = f.start, size = f.size, note = U.Clean(f.note),
    exp = f.start + C.TTL.event }, now)
end

function Events.Upcoming(gdb, now)
  local list = Store.List(gdb, "event", now)
  table.sort(list, function(a, b)
    if a.start ~= b.start then
      return a.start < b.start
    end
    return a.id < b.id
  end)
  return list
end

--- The events of `days` calendar days from `first` (a local midnight), by day:
--- { [0] = {events of day 0}, [1] = {...}, ... }. `list` is sorted by start, as Upcoming gives it.
function Events.ByDay(list, first, days)
  local out, edges = {}, {}
  for i = 0, days do
    edges[i] = U.DayStart(first, i)
  end
  for i = 0, days - 1 do
    out[i] = {}
  end
  for _, e in ipairs(list) do
    for i = 0, days - 1 do
      if e.start >= edges[i] and e.start < edges[i + 1] then
        out[i][#out[i] + 1] = e
        break
      end
    end
  end
  return out
end

local function signupId(eventId, by)
  return "signup:" .. eventId .. ":" .. by
end

function Events.Signup(by, event, role, tentative, now)
  if not tContains(C.EVENT_ROLES, role) then
    return nil, "Pick a role"
  end
  return Store.New("signup", by, { event = event.id, role = role, tentative = tentative and true or nil, exp = event.exp },
    now, signupId(event.id, by))
end

function Events.MySignup(gdb, eventId, by, now)
  return Store.Get(gdb, signupId(eventId, by), now)
end

--- Sign-ups of one event: { Tank = {names}, Healer = {...}, DPS = {...}, tentative = {names}, total = n }.
--- Tentative players are listed under their role too, but not counted in total.
function Events.Roster(gdb, eventId, now)
  local out = { tentative = {}, total = 0 }
  for _, role in ipairs(C.EVENT_ROLES) do
    out[role] = {}
  end
  local list = Store.List(gdb, "signup", now, function(r)
    return r.event == eventId
  end)
  table.sort(list, function(a, b)
    return a.t < b.t
  end)
  for _, s in ipairs(list) do
    local bucket = out[s.role]
    if bucket then
      bucket[#bucket + 1] = s.by
      if s.tentative then
        out.tentative[#out.tentative + 1] = s.by
      else
        out.total = out.total + 1
      end
    end
  end
  return out
end

--- Wanted tanks, healers, DPS for a size.
function Events.Needs(size)
  local n = C.EVENT_NEEDS[size] or C.EVENT_NEEDS[5]
  return { Tank = n[1], Healer = n[2], DPS = n[3] }
end

--- The role to suggest: the last one this player picked, else what their class usually plays.
function Events.DefaultRole(mine, classFile)
  if mine and tContains(C.EVENT_ROLES, mine.lastRole) then
    return mine.lastRole
  end
  return C.CLASS_ROLE[classFile or ""] or "DPS"
end
