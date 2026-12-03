local _, ns = ...
local UI, C, U = ns.UI, ns.C, ns.U
local COLOR = UI.COLOR

-- Boosts tab. Left: open runs (search + dungeon filter) and boost requests. Right: post a run,
-- ask for a boost, or manage my runs (spots taken, who asked, invite, announce, remove).
-- When someone asks for a spot on my runs, "My runs (N)" glows and the panel opens on it.

local ROW_H = 24
local LEFT_W, RIGHT_W = 540, 324

local function label(parent, text, x, y)
  local fs = UI.Text(parent, { x = x, y = y, w = 84, h = 14, color = COLOR.dim })
  fs:SetText(text)
  return fs
end

local function playerLevel()
  return UnitLevel and UnitLevel("player") or 60
end

local function filterItems()
  local out = { { value = "", text = "All dungeons" } }
  for _, d in ipairs(C.DUNGEONS) do
    out[#out + 1] = { value = d[1], text = d[1], sub = format("%d-%d", d[2], d[3]) }
  end
  return out
end

----------------------------------------------------------------------------------------------
-- Actions (also called by the specs)
----------------------------------------------------------------------------------------------

--- Post a run from the form values f (see Boosts.NewOffer); announce in /g when asked.
function UI.PostOffer(f, announce)
  local ctx = UI.Ctx()
  local rec, err = ns.Boosts.NewOffer(ctx.me, f, ctx.info.priceCap, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  if announce then
    ns.App.AnnounceOffer(rec)
  end
  UI.state.myOffer = rec.id
  return UI.Result(true, "Run posted for " .. rec.dungeon)
end

function UI.PostRequest(want, level, price)
  local ctx = UI.Ctx()
  local rec, err = ns.Boosts.NewRequest(ctx.me, want, level, price, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  return UI.Result(true, "Boost request posted")
end

function UI.AskSpot(offer)
  local ctx = UI.Ctx()
  local rec, err = ns.Boosts.NewAsk(ctx.me, offer, "", ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  return UI.Result(true, "Asked " .. offer.by .. " for a spot")
end

function UI.ChangeTaken(offer, delta)
  local ctx = UI.Ctx()
  ns.App.Commit(ns.Boosts.SetTaken(offer, (offer.taken or 0) + delta, ctx.now))
  return UI.Result(true, nil)
end

--- Remove a shared record. The guild hears about it only after C.UNDO_SECONDS; until then the
--- Undo bar can put it back. Used by every tab.
function UI.RemoveRecord(rec, what)
  what = what or "Entry"
  local ok, err = ns.App.Remove(rec, C.UNDO_SECONDS)
  if ok then
    UI.ShowUndo(what .. " removed", function()
      ns.App.Undo(rec.id)
      UI.Result(true, what .. " is back")
    end)
  end
  return UI.Result(ok, ok and (what .. " removed") or err)
end

--- A Remove button: first click asks "Sure?", the second removes (with Undo after).
function UI.ConfirmRemove(button, rec, what)
  return UI.Confirm(button, rec.id, function()
    UI.RemoveRecord(rec, what)
  end)
end

----------------------------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------------------------

local function buildOfferForm(p, T)
  local y = -8
  label(p, "Dungeon", 10, y - 4)
  T.fDungeon = UI.Dropdown(p, 214, 20, function(name)
    local d = ns.Boosts.Dungeon(name)
    UI.SetInput(T.fMin, tostring(d[2]))
    UI.SetInput(T.fMax, tostring(d[3]))
  end)
  T.fDungeon:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  y = y - 26
  label(p, "Levels", 10, y - 4)
  T.fMin = UI.Input(p, 40, 20, { numeric = true, max = 2 })
  T.fMin:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  T.fMax = UI.Input(p, 40, 20, { numeric = true, max = 2 })
  T.fMax:SetPoint("TOPLEFT", p, "TOPLEFT", 146, y)
  y = y - 26
  label(p, "Spots", 10, y - 4)
  T.fSpots = UI.Cycle(p, 60, 20, { 1, 2, 3, 4 })
  UI.CycleSet(T.fSpots, 4)
  T.fSpots:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  y = y - 26
  label(p, "Price (gold)", 10, y - 4)
  T.fPrice = UI.Input(p, 60, 20, { numeric = true, max = 4, placeholder = "0 = free" })
  T.fPrice:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  T.fCap = UI.Text(p, { x = 164, y = y - 4, w = 140, h = 14, color = COLOR.dim })
  y = y - 26
  label(p, "Start", 10, y - 4)
  T.fDay = UI.Dropdown(p, 120, 20)
  T.fDay:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  T.fTime = UI.Input(p, 54, 20, { max = 5, placeholder = "20:30" })
  T.fTime:SetPoint("TOPLEFT", p, "TOPLEFT", 222, y)
  y = y - 26
  label(p, "Note", 10, y - 4)
  T.fNote = UI.Input(p, 214, 20, { placeholder = "e.g. full clear, quests ok" })
  T.fNote:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  y = y - 34

  local function submit(announce)
    local now = U.Now()
    local start, err = U.StartFrom(UI.DropdownGet(T.fDay), T.fTime:GetText(), now)
    if not start then
      return UI.Result(false, err)
    end
    return UI.PostOffer({
      dungeon = UI.DropdownGet(T.fDungeon), min = T.fMin:GetText(), max = T.fMax:GetText(),
      spots = UI.CycleGet(T.fSpots), price = T.fPrice:GetText(), note = T.fNote:GetText(), start = start,
    }, announce)
  end
  local post = UI.Button(p, "Post run", 100, 22, function()
    submit(false)
  end)
  post:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
  T.postButton = post
  local both = UI.Button(p, "Post + announce in /g", 160, 22, function()
    submit(true)
  end)
  both:SetPoint("TOPLEFT", p, "TOPLEFT", 116, y)
  T.postOffer = submit
  UI.TabChain({ T.fMin, T.fMax, T.fPrice, T.fTime, T.fNote }, function()
    submit(false)
  end)

  local now = U.Now()
  UI.DropdownItems(T.fDungeon, ns.Boosts.DungeonChoices(playerLevel()))
  local d = ns.Boosts.Dungeon(UI.DropdownGet(T.fDungeon))
  UI.SetInput(T.fMin, tostring(d[2]))
  UI.SetInput(T.fMax, tostring(d[3]))
  UI.DropdownItems(T.fDay, U.DayChoices(now, true))
  UI.SetInput(T.fTime, U.NextHalfHour(now))
  local hint = UI.Text(p, { x = 10, y = y - 32, w = RIGHT_W - 30, h = 76, color = COLOR.dim })
  hint:SetWordWrap(true)
  hint:SetText("Everyone with the addon sees the run here. Guildies click Ask spot; you invite them from My runs. "
    .. "Tab moves between boxes, Enter posts. The /g line can be posted once every 5 minutes.")
end

local function buildAskForm(p, T)
  local y = -8
  label(p, "I want", 10, y - 4)
  T.aWant = UI.Input(p, 214, 20, { placeholder = "e.g. SM Armory, quests" })
  T.aWant:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  y = y - 26
  label(p, "My level", 10, y - 4)
  T.aLevel = UI.Input(p, 40, 20, { numeric = true, max = 2 })
  T.aLevel:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  y = y - 26
  label(p, "I pay (gold)", 10, y - 4)
  T.aPrice = UI.Input(p, 60, 20, { numeric = true, max = 4, placeholder = "0 = free" })
  T.aPrice:SetPoint("TOPLEFT", p, "TOPLEFT", 96, y)
  y = y - 34
  local function submit()
    if UI.PostRequest(T.aWant:GetText(), T.aLevel:GetText(), T.aPrice:GetText()) then
      UI.SetInput(T.aWant, "")
    end
  end
  local post = UI.Button(p, "Post request", 110, 22, submit)
  post:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
  UI.TabChain({ T.aWant, T.aLevel, T.aPrice }, submit)
  UI.SetInput(T.aLevel, tostring(playerLevel()))
  local hint = UI.Text(p, { x = 10, y = y - 32, w = RIGHT_W - 30, h = 44, color = COLOR.dim })
  hint:SetWordWrap(true)
  hint:SetText("Requests stay up for 24 hours. Boosters see them under Boost requests and whisper you.")
end

local function buildMine(p, T)
  UI.Heading(p, "My runs (click one)", 10, -6)
  T.mine = UI.List(p, {
    x = 6, y = -26, width = RIGHT_W - 14, rows = 3, rowH = ROW_H,
    onClick = function(_, item)
      UI.state.myOffer = item.id
      UI.Refresh()
    end,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -5, w = 140, h = 14 })
      row.spots = UI.Text(row, { x = 148, y = -5, w = 40, h = 14, color = COLOR.gold })
      row.minus = UI.Button(row, "-", 22, 18, function(self)
        local item = self:GetParent().item
        if item then
          UI.ChangeTaken(item, -1)
        end
      end)
      row.minus.ekTip = "One spot fewer taken"
      row.minus:SetPoint("TOPLEFT", row, "TOPLEFT", 192, -3)
      row.plus = UI.Button(row, "+", 22, 18, function(self)
        local item = self:GetParent().item
        if item then
          UI.ChangeTaken(item, 1)
        end
      end)
      row.plus.ekTip = "One more spot taken (someone joined)"
      row.plus:SetPoint("TOPLEFT", row, "TOPLEFT", 218, -3)
    end,
    set = function(row, o)
      row.name:SetText(o.dungeon)
      row.spots:SetText(format("%d/%d", o.taken or 0, o.spots))
      row.ekHL:SetShown(o.id == UI.state.myOffer)
    end,
  })
  local y = -26 - 3 * ROW_H - 6
  T.announce = UI.Button(p, "Announce in /g", 120, 20, function()
    local o = T.selected
    if o then
      UI.Result(ns.App.AnnounceOffer(o))
    end
  end)
  T.announce:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
  T.removeMine = UI.Button(p, "Remove run", 100, 20, function(self)
    if T.selected then
      UI.ConfirmRemove(self, T.selected, "Run")
    end
  end)
  T.removeMine:SetPoint("TOPLEFT", p, "TOPLEFT", 136, y)
  y = y - 28
  T.asksHead = UI.Heading(p, "Asked for a spot", 10, y, RIGHT_W - 20)
  T.asks = UI.List(p, {
    x = 6, y = y - 20, width = RIGHT_W - 14, rows = 6, rowH = ROW_H,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -5, w = 140, h = 14 })
      row.inv = UI.Button(row, "Invite", 56, 18, function(self)
        local item = self:GetParent().item
        if item then
          UI.Result(ns.App.Invite(item.by))
        end
      end)
      row.inv:SetPoint("TOPRIGHT", row, "TOPRIGHT", -76, -3)
      row.w = UI.Button(row, "Whisper", 60, 18, function(self)
        local item = self:GetParent().item
        if item then
          ns.App.Whisper(item.by)
        end
      end)
      row.w:SetPoint("TOPRIGHT", row, "TOPRIGHT", -12, -3)
    end,
    set = function(row, a)
      local cur = UI.Cur()
      local m = cur.member(a.by)
      row.name:SetText(UI.NameText(a.by, m) .. (m and format(" |cff9d9d9d%d|r", m.level) or ""))
    end,
  })
  T.asksEmpty = UI.Text(p, { x = 10, y = y - 26, w = RIGHT_W - 30, h = 30, color = COLOR.dim })
  T.asksEmpty:SetWordWrap(true)
end

--- Hovering a run shows everything about it, note included (the row cuts long text).
local function offerTooltip(row)
  local o = row.item
  if not (o and GameTooltip) then
    return
  end
  local cur = UI.Cur()
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:SetText(o.dungeon, 1, 0.82, 0.3)
  GameTooltip:AddLine(format("Levels %d-%d, %d of %d spots taken, %s", o.min, o.max, o.taken or 0, o.spots, U.Gold(o.price)), 1, 1, 1)
  GameTooltip:AddLine(format("Booster %s, starts %s", o.by, date("%a %H:%M", o.start)), 0.8, 0.8, 0.8)
  if o.note and o.note ~= "" then
    GameTooltip:AddLine(o.note, 1, 1, 1, true)
  end
  local asks = #ns.Boosts.AsksFor(cur.gdb, o.id, cur.now)
  if asks > 0 then
    GameTooltip:AddLine(format("%d asked for a spot", asks), 0.6, 0.9, 0.6)
  end
  GameTooltip:Show()
end

local function build(content, T)
  local H = UI.CONTENT_H - 28
  T.search = UI.Input(content, 180, 20, { placeholder = "Search dungeon or booster", onChange = function()
    UI.Refresh()
  end })
  T.search:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -2)
  T.filter = UI.Dropdown(content, 190, 20, function()
    UI.Refresh()
  end)
  UI.DropdownItems(T.filter, filterItems())
  T.filter:SetPoint("TOPLEFT", content, "TOPLEFT", 188, -2)
  T.count = UI.Text(content, { x = 388, y = -5, w = 150, h = 14, color = COLOR.dim })

  local left = UI.Panel(content, LEFT_W, H, 0, -28)
  UI.Heading(left, "Open runs", 10, -6)
  UI.Columns(left, -24, { { 12, "Dungeon" }, { 164, "Booster" }, { 256, "Levels" }, { 306, "Spots" }, { 348, "Price" },
    { 404, "Starts" } })
  T.offers = UI.List(left, {
    x = 8, y = -38, width = LEFT_W - 16, rows = 9, rowH = ROW_H,
    create = function(row)
      row.dungeon = UI.Text(row, { x = 4, y = -5, w = 150, h = 14 })
      row.booster = UI.Text(row, { x = 156, y = -5, w = 90, h = 14 })
      row.levels = UI.Text(row, { x = 248, y = -5, w = 46, h = 14, color = COLOR.dim })
      row.spots = UI.Text(row, { x = 298, y = -5, w = 40, h = 14 })
      row.price = UI.Text(row, { x = 340, y = -5, w = 54, h = 14, color = COLOR.gold })
      row.when = UI.Text(row, { x = 396, y = -5, w = 66, h = 14 })
      row:SetScript("OnEnter", offerTooltip)
      row:SetScript("OnLeave", function()
        if GameTooltip then
          GameTooltip:Hide()
        end
      end)
      row.act = UI.Button(row, "", 60, 18, function(self)
        local item = self:GetParent().item
        if not item then
          return
        end
        local cur = UI.Cur()
        if item.by == cur.me or (cur.officer and ns.Boosts.Free(item) == 0) then
          UI.ConfirmRemove(self, item, "Run")
        else
          UI.AskSpot(item)
        end
      end)
      row.act:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -3)
    end,
    set = function(row, o)
      local cur = UI.Cur()
      UI.KeepArmed(row.act, o.id)
      row.dungeon:SetText(o.dungeon)
      row.booster:SetText(UI.NameText(o.by, cur.member(o.by)))
      row.levels:SetText(format("%d-%d", o.min, o.max))
      local free = ns.Boosts.Free(o)
      row.spots:SetText(free == 0 and "|cffe65a4dfull|r" or format("%d/%d", o.taken or 0, o.spots))
      row.price:SetText(U.Gold(o.price))
      row.when:SetText(U.When(o.start, cur.now))
      row.act.ekTip = nil
      if o.by == cur.me then
        UI.SetLabel(row.act, "Remove")
        UI.SetEnabled(row.act, true)
      elseif ns.Boosts.HasAsked(cur.gdb, o.id, cur.me, cur.now) then
        UI.SetLabel(row.act, "Asked")
        UI.SetEnabled(row.act, false, "You already asked; the booster invites you")
      elseif cur.officer and free == 0 then
        UI.SetLabel(row.act, "Remove")
        UI.SetEnabled(row.act, true)
        row.act.ekTip = "Officer: remove this full run for everyone"
      else
        UI.SetLabel(row.act, "Ask spot")
        UI.SetEnabled(row.act, free > 0, "The run is full")
      end
    end,
  })
  T.offersEmpty = UI.Text(left, { x = 12, y = -46, w = 500, h = 14, color = COLOR.dim })
  T.offersArt = UI.Art(left, "empty-boosts", 150, -66)

  local ry = -38 - 9 * ROW_H - 8
  UI.Heading(left, "Boost requests", 10, ry)
  T.requests = UI.List(left, {
    x = 8, y = ry - 20, width = LEFT_W - 16, rows = 5, rowH = ROW_H,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -5, w = 100, h = 14 })
      row.want = UI.Text(row, { x = 106, y = -5, w = 240, h = 14 })
      row.level = UI.Text(row, { x = 350, y = -5, w = 40, h = 14, color = COLOR.dim })
      row.price = UI.Text(row, { x = 392, y = -5, w = 50, h = 14, color = COLOR.gold })
      row:SetScript("OnEnter", function(self)
        if self.item and GameTooltip then
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText(self.item.want, 1, 1, 1, 1, true)
          GameTooltip:AddLine(format("%s, level %d, pays %s", self.item.by, self.item.level, U.Gold(self.item.price)), 0.8, 0.8, 0.8)
          GameTooltip:Show()
        end
      end)
      row:SetScript("OnLeave", function()
        if GameTooltip then
          GameTooltip:Hide()
        end
      end)
      row.act = UI.Button(row, "Whisper", 60, 18, function(self)
        local item = self:GetParent().item
        if not item then
          return
        end
        local cur = UI.Cur()
        if item.by == cur.me or cur.officer then
          UI.ConfirmRemove(self, item, "Request")
        else
          ns.App.Whisper(item.by)
        end
      end)
      row.act:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -3)
    end,
    set = function(row, r)
      local cur = UI.Cur()
      UI.KeepArmed(row.act, r.id)
      row.name:SetText(UI.NameText(r.by, cur.member(r.by)))
      row.want:SetText(r.want)
      row.level:SetText(r.level > 0 and ("lvl " .. r.level) or "")
      row.price:SetText(U.Gold(r.price))
      UI.SetLabel(row.act, (r.by == cur.me or cur.officer) and "Remove" or "Whisper")
    end,
  })
  T.requestsEmpty = UI.Text(left, { x = 12, y = ry - 26, w = 500, h = 14, color = COLOR.dim })

  local right = UI.Panel(content, RIGHT_W, H, LEFT_W + 12, -28)
  T.modes = {}
  local modes = { { "offer", "Offer a run" }, { "ask", "Ask for boost" }, { "mine", "My runs" } }
  T.forms = {}
  for i, m in ipairs(modes) do
    local b = UI.Button(right, m[2], 102, 22, function()
      UI.state.boostMode = m[1]
      UI.state.boostModeChosen = true
      UI.Refresh()
    end)
    b:SetPoint("TOPLEFT", right, "TOPLEFT", 4 + (i - 1) * 106, -6)
    T.modes[m[1]] = b
    local f = CreateFrame("Frame", nil, right)
    f:SetSize(RIGHT_W - 4, H - 36)
    f:SetPoint("TOPLEFT", right, "TOPLEFT", 2, -34)
    T.forms[m[1]] = f
  end
  buildOfferForm(T.forms.offer, T)
  buildAskForm(T.forms.ask, T)
  buildMine(T.forms.mine, T)
end

----------------------------------------------------------------------------------------------
-- Refresh
----------------------------------------------------------------------------------------------

--- Asks waiting on all of my runs.
local function asksWaiting(ctx)
  local n = 0
  for _, o in ipairs(ns.Store.List(ctx.gdb, "offer", ctx.now, function(r)
    return r.by == ctx.me
  end)) do
    n = n + #ns.Boosts.AsksFor(ctx.gdb, o.id, ctx.now)
  end
  return n
end

local function refresh(ctx, T)
  local B = ns.Boosts
  local offers = B.Offers(ctx.gdb, ctx.now, T.search:GetText(), UI.DropdownGet(T.filter))
  T.offers:SetData(offers)
  T.count:SetText(format("%d run%s", #offers, #offers == 1 and "" or "s"))
  T.offersArt:SetShown(#offers == 0)
  T.offersEmpty:SetText(#offers == 0 and "No runs right now. Post one, or ask for a boost and boosters will see it." or "")
  local reqs = B.Requests(ctx.gdb, ctx.now)
  T.requests:SetData(reqs)
  T.requestsEmpty:SetText(#reqs == 0 and "Nobody is asking for a boost." or "")

  -- someone asked for a spot: open on My runs (until the player picks a view themselves)
  local waiting = asksWaiting(ctx)
  if waiting > 0 and not UI.state.boostModeChosen then
    UI.state.boostMode = "mine"
  end
  local mode = UI.state.boostMode or "offer"
  for k, b in pairs(T.modes) do
    UI.SetActive(b, k == mode)
    T.forms[k]:SetShown(k == mode)
  end
  UI.SetLabel(T.modes.mine, waiting > 0 and format("My runs (%d)", waiting) or "My runs")
  UI.SetPulse(T.modes.mine, waiting > 0 and mode ~= "mine")
  T.fCap:SetText(format("guild cap %s", U.Gold(ctx.info.priceCap)))

  local mine = ns.Store.List(ctx.gdb, "offer", ctx.now, function(r)
    return r.by == ctx.me
  end)
  table.sort(mine, function(a, b)
    return a.start < b.start
  end)
  T.selected = nil
  for _, o in ipairs(mine) do
    if o.id == UI.state.myOffer then
      T.selected = o
    end
  end
  if not T.selected and mine[1] then
    T.selected = mine[1]
    UI.state.myOffer = mine[1].id
  end
  T.mine:SetData(mine)
  UI.KeepArmed(T.removeMine, T.selected and T.selected.id)
  UI.SetEnabled(T.announce, T.selected ~= nil, "Post a run first")
  UI.SetEnabled(T.removeMine, T.selected ~= nil, "Post a run first")
  local asks = T.selected and B.AsksFor(ctx.gdb, T.selected.id, ctx.now) or {}
  T.asks:SetData(asks)
  T.asksHead:SetText(T.selected and format("Asked for a spot on %s (%d)", T.selected.dungeon, #asks) or "Asked for a spot")
  if #mine == 0 then
    T.asksEmpty:SetText("You have no runs up. Post one under Offer a run.")
  elseif #asks == 0 then
    T.asksEmpty:SetText("Nobody has asked yet. Announcing in /g helps.")
  else
    T.asksEmpty:SetText("")
  end
end

UI.RegisterTab("boosts", "Boosts", { build = build, refresh = refresh, badge = asksWaiting })
