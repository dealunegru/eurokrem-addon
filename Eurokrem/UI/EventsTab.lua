local _, ns = ...
local UI, C, U = ns.UI, ns.C, ns.U
local COLOR = UI.COLOR

-- Events tab. Left: upcoming events (click one). Right: the chosen event's sign-ups by role with
-- sign up / tentative / withdraw, or the form for a new event.

local ROW_H = 24
local LEFT_W, RIGHT_W = 470, 394
local DAYS = { 0, 1, 2, 3, 4, 5, 6 }

local function dayLabel(d)
  if d == 0 then
    return "Today"
  elseif d == 1 then
    return "Tomorrow"
  end
  return date("%A", U.Now() + d * C.DAY)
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

function UI.SignUp(event, role, tentative)
  local ctx = UI.Ctx()
  local rec, err = ns.Events.Signup(ctx.me, event, role, tentative, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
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
  y = y - 26
  T.role = UI.Cycle(p, 90, 22, C.EVENT_ROLES)
  UI.CycleSet(T.role, "DPS")
  T.role:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
  T.signup = UI.Button(p, "Sign up", 80, 22, function()
    if T.event then
      UI.SignUp(T.event, UI.CycleGet(T.role), false)
    end
  end)
  T.signup:SetPoint("TOPLEFT", p, "TOPLEFT", 106, y)
  T.tent = UI.Button(p, "Tentative", 80, 22, function()
    if T.event then
      UI.SignUp(T.event, UI.CycleGet(T.role), true)
    end
  end)
  T.tent:SetPoint("TOPLEFT", p, "TOPLEFT", 192, y)
  T.withdraw = UI.Button(p, "Withdraw", 80, 22, function()
    if T.event then
      UI.Withdraw(T.event)
    end
  end)
  T.withdraw:SetPoint("TOPLEFT", p, "TOPLEFT", 278, y)
  T.removeEvent = UI.Button(p, "Cancel event", 100, 20, function()
    if T.event then
      UI.RemoveRecord(T.event, "Event")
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
  T.nDay = UI.Cycle(p, 120, 20, DAYS, dayLabel)
  T.nDay:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -56)
  row("Time", -82)
  T.nTime = UI.Input(p, 60, 20, { max = 5, placeholder = "20:30" })
  T.nTime:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -82)
  local tz = UI.Text(p, { x = 164, y = -86, w = 200, h = 14, color = COLOR.dim })
  tz:SetText("your local time; others see theirs")
  row("Group size", -108)
  T.nSize = UI.Cycle(p, 60, 20, C.EVENT_SIZES)
  UI.CycleSet(T.nSize, 20)
  T.nSize:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -108)
  row("Note", -134)
  T.nNote = UI.Input(p, 250, 20, { placeholder = "e.g. bring fire resist, meet at the stone" })
  T.nNote:SetPoint("TOPLEFT", p, "TOPLEFT", 96, -134)
  local create = UI.Button(p, "Create event", 110, 22, function()
    if UI.CreateEvent(T.nTitle:GetText(), UI.CycleGet(T.nDay), T.nTime:GetText(), UI.CycleGet(T.nSize), T.nNote:GetText()) then
      UI.SetInput(T.nTitle, "")
      UI.SetInput(T.nNote, "")
    end
  end)
  create:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -170)
  local cancel = UI.Button(p, "Back", 70, 22, function()
    UI.state.eventForm = false
    UI.Refresh()
  end)
  cancel:SetPoint("TOPLEFT", p, "TOPLEFT", 126, -170)
end

local function build(content, T)
  local H = UI.CONTENT_H - 28
  local hint = UI.Text(content, { x = 0, y = -5, w = 500, h = 14, color = COLOR.dim })
  hint:SetText("Times show in your own clock. Sign-ups sync to everyone with the addon.")
  local new = UI.Button(content, "+ New event", 110, 22, function()
    UI.state.eventForm = true
    UI.Refresh()
  end)
  new:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -1)

  local left = UI.Panel(content, LEFT_W, H, 0, -28)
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
  T.list:SetData(events)
  T.art:SetShown(#events == 0)
  T.empty:SetText(#events == 0 and "No events planned. Click + New event." or "")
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
  if showForm then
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
  UI.SetLabel(T.signup, mine and "Change" or "Sign up")
  T.removeEvent:SetShown(e.by == ctx.me or ctx.officer)
end

UI.RegisterTab("events", "Events", { build = build, refresh = refresh })
