local _, ns = ...
local UI, C, U = ns.UI, ns.C, ns.U
local COLOR = UI.COLOR

-- Recruit tab. Left: the ad (long/short presets, character count, channel, Post with a 15-minute
-- cooldown), the Discord link to copy, and the whisper for good players. Right: players met in the
-- world, with whisper, status and the /ginvite line to copy (the game takes guild invites only typed
-- or from its own menus, never from an addon or a macro).

local ROW_H = 24
local LEFT_W, RIGHT_W = 430, 434

local function channelLabel(num)
  for _, ch in ipairs(C.AD_CHANNELS) do
    if ch[1] == num then
      return ch[2]
    end
  end
  return "Channel " .. tostring(num)
end

local function channelNumbers()
  local out = {}
  for _, ch in ipairs(C.AD_CHANNELS) do
    out[#out + 1] = ch[1]
  end
  return out
end

----------------------------------------------------------------------------------------------
-- Actions (also called by the specs)
----------------------------------------------------------------------------------------------

--- Post `text` in chat channel `num`, at most once per C.AD_COOLDOWN. Returns ok.
function UI.PostAd(text, num)
  local ctx = UI.Ctx()
  local ad, err = ns.Recruit.CheckAd(text)
  if not ad then
    return UI.Result(false, err)
  end
  local wait = ns.Recruit.AdWait(ctx.gdb.mine, ctx.now)
  if wait > 0 then
    return UI.Result(false, format("Ad cooldown: post again in %d:%02d", math.floor(wait / 60), wait % 60))
  end
  SendChatMessage(ad, "CHANNEL", nil, num)
  ctx.gdb.mine.lastAd = ctx.now
  ctx.gdb.mine.ad = ad ~= C.DEFAULT_AD and ad or nil
  return UI.Result(true, "Ad posted in " .. channelLabel(num))
end

--- Add the current target (a player of our faction) to the list. Returns ok.
function UI.AddTarget(note)
  if not (UnitExists and UnitExists("target") and UnitIsPlayer("target")) then
    return UI.Result(false, "Target a player first")
  end
  if UnitFactionGroup and UnitFactionGroup("target") ~= UnitFactionGroup("player") then
    return UI.Result(false, "That player is from the other faction")
  end
  local name = UnitName("target")
  local _, classFile = UnitClass("target")
  return UI.AddProspect(name, UnitLevel("target"), classFile, note)
end

function UI.AddProspect(name, level, classFile, note)
  local ctx = UI.Ctx()
  local ok, msg = ns.Recruit.Add(ctx.gdb.mine, name, level, classFile, note, ctx.now)
  if ok then
    UI.state.prospect = U.Short(name)
  end
  return UI.Result(ok, msg)
end

--- Send the recruit whisper to `name` and mark them whispered.
function UI.WhisperProspect(name)
  local ctx = UI.Ctx()
  SendChatMessage(ns.Recruit.WhisperText(ctx.gdb.mine), "WHISPER", nil, name)
  ns.Recruit.SetStatus(ctx.gdb.mine, name, "whispered")
  UI.state.prospect = name
  return UI.Result(true, "Whispered " .. name .. ". If they say yes, copy the /ginvite line below.")
end

--- Take a player off the list, with Undo for a few seconds (the list is local, so Undo just puts
--- the entry back).
function UI.DropProspect(name)
  local mine = UI.Ctx().gdb.mine
  local rec = mine.prospects and mine.prospects[name]
  if not rec or not ns.Recruit.Remove(mine, name) then
    return UI.Result(false, name .. " is not on your list")
  end
  UI.ShowUndo(name .. " dropped", function()
    mine.prospects[name] = rec
    UI.Result(true, name .. " is back on your list")
  end)
  return UI.Result(true, name .. " removed from your list")
end

function UI.SaveWhisper(text)
  local ctx = UI.Ctx()
  text = U.Clean(text, 255)
  if text == "" then
    return UI.Result(false, "The whisper is empty")
  end
  ctx.gdb.mine.whisper = text ~= C.RECRUIT_WHISPER and text or nil
  return UI.Result(true, "Whisper saved")
end

----------------------------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------------------------

local function build(content, T)
  local H = UI.CONTENT_H
  local left = UI.Panel(content, LEFT_W, H, 0, 0)
  UI.Heading(left, "Recruitment ad", 10, -6)
  T.count = UI.Text(left, { x = LEFT_W - 110, y = -8, w = 100, h = 14, justify = "RIGHT", color = COLOR.dim })
  T.ad = UI.Input(left, LEFT_W - 20, 22, { max = 255, onChange = function(_, text)
    T.count:SetText(format("%d/255", #text))
  end })
  T.ad:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -28)
  local long = UI.Button(left, "Long ad", 80, 20, function()
    UI.SetInput(T.ad, C.DEFAULT_AD)
    T.count:SetText(format("%d/255", #C.DEFAULT_AD))
  end)
  long:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -56)
  local short = UI.Button(left, "Short ad", 80, 20, function()
    UI.SetInput(T.ad, C.SHORT_AD)
    T.count:SetText(format("%d/255", #C.SHORT_AD))
  end)
  short:SetPoint("TOPLEFT", left, "TOPLEFT", 94, -56)
  T.channel = UI.Cycle(left, 160, 20, channelNumbers(), channelLabel)
  T.channel:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -84)
  T.post = UI.Button(left, "Post ad", 90, 22, function()
    UI.PostAd(T.ad:GetText(), UI.CycleGet(T.channel))
  end)
  T.post:SetPoint("TOPLEFT", left, "TOPLEFT", 176, -83)
  T.wait = UI.Text(left, { x = 272, y = -88, w = 150, h = 14, color = COLOR.dim })
  local tip = UI.Text(left, { x = 10, y = -112, w = LEFT_W - 20, h = 28, color = COLOR.dim })
  tip:SetWordWrap(true)
  tip:SetText("Post in a capital city. The number is the one /chatlist shows. One ad every 15 minutes keeps us from being reported.")

  UI.Heading(left, "Discord invite (click, Ctrl+C)", 10, -150, LEFT_W - 20)
  T.discord = UI.CommandBox(left, LEFT_W - 20, 20)
  T.discord:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -170)

  UI.Heading(left, "Whisper for good players", 10, -204, LEFT_W - 20)
  T.whisper = UI.Input(left, LEFT_W - 20, 22, { max = 255 })
  T.whisper:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -224)
  local save = UI.Button(left, "Save whisper", 100, 20, function()
    UI.SaveWhisper(T.whisper:GetText())
  end)
  save:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -252)
  local reset = UI.Button(left, "Default", 70, 20, function()
    UI.SetInput(T.whisper, C.RECRUIT_WHISPER)
  end)
  reset:SetPoint("TOPLEFT", left, "TOPLEFT", 114, -252)
  local how = UI.Text(left, { x = 10, y = -284, w = LEFT_W - 20, h = 140, color = COLOR.dim })
  how:SetWordWrap(true)
  how:SetJustifyV("TOP")
  how:SetText("Met someone good? Target them and press Add my target on the right. Whisper sends the text above "
    .. "and marks them whispered. When they say yes, copy the /ginvite line under the list and paste it in chat: "
    .. "the game only takes guild invites typed or from its own menus (right-click their name > Guild Invite).\n\n"
    .. "Your list and ad are yours only; they are not shared with the guild.")

  local right = UI.Panel(content, RIGHT_W, H, LEFT_W + 12, 0)
  T.head = UI.Heading(right, "Players you met", 10, -6, RIGHT_W - 20)
  local function addTarget()
    if UI.AddTarget(T.note:GetText()) then
      UI.SetInput(T.note, "")
    end
  end
  local add = UI.Button(right, "Add my target", 110, 20, addTarget)
  add.ekTip = "Target a player you liked first. Enter in the note box does the same."
  add:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -28)
  T.note = UI.Input(right, RIGHT_W - 140, 20, { max = 60, placeholder = "note, e.g. great tank in WC", onEnter = addTarget })
  T.note:SetPoint("TOPLEFT", right, "TOPLEFT", 126, -28)
  UI.Columns(right, -56, { { 12, "Name" }, { 112, "Lvl" }, { 142, "Status" }, { 212, "Note" } })
  T.list = UI.List(right, {
    x = 8, y = -70, width = RIGHT_W - 16, rows = 13, rowH = ROW_H,
    onClick = function(_, item)
      UI.state.prospect = item.name
      UI.Refresh()
    end,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -5, w = 100, h = 14 })
      row.level = UI.Text(row, { x = 104, y = -5, w = 28, h = 14, color = COLOR.dim })
      row.status = UI.Button(row, "", 64, 18, function(self)
        local item = self:GetParent().item
        if item then
          ns.Recruit.NextStatus(UI.Cur().gdb.mine, item.name)
          UI.Refresh()
        end
      end)
      row.status:SetPoint("TOPLEFT", row, "TOPLEFT", 134, -3)
      row.status.ekTip = "Click to move on: new > whispered > invited > joined > declined"
      row.note = UI.Text(row, { x = 204, y = -5, w = 76, h = 14, color = COLOR.dim })
      row.w = UI.Button(row, "Whisper", 56, 18, function(self)
        local item = self:GetParent().item
        if item then
          UI.WhisperProspect(item.name)
        end
      end)
      row.w:SetPoint("TOPRIGHT", row, "TOPRIGHT", -48, -3)
      row.x = UI.Button(row, "Drop", 44, 18, function(self)
        local item = self:GetParent().item
        if item then
          UI.Confirm(self, item.name, function()
            UI.DropProspect(item.name)
          end)
        end
      end)
      row.x.ekTip = "Take this player off your list (asks first, then you can undo)"
      row.x:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -3)
      row:SetScript("OnEnter", function(self)
        local p = self.item
        if p and GameTooltip then
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText(p.name, 1, 0.82, 0.3)
          GameTooltip:AddLine(format("Level %s, %s, added %s", tostring(p.level or "?"), p.status, date("%d %b", p.t)), 0.8, 0.8, 0.8)
          if p.note and p.note ~= "" then
            GameTooltip:AddLine(p.note, 1, 1, 1, true)
          end
          GameTooltip:Show()
        end
      end)
      row:SetScript("OnLeave", function()
        if GameTooltip then
          GameTooltip:Hide()
        end
      end)
    end,
    set = function(row, p)
      UI.KeepArmed(row.x, p.name)
      row.name:SetText(UI.NameText(p.name, p))
      row.level:SetText(p.level and p.level > 0 and tostring(p.level) or "")
      UI.SetLabel(row.status, p.status)
      UI.SetActive(row.status, p.status == "joined")
      row.note:SetText(p.note or "")
      row.ekHL:SetShown(p.name == UI.state.prospect)
    end,
  })
  T.empty = UI.Text(right, { x = 12, y = -78, w = RIGHT_W - 24, h = 30, color = COLOR.dim })
  T.empty:SetWordWrap(true)
  T.art = UI.Art(right, "empty-recruit", 180, -112)
  local y = -70 - 13 * ROW_H - 8
  T.invHead = UI.Heading(right, "Invite (click, Ctrl+C, paste in chat)", 10, y, RIGHT_W - 20)
  T.invite = UI.CommandBox(right, RIGHT_W - 20, 20)
  T.invite:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y - 20)
end

----------------------------------------------------------------------------------------------
-- Refresh
----------------------------------------------------------------------------------------------

local function refresh(ctx, T)
  local mine = ctx.gdb.mine
  if not T.ad.ekFocused and T.ad:GetText() == "" then
    UI.SetInput(T.ad, ns.Recruit.AdText(mine))
  end
  T.count:SetText(format("%d/255", #(T.ad:GetText() or "")))
  if not T.whisper.ekFocused and T.whisper:GetText() == "" then
    UI.SetInput(T.whisper, ns.Recruit.WhisperText(mine))
  end
  local wait = ns.Recruit.AdWait(mine, ctx.now)
  UI.SetEnabled(T.post, wait == 0, "Wait for the cooldown")
  T.wait:SetText(wait > 0 and format("next ad in %d:%02d", math.floor(wait / 60), wait % 60) or "ready")
  T.discord:SetCommand(ctx.info.discord)

  local list = ns.Recruit.List(mine)
  T.list:SetData(list)
  local n = ns.Recruit.Counts(mine)
  T.head:SetText(format("Players you met (%d, %d joined)", #list, n.joined or 0))
  T.art:SetShown(#list == 0)
  T.empty:SetText(#list == 0 and "Nobody yet. Target a player you liked and press Add my target." or "")
  local sel = UI.state.prospect and mine.prospects[UI.state.prospect]
  if not sel and list[1] then
    sel = list[1]
    UI.state.prospect = sel.name
  end
  T.invite:SetCommand(sel and ns.Recruit.InviteCommand(sel.name) or "")
  T.invHead:SetText(sel and format("Invite %s (click, Ctrl+C, paste in chat)", sel.name) or "Invite (pick a player above)")
end

UI.RegisterTab("recruit", "Recruit", { build = build, refresh = refresh })
