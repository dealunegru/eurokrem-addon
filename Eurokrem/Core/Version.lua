local _, ns = ...
local U = ns.U

-- Which version of the addon each guildie runs, learned from their addon messages, and whether a
-- newer one than ours is out. Kept per guild in gdb.versions = { [name] = { v = "0.1.0", t = stamp } }.
local Version = {}
ns.Version = Version

local ADDON = ...

function Version.Mine()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local v = get and get(ADDON, "Version") or nil
  if type(v) ~= "string" or v == "" or v:find("@") then
    return "0.0.0" -- an unpackaged checkout
  end
  return v
end

function Version.Seen(gdb, name, v, now)
  if type(name) ~= "string" or type(v) ~= "string" or #v > 20 then
    return
  end
  gdb.versions[name] = { v = v, t = now }
end

--- The highest version anyone was seen with, and one name that runs it.
function Version.Newest(gdb, mine)
  local best, who = mine, nil
  for name, rec in pairs(gdb.versions) do
    if U.VersionCmp(rec.v, best) > 0 then
      best, who = rec.v, name
    end
  end
  return best, who
end

--- version -> count, sorted newest first: { {v, n}, ... }.
function Version.Counts(gdb)
  local counts, list = {}, {}
  for _, rec in pairs(gdb.versions) do
    counts[rec.v] = (counts[rec.v] or 0) + 1
  end
  for v, n in pairs(counts) do
    list[#list + 1] = { v = v, n = n }
  end
  table.sort(list, function(a, b)
    return U.VersionCmp(a.v, b.v) > 0
  end)
  return list
end
