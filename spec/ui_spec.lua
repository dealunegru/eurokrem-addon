-- The window in the headless stub: every tab builds and repaints, and the actions behind the
-- buttons do what they say.
local Stub = require("support.wowstub")
local World = require("support.world")

local NOW = World.NOW

describe("window", function()
  local w, UI

  before_each(function()
    w = World.new("Krembot")
    World.drain(10)
    UI = w.ns.UI
  end)
  after_each(World.restore)

  local function calls(fn)
    return Stub.callsOf(fn)
  end

  it("opens with /ekr and paints every tab without errors", function()
    assert.is_true(Stub.slash("/ekr"))
    assert.is_true(UI.frame:IsShown())
    for _, key in ipairs(UI.tabOrder) do
      UI.SelectTab(key)
      assert.equals(key, UI.state.tab)
    end
    assert.same({}, Stub.errors)
  end)

  it("opens on a named tab", function()
    Stub.slash("/ekr events")
    assert.equals("events", UI.state.tab)
  end)

  it("posts a run, announces it once, and refuses a second announce within 5 minutes", function()
    Stub.slash("/ekr")
    assert.is_true(UI.PostOffer({ dungeon = "Maraudon", min = "46", max = "55", spots = 4, price = "10", start = NOW }, true))
    local said = calls("SendChatMessage")
    assert.equals(1, #said)
    assert.equals("GUILD", said[1].args[2])
    assert.matches("Maraudon 46%-55", said[1].args[1])
    local offer = w.ns.Boosts.Offers(w.gdb, Stub.now(), "", "")[1]
    local ok, msg = w.ns.App.AnnounceOffer(offer)
    assert.is_false(ok)
    assert.matches("announce again", msg)
  end)

  it("refuses a run above the guild price cap", function()
    Stub.slash("/ekr")
    assert.is_false(UI.PostOffer({ dungeon = "Maraudon", min = 46, max = 55, spots = 4, price = 50, start = NOW }, false))
    assert.equals("Guild price cap is 20g", UI.lastStatus)
  end)

  it("invites from My runs with a party invite", function()
    assert.is_true(w.ns.App.Invite("Lumi"))
    assert.equals("Lumi", calls("InviteUnit")[1].args[1])
  end)

  it("lists me as a helper for an hour and takes me off again", function()
    Stub.slash("/ekr helpers")
    UI.ToggleRole("Dungeons")
    assert.is_true(UI.ToggleAvailable())
    local a = w.ns.Helpers.MyAvail(w.gdb, "Krembot", Stub.now())
    assert.same({ "Dungeons" }, a.roles)
    UI.ToggleRole("Quests") -- re-shared with both roles
    assert.same({ "Quests", "Dungeons" }, w.ns.Helpers.MyAvail(w.gdb, "Krembot", Stub.now()).roles)
    UI.ToggleAvailable()
    assert.is_nil(w.ns.Helpers.MyAvail(w.gdb, "Krembot", Stub.now()))
  end)

  it("needs a role ticked before listing me", function()
    assert.is_false(UI.ToggleAvailable())
    assert.equals("Tick at least one thing you help with", UI.lastStatus)
  end)

  it("creates an event and signs up", function()
    Stub.slash("/ekr events")
    assert.is_true(UI.CreateEvent("Zul'Gurub", 1, "20:30", 20, "bring mana pots"))
    local e = w.ns.Events.Upcoming(w.gdb, Stub.now())[1]
    assert.is_true(UI.SignUp(e, "Tank", false))
    assert.same({ "Krembot" }, w.ns.Events.Roster(w.gdb, e.id, Stub.now()).Tank)
    assert.is_true(UI.Withdraw(e))
    assert.equals(0, w.ns.Events.Roster(w.gdb, e.id, Stub.now()).total)
    assert.is_false(UI.CreateEvent("x", 0, "8pm", 20, ""))
  end)

  it("shares professions when the trade skill window opens", function()
    Stub.setTradeSkill("Tailoring", 300, 300, { { "Mooncloth" }, { "Bolt of Runecloth" } })
    Stub.fireEvent("TRADE_SKILL_SHOW")
    World.pump(2)
    local r = w.gdb.records["craft:Krembot:Tailoring"]
    assert.is_not_nil(r)
    assert.equals(2, #r.recipes)
    assert.matches("Shared your 2 Tailoring recipes", w.ns.App.lastMessage)
  end)

  it("sends the welcome whisper once when enabled", function()
    EurokremDB.settings.welcome = true
    Stub.fireEvent("CHAT_MSG_SYSTEM", "Lumi has joined the guild.")
    World.pump(6)
    local said = calls("SendChatMessage")
    assert.equals(1, #said)
    assert.equals("WHISPER", said[1].args[2])
    assert.equals("Lumi", said[1].args[4])
    assert.matches("Welcome to EUROKREM, Lumi", said[1].args[1])
  end)

  it("stays quiet on joins when another officer already welcomed", function()
    EurokremDB.settings.welcome = true
    Stub.fireEvent("CHAT_MSG_SYSTEM", "Lumi has joined the guild.")
    w.ns.Comm.welcomed.Lumi = true
    World.pump(6)
    assert.equals(0, #calls("SendChatMessage"))
  end)

  it("keeps non-officers from saving guild info", function()
    World.restore()
    w = World.new("Lumi")
    World.drain(10)
    assert.is_false(w.ns.UI.SaveInfo("x", "y", "5"))
  end)
end)
