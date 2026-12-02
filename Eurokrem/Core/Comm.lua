local _, ns = ...
local C, U, Store, Roster = ns.C, ns.U, ns.Store, ns.Roster

-- Addon messages on the GUILD channel (AceComm splits long ones, AceSerializer encodes tables).
-- Every message carries the sender's addon version (v). Ops:
--   H  hello: { m = manifest }        "this is what I have" (on login and /ekr sync)
--   R  reply: { to = name, r = recs }  records the hello's sender lacks; one guildie answers
--   Q  want:  { ids = {...} }          whispered: "send me these, yours are newer"
--   P  put:   { r = recs }             new or changed records
--   W  welcomed: { n = name }          "I sent the welcome whisper to name"
-- Records are accepted only from guild members, and only as Store.Allowed says.
local Comm = { pendingReply = {}, welcomed = {} }
ns.Comm = Comm

local serializer

--- hooks: gdb() -> the guild's data or nil; onRecords(list of new records, sender); onVersion(name, v);
--- onWelcomed(name).
function Comm.Init(hooks)
  Comm.hooks = hooks
  if Comm.lib then
    return
  end
  local AceComm = LibStub and LibStub("AceComm-3.0", true)
  serializer = LibStub and LibStub("AceSerializer-3.0", true)
  if not AceComm or not serializer then
    return
  end
  Comm.lib = {}
  AceComm:Embed(Comm.lib)
  Comm.lib:RegisterComm(C.COMM_PREFIX, function(prefix, text, channel, sender)
    Comm.OnMessage(prefix, text, channel, sender)
  end)
end

function Comm.Encode(msg)
  return serializer:Serialize(msg)
end

function Comm.Decode(text)
  if not serializer or type(text) ~= "string" then
    return nil
  end
  local ok, msg = serializer:Deserialize(text)
  if ok and type(msg) == "table" and type(msg.op) == "string" then
    return msg
  end
  return nil
end

local function send(msg, channel, target, prio)
  if not Comm.lib or not (IsInGuild and IsInGuild()) then
    return false
  end
  msg.v = Comm.version
  Comm.lib:SendCommMessage(C.COMM_PREFIX, Comm.Encode(msg), channel or "GUILD", target, prio or "NORMAL")
  return true
end

--- Share new or changed records with the guild.
function Comm.Put(records)
  if #records == 0 then
    return false
  end
  return send({ op = "P", r = records }, "GUILD", nil, "NORMAL")
end

--- Tell the guild what we have, so someone sends what we missed.
function Comm.Hello(gdb, now)
  return send({ op = "H", m = Store.Manifest(gdb, now) }, "GUILD", nil, "BULK")
end

function Comm.Welcomed(name)
  Comm.welcomed[name] = true
  return send({ op = "W", n = name }, "GUILD", nil, "NORMAL")
end

----------------------------------------------------------------------------------------------
-- Incoming
----------------------------------------------------------------------------------------------

--- Merge records from `sender`. Returns the list of records that were new or newer.
function Comm.Accept(gdb, records, sender, now)
  local kept = {}
  if type(records) ~= "table" then
    return kept
  end
  local officer = Roster.IsOfficer(sender)
  for _, rec in ipairs(records) do
    if Store.Valid(rec) and Store.Allowed(rec, sender, officer, gdb.records[rec.id]) and Store.Put(gdb, rec, now) then
      kept[#kept + 1] = rec
    end
  end
  return kept
end

--- The member who wrote this version of a record: the officer who last edited the guild info, the
--- player who deleted a record, or else its owner.
function Comm.Writer(rec)
  if rec.kind == "info" then
    return rec.editedBy or rec.by
  end
  if rec.del then
    return rec.delBy or rec.by
  end
  return rec.by
end

--- Records relayed by someone else (a reply to our hello, an answer to our want list): checked
--- against the rights of whoever wrote them rather than the relay's.
function Comm.AcceptRelayed(gdb, records, now)
  local kept = {}
  if type(records) ~= "table" then
    return kept
  end
  for _, rec in ipairs(records) do
    if Store.Valid(rec) then
      local w = Comm.Writer(rec)
      if Store.Allowed(rec, w, Roster.IsOfficer(w), gdb.records[rec.id]) and Store.Put(gdb, rec, now) then
        kept[#kept + 1] = rec
      end
    end
  end
  return kept
end

local function deliver(kept, sender)
  if #kept > 0 and Comm.hooks.onRecords then
    Comm.hooks.onRecords(kept, sender)
  end
end

function Comm.OnMessage(prefix, text, channel, sender)
  if prefix ~= C.COMM_PREFIX then
    return
  end
  local name = U.Short(Ambiguate and Ambiguate(sender or "", "none") or sender)
  local me = U.Me()
  if not name or name == me or not Comm.hooks then
    return
  end
  if Roster.count > 0 and not Roster.IsMember(name) then
    return -- not in our guild (or a stale roster: the next hello fixes it)
  end
  local gdb = Comm.hooks.gdb()
  local msg = Comm.Decode(text)
  if not gdb or not msg then
    return
  end
  local now = U.Now()
  if type(msg.v) == "string" and Comm.hooks.onVersion then
    Comm.hooks.onVersion(name, msg.v)
  end

  if msg.op == "P" then
    -- on GUILD the sender wrote them (own records, officer deletes, info); a whisper answers our Q
    if channel == "WHISPER" then
      deliver(Comm.AcceptRelayed(gdb, msg.r, now), name)
    else
      deliver(Comm.Accept(gdb, msg.r, name, now), name)
    end
  elseif msg.op == "H" then
    local give, want = Store.Diff(gdb, msg.m, now)
    if #want > 0 then
      send({ op = "Q", ids = want }, "WHISPER", sender, "BULK")
    end
    if #give > 0 and not Comm.pendingReply[name] then
      local delay = C.REPLY_DELAY_MIN + math.random() * (C.REPLY_DELAY_MAX - C.REPLY_DELAY_MIN)
      Comm.pendingReply[name] = U.After(delay, function()
        Comm.pendingReply[name] = nil
        local g = Comm.hooks.gdb()
        if g then
          local list = Store.Diff(g, msg.m, U.Now())
          if #list > 0 then
            send({ op = "R", to = name, r = list }, "GUILD", nil, "BULK")
          end
        end
      end)
    end
  elseif msg.op == "R" then
    if type(msg.to) == "string" and Comm.pendingReply[msg.to] then
      U.Cancel(Comm.pendingReply[msg.to]) -- someone else answered
      Comm.pendingReply[msg.to] = nil
    end
    deliver(Comm.AcceptRelayed(gdb, msg.r, now), name)
  elseif msg.op == "Q" then
    if type(msg.ids) == "table" then
      local list = {}
      for _, id in ipairs(msg.ids) do
        local r = type(id) == "string" and gdb.records[id] or nil
        if r and r.exp > now then
          list[#list + 1] = r
        end
      end
      if #list > 0 then
        send({ op = "P", r = list }, "WHISPER", sender, "BULK")
      end
    end
  elseif msg.op == "W" then
    if type(msg.n) == "string" then
      Comm.welcomed[msg.n] = true
      if Comm.hooks.onWelcomed then
        Comm.hooks.onWelcomed(msg.n)
      end
    end
  end
end
