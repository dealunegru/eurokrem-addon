-- The Events calendar (0.6.0): four weeks from this Monday, events planned up to four weeks
-- ahead, a click on a day opens its events or plans a new one there.
local Stub = require("support.wowstub")
local World = require("support.world")

local NOW = World.NOW

describe("events calendar", function()
  local w, UI, U, E, T

  -- index in the grid of the day `offset` days after today
  local function cellOf(offset)
    local first = U.WeekStart(Stub.now())
    local day = U.DayStart(Stub.now(), offset)
    return math.floor((day - first) / 86400 + 0.5)
  end

  before_each(function()
    w = World.new("Krembot")
    World.drain(10)
    UI, U, E = w.ns.UI, w.ns.U, w.ns.Events
    Stub.slash("/ekr events")
    T = UI.T.events
  end)
  after_each(World.restore)

  describe("days", function()
    it("starts the grid on the Monday of this week, at midnight", function()
      local first = U.WeekStart(NOW)
      local d = os.date("*t", first)
      assert.equals(2, d.wday) -- Monday
      assert.equals(0, d.hour)
      assert.equals(0, d.min)
      assert.is_true(first <= NOW and NOW - first < 7 * 86400)
    end)

    it("counts calendar days, not 24 h blocks", function()
      for i = 0, 27 do
        local d = os.date("*t", U.DayStart(NOW, i))
        assert.equals(0, d.hour)
      end
      assert.equals(os.date("%d", NOW + 3 * 86400), os.date("%d", U.DayStart(NOW, 3)))
    end)

    it("offers four weeks of days for events, with dates past the first week", function()
      local days = U.DayChoices(NOW, false, 28)
      assert.equals(28, #days)
      assert.equals("Today", days[1].text)
      assert.matches("^%a%a%a %d%d %a%a%a$", days[8].text)
      assert.equals(7, #U.DayChoices(NOW, false)) -- boosts keep one week
    end)

    it("plans events up to four weeks ahead, and no further", function()
      local ok = E.New("Krembot", { title = "Onyxia", start = U.ParseStart(27, "20:00", NOW), size = 40 }, NOW)
      assert.is_not_nil(ok)
      local rec, err = E.New("Krembot", { title = "Onyxia", start = U.ParseStart(28, "20:00", NOW), size = 40 }, NOW)
      assert.is_nil(rec)
      assert.matches("4 weeks", err)
    end)

    it("puts each event on its own day", function()
      UI.CreateEvent("ZG", 2, "20:30", 20, "")
      UI.CreateEvent("Strat", 2, "18:00", 5, "")
      UI.CreateEvent("MC", 9, "19:00", 40, "")
      local first = U.WeekStart(Stub.now())
      local by = E.ByDay(E.Upcoming(w.gdb, Stub.now()), first, 28)
      assert.equals(2, #by[cellOf(2)])
      assert.equals("Strat", by[cellOf(2)][1].title) -- earlier first
      assert.equals("MC", by[cellOf(9)][1].title)
      assert.equals(0, #by[cellOf(1)])
    end)
  end)

  describe("view", function()
    it("switches between list and calendar and remembers the choice", function()
      assert.equals("list", UI.EventView())
      assert.is_true(T.listView:IsShown())
      Stub.fireScript(T.viewCal, "OnClick", "LeftButton")
      assert.equals("cal", w.gdb.mine.eventView)
      assert.is_true(T.calView:IsShown())
      assert.is_false(T.listView:IsShown())
      Stub.fireScript(T.viewList, "OnClick", "LeftButton")
      assert.equals("list", UI.EventView())
    end)

    it("shows events in their day, with the time, and marks today", function()
      UI.SetEventView("cal")
      UI.CreateEvent("Zul'Gurub", 3, "20:30", 20, "")
      local cell = T.cells[cellOf(3)]
      assert.equals("20:30 Zul'Gurub", cell.lines[1]:GetText())
      assert.matches("Zul'Gurub", cell.ekTip)
      assert.is_true(T.cells[cellOf(0)].ekToday:IsShown())
      assert.is_false(cell.ekToday:IsShown())
    end)

    it("folds a busy day into +N more", function()
      UI.SetEventView("cal")
      for k = 1, 6 do
        UI.CreateEvent("Run " .. k, 4, format("1%d:00", k), 5, "")
      end
      local cell = T.cells[cellOf(4)]
      assert.equals("+3 more", cell.lines[4]:GetText())
      assert.matches("Run 6", cell.ekTip)
    end)
  end)

  describe("clicks", function()
    before_each(function()
      UI.SetEventView("cal")
    end)

    it("opens the event of a day, and the next one on a second click", function()
      UI.CreateEvent("Early", 5, "18:00", 5, "")
      UI.CreateEvent("Late", 5, "21:00", 5, "")
      UI.CreateEvent("Other day", 6, "21:00", 5, "") -- selected after creating
      local cell = T.cells[cellOf(5)]
      Stub.fireScript(cell, "OnClick", "LeftButton")
      assert.equals("Early", T.event.title)
      assert.is_true(T.detail:IsShown())
      assert.is_true(cell.ekSel:IsShown())
      Stub.fireScript(cell, "OnClick", "LeftButton")
      assert.equals("Late", T.event.title)
      Stub.fireScript(cell, "OnClick", "LeftButton")
      assert.equals("Early", T.event.title)
    end)

    it("plans an event on an empty day", function()
      Stub.fireScript(T.cells[cellOf(10)], "OnClick", "LeftButton")
      assert.is_true(T.form:IsShown())
      assert.equals(10, UI.DropdownGet(T.nDay))
      assert.is_true(T.cells[cellOf(10)].ekSel:IsShown())
      UI.SetInput(T.nTitle, "Gnomer clear")
      UI.SetInput(T.nTime, "20:00")
      Stub.fireScript(T.nTitle, "OnEnterPressed")
      local e = E.Upcoming(w.gdb, Stub.now())[1]
      assert.equals("Gnomer clear", e.title)
      assert.equals(os.date("%d", U.DayStart(Stub.now(), 10)), os.date("%d", e.start))
      assert.equals("20:00 Gnomer clear", T.cells[cellOf(10)].lines[1]:GetText())
    end)

    it("refuses a day that is over", function()
      local today = cellOf(0)
      if today == 0 then
        return -- today is the Monday: no earlier day on the grid
      end
      assert.is_false(UI.CalendarPick(today - 1))
      assert.equals("That day is over", UI.lastStatus)
    end)
  end)
end)
