-- Pure core modules: Util, Store, Boosts, Helpers, Crafters, Events, Info, Version.
local Stub = require("support.wowstub")
local Addon = require("support.addon")

local NOW = 1700000000
local CORE = {
  "Constants.lua", "Core/Util.lua", "Core/DB.lua", "Core/Store.lua", "Core/Roster.lua", "Core/Boosts.lua",
  "Core/Helpers.lua", "Core/Crafters.lua", "Core/Events.lua", "Core/Info.lua", "Core/Version.lua",
}

local ns, gdb

before_each(function()
  Stub.reset()
  ns = Addon.load(CORE)
  gdb = ns.DB.Guild({}, "G-R")
end)

describe("Util", function()
  it("compares versions", function()
    local cmp = ns.U.VersionCmp
    assert.equals(-1, cmp("0.1.3", "0.2.0"))
    assert.equals(1, cmp("1.0.0", "0.9.9"))
    assert.equals(0, cmp("v0.2", "0.2.0"))
    assert.equals(-1, cmp("junk", "0.0.1"))
  end)

  it("cleans text: trims, drops escapes, cuts", function()
    assert.equals("hi there", ns.U.Clean("  hi |cffff0000there  "):gsub("cffff0000", ""))
    assert.equals(5, #ns.U.Clean("abcdefgh", 5))
  end)

  it("parses start times and rejects bad ones", function()
    local t = ns.U.ParseStart(1, "20:30", NOW)
    assert.equals("20:30", os.date("%H:%M", t))
    assert.is_nil((ns.U.ParseStart(0, "25:00", NOW)))
    assert.is_nil((ns.U.ParseStart(0, "8pm", NOW)))
  end)

  it("formats gold and start times", function()
    assert.equals("free", ns.U.Gold(0))
    assert.equals("15g", ns.U.Gold(15))
    assert.equals("now", ns.U.When(NOW + 30, NOW))
    assert.equals("in 25 min", ns.U.When(NOW + 25 * 60, NOW))
  end)
end)

describe("Store", function()
  local function offer(by, t)
    return ns.Store.New("offer", by, { dungeon = "SM Library", min = 29, max = 39, spots = 4, taken = 0, price = 10,
      start = NOW, exp = NOW + 3600 }, t or NOW)
  end

  it("validates shape per kind", function()
    assert.is_true((ns.Store.Valid(offer("A"))))
    local bad = offer("A")
    bad.spots = "four"
    assert.is_false((ns.Store.Valid(bad)))
    assert.is_false((ns.Store.Valid({ id = "x", kind = "nope", by = "A", t = 1, exp = 2 })))
    local craft = ns.Store.New("craft", "A", { prof = "Tailoring", rank = 1, maxRank = 75, recipes = { "Linen Bag", 5 } }, NOW)
    assert.is_false((ns.Store.Valid(craft)))
  end)

  it("keeps the newer stamp and ignores older or equal ones", function()
    local r = offer("A")
    assert.is_true(ns.Store.Put(gdb, r, NOW))
    assert.is_false(ns.Store.Put(gdb, r, NOW))
    local newer = ns.Store.Update(r, { taken = 2 }, NOW)
    assert.is_true(ns.Store.Put(gdb, newer, NOW))
    local older = ns.Store.Update(r, { taken = 1 }, NOW)
    older.t = r.t
    assert.is_false(ns.Store.Put(gdb, older, NOW))
    assert.equals(2, gdb.records[r.id].taken)
  end)

  it("refuses expired records and prunes them later", function()
    local r = offer("A")
    assert.is_false(ns.Store.Put(gdb, r, NOW + 7200))
    ns.Store.Put(gdb, r, NOW)
    assert.equals(1, ns.Store.Prune(gdb, NOW + 7200))
    assert.is_nil(gdb.records[r.id])
  end)

  it("deletes with a tombstone that wins over the record", function()
    local r = offer("A")
    ns.Store.Put(gdb, r, NOW)
    local tomb = ns.Store.Delete(gdb, r.id, NOW, "A")
    assert.is_true(tomb.del)
    assert.is_true(tomb.t > r.t)
    assert.is_false(ns.Store.Put(gdb, r, NOW)) -- the old copy cannot come back
    assert.equals(0, #ns.Store.List(gdb, "offer", NOW))
  end)

  it("lets owners write their records and officers delete anyone's", function()
    local r = offer("A")
    assert.is_true(ns.Store.Allowed(r, "A", false, nil))
    assert.is_false(ns.Store.Allowed(r, "B", false, nil))
    assert.is_false(ns.Store.Allowed(r, "B", true, nil)) -- an officer cannot edit
    local tomb = { id = r.id, kind = "offer", by = "A", t = NOW + 1, exp = NOW + 10, del = true }
    assert.is_true(ns.Store.Allowed(tomb, "B", true, r))
    assert.is_false(ns.Store.Allowed(tomb, "B", false, r))
    local hijack = offer("B")
    hijack.id = r.id
    assert.is_false(ns.Store.Allowed(hijack, "B", false, r))
  end)

  it("diffs against a manifest both ways", function()
    local a, b = offer("A"), offer("B")
    ns.Store.Put(gdb, a, NOW)
    ns.Store.Put(gdb, b, NOW)
    local give, want = ns.Store.Diff(gdb, { [a.id] = a.t, [b.id] = b.t - 1, ["C-1-1"] = NOW }, NOW)
    assert.equals(1, #give)
    assert.equals(b.id, give[1].id)
    assert.same({ "C-1-1" }, want)
  end)
end)

describe("Boosts", function()
  local B

  before_each(function()
    B = ns.Boosts
  end)

  local function f(over)
    local t = { dungeon = "SM Cathedral", min = 35, max = 45, spots = 3, price = 15, start = NOW + 600 }
    for k, v in pairs(over or {}) do
      t[k] = v
    end
    return t
  end

  it("makes a run that expires 3 hours after its start", function()
    local r = assert(B.NewOffer("Krembot", f(), 20, NOW))
    assert.equals(NOW + 600 + 3 * 3600, r.exp)
    assert.equals(0, r.taken)
    assert.is_true((ns.Store.Valid(r)))
  end)

  it("refuses bad runs with a reason", function()
    assert.equals("Pick a dungeon", select(2, B.NewOffer("K", f({ dungeon = "Narnia" }), 20, NOW)))
    assert.equals("Pick a dungeon", select(2, B.NewOffer("K", f({ dungeon = "The Stockade" }), 20, NOW))) -- Horde guild
    assert.equals("Levels must be 1-60, low to high", select(2, B.NewOffer("K", f({ min = 50, max = 40 }), 20, NOW)))
    assert.equals("Spots must be 1 to 4", select(2, B.NewOffer("K", f({ spots = 5 }), 20, NOW)))
    assert.equals("Guild price cap is 10g", select(2, B.NewOffer("K", f({ price = 15 }), 10, NOW)))
    assert.equals("Start time is in the past", select(2, B.NewOffer("K", f({ start = NOW - 7200 }), 20, NOW)))
  end)

  it("tracks taken spots and asks", function()
    local r = B.NewOffer("Krembot", f(), 20, NOW)
    ns.Store.Put(gdb, r, NOW)
    local full = B.SetTaken(r, 9, NOW)
    assert.equals(3, full.taken)
    assert.equals(0, B.Free(full))
    assert.equals("That run is full", select(2, B.NewAsk("Lumi", full, "", NOW)))
    assert.equals("That is your own run", select(2, B.NewAsk("Krembot", r, "", NOW)))
    local ask = assert(B.NewAsk("Lumi", r, "", NOW))
    ns.Store.Put(gdb, ask, NOW)
    assert.is_true(B.HasAsked(gdb, r.id, "Lumi", NOW))
    assert.equals(1, #B.AsksFor(gdb, r.id, NOW))
  end)

  it("filters and sorts runs soonest first", function()
    ns.Store.Put(gdb, B.NewOffer("Krembot", f({ start = NOW + 3000 }), 20, NOW), NOW)
    ns.Store.Put(gdb, B.NewOffer("Bianca", f({ dungeon = "Maraudon", min = 46, max = 55, start = NOW + 60 }), 20, NOW), NOW)
    local all = B.Offers(gdb, NOW, "", "")
    assert.equals("Bianca", all[1].by)
    assert.equals(1, #B.Offers(gdb, NOW, "krem", ""))
    assert.equals(1, #B.Offers(gdb, NOW, "", "Maraudon"))
  end)

  it("writes the guild chat line and rate-limits it", function()
    local r = B.NewOffer("Krembot", f({ start = NOW + 30 }), 20, NOW)
    assert.equals("[EKR] Boosting SM Cathedral 35-45, 3 spots left, 15g guild price. Starts now. Sign up in /ekr or whisper me.",
      B.AnnounceText(r, NOW))
    local mine = {}
    assert.equals(0, B.AnnounceWait(mine, NOW))
    mine.lastAnnounce = NOW
    assert.equals(300, B.AnnounceWait(mine, NOW))
    assert.equals(0, B.AnnounceWait(mine, NOW + 301))
  end)

  it("needs words in a boost request", function()
    assert.equals("Say what you want boosted", select(2, B.NewRequest("Lumi", "  ", 19, 0, NOW)))
    local r = assert(B.NewRequest("Lumi", "Deadmines", 19, 0, NOW))
    assert.equals(NOW + 24 * 3600, r.exp)
  end)
end)

describe("Helpers", function()
  it("lists a helper with the ticked roles for an hour", function()
    local H = ns.Helpers
    assert.is_nil((H.SetAvailable("Bianca", {}, 60, NOW)))
    local a = assert(H.SetAvailable("Bianca", { Quests = true, ["New players"] = true, Bogus = true }, 60, NOW))
    assert.same({ "Quests", "New players" }, a.roles)
    assert.equals("avail:Bianca", a.id)
    assert.equals(NOW + 3600, a.exp)
    assert.is_true((ns.Store.Valid(a)))
  end)

  it("pings only helpers available for the topic", function()
    local H = ns.Helpers
    local a = H.SetAvailable("Bianca", { Quests = true }, 60, NOW)
    local q = assert(H.NewHelp("Lumi", "Quests", "Need 2 for Mor'Ladim", NOW))
    local s = assert(H.NewHelp("Lumi", "Summons", "Summon to ZF", NOW))
    assert.is_true(H.ShouldPing(q, a, "Bianca"))
    assert.is_false(H.ShouldPing(s, a, "Bianca"))
    assert.is_false(H.ShouldPing(q, nil, "Bianca"))
    assert.is_nil((H.NewHelp("Lumi", "Cooking", "x", NOW)))
  end)
end)

describe("Crafters", function()
  local Cr

  before_each(function()
    Cr = ns.Crafters
  end)

  it("reads the classic trade skill window, skipping headers", function()
    Stub.setTradeSkill("Tailoring", 300, 300, { { "Cloth", "header" }, { "Mooncloth" }, { "Bolt of Runecloth" }, { "Mooncloth" } })
    local scan = Cr.Normalize(Cr.ScanTradeClassic())
    assert.equals("Tailoring", scan.prof)
    assert.same({ "Bolt of Runecloth", "Mooncloth" }, scan.recipes)
  end)

  it("shares a scan once and again only when it changed", function()
    local scan = { prof = "Alchemy", rank = 250, maxRank = 300, recipes = { "Major Healing Potion" } }
    local r = assert(Cr.Record("Bianca", scan, nil, NOW))
    assert.equals("craft:Bianca:Alchemy", r.id)
    assert.is_nil(Cr.Record("Bianca", scan, r, NOW + 60))
    scan.rank = 255
    assert.is_not_nil(Cr.Record("Bianca", scan, r, NOW + 60))
  end)

  it("searches recipes across crafters", function()
    ns.Store.Put(gdb, Cr.Record("Bianca", { prof = "Tailoring", rank = 300, maxRank = 300, recipes = { "Mooncloth", "Robe of the Void" } }, nil, NOW), NOW)
    ns.Store.Put(gdb, Cr.Record("Daedrus", { prof = "Tailoring", rank = 290, maxRank = 300, recipes = { "Mooncloth" } }, nil, NOW), NOW)
    ns.Store.Put(gdb, Cr.Record("Daedrus", { prof = "Enchanting", rank = 300, maxRank = 300, recipes = { "Enchant Weapon - Crusader" } }, nil, NOW), NOW)
    local rows, total = Cr.Search(gdb, NOW, "moon", "", 10)
    assert.equals(1, total)
    assert.equals(2, #rows[1].crafters)
    assert.equals(3, select(2, Cr.Search(gdb, NOW, "", "", 10)))
    assert.equals(1, select(2, Cr.Search(gdb, NOW, "", "Enchanting", 10)))
    assert.same({ "Enchanting", "Tailoring" }, Cr.Professions(gdb, NOW))
  end)
end)

describe("Events", function()
  it("creates an event and counts sign-ups by role, tentative apart", function()
    local E = ns.Events
    assert.equals("Pick a group size", select(2, E.New("Daedrus", { title = "ZG", start = NOW + 3600, size = 7 }, NOW)))
    local e = assert(E.New("Daedrus", { title = "ZG", start = NOW + 3600, size = 20 }, NOW))
    ns.Store.Put(gdb, e, NOW)
    ns.Store.Put(gdb, E.Signup("Bianca", e, "Healer", false, NOW), NOW)
    ns.Store.Put(gdb, E.Signup("Vladutz", e, "DPS", true, NOW), NOW)
    ns.Store.Put(gdb, E.Signup("Krembot", e, "Tank", false, NOW), NOW)
    -- changing role replaces the sign-up (same id, newer stamp)
    ns.Store.Put(gdb, E.Signup("Krembot", e, "DPS", false, NOW + 1), NOW + 1)
    local r = E.Roster(gdb, e.id, NOW + 1)
    assert.equals(2, r.total)
    assert.same({}, r.Tank)
    assert.same({ "Vladutz", "Krembot" }, r.DPS)
    assert.same({ "Vladutz" }, r.tentative)
    assert.same({ Tank = 3, Healer = 5, DPS = 12 }, E.Needs(20))
  end)
end)

describe("Info", function()
  it("finds the name in a join message", function()
    assert.equals("Lumi", ns.Info.JoinedName("Lumi has joined the guild."))
    assert.equals("Lumi", ns.Info.JoinedName("Lumi-Daedralord has joined the guild."))
    assert.is_nil(ns.Info.JoinedName("Lumi has left the guild."))
  end)

  it("validates and fills the welcome text", function()
    local I = ns.Info
    assert.is_nil((I.Make("Krembot", { rules = "r", welcome = "Hi %d", priceCap = 10 }, gdb, NOW)))
    assert.is_nil((I.Make("Krembot", { rules = "r", welcome = "Hi", priceCap = -1 }, gdb, NOW)))
    local r = assert(I.Make("Krembot", { rules = "Be nice", welcome = "Hi %s!", priceCap = 25 }, gdb, NOW))
    ns.Store.Put(gdb, r, NOW)
    local info = I.Get(gdb, NOW)
    assert.equals(25, info.priceCap)
    assert.equals("Hi Lumi!", I.WelcomeText(info, "Lumi"))
    -- a second officer's edit keeps the first owner and wins
    local r2 = I.Make("Daedrus", { rules = "Be nicer", welcome = "Hi", priceCap = 30 }, gdb, NOW)
    assert.equals("Krembot", r2.by)
    assert.equals("Daedrus", r2.editedBy)
    assert.is_true(ns.Store.Put(gdb, r2, NOW))
  end)

  it("has defaults before anyone saved", function()
    local info = ns.Info.Get(gdb, NOW)
    assert.equals(20, info.priceCap)
    assert.matches("Lumi", ns.Info.WelcomeText(info, "Lumi"))
  end)
end)

describe("Version", function()
  it("finds the newest version seen", function()
    local V = ns.Version
    V.Seen(gdb, "Krembot", "0.2.0", NOW)
    V.Seen(gdb, "Lumi", "0.1.3", NOW)
    assert.same({ "0.2.0", "Krembot" }, { V.Newest(gdb, "0.1.3") })
    assert.same({ "0.3.0" }, { V.Newest(gdb, "0.3.0") })
    assert.same({ { v = "0.2.0", n = 1 }, { v = "0.1.3", n = 1 } }, V.Counts(gdb))
  end)
end)
