-- The 0.5.0 ergonomic pass (docs/mockup/ergonomics.html): text size and window comfort, the
-- dungeon dropdown, confirm + undo on removing, asks on My runs, one-click sign-up, keyboard,
-- tooltips, and errors next to the button.
local Stub = require("support.wowstub")
local World = require("support.world")

local NOW = World.NOW

local function click(button, mouse)
  return Stub.fireScript(button, "OnClick", mouse or "LeftButton")
end

local function lastCall(widget, name)
  local found
  for _, c in ipairs(widget._calls) do
    if c[1] == name then
      found = c
    end
  end
  return found
end

local function label(button)
  return button.ekLabel:GetText()
end

describe("ergonomics", function()
  local w, UI, T

  before_each(function()
    w = World.new("Krembot")
    World.drain(10)
    UI = w.ns.UI
    Stub.slash("/ekr")
    T = UI.T.boosts
  end)
  after_each(World.restore)

  describe("1. text size and window", function()
    it("starts at Large and resizes every text through the shared fonts", function()
      assert.equals("Large", w.db.settings.textSize)
      assert.equals(13, lastCall(_G.EurokremFontText, "SetFont")[3])
      assert.is_true(UI.SetTextSize("Huge"))
      assert.equals(15, lastCall(_G.EurokremFontText, "SetFont")[3])
      assert.equals(17, lastCall(_G.EurokremFontHeading, "SetFont")[3])
      assert.equals("Huge", w.db.settings.textSize)
      assert.is_false(UI.SetTextSize("Gigantic"))
    end)

    it("keeps the window scale between 80% and 140%", function()
      assert.equals(1.4, UI.SetWindowScale(3))
      assert.equals(0.8, UI.SetWindowScale(0.1))
      assert.equals(1.15, UI.SetWindowScale(1.13))
      assert.equals(1.15, w.db.settings.scale)
    end)

    it("remembers where the window was dragged to", function()
      UI.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 120, -80)
      Stub.fireScript(UI.frame, "OnDragStop")
      assert.same({ "TOPLEFT", "TOPLEFT", 120, -80 }, w.db.settings.pos)
      UI.ResetPosition()
      assert.is_nil(w.db.settings.pos)
    end)
  end)

  describe("2. dungeon list and start time", function()
    it("suggests the dungeons that fit the booster's level first", function()
      local items = w.ns.Boosts.DungeonChoices(58)
      assert.same({ header = true, text = "Fits level 58" }, items[1])
      local first, ragefire, strat
      for i, item in ipairs(items) do
        if item.value == "Stratholme" then
          strat = i
        elseif item.value == "Ragefire Chasm" then
          ragefire = i
        end
        first = first or (not item.header and item.value)
      end
      assert.is_true(strat < ragefire)
      assert.equals("Other", items[#items].value)
      assert.equals("Sunken Temple", first) -- 50-56 still tops out at level - 2
    end)

    it("posts a run for the dungeon picked in the list, on another day", function()
      UI.DropdownSet(T.fDungeon, "Stratholme")
      UI.SetInput(T.fMin, "58")
      UI.SetInput(T.fMax, "60")
      UI.SetInput(T.fPrice, "10")
      UI.DropdownSet(T.fDay, 1)
      UI.SetInput(T.fTime, "21:00")
      assert.is_true(T.postOffer(false))
      local o = w.ns.Boosts.Offers(w.gdb, Stub.now(), "", "")[1]
      assert.equals("Stratholme", o.dungeon)
      assert.equals("21:00", os.date("%H:%M", o.start))
      assert.is_true(o.start > NOW + 3600)
    end)

    it("offers Now plus seven days, and a default time on the half hour", function()
      local days = w.ns.U.DayChoices(NOW, true)
      assert.equals("now", days[1].value)
      assert.equals("Today", days[2].text)
      assert.equals("Tomorrow", days[3].text)
      assert.equals(8, #days)
      assert.matches("^%d%d:[03]0$", w.ns.U.NextHalfHour(NOW))
      assert.equals(NOW, w.ns.U.StartFrom("now", "", NOW))
    end)
  end)

  describe("3. confirm and undo", function()
    local function myRun()
      UI.PostOffer({ dungeon = "Maraudon", min = 46, max = 55, spots = 4, price = 10, start = Stub.now() }, false)
      World.drain(3)
      return w.ns.Boosts.Offers(w.gdb, Stub.now(), "", "")[1]
    end

    it("asks Sure? first and removes only on the second click", function()
      local o = myRun()
      local act = T.offers.rows[1].act
      assert.equals("Remove", label(act))
      click(act)
      assert.equals("Sure?", label(act))
      assert.is_not_nil(w.ns.Store.Get(w.gdb, o.id, Stub.now()))
      click(act)
      assert.is_nil(w.ns.Store.Get(w.gdb, o.id, Stub.now()))
    end)

    it("forgets the Sure? after a few seconds", function()
      myRun()
      local act = T.offers.rows[1].act
      click(act)
      World.pump(4)
      assert.equals("Remove", label(act))
    end)

    it("shares the removal only after the undo time, and Undo puts the run back", function()
      local o = myRun()
      local act = T.offers.rows[1].act
      click(act)
      click(act)
      assert.equals(0, #Stub.outbox) -- nothing sent yet
      assert.is_true(UI.undoBar:IsShown())
      click(UI.undoBar.button)
      assert.is_not_nil(w.ns.Store.Get(w.gdb, o.id, Stub.now()))
      World.pump(12)
      assert.equals(0, #Stub.outbox) -- undone: never sent

      click(act)
      click(act)
      local sent = World.drain(12)
      assert.is_true(#sent > 0) -- the tombstone went out after the delay
      assert.is_true(w.gdb.records[o.id].del)
    end)

    it("asks before dropping a recruit and can undo it", function()
      UI.AddProspect("Kalgar", 34, "WARRIOR", "")
      UI.SelectTab("recruit")
      local drop = UI.T.recruit.list.rows[1].x
      click(drop)
      assert.is_not_nil(w.gdb.mine.prospects.Kalgar)
      click(drop)
      assert.is_nil(w.gdb.mine.prospects.Kalgar)
      click(UI.undoBar.button)
      assert.is_not_nil(w.gdb.mine.prospects.Kalgar)
    end)
  end)

  describe("4. asks on my runs", function()
    it("opens My runs and counts the asks when someone wants a spot", function()
      UI.PostOffer({ dungeon = "Maraudon", min = 46, max = 55, spots = 4, price = 10, start = Stub.now() }, false)
      local o = w.ns.Boosts.Offers(w.gdb, Stub.now(), "", "")[1]
      w.ns.Store.Put(w.gdb, w.ns.Boosts.NewAsk("Lumi", o, "", Stub.now()), Stub.now())
      UI.Refresh()
      assert.equals("mine", UI.state.boostMode)
      assert.equals("My runs (1)", label(T.modes.mine))
      -- once the player picks a view, it stays
      click(T.modes.offer)
      assert.equals("offer", UI.state.boostMode)
    end)
  end)

  describe("5. one-click sign-up", function()
    it("suggests the class's usual role, then the last one picked", function()
      local E = w.ns.Events
      assert.equals("Healer", E.DefaultRole({}, "PRIEST"))
      assert.equals("Tank", E.DefaultRole({}, "WARRIOR"))
      assert.equals("DPS", E.DefaultRole({}, "MAGE"))
      assert.equals("Tank", E.DefaultRole({ lastRole = "Tank" }, "PRIEST"))
    end)

    it("signs up with one click on a role and remembers it", function()
      UI.CreateEvent("Zul'Gurub", 1, "20:30", 20, "")
      UI.SelectTab("events")
      click(UI.T.events.roleButtons.Healer)
      local e = w.ns.Events.Upcoming(w.gdb, Stub.now())[1]
      assert.same({ "Krembot" }, w.ns.Events.Roster(w.gdb, e.id, Stub.now()).Healer)
      assert.equals("Healer", w.gdb.mine.lastRole)
      -- tentative toggle, then switch role
      click(UI.T.events.tent)
      click(UI.T.events.roleButtons.Tank)
      local r = w.ns.Events.Roster(w.gdb, e.id, Stub.now())
      assert.same({ "Krembot" }, r.Tank)
      assert.same({ "Krembot" }, r.tentative)
    end)
  end)

  describe("6. keyboard", function()
    it("moves through the run form with Tab and posts it with Enter", function()
      assert.equals(T.fMax, T.fMin.ekNext)
      assert.equals(T.fNote, T.fMin.ekPrev) -- wraps around
      Stub.fireScript(T.fMin, "OnTabPressed")
      assert.is_not_nil(lastCall(T.fMax, "SetFocus"))
      Stub.setShift(true)
      Stub.fireScript(T.fMin, "OnTabPressed")
      assert.is_not_nil(lastCall(T.fNote, "SetFocus"))
      Stub.setShift(false)
      UI.DropdownSet(T.fDay, "now")
      UI.SetInput(T.fPrice, "5")
      Stub.fireScript(T.fNote, "OnEnterPressed")
      assert.equals(1, #w.ns.Boosts.Offers(w.gdb, Stub.now(), "", ""))
    end)

    it("has a key binding", function()
      assert.equals("function", type(_G.EurokremToggle))
      assert.is_string(_G.BINDING_NAME_EUROKREM_TOGGLE)
      local f = io.open("Eurokrem/Bindings.xml", "rb")
      local xml = f:read("*a")
      f:close()
      assert.matches("EUROKREM_TOGGLE", xml)
      assert.matches("EurokremToggle%(%)", xml)
    end)
  end)

  describe("7 and 8. tooltips and errors", function()
    it("explains cycle and dropdown buttons", function()
      assert.matches("Right%-click", T.fSpots.ekTip)
      assert.matches("Click to choose", T.fDungeon.ekTip)
    end)

    it("shows an error in a bubble above the button that caused it", function()
      UI.SetInput(T.fPrice, "50") -- over the 20g cap
      UI.DropdownSet(T.fDay, "now")
      click(T.postButton)
      assert.is_true(UI.flash:IsShown())
      assert.equals("Guild price cap is 20g", UI.flash.msg)
      World.pump(5)
      assert.is_false(UI.flash:IsShown())
    end)
  end)
end)
