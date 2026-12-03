local _, ns = ...
local UI, C, U = ns.UI, ns.C, ns.U
local COLOR = UI.COLOR

-- Events tab. Left: upcoming events (click one). Right: the chosen event's sign-ups by role with
-- one-click role buttons (Tank / Healer / DPS, the usual one highlighted), tentative and withdraw,
-- or the form for a new event.

local ROW_H = 24
local LEFT_W, RIGHT_W = 470, 394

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
  UI.DropdownItems(T.nDay, U.DayChoices(U.Now(), false))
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
