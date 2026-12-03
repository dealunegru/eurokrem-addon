local _, ns = ...
local UI, C = ns.UI, ns.C
local COLOR = UI.COLOR

-- Helpers tab. Top: what I help with (toggles) and "I'm available" for an hour. Left: helpers
-- available now. Right: help requests, and a form to ask for help (pings matching helpers).

local ROW_H = 24
local LEFT_W, RIGHT_W = 430, 434

----------------------------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------------------------

function UI.ToggleRole(role)
  local ctx = UI.Ctx()
  local roles = ctx.gdb.mine.roles
  roles[role] = not roles[role] or nil
  -- already available: re-share with the new roles, same end time
  local avail = ns.Helpers.MyAvail(ctx.gdb, ctx.me, ctx.now)
  if avail then
    local minutes = math.max(1, math.floor((avail.exp - ctx.now) / 60))
    local rec = ns.Helpers.SetAvailable(ctx.me, roles, minutes, ctx.now, avail.level, avail.zone)
    if rec then
      ns.App.Commit(rec)
    else
      ns.App.Remove(avail)
    end
  end
  return UI.Result(true, nil)
end

--- Available for an hour, or stop being available.
function UI.ToggleAvailable()
  local ctx = UI.Ctx()
  local avail = ns.Helpers.MyAvail(ctx.gdb, ctx.me, ctx.now)
  if avail then
    ns.App.Remove(avail)
    return UI.Result(true, "You are no longer listed as a helper")
  end
  local m = ctx.member(ctx.me)
  local rec, err = ns.Helpers.SetAvailable(ctx.me, ctx.gdb.mine.roles, 60, ctx.now, m and m.level, m and m.zone)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  return UI.Result(true, "Listed as a helper for the next hour")
end

function UI.AskHelp(topic, text)
  local ctx = UI.Ctx()
  local rec, err = ns.Helpers.NewHelp(ctx.me, topic, text, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  return UI.Result(true, "Asked the guild's " .. topic:lower() .. " helpers")
end

----------------------------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------------------------

local function build(content, T)
  local H = UI.CONTENT_H - 30
  local lbl = UI.Text(content, { x = 0, y = -5, w = 110, h = 14, color = COLOR.dim })
  lbl:SetText("I help with:")
  T.roles = {}
  local x = 80
  for _, role in ipairs(C.ROLES) do
    local w = #role * 6 + 20
    local b = UI.Button(content, role, w, 20, function()
      UI.ToggleRole(role)
    end)
    b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -2)
    T.roles[role] = b
    x = x + w + 4
  end
  T.avail = UI.Button(content, "", 190, 22, function()
    UI.ToggleAvailable()
  end)
  T.avail:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -1)

  local left = UI.Panel(content, LEFT_W, H, 0, -30)
  T.helpersHead = UI.Heading(left, "Helpers available", 10, -6)
  UI.Columns(left, -24, { { 12, "Helper" }, { 112, "Lvl" }, { 144, "Helps with" }, { 330, "Zone" } })
  T.helpers = UI.List(left, {
    x = 8, y = -38, width = LEFT_W - 16, rows = 15, rowH = ROW_H,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -5, w = 100, h = 14 })
      row.level = UI.Text(row, { x = 104, y = -5, w = 30, h = 14, color = COLOR.dim })
      row.roles = UI.Text(row, { x = 136, y = -5, w = 180, h = 14, color = COLOR.gold })
      row.zone = UI.Text(row, { x = 322, y = -5, w = 90, h = 14, color = COLOR.dim })
    end,
    set = function(row, a)
      local cur = UI.Cur()
      local m = cur.member(a.by)
      local online = cur.isOnline(a.by)
      row.name:SetText((online and "" or "|cff808080") .. UI.NameText(a.by, online and m or nil) .. (online and "" or "|r"))
      row.level:SetText(tostring((m and m.level) or a.level or ""))
      row.roles:SetText(table.concat(a.roles, ", "))
      row.zone:SetText(online and ((m and m.zone) or a.zone or "") or "offline")
    end,
    onClick = function(_, item)
      ns.App.Whisper(item.by)
    end,
  })
  T.helpersEmpty = UI.Text(left, { x = 12, y = -46, w = LEFT_W - 24, h = 30, color = COLOR.dim })
  T.helpersEmpty:SetWordWrap(true)
  T.helpersArt = UI.Art(left, "empty-helpers", 180, -90)

  local right = UI.Panel(content, RIGHT_W, H, LEFT_W + 12, -30)
  UI.Heading(right, "Help requests", 10, -6)
  T.requests = UI.List(right, {
    x = 8, y = -26, width = RIGHT_W - 16, rows = 11, rowH = ROW_H,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -5, w = 90, h = 14 })
      row.topic = UI.Text(row, { x = 96, y = -5, w = 80, h = 14, color = COLOR.blue })
      row.text = UI.Text(row, { x = 178, y = -5, w = 160, h = 14 })
      row.act = UI.Button(row, "", 64, 18, function(self)
        local item = self:GetParent().item
        if not item then
          return
        end
        local cur = UI.Cur()
        if item.by == cur.me or cur.officer then
          UI.ConfirmRemove(self, item, "Help request")
        else
          ns.App.Whisper(item.by, "I can help: " .. item.text)
        end
      end)
      row.act:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -3)
      row:SetScript("OnEnter", function(self)
        if self.item and GameTooltip then
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText(self.item.text, 1, 1, 1, 1, true)
          GameTooltip:AddLine(format("%s, %s ago", self.item.by, SecondsToTime and SecondsToTime(UI.Cur().now - self.item.t) or ""), 0.7, 0.7, 0.7)
          GameTooltip:Show()
        end
      end)
      row:SetScript("OnLeave", function()
        if GameTooltip then
          GameTooltip:Hide()
        end
      end)
    end,
    set = function(row, h)
      local cur = UI.Cur()
      UI.KeepArmed(row.act, h.id)
      row.name:SetText(UI.NameText(h.by, cur.member(h.by)))
      row.topic:SetText(h.topic)
      row.text:SetText(h.text)
      UI.SetLabel(row.act, (h.by == cur.me or cur.officer) and "Remove" or "I'll help")
    end,
  })
  T.requestsEmpty = UI.Text(right, { x = 12, y = -34, w = RIGHT_W - 24, h = 14, color = COLOR.dim })

  local fy = -26 - 11 * ROW_H - 10
  UI.Heading(right, "Ask for help", 10, fy)
  T.topic = UI.Cycle(right, 120, 20, C.ROLES)
  T.topic:SetPoint("TOPLEFT", right, "TOPLEFT", 10, fy - 22)
  T.text = UI.Input(right, RIGHT_W - 150, 20, { placeholder = "What do you need?", onEnter = function(box)
    if UI.AskHelp(UI.CycleGet(T.topic), box:GetText()) then
      UI.SetInput(box, "")
    end
  end })
  T.text:SetPoint("TOPLEFT", right, "TOPLEFT", 136, fy - 22)
  local ask = UI.Button(right, "Ask", 60, 20, function()
    if UI.AskHelp(UI.CycleGet(T.topic), T.text:GetText()) then
      UI.SetInput(T.text, "")
    end
  end)
  ask:SetPoint("TOPLEFT", right, "TOPLEFT", 10, fy - 48)
  local hint = UI.Text(right, { x = 78, y = fy - 51, w = RIGHT_W - 90, h = 14, color = COLOR.dim })
  hint:SetText("Pings online helpers for that topic. Lasts 2 hours.")
end

----------------------------------------------------------------------------------------------
-- Refresh
----------------------------------------------------------------------------------------------

local function refresh(ctx, T)
  local roles = ctx.gdb.mine.roles
  for role, b in pairs(T.roles) do
    UI.SetActive(b, roles[role] and true or false)
  end
  local avail = ns.Helpers.MyAvail(ctx.gdb, ctx.me, ctx.now)
  if avail then
    UI.SetLabel(T.avail, format("Available (%d min left), stop", math.max(1, math.floor((avail.exp - ctx.now) / 60))))
    UI.SetActive(T.avail, true)
  else
    UI.SetLabel(T.avail, "I'm available for an hour")
    UI.SetActive(T.avail, false)
  end
  local list = ns.Helpers.Available(ctx.gdb, ctx.now, ctx.isOnline)
  T.helpers:SetData(list)
  local online = 0
  for _, a in ipairs(list) do
    if ctx.isOnline(a.by) then
      online = online + 1
    end
  end
  T.helpersHead:SetText(format("Helpers available (%d online)", online))
  T.helpersArt:SetShown(#list == 0)
  T.helpersEmpty:SetText(#list == 0 and "Nobody is listed right now. Tick what you help with above and click I'm available." or "")
  local reqs = ns.Helpers.Requests(ctx.gdb, ctx.now)
  T.requests:SetData(reqs)
  T.requestsEmpty:SetText(#reqs == 0 and "No open requests." or "")
end

--- Tab badge: open help requests I could answer.
local function badge(ctx)
  local avail = ns.Helpers.MyAvail(ctx.gdb, ctx.me, ctx.now)
  local n = 0
  for _, h in ipairs(ns.Helpers.Requests(ctx.gdb, ctx.now)) do
    if ns.Helpers.ShouldPing(h, avail, ctx.me) then
      n = n + 1
    end
  end
  return n
end

UI.RegisterTab("helpers", "Helpers", { build = build, refresh = refresh, badge = badge })
