local _, ns = ...
local C, U = ns.C, ns.U

-- Recruiting, kept per player (gdb.mine, never synced): the ad text and when it was last posted,
-- the whisper for good players, and the list of players met in the world with where each stands.
-- Guild invites cannot be sent by an addon or a macro, so the addon only shows the command to copy.
local Recruit = {}
ns.Recruit = Recruit

Recruit.STATUSES = { "new", "whispered", "invited", "joined", "declined" }
Recruit.MAX_AD = 255 -- the longest chat message the game sends

--- The ad this player uses (their own edit, or the default).
function Recruit.AdText(mine)
  return mine.ad or C.DEFAULT_AD
end

--- Cleaned ad text, or nil and why.
function Recruit.CheckAd(text)
  text = U.Clean(text, 1000)
  if text == "" then
    return nil, "The ad is empty"
  end
  if #text > Recruit.MAX_AD then
    return nil, format("The ad is %d characters; chat takes %d at most", #text, Recruit.MAX_AD)
  end
  return text
end

--- Seconds until this player may post the ad again (0 = now).
function Recruit.AdWait(mine, now)
  if not mine.lastAd then
    return 0
  end
  return math.max(0, C.AD_COOLDOWN - (now - mine.lastAd))
end

function Recruit.WhisperText(mine)
  return mine.whisper or C.RECRUIT_WHISPER
end

local function list(mine)
  if type(mine.prospects) ~= "table" then
    mine.prospects = {}
  end
  return mine.prospects
end

--- Remember a player met in the world. Adding someone already listed refreshes level and note.
--- Returns ok, message.
function Recruit.Add(mine, name, level, classFile, note, now)
  name = U.Short(name)
  if not name then
    return false, "Target a player first"
  end
  local p = list(mine)
  local cur = p[name]
  if cur then
    cur.level = level or cur.level
    cur.classFile = classFile or cur.classFile
    if note and U.Trim(note) ~= "" then
      cur.note = U.Clean(note, 60)
    end
    return true, name .. " is already on your list (updated)"
  end
  p[name] = { name = name, level = level or 0, classFile = classFile, note = U.Clean(note, 60), status = "new", t = now }
  return true, name .. " added to your list"
end

--- Players met, newest first.
function Recruit.List(mine)
  local out = {}
  for _, rec in pairs(list(mine)) do
    out[#out + 1] = rec
  end
  table.sort(out, function(a, b)
    if a.t ~= b.t then
      return a.t > b.t
    end
    return a.name < b.name
  end)
  return out
end

--- Step a player to the next status (after declined it starts over at new).
function Recruit.NextStatus(mine, name)
  local rec = list(mine)[name]
  if not rec then
    return nil
  end
  local i = 1
  for k, s in ipairs(Recruit.STATUSES) do
    if s == rec.status then
      i = k
    end
  end
  rec.status = Recruit.STATUSES[i % #Recruit.STATUSES + 1]
  return rec.status
end

function Recruit.SetStatus(mine, name, status)
  local rec = list(mine)[name]
  if rec and tContains(Recruit.STATUSES, status) then
    rec.status = status
    return true
  end
  return false
end

function Recruit.Remove(mine, name)
  local p = list(mine)
  if p[name] then
    p[name] = nil
    return true
  end
  return false
end

--- What to type to invite `name` (the game only accepts it typed or from its own menus).
function Recruit.InviteCommand(name)
  return "/ginvite " .. name
end

--- Count of players by status, for the tab header.
function Recruit.Counts(mine)
  local n = {}
  for _, rec in pairs(list(mine)) do
    n[rec.status] = (n[rec.status] or 0) + 1
  end
  return n
end
