local _, ns = ...
local C = ns.C

-- Small helpers shared by every module: names, time, ids, versions, money, and one timer frame.
local U = {}
ns.U = U

--- "Name-Realm" -> "Name". nil for anything that is not a non-empty string.
function U.Short(name)
  if type(name) ~= "string" or name == "" then
    return nil
  end
  return (name:gsub("%-.*$", ""))
end

--- Seconds since epoch, the same on every client (server time when the client has it).
function U.Now()
  if GetServerTime then
    return GetServerTime()
  end
  return time()
end

function U.Me()
  return UnitName and UnitName("player") or "?"
end

local counter = 0

--- A record id that no other client will make: owner, stamp and a per-session counter.
function U.NewId(by, now)
  counter = counter + 1
  return format("%s-%d-%d", by, now, counter)
end

function U.Trim(s)
  if type(s) ~= "string" then
    return ""
  end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Trimmed and cut to `n` characters (C.MAX_TEXT by default); "|" is dropped so text cannot carry escapes.
function U.Clean(s, n)
  s = U.Trim(s):gsub("|", "")
  n = n or C.MAX_TEXT
  if #s > n then
    s = s:sub(1, n)
  end
  return s
end

--- Copy of a table, one level deep for lists inside it.
function U.Copy(t)
  local out = {}
  for k, v in pairs(t) do
    if type(v) == "table" then
      local inner = {}
      for k2, v2 in pairs(v) do
        inner[k2] = v2
      end
      out[k] = inner
    else
      out[k] = v
    end
  end
  return out
end

----------------------------------------------------------------------------------------------
-- Versions
----------------------------------------------------------------------------------------------

local function parts(v)
  local a, b, c = tostring(v or ""):match("^v?(%d+)%.(%d+)%.?(%d*)")
  return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end

--- -1, 0 or 1 as version a is older than, the same as, or newer than b ("1.2.3"; junk counts as 0.0.0).
function U.VersionCmp(a, b)
  local a1, a2, a3 = parts(a)
  local b1, b2, b3 = parts(b)
  if a1 ~= b1 then
    return a1 < b1 and -1 or 1
  end
  if a2 ~= b2 then
    return a2 < b2 and -1 or 1
  end
  if a3 ~= b3 then
    return a3 < b3 and -1 or 1
  end
  return 0
end

----------------------------------------------------------------------------------------------
-- Text
----------------------------------------------------------------------------------------------

--- 0 -> "free", 15 -> "15g".
function U.Gold(g)
  g = tonumber(g) or 0
  if g <= 0 then
    return "free"
  end
  return format("%dg", g)
end

--- A start time as the viewer reads it: "now", "in 25 min", "21:30", or "Sat 18:00" past today.
function U.When(ts, now)
  if not ts then
    return "?"
  end
  local diff = ts - now
  if diff <= 60 then
    return "now"
  end
  if diff < C.HOUR then
    return format("in %d min", math.floor(diff / 60))
  end
  if date("%Y%m%d", ts) == date("%Y%m%d", now) then
    return date("%H:%M", ts)
  end
  return date("%a %H:%M", ts)
end

--- Dropdown items for a start day: optionally "Now", then today, tomorrow and the five days after
--- by weekday name. Values: "now" or a day offset (0..6).
function U.DayChoices(now, withNow, days)
  local out = {}
  if withNow then
    out[#out + 1] = { value = "now", text = "Now" }
  end
  for d = 0, (days or 7) - 1 do
    local t = U.DayStart(now, d) + 12 * C.HOUR -- midday, so a clock change never lands on the wrong day
    local text = d == 0 and "Today" or d == 1 and "Tomorrow" or (d < 7 and date("%A", t) or date("%a %d %b", t))
    out[#out + 1] = { value = d, text = text, sub = d < 7 and date("%d %b", t) or nil }
  end
  return out
end

--- Local midnight of the day `offset` days after the day of `ts` (calendar days, so clock changes
--- do not shift it).
function U.DayStart(ts, offset)
  local d = date("*t", ts)
  return time({ year = d.year, month = d.month, day = d.day + (offset or 0), hour = 0, min = 0, sec = 0 })
end

--- Local midnight of the Monday of the week holding `ts`.
function U.WeekStart(ts)
  local wday = date("*t", ts).wday -- 1 = Sunday
  return U.DayStart(ts, -((wday + 5) % 7))
end

--- The next whole half hour after `now` as "HH:MM" (the default for a new run or event).
function U.NextHalfHour(now)
  local t = (math.floor(now / 1800) + 1) * 1800
  return date("%H:%M", t)
end

--- A start stamp from a day choice ("now" or an offset) and "HH:MM". nil, why when not valid.
function U.StartFrom(day, hhmm, now)
  if day == "now" then
    return now
  end
  return U.ParseStart(day, hhmm, now)
end

--- "HH:MM" on the day `dayOffset` days after `now` (local time). nil, reason when the time is not valid.
function U.ParseStart(dayOffset, hhmm, now)
  local h, m = tostring(hhmm or ""):match("^%s*(%d%d?):(%d%d)%s*$")
  h, m = tonumber(h), tonumber(m)
  if not h or h > 23 or m > 59 then
    return nil, "Time must look like 20:30"
  end
  local d = date("*t", now)
  return time({ year = d.year, month = d.month, day = d.day + (dayOffset or 0), hour = h, min = m, sec = 0 })
end

----------------------------------------------------------------------------------------------
-- Timers: one hidden OnUpdate frame, running only while something waits
----------------------------------------------------------------------------------------------

local waiting = {}
local timerFrame

local function tick(self, elapsed)
  local due = {}
  for handle, w in pairs(waiting) do
    w.left = w.left - (elapsed or 0)
    if w.left <= 0 then
      due[#due + 1] = handle
    end
  end
  for _, handle in ipairs(due) do
    local w = waiting[handle]
    waiting[handle] = nil
    if w then
      w.fn()
    end
  end
  if next(waiting) == nil then
    self:Hide()
  end
end

--- Run fn after `seconds`. Returns a handle for U.Cancel.
function U.After(seconds, fn)
  if not timerFrame then
    timerFrame = CreateFrame("Frame")
    timerFrame:SetScript("OnUpdate", tick)
  end
  local handle = {}
  waiting[handle] = { left = seconds, fn = fn }
  timerFrame:Show()
  return handle
end

function U.Cancel(handle)
  if handle then
    waiting[handle] = nil
  end
end

--- For tests: forget every pending timer and the frame (the stub is rebuilt between tests).
function U.ResetTimers()
  wipe(waiting)
  timerFrame = nil
end
