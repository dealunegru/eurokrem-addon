local _, ns = ...
local C, U = ns.C, ns.U

-- Every shared list (runs, asks, requests, helpers, crafts, events, sign-ups, guild info) lives
-- in one table of records keyed by id. A record has id, kind, by (owner), t (stamp), exp (expiry)
-- and its kind's fields from C.SCHEMA; a deleted one is a tombstone with del = true.
-- The newer stamp wins, so any two clients that have seen the same records agree.
-- All functions here are pure apart from changing the gdb they are given.
local Store = {}
ns.Store = Store

local function isList(v)
  if type(v) ~= "table" then
    return false
  end
  local n = 0
  for k, x in pairs(v) do
    if type(k) ~= "number" or type(x) ~= "string" then
      return false
    end
    n = n + 1
  end
  return n <= C.MAX_RECIPES
end

--- True when `rec` has the shape of its kind. A tombstone needs only id, kind, by, t, exp.
function Store.Valid(rec)
  if type(rec) ~= "table" then
    return false, "not a table"
  end
  if type(rec.id) ~= "string" or rec.id == "" or #rec.id > 80 then
    return false, "bad id"
  end
  local schema = C.SCHEMA[rec.kind]
  if not schema then
    return false, "unknown kind"
  end
  if type(rec.by) ~= "string" or rec.by == "" then
    return false, "no owner"
  end
  if type(rec.t) ~= "number" or type(rec.exp) ~= "number" then
    return false, "no stamp"
  end
  if rec.del then
    return true
  end
  for field, want in pairs(schema) do
    local optional = want:sub(-1) == "?"
    local kind = optional and want:sub(1, -2) or want
    local v = rec[field]
    if v == nil then
      if not optional then
        return false, "missing " .. field
      end
    elseif kind == "list" then
      if not isList(v) then
        return false, "bad " .. field
      end
    elseif type(v) ~= kind then
      return false, "bad " .. field
    elseif kind == "string" and #v > C.MAX_TEXT * 2 then
      return false, "long " .. field
    end
  end
  return true
end

--- May `sender` (short name) write `rec`, given the copy we hold (`existing`, may be nil)?
--- Owners write their own records; officers also delete anyone's and own the guild info.
function Store.Allowed(rec, sender, senderIsOfficer, existing)
  if existing and existing.by ~= rec.by then
    return false -- an id never changes owner
  end
  if rec.kind == "info" then
    return senderIsOfficer and true or false
  end
  if rec.by == sender then
    return true
  end
  return (rec.del and senderIsOfficer) and true or false
end

--- Keep `rec` if it is newer than what we hold and not expired. Returns true when kept.
function Store.Put(gdb, rec, now)
  if not Store.Valid(rec) or rec.exp <= now then
    return false
  end
  local old = gdb.records[rec.id]
  if old and old.t >= rec.t then
    return false
  end
  gdb.records[rec.id] = rec
  return true
end

function Store.Get(gdb, id, now)
  local r = gdb.records[id]
  if r and not r.del and r.exp > now then
    return r
  end
  return nil
end

--- Replace the record with a tombstone that remembers who deleted it. Returns the tombstone (to send),
--- or nil when there was nothing.
function Store.Delete(gdb, id, now, delBy)
  local r = gdb.records[id]
  if not r or r.del then
    return nil
  end
  local tomb = { id = id, kind = r.kind, by = r.by, t = math.max(now, r.t + 1), exp = now + C.TTL.tombstone, del = true,
    delBy = delBy }
  gdb.records[id] = tomb
  return tomb
end

--- Live records of one kind, filtered by keep(rec) when given, in no particular order.
function Store.List(gdb, kind, now, keep)
  local out = {}
  for _, r in pairs(gdb.records) do
    if r.kind == kind and not r.del and r.exp > now and (not keep or keep(r)) then
      out[#out + 1] = r
    end
  end
  return out
end

--- Drop expired records and tombstones. Returns how many went.
function Store.Prune(gdb, now)
  local n = 0
  for id, r in pairs(gdb.records) do
    if type(r) ~= "table" or type(r.exp) ~= "number" or r.exp <= now then
      gdb.records[id] = nil
      n = n + 1
    end
  end
  return n
end

--- { [id] = stamp } of everything we hold that has not expired, tombstones included.
function Store.Manifest(gdb, now)
  local m = {}
  for id, r in pairs(gdb.records) do
    if r.exp > now then
      m[id] = r.t
    end
  end
  return m
end

--- Compare our records with another client's manifest.
--- Returns give (records they lack or hold older) and want (ids they hold newer than ours).
function Store.Diff(gdb, manifest, now)
  local give, want = {}, {}
  manifest = type(manifest) == "table" and manifest or {}
  for id, r in pairs(gdb.records) do
    local theirs = manifest[id]
    if r.exp > now and (type(theirs) ~= "number" or theirs < r.t) then
      give[#give + 1] = r
    end
  end
  for id, t in pairs(manifest) do
    local ours = gdb.records[id]
    if type(id) == "string" and type(t) == "number" and (not ours or ours.t < t) then
      want[#want + 1] = id
    end
  end
  table.sort(want)
  return give, want
end

--- A new record of `kind` owned by `by`. `fields` are copied in; exp is now + the kind's TTL unless given.
function Store.New(kind, by, fields, now, id)
  local rec = U.Copy(fields)
  rec.id = id or U.NewId(by, now)
  rec.kind = kind
  rec.by = by
  rec.t = now
  rec.exp = rec.exp or (now + C.TTL[kind])
  return rec
end

--- A changed copy of `rec`, stamped newer than the old one so it wins everywhere.
function Store.Update(rec, changes, now)
  local out = U.Copy(rec)
  for k, v in pairs(changes) do
    out[k] = v
  end
  out.t = math.max(now, rec.t + 1)
  return out
end
