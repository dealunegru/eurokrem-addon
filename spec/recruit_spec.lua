-- Recruiting: the ad and its cooldown, players met, the whisper, and the Discord link in guild info.
local Stub = require("support.wowstub")
local World = require("support.world")

describe("recruiting", function()
  local w, UI, R, C

  before_each(function()
    w = World.new("Krembot")
    World.drain(10)
    UI, R, C = w.ns.UI, w.ns.Recruit, w.ns.C
  end)
  after_each(World.restore)

  local function said()
    return Stub.callsOf("SendChatMessage")
  end

  it("ships ads that fit in one chat message", function()
    assert.is_true(#C.DEFAULT_AD <= 255)
    assert.is_true(#C.SHORT_AD <= 255)
    assert.is_true(#C.RECRUIT_WHISPER <= 255)
    assert.is_nil((R.CheckAd(string.rep("x", 256))))
    assert.is_nil((R.CheckAd("   ")))
  end)

  it("posts the ad in the chosen channel, then waits 15 minutes", function()
    Stub.slash("/ekr recruit")
    assert.is_true(UI.PostAd(C.DEFAULT_AD, 2))
    local s = said()
    assert.equals(1, #s)
    assert.equals("CHANNEL", s[1].args[2])
    assert.equals(2, s[1].args[4])
    assert.matches("rising again", s[1].args[1])
    assert.is_false(UI.PostAd(C.SHORT_AD, 4))
    assert.matches("Ad cooldown: post again in 15:00", UI.lastStatus)
    Stub.advance(901)
    assert.is_true(UI.PostAd(C.SHORT_AD, 4))
    assert.equals(2, #said())
    -- a changed ad is remembered, the default is not stored
    assert.equals(C.SHORT_AD, w.gdb.mine.ad)
  end)

  it("adds the target only when it is a player of our faction", function()
    assert.is_false(UI.AddTarget())
    assert.equals("Target a player first", UI.lastStatus)
    Stub.setTarget({ name = "Gnomey", level = 30, faction = "Alliance" })
    assert.is_false(UI.AddTarget())
    assert.equals("That player is from the other faction", UI.lastStatus)
    Stub.setTarget({ name = "Kalgar-Daedralord", level = 34, class = "Warrior", classFile = "WARRIOR" })
    assert.is_true(UI.AddTarget("great tank in SFK"))
    local p = w.gdb.mine.prospects.Kalgar
    assert.equals(34, p.level)
    assert.equals("WARRIOR", p.classFile)
    assert.equals("great tank in SFK", p.note)
    assert.equals("new", p.status)
    -- adding again updates instead of duplicating
    assert.is_true(UI.AddTarget(""))
    assert.equals(1, #R.List(w.gdb.mine))
  end)

  it("whispers a player, marks them, and offers the invite line to copy", function()
    UI.AddProspect("Kalgar", 34, "WARRIOR", "")
    Stub.slash("/ekr recruit")
    assert.is_true(UI.WhisperProspect("Kalgar"))
    local s = said()[1]
    assert.equals("WHISPER", s.args[2])
    assert.equals("Kalgar", s.args[4])
    assert.equals(C.RECRUIT_WHISPER, s.args[1])
    assert.equals("whispered", w.gdb.mine.prospects.Kalgar.status)
    assert.equals("/ginvite Kalgar", R.InviteCommand("Kalgar"))
    assert.equals("/ginvite Kalgar", UI.T.recruit.invite.ekText)
  end)

  it("steps through statuses and removes players", function()
    UI.AddProspect("Kalgar", 34, "WARRIOR", "")
    local mine = w.gdb.mine
    assert.equals("whispered", R.NextStatus(mine, "Kalgar"))
    assert.equals("invited", R.NextStatus(mine, "Kalgar"))
    assert.equals("joined", R.NextStatus(mine, "Kalgar"))
    assert.equals("declined", R.NextStatus(mine, "Kalgar"))
    assert.equals("new", R.NextStatus(mine, "Kalgar"))
    assert.is_true(R.Remove(mine, "Kalgar"))
    assert.equals(0, #R.List(mine))
  end)

  it("keeps a custom whisper and goes back to the default", function()
    assert.is_true(UI.SaveWhisper("Hey, want to join EUROKREM?"))
    assert.equals("Hey, want to join EUROKREM?", R.WhisperText(w.gdb.mine))
    UI.SaveWhisper(C.RECRUIT_WHISPER)
    assert.is_nil(w.gdb.mine.whisper)
  end)

  it("shows the default Discord link and lets officers change it", function()
    local info = w.ns.Info.Get(w.gdb, Stub.now())
    assert.equals("discord.gg/S5UYrKhmNc", info.discord)
    assert.is_true(UI.SaveInfo("Be nice", "Hi %s", "20", "discord.gg/NEWCODE"))
    assert.equals("discord.gg/NEWCODE", w.ns.Info.Get(w.gdb, Stub.now()).discord)
    -- a save without a link keeps the saved one
    Stub.advance(1)
    assert.is_true(UI.SaveInfo("Be nicer", "Hi %s", "25"))
    assert.equals("discord.gg/NEWCODE", w.ns.Info.Get(w.gdb, Stub.now()).discord)
  end)

  it("keeps the list out of the synced records", function()
    UI.AddProspect("Kalgar", 34, "WARRIOR", "")
    for _, rec in pairs(w.gdb.records) do
      assert.is_not.equals("Kalgar", rec.name)
    end
    assert.equals(0, #World.drain(5)) -- nothing sent for it
  end)
end)
