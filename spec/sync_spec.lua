-- Whole-addon sync between players: each test builds one world per player in turn and carries
-- the addon messages from one to the next through Stub.outbox, as the GUILD channel would.
local Stub = require("support.wowstub")
local World = require("support.world")

local NOW = World.NOW

local function run(w)
  return w.ns.Boosts.NewOffer(w.name, { dungeon = "SM Cathedral", min = 35, max = 45, spots = 3, price = 15,
    start = NOW + 600 }, 20, Stub.now())
end

local function sentOps(msgs, ns)
  local ops = {}
  for _, m in ipairs(msgs) do
    local msg = ns.Comm.Decode(m.message)
    if msg then
      ops[#ops + 1] = msg.op
    end
  end
  return ops
end

describe("sync", function()
  after_each(World.restore)

  it("says hello after login with a manifest", function()
    local a = World.new("Krembot")
    local msgs = World.drain(10)
    assert.same({ "H" }, sentOps(msgs, a.ns))
    assert.equals("GUILD", msgs[1].channel)
  end)

  it("carries a run, an ask and a deletion between two players", function()
    local a = World.new("Krembot")
    World.drain(10)
    local offer = run(a)
    assert.is_true(a.ns.App.Commit(offer))
    local fromA = World.drain(5)
    local dbA = a.db

    local b = World.new("Lumi")
    World.drain(10)
    World.deliver(fromA, "Krembot")
    assert.is_not_nil(b.gdb.records[offer.id])
    assert.equals("0.1.0", b.gdb.versions.Krembot.v)
    local ask = b.ns.Boosts.NewAsk("Lumi", b.gdb.records[offer.id], "", Stub.now())
    b.ns.App.Commit(ask)
    local fromB = World.drain(5)

    a = World.new("Krembot", { db = dbA })
    World.drain(10)
    World.deliver(fromB, "Lumi")
    assert.equals(1, #a.ns.Boosts.AsksFor(a.gdb, offer.id, Stub.now()))
    assert.matches("Lumi asked for a spot", a.ns.App.lastMessage)
    -- Krembot removes the run; the tombstone reaches Lumi
    assert.is_true(a.ns.App.Remove(a.gdb.records[offer.id]))
    local tomb = World.drain(5)
    b = World.new("Lumi", { db = b.db })
    World.drain(10)
    World.deliver(tomb, "Krembot")
    assert.is_true(b.gdb.records[offer.id].del)
  end)

  it("ignores records written in someone else's name", function()
    local a = World.new("Krembot")
    World.drain(10)
    local forged = run(a)
    forged.by = "Daedrus"
    forged.id = "Daedrus-1-1"
    a.ns.Comm.Put({ forged }) -- sent by Krembot, claims to be Daedrus's
    local msgs = World.drain(5)
    local b = World.new("Lumi")
    World.drain(10)
    World.deliver(msgs, "Krembot")
    assert.is_nil(b.gdb.records[forged.id])
  end)

  it("lets only officers change the guild info", function()
    local v = World.new("Vladutz") -- a Member
    World.drain(10)
    local rec = v.ns.Info.Make("Vladutz", { rules = "No rules", welcome = "Hi", priceCap = 999 }, v.gdb, Stub.now())
    v.ns.Comm.Put({ rec })
    local msgs = World.drain(5)
    local b = World.new("Lumi")
    World.drain(10)
    World.deliver(msgs, "Vladutz")
    assert.equals(20, b.ns.Info.Get(b.gdb, Stub.now()).priceCap)

    local d = World.new("Daedrus") -- an Officer
    World.drain(10)
    assert.is_true(d.ns.UI.SaveInfo("Be nice", "Hi %s", "30"))
    msgs = World.drain(5)
    b = World.new("Lumi", { db = b.db })
    World.drain(10)
    World.deliver(msgs, "Daedrus")
    assert.equals(30, b.ns.Info.Get(b.gdb, Stub.now()).priceCap)
  end)

  it("catches a late joiner up through hello and reply", function()
    local a = World.new("Krembot")
    World.drain(10)
    local offer = run(a)
    a.ns.App.Commit(offer)
    local e = a.ns.Events.New("Krembot", { title = "ZG", start = NOW + 7200, size = 20 }, Stub.now())
    a.ns.App.Commit(e)
    World.drain(5)
    local dbA = a.db

    -- Lumi logs in later and says hello with an empty manifest
    local b = World.new("Lumi")
    local hello = World.drain(10)
    assert.same({ "H" }, sentOps(hello, b.ns))
    local dbB = b.db

    -- Krembot hears the hello and, after the random wait, replies with both records
    World.new("Krembot", { db = dbA })
    World.drain(10)
    World.deliver(hello, "Lumi")
    local reply = World.drain(10)
    assert.is_true(#reply > 0) -- an R split into parts by AceComm; Lumi receiving it below is the proof

    b = World.new("Lumi", { db = dbB })
    World.drain(10)
    World.deliver(reply, "Krembot")
    assert.is_not_nil(b.ns.Store.Get(b.gdb, offer.id, Stub.now()))
    assert.is_not_nil(b.ns.Store.Get(b.gdb, e.id, Stub.now()))
  end)

  it("asks for records it lacks when a hello shows newer ones", function()
    local a = World.new("Krembot")
    World.drain(10)
    local offer = run(a)
    a.ns.App.Commit(offer)
    World.drain(5)
    local hello = (function()
      a.ns.App.Hello()
      return World.drain(10)
    end)()

    local b = World.new("Lumi")
    World.drain(10)
    World.deliver(hello, "Krembot")
    local out = World.drain(10)
    local q
    for _, m in ipairs(out) do
      local msg = b.ns.Comm.Decode(m.message)
      if msg and msg.op == "Q" then
        q = m
        assert.same({ offer.id }, msg.ids)
      end
    end
    assert.is_not_nil(q)
    assert.equals("WHISPER", q.channel)
  end)

  it("shows the update banner when a guildie runs a newer version", function()
    local a = World.new("Krembot", { version = "0.2.0" })
    local hello = World.drain(10)
    local b = World.new("Lumi", { version = "0.1.0" })
    World.drain(10)
    World.deliver(hello, "Krembot")
    local ctx = b.ns.App.Ctx()
    assert.equals("0.2.0", ctx.newest)
    assert.equals("Krembot", ctx.newestWho)
    assert.matches("Version 0.2.0 is out", b.ns.App.lastMessage)
    assert.is_not_nil(a)
  end)

  it("ignores messages from people outside the guild", function()
    local a = World.new("Krembot")
    World.drain(10)
    a.ns.App.Commit(run(a))
    local msgs = World.drain(5)
    local b = World.new("Lumi")
    World.drain(10)
    World.deliver(msgs, "Stranger")
    assert.equals(0, #b.ns.Store.List(b.gdb, "offer", Stub.now()))
  end)
end)
