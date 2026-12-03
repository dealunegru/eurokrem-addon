local _, ns = ...
local UI, C, U = ns.UI, ns.C, ns.U
local COLOR = UI.COLOR

-- Events tab. Left: upcoming events as a list or as a four-week calendar (click one). Right: the
-- chosen event's sign-ups by role with one-click role buttons (Tank / Healer / DPS, the usual one
-- highlighted), tentative and withdraw, or the form for a new event. Clicking an empty day in the
-- calendar opens the form on that day.

local ROW_H = 24
local LEFT_W, RIGHT_W = 470, 394
local WEEKS = C.EVENT_DAYS / 7
local CAL_LINES = 4 -- event lines in one calendar day
local WEEKDAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }

local function playerClass()
  if UnitClass then
    local _, classFile = UnitClass("player")
    return classFile
  end
  return nil
end

----------------------------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------------------------

function UI.CreateEvent(title, dayOffset, hhmm, size, note)
  local ctx = UI.Ctx()
  local start, err = U.ParseStart(dayOffset, hhmm, ctx.now)
  if not start then
    return UI.Result(false, err)
  end
  local rec
  rec, err = ns.Events.New(ctx.me, { title = title, start = start, size = size, note = note }, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  UI.state.event = rec.id
  UI.state.eventForm = false
  return UI.Result(true, "Event created: " .. rec.title)
end

--- "list" or "cal", remembered per guild.
function UI.EventView()
  local ctx = UI.Cur()
  return (ctx.gdb and ctx.gdb.mine.eventView == "cal") and "cal" or "list"
end

function UI.SetEventView(view)
  local ctx = UI.Ctx()
  if ctx.gdb then
    ctx.gdb.mine.eventView = (view == "cal") and "cal" or "list"
  end
  UI.Refresh()
end

--- Click on calendar day `i` (0 = the Monday of this week). A day with events selects its first
--- event, and each further click moves to the next one that day. An empty day from today on opens
--- the new-event form on that day. Returns true when something happened.
function UI.CalendarPick(i)
  local ctx = UI.Ctx()
  local first = U.WeekStart(ctx.now)
  local byDay = ns.Events.ByDay(ns.Events.Upcoming(ctx.gdb, ctx.now), first, C.EVENT_DAYS)
  local list = byDay[i]
  if not list then
    return false
  end
  UI.state.calDay = i
  if #list > 0 then
    local pick = 1
    for k, e in ipairs(list) do
      if e.id == UI.state.event and not UI.state.eventForm then
        pick = k % #list + 1
      end
    end
    UI.state.event = list[pick].id
    UI.state.eventForm = false
    UI.Refresh()
    return true
  end
  local offset = i - (U.DayStart(ctx.now) - first + C.HOUR) / C.DAY -- + 1 h: a 23 h day still counts
  offset = math.floor(offset + 0.5)
  if offset < 0 then
    return UI.Result(false, "That day is over")
  end
  UI.state.eventForm = true
  UI.state.formDay = offset
  UI.Refresh()
  return true
end

function UI.SignUp(event, role, tentative)
  local ctx = UI.Ctx()
  local rec, err = ns.Events.Signup(ctx.me, event, role, tentative, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  ctx.gdb.mine.lastRole = role -- next time this role is suggested first
  return UI.Result(true, format("Signed up for %s as %s%s", event.title, role, tentative and " (tentative)" or ""))
end

function UI.Withdraw(event)
  local ctx = UI.Ctx()
  local mine = ns.Events.MySignup(ctx.gdb, event.id, ctx.me, ctx.now)
  if not mine then
    return UI.Result(false, "You are not signed up")
  end
  ns.App.Remove(mine)
  return UI.Result(true, "Signed off " .. event.title)
end

----------------------------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------------------------

local function buildDetail(p, T)
  T.dTitle = UI.Heading(p, "", 10, -6, RIGHT_W - 20)
  T.dInfo = UI.Text(p, { x = 10, y = -26, w = RIGHT_W - 20, h = 28, color = COLOR.dim })
  T.dInfo:SetWordWrap(true)
  T.bars, T.counts, T.names = {}, {}, {}
  local y = -60
  for _, role in ipairs(C.EVENT_ROLES) do
    local l = UI.Text(p, { x = 10, y = y - 1, w = 60, h = 14 })
    l:SetText(role)
    T.bars[role] = UI.Bar(p, 220, 10)
    T.bars[role]:SetPoint("TOPLEFT", p, "TOPLEFT", 72, y - 3)
    T.counts[role] = UI.Text(p, { x = 300, y = y - 1, w = 60, h = 14, color = COLOR.gold })
    T.names[role] = UI.Text(p, { x = 72, y = y - 18, w = RIGHT_W - 84, h = 28 })
    T.names[role]:SetWordWrap(true)
    T.names[role]:SetJustifyV("TOP")
    y = y - 54
  end
  T.tentative = UI.Text(p, { x = 10, y = y, w = RIGHT_W - 20, h = 14, color = COLOR.dim })
  y = y - 22
  T.signHead = UI.Text(p, { x = 10, y = y, w = RIGHT_W - 20, h = 14, color = COLOR.dim })
  y = y - 20
  -- one click signs up as that role; the highlighted one is your current or usual role
  T.roleButtons = {}
  for i, role in ipairs(C.EVENT_ROLES) do
    local b = UI.Button(p, role, 76, 24, function()
      if T.event then
        UI.SignUp(T.event, role, UI.state.tentative and true or false)
      end
    end)
    b:SetPoint("TOPLEFT", p, "TOPLEFT", 10 + (i - 1) * 80, y)
    T.roleButtons[role] = b
  end
  T.tent = UI.Button(p, "Tentative", 70, 24, function()
    UI.state.tentative = not UI.state.tentative
    UI.Refresh()
  end)
  T.tent.ekTip = "When this is on, the role buttons sign you up as tentative (maybe)"
  T.tent:SetPoint("TOPLEFT", p, "TOPLEFT", 252, y)
  y = y - 30
  T.withdraw = UI.Button(p, "Withdraw", 80, 22, function()
    if T.event then
      UI.Withdraw(T.event)
    end
  end)
  T.withdraw:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
  T.removeEvent = UI.Button(p, "Cancel event", 100, 20, function(self)
    if T.event then
      UI.ConfirmRemove(self, T.event, "Event")
    end
  end)
  T.removeEvent:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -8, 8)
end

local function buildForm(p, T)
  UI.Heading(p, "New event", 10, -6)
  local function row(text, y)
    local l = UI.Text(p, { x = 10, y = y - 4, w = 80, h = 14, color = COLOR.dim })
    l:SetText(text)
  end
  row("Name", -30)
  T.nTitle = UI.Input(p, 250, 20, { max = 60, placeholder = "e.g. Zul'Gurub, lowbie boost night" })
  T.nTitle:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -30)
  row("Day", -56)
  T.nDay = UI.Dropdown(p, 160, 20)
  UI.DropdownItems(T.nDay, U.DayChoices(U.Now(), false, C.EVENT_DAYS))
  T.nDayFrom = U.DayStart(U.Now())
  T.nDay:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -56)
  row("Time", -82)
  T.nTime = UI.Input(p, 60, 20, { max = 5, placeholder = "20:30" })
  T.nTime:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -82)
  UI.SetInput(T.nTime, U.NextHalfHour(U.Now()))
  local tz = UI.Text(p, { x = 164, y = -86, w = 200, h = 14, color = COLOR.dim })
  tz:SetText("your local time; others see theirs")
  row("Group size", -108)
  T.nSize = UI.Cycle(p, 60, 20, C.EVENT_SIZES)
  UI.CycleSet(T.nSize, 20)
  T.nSize:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -108)
  row("Note", -134)
  T.nNote = UI.Input(p, 250, 20, { placeholder = "e.g. bring fire resist, meet at the stone" })
  T.nNote:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -134)
  local function submit()
    if UI.CreateEvent(T.nTitle:GetText(), UI.DropdownGet(T.nDay), T.nTime:GetText(), UI.CycleGet(T.nSize), T.nNote:GetText()) then
      UI.SetInput(T.nTitle, "")
      UI.SetInput(T.nNote, "")
    end
  end
  local create = UI.Button(p, "Create event", 110, 22, submit)
  UI.TabChain({ T.nTitle, T.nTime, T.nNote }, submit)
  create:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -170)
  local cancel = UI.Button(p, "Back", 70, 22, function()
    UI.state.eventForm = false
    UI.Refresh()
  end)
  cancel:SetPoint("TOPLEFT", p, "TOPLEFT", 126, -170)
end

local function buildCalendar(p, T, H)
  local gap = 1
  local cw = math.floor((LEFT_W - 16 - 6 * gap) / 7)
  local top = -24
  local ch = math.floor((H + top - 26 - (WEEKS - 1) * gap) / WEEKS)
  for i, name in ipairs(WEEKDAYS) do
    local fs = UI.Text(p, { x = 8 + (i - 1) * (cw + gap) + 4, y = -8, w = cw - 8, h = 12, color = COLOR.dim })
    fs:SetText(name)
  end
  T.cells = {}
  for i = 0, C.EVENT_DAYS - 1 do
    local col, rowN = i % 7, math.floor(i / 7)
    local cell = CreateFrame("Button", nil, p)
    cell:SetSize(cw, ch)
    cell:SetPoint("TOPLEFT", p, "TOPLEFT", 8 + col * (cw + gap), top - rowN * (ch + gap))
    cell.ekBg = cell:CreateTexture(nil, "BACKGROUND")
    cell.ekBg:SetAllPoints(cell)
    cell.ekSel = cell:CreateTexture(nil, "BORDER")
    cell.ekSel:SetAllPoints(cell)
    UI.Fill(cell.ekSel, COLOR.sel)
    cell.ekSel:Hide()
    cell.ekToday = cell:CreateTexture(nil, "ARTWORK") -- a gold stripe along the top of today
    cell.ekToday:SetHeight(2)
    cell.ekToday:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
    cell.ekToday:SetPoint("TOPRIGHT", cell, "TOPRIGHT", 0, 0)
    UI.Fill(cell.ekToday, COLOR.gold)
    cell.ekToday:Hide()
    local hl = cell:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(cell)
    hl:SetColorTexture(1, 1, 1, 0.10)
    cell.num = UI.Text(cell, { x = 4, y = -3, w = cw - 8, h = 12 })
    cell.lines = {}
    for k = 1, CAL_LINES do
      cell.lines[k] = UI.Text(cell, { x = 4, y = -3 - k * 18, w = cw - 6, h = 12 })
    end
    cell:EnableMouse(true)
    cell:RegisterForClicks("LeftButtonUp")
    cell:SetScript("OnClick", function()
      UI.lastClicked = cell
      UI.CalendarPick(i)
      UI.lastClicked = nil
    end)
    cell:SetScript("OnEnter", function(self)
      if self.ekTip and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.ekTip, 1, 1, 1, 1, true)
        GameTooltip:Show()
      end
    end)
    cell:SetScript("OnLeave", function()
      if GameTooltip then
        GameTooltip:Hide()
      end
    end)
    cell.ekTip = false
    T.cells[i] = cell
  end
  T.calLegend = UI.Text(p, { x = 10, y = -(H - 22), w = LEFT_W - 20, h = 14, color = COLOR.dim })
end

local function paintCalendar(ctx, T, events)
  local first = U.WeekStart(ctx.now)
  local today = U.DayStart(ctx.now)
  local byDay = ns.Events.ByDay(events, first, C.EVENT_DAYS)
  local selected = UI.state.eventForm and UI.state.calDay or nil
  for i = 0, C.EVENT_DAYS - 1 do
    local cell, list = T.cells[i], byDay[i]
    local dayT = U.DayStart(first, i)
    local d = date("*t", dayT + 12 * C.HOUR)
    local past = dayT < today
    local isToday = dayT == today
    UI.Fill(cell.ekBg, past and COLOR.btnOff or ((math.floor(i / 7) % 2 == 0) and COLOR.row or COLOR.rowAlt))
    cell.ekToday:SetShown(isToday)
    cell.num:SetText((i == 0 or d.day == 1) and date("%d %b", dayT + 12 * C.HOUR) or tostring(d.day))
    local c = isToday and COLOR.gold or (past and COLOR.dim or COLOR.text)
    cell.num:SetTextColor(c[1], c[2], c[3])
    local isSel = selected == i
    local tip = { date("%A %d %B", dayT + 12 * C.HOUR) }
    for k = 1, CAL_LINES do
      local e = list[k]
      local line = cell.lines[k]
      if k == CAL_LINES and #list > CAL_LINES then
        line:SetText(format("+%d more", #list - CAL_LINES + 1))
        line:SetTextColor(COLOR.dim[1], COLOR.dim[2], COLOR.dim[3])
      elseif e then
        line:SetText(date("%H:%M", e.start) .. " " .. e.title)
        local lc = (e.id == UI.state.event and not UI.state.eventForm) and COLOR.gold or COLOR.text
        line:SetTextColor(lc[1], lc[2], lc[3])
      else
        line:SetText("")
      end
    end
    for _, e in ipairs(list) do
      local r = ns.Events.Roster(ctx.gdb, e.id, ctx.now)
      tip[#tip + 1] = format("%s  %s  (%d/%d)", date("%H:%M", e.start), e.title, r.total, e.size)
      if e.id == UI.state.event and not UI.state.eventForm then
        isSel = true
      end
    end
    if #list == 0 then
      tip[#tip + 1] = past and "Nothing planned." or "Nothing planned. Click to plan an event on this day."
    elseif #list > 1 then
      tip[#tip + 1] = "Click again for the next event that day."
    end
    cell.ekSel:SetShown(isSel)
    cell.ekTip = table.concat(tip, "\n")
  end
  local last = U.DayStart(first, C.EVENT_DAYS - 1) + 12 * C.HOUR
  T.calLegend:SetText(format("%s to %s.  %s", date("%d %b", first + 12 * C.HOUR), date("%d %b", last),
    #events == 0 and "No events yet: click a day to plan one." or "Click a day to open it, or an empty day to plan one."))
end

local function build(content, T)
  local H = UI.CONTENT_H - 28
  T.viewList = UI.Button(content, "List", 56, 22, function()
    UI.SetEventView("list")
  end)
  T.viewList:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -1)
  T.viewList.ekTip = "Upcoming events, soonest first"
  T.viewCal = UI.Button(content, "Calendar", 80, 22, function()
    UI.SetEventView("cal")
  end)
  T.viewCal:SetPoint("TOPLEFT", content, "TOPLEFT", 60, -1)
  T.viewCal.ekTip = "This week and the next three"
  local hint = UI.Text(content, { x = 152, y = -5, w = 560, h = 14, color = COLOR.dim })
  hint:SetText("Times show in your own clock. Sign-ups sync to everyone with the addon.")
  local new = UI.Button(content, "+ New event", 110, 22, function()
    UI.state.eventForm = true
    UI.Refresh()
  end)
  new:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -1)

  local panel = UI.Panel(content, LEFT_W, H, 0, -28)
  T.calView = CreateFrame("Frame", nil, panel)
  T.calView:SetAllPoints(panel)
  buildCalendar(T.calView, T, H)
  local left = CreateFrame("Frame", nil, panel)
  left:SetAllPoints(panel)
  T.listView = left
  UI.Columns(left, -8, { { 12, "When" }, { 112, "Event" }, { 282, "Lead" }, { 372, "Signed" } })
  T.list = UI.List(left, {
    x = 8, y = -24, width = LEFT_W - 16, rows = 16, rowH = ROW_H,
    onClick = function(_, item)
      UI.state.event = item.id
      UI.state.eventForm = false
      UI.Refresh()
    end,
    create = function(row)
      row.when = UI.Text(row, { x = 4, y = -5, w = 100, h = 14, color = COLOR.gold })
      row.title = UI.Text(row, { x = 104, y = -5, w = 166, h = 14 })
      row.lead = UI.Text(row, { x = 274, y = -5, w = 88, h = 14 })
      row.signed = UI.Text(row, { x = 364, y = -5, w = 70, h = 14 })
    end,
    set = function(row, e)
      local cur = UI.Cur()
      row.when:SetText(U.When(e.start, cur.now))
      row.title:SetText(e.title)
      row.lead:SetText(UI.NameText(e.by, cur.member(e.by)))
      local r = ns.Events.Roster(cur.gdb, e.id, cur.now)
      row.signed:SetText(format("%d/%d", r.total, e.size))
      row.ekHL:SetShown(e.id == UI.state.event)
    end,
  })
  T.empty = UI.Text(left, { x = 12, y = -32, w = LEFT_W - 24, h = 14, color = COLOR.dim })
  T.art = UI.Art(left, "empty-events", 180, -60)

  local right = UI.Panel(content, RIGHT_W, H, LEFT_W + 12, -28)
  T.detail = CreateFrame("Frame", nil, right)
  T.detail:SetAllPoints(right)
  T.form = CreateFrame("Frame", nil, right)
  T.form:SetAllPoints(right)
  buildDetail(T.detail, T)
  buildForm(T.form, T)
end

----------------------------------------------------------------------------------------------
-- Refresh
----------------------------------------------------------------------------------------------

local function refresh(ctx, T)
  local events = ns.Events.Upcoming(ctx.gdb, ctx.now)
  local cal = UI.EventView() == "cal"
  UI.SetActive(T.viewList, not cal)
  UI.SetActive(T.viewCal, cal)
  T.listView:SetShown(not cal)
  T.calView:SetShown(cal)
  T.list:SetData(events)
  T.art:SetShown(#events == 0)
  T.empty:SetText(#events == 0 and "No events planned. Click + New event, or plan one in the Calendar." or "")
  T.event = nil
  for _, e in ipairs(events) do
    if e.id == UI.state.event then
      T.event = e
    end
  end
  if not T.event and events[1] then
    T.event = events[1]
    UI.state.event = events[1].id
  end
  local showForm = UI.state.eventForm or not T.event
  T.form:SetShown(showForm and true or false)
  T.detail:SetShown(not showForm)
  if cal then
    paintCalendar(ctx, T, events)
  end
  if showForm then
    local today = U.DayStart(ctx.now)
    if T.nDayFrom ~= today then -- a new day: the choices start from today again
      UI.DropdownItems(T.nDay, U.DayChoices(ctx.now, false, C.EVENT_DAYS))
      T.nDayFrom = today
    end
    if UI.state.formDay then
      UI.DropdownSet(T.nDay, UI.state.formDay)
      UI.state.formDay = nil
    end
    return
  end
  local e = T.event
  T.dTitle:SetText(e.title)
  T.dInfo:SetText(format("%s, %s. Lead %s. %s", date("%A %d %b %H:%M", e.start), U.When(e.start, ctx.now), e.by, e.note or ""))
  local r = ns.Events.Roster(ctx.gdb, e.id, ctx.now)
  local need = ns.Events.Needs(e.size)
  for _, role in ipairs(C.EVENT_ROLES) do
    local names = {}
    for _, n in ipairs(r[role]) do
      names[#names + 1] = UI.NameText(n, ctx.member(n))
    end
    UI.SetBar(T.bars[role], #r[role] / math.max(1, need[role]))
    T.counts[role]:SetText(format("%d/%d", #r[role], need[role]))
    T.names[role]:SetText(#names > 0 and table.concat(names, ", ") or "|cff808080nobody yet|r")
  end
  T.tentative:SetText(#r.tentative > 0 and ("Tentative: " .. table.concat(r.tentative, ", ")) or "")
  local mine = ns.Events.MySignup(ctx.gdb, e.id, ctx.me, ctx.now)
  UI.SetEnabled(T.withdraw, mine ~= nil, "You are not signed up")
  local current = mine and mine.role or ns.Events.DefaultRole(ctx.gdb.mine, playerClass())
  for role, b in pairs(T.roleButtons) do
    UI.SetActive(b, role == current)
    b.ekTip = mine and (role == mine.role and "You are signed up as " .. role or "Switch to " .. role)
      or (role == current and "Sign up as " .. role .. " (your usual role)" or "Sign up as " .. role)
  end
  UI.SetActive(T.tent, UI.state.tentative and true or false)
  if mine then
    T.signHead:SetText(format("You are in as %s%s. Click another role to switch.", mine.role, mine.tentative and " (tentative)" or ""))
  else
    T.signHead:SetText("Click a role to sign up:")
  end
  UI.KeepArmed(T.removeEvent, e.id)
  T.removeEvent:SetShown(e.by == ctx.me or ctx.officer)
end

UI.RegisterTab("events", "Events", { build = build, refresh = refresh })
