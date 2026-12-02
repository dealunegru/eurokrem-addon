local _, ns = ...
local C, U = ns.C, ns.U

-- The guild roster as this session last read it: who is in the guild, online, their rank and class.
-- Comm uses it to accept addon messages only from members, and to know who is an officer.
local Roster = { members = {}, count = 0, online = 0, lastRequest = nil }
ns.Roster = Roster

--- Ask the server for the roster, at most once per C.ROSTER_THROTTLE. Returns true when asked.
function Roster.Request(now)
  if Roster.lastRequest and now - Roster.lastRequest < C.ROSTER_THROTTLE then
    return false
  end
  Roster.lastRequest = now
  if GetGuildRosterShowOffline and SetGuildRosterShowOffline and not GetGuildRosterShowOffline() then
    SetGuildRosterShowOffline(true)
  end
  if C_GuildInfo and C_GuildInfo.GuildRoster then
    C_GuildInfo.GuildRoster()
  elseif GuildRoster then
    GuildRoster()
  end
  return true
end

--- Read the whole roster into Roster.members. An empty read (not loaded yet) keeps the old one.
function Roster.Read()
  local total = GetNumGuildMembers and GetNumGuildMembers() or 0
  if total == 0 then
    return false
  end
  local members, online = {}, 0
  for i = 1, total do
    local full, rankName, rankIndex, level, _, zone, _, _, isOnline, _, classFile = GetGuildRosterInfo(i)
    local name = U.Short(full)
    if name then
      members[name] = {
        name = name, rankName = rankName, rankIndex = rankIndex or 99, level = level or 0,
        classFile = classFile, zone = zone or "", online = isOnline and true or false,
      }
      if isOnline then
        online = online + 1
      end
    end
  end
  Roster.members, Roster.count, Roster.online = members, total, online
  return true
end

function Roster.Get(name)
  return Roster.members[name]
end

function Roster.IsMember(name)
  return Roster.members[name] ~= nil
end

function Roster.IsOnline(name)
  local m = Roster.members[name]
  return m and m.online or false
end

--- Officer = rank index at or below C.OFFICER_RANK (the guild master is 0).
function Roster.IsOfficer(name)
  local m = Roster.members[name]
  return m ~= nil and m.rankIndex <= C.OFFICER_RANK
end

--- Members sorted by name, for the Guild tab.
function Roster.List()
  local out = {}
  for _, m in pairs(Roster.members) do
    out[#out + 1] = m
  end
  table.sort(out, function(a, b)
    if a.online ~= b.online then
      return a.online
    end
    return a.name < b.name
  end)
  return out
end

--- For tests.
function Roster.Reset()
  Roster.members, Roster.count, Roster.online, Roster.lastRequest = {}, 0, 0, nil
end
