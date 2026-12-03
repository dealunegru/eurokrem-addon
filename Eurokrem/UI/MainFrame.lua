local _, ns = ...
local UI = ns.UI
local COLOR = UI.COLOR

-- The one movable window: leather-and-iron background, the spiked header plate with the logo on
-- it (sticking out over the top edge like a WoW frame), guild line, close button, the update
-- banner, the bottom tabs and a status line. Tab files call UI.RegisterTab at load time; the
-- frame itself is built on the first Toggle. Actions go through ns.App (Eurokrem.lua).

local MEDIA = "Interface\\AddOns\\Eurokrem\\Media\\"
local FRAME_W, FRAME_H = 900, 640
local BANNER_H = 24
local TITLE_H = 86 -- room for the header plate's hanging cloth above the banner
UI.CONTENT_W, UI.CONTENT_H = FRAME_W - 24, FRAME_H - 106 - BANNER_H - 40
UI.MEDIA = MEDIA

UI.state = { tab = "boosts" }
UI.tabDefs = {} -- key -> { label, build(content, T), refresh(ctx, T), badge(ctx) }
UI.tabOrder = {}
UI.tabFrames = {}
UI.tabButtons = {}
UI.T = {} -- each tab's widget handles, filled by its build()

function UI.RegisterTab(key, label, def)
  def.label = label
  UI.tabDefs[key] = def
  UI.tabOrder[#UI.tabOrder + 1] = key
  UI.T[key] = {}
end

--- What every tab paints from. App.Ctx() lives in Eurokrem.lua; this is the fallback when not loaded.
function UI.Ctx()
  if ns.App and ns.App.Ctx then
    return ns.App.Ctx()
  end
  return { inGuild = false }
end

--- The context of the last repaint, for row callbacks.
function UI.Cur()
  return UI.cur or UI.Ctx()
end

--- The status line at the bottom right. An error caused by a button click also pops up in a
--- bubble right above that button, where the player is looking.
function UI.SetStatus(msg, isError)
  UI.lastStatus = msg
  UI.lastStatusIsError = isError and true or false
  if UI.statusText then
    local c = isError and COLOR.red or COLOR.green
    UI.statusText:SetTextColor(c[1], c[2], c[3])
    UI.statusText:SetText(msg or "")
  end
  if isError and msg and UI.lastClicked then
    UI.Flash(UI.lastClicked, msg)
  end
end

--- A small red bubble above `anchor` with `msg`, gone after C.FLASH_SECONDS.
function UI.Flash(anchor, msg)
  local f = UI.frame
  if not f then
    return
  end
  local bubble = UI.flash
  if not bubble then
    bubble = UI.NewFrame("Frame", f, 240, 30)
    bubble:SetFrameStrata("DIALOG")
    UI.Backdrop(bubble, COLOR.flash, COLOR.red)
    bubble.text = UI.Text(bubble, { x = 8, y = -5, w = 224, h = 30 })
    bubble.text:SetWordWrap(true)
    bubble:Hide()
    UI.flash = bubble
  end
  bubble.text:SetText(msg)
  bubble.msg = msg
  bubble:ClearAllPoints()
  bubble:SetPoint("BOTTOM", anchor, "TOP", 0, 4)
  bubble:Show()
  ns.U.Cancel(bubble.timer)
  bubble.timer = ns.U.After(ns.C.FLASH_SECONDS, function()
    bubble:Hide()
  end)
end

--- "Removed. Undo (10)": shown in place of the status line; fn puts the thing back.
function UI.ShowUndo(msg, fn)
  local bar = UI.undoBar
  if not bar then
    return
  end
  local U = ns.U
  U.Cancel(bar.timer)
  bar.fn, bar.left = fn, ns.C.UNDO_SECONDS
  bar.text:SetText(msg)
  UI.SetLabel(bar.button, format("Undo (%d)", bar.left))
  bar:Show()
  UI.statusText:Hide()
  local function tick()
    bar.left = bar.left - 1
    if bar.left <= 0 then
      UI.HideUndo()
    else
      UI.SetLabel(bar.button, format("Undo (%d)", bar.left))
      bar.timer = U.After(1, tick)
    end
  end
  bar.timer = U.After(1, tick)
end

function UI.HideUndo()
  local bar = UI.undoBar
  if bar then
    ns.U.Cancel(bar.timer)
    bar.fn = false
    bar:Hide()
    UI.statusText:Show()
  end
end

--- Window size, 80% to 140%, kept between sessions.
function UI.SetWindowScale(scale)
  local C = ns.C
  scale = math.max(C.SCALE_MIN, math.min(C.SCALE_MAX, math.floor(scale * 20 + 0.5) / 20))
  if EurokremDB and EurokremDB.settings then
    EurokremDB.settings.scale = scale
  end
  if UI.frame then
    UI.frame:SetScale(scale)
  end
  return scale
end

--- Remember where the window was dragged to.
function UI.SavePosition()
  local f = UI.frame
  if not f or not (EurokremDB and EurokremDB.settings) then
    return
  end
  local point, _, relPoint, x, y = f:GetPoint()
  if point then
    EurokremDB.settings.pos = { point, relPoint, x, y }
  end
end

function UI.ResetPosition()
  if EurokremDB and EurokremDB.settings then
    EurokremDB.settings.pos = nil
  end
  if UI.frame then
    UI.frame:ClearAllPoints()
    UI.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

function UI.SetTextSize(name)
  if not ns.C.TEXT_SIZES[name] then
    return false
  end
  if EurokremDB and EurokremDB.settings then
    EurokremDB.settings.textSize = name
  end
  UI.ApplyTextSize(name)
  UI.Refresh()
  return true
end

--- Show the outcome of an action: ok, message -> status line, and repaint.
function UI.Result(ok, msg)
  if msg then
    UI.SetStatus(msg, not ok)
  end
  UI.Refresh()
  return ok
end

function UI.SelectTab(key)
  if not UI.tabDefs[key] then
    return
  end
  UI.Create()
  UI.CloseDropdown()
  UI.state.tab = key
  for _, k in ipairs(UI.tabOrder) do
    UI.tabFrames[k]:SetShown(k == key)
    UI.SetActive(UI.tabButtons[k], k == key)
  end
  UI.Refresh()
end

function UI.Create()
  if UI.frame then
    return UI.frame
  end
  local settings = (EurokremDB and EurokremDB.settings) or {}
  UI.ApplyTextSize(settings.textSize) -- before any text is made, so every font string starts right
  local f = UI.NewFrame("Frame", UIParent, FRAME_W, FRAME_H)
  _G.EurokremFrame = f -- named so Escape can close it
  local pos = settings.pos
  if type(pos) == "table" and pos[1] then
    f:SetPoint(pos[1], UIParent, pos[2], pos[3] or 0, pos[4] or 0)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
  f:SetScale(settings.scale or 1)
  f:SetFrameStrata("HIGH")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    self:StartMoving()
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    UI.SavePosition()
  end)
  f:SetScript("OnHide", function()
    UI.CloseDropdown()
  end)
  UI.Backdrop(f, COLOR.bg, COLOR.border)
  f:Hide()
  UI.frame = f
  if UISpecialFrames and not tContains(UISpecialFrames, "EurokremFrame") then
    tinsert(UISpecialFrames, "EurokremFrame")
  end

  -- background: the 512x512 leather texture, cropped to the window's shape so it is not stretched
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  bg:SetTexture(MEDIA .. "background")
  bg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
  bg:SetTexCoord(0, 1, 0, (FRAME_H - 2) / (FRAME_W - 2))
  bg:SetVertexColor(0.9, 0.85, 0.85)
  UI.background = bg

  -- header plate (512x256) centred on the top edge, the EUROKREM logo (512x128) on its face
  local header = f:CreateTexture(nil, "ARTWORK")
  header:SetTexture(MEDIA .. "header")
  header:SetSize(320, 160)
  header:SetPoint("TOP", f, "TOP", 0, 44)
  local logo = f:CreateTexture(nil, "OVERLAY")
  logo:SetTexture(MEDIA .. "logo")
  logo:SetSize(240, 60)
  logo:SetPoint("TOP", f, "TOP", 0, 4)
  UI.header, UI.logo = header, logo
  UI.guildText = UI.Text(f, { x = 14, y = -16, w = 270, h = 14, color = COLOR.dim })
  UI.closeButton = UI.Button(f, "X", 24, 20, function()
    f:Hide()
  end)
  UI.closeButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)

  -- update banner: shown only when a guildie runs a newer version
  local banner = UI.NewFrame("Frame", f, FRAME_W - 24, BANNER_H)
  banner:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -TITLE_H)
  UI.Backdrop(banner, COLOR.banner, COLOR.bannerEdge)
  UI.bannerText = UI.Text(banner, { x = 8, y = -5, w = FRAME_W - 140, h = 14, color = COLOR.blue })
  local dismiss = UI.Button(banner, "Dismiss", 70, 18, function()
    UI.state.bannerDismissed = true
    UI.Refresh()
  end)
  dismiss:SetPoint("TOPRIGHT", banner, "TOPRIGHT", -3, -3)
  banner:Hide()
  UI.banner = banner

  local x = 12
  for _, key in ipairs(UI.tabOrder) do
    local def = UI.tabDefs[key]
    local b = UI.Button(f, def.label, 98, 26, function()
      UI.SelectTab(key)
    end)
    b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 10)
    UI.tabButtons[key] = b
    x = x + 102
  end
  -- six tabs end at x = 624; the status line takes the rest of the bottom bar
  UI.statusText = UI.Text(f, { w = 230, h = 14, justify = "RIGHT" })
  UI.statusText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 14)

  -- the Undo bar takes the status line's place for a few seconds after a removal
  local undo = CreateFrame("Frame", nil, f)
  undo:SetSize(240, 24)
  undo:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -26, 10)
  undo.text = UI.Text(undo, { w = 150, h = 14, justify = "RIGHT", color = COLOR.green })
  undo.text:SetPoint("RIGHT", undo, "RIGHT", -86, 0)
  undo.button = UI.Button(undo, "Undo", 80, 22, function()
    local fn = undo.fn
    UI.HideUndo()
    if fn then
      fn()
    end
  end)
  undo.button:SetPoint("RIGHT", undo, "RIGHT", 0, 0)
  undo.fn, undo.timer = false, false
  undo:Hide()
  UI.undoBar = undo

  -- resize grip: drag the bottom-right corner to make the whole window bigger or smaller
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function(self)
    local startX = GetCursorPosition()
    self.startX, self.startScale = startX, f:GetScale()
    self:SetScript("OnUpdate", function()
      local cx = GetCursorPosition()
      local px = (cx - self.startX) / (UIParent:GetEffectiveScale() or 1)
      UI.SetWindowScale(self.startScale * (1 + px / FRAME_W))
    end)
  end)
  grip:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    UI.SavePosition()
  end)
  UI.grip = grip

  for _, key in ipairs(UI.tabOrder) do
    local content = CreateFrame("Frame", nil, f)
    content:SetSize(UI.CONTENT_W, UI.CONTENT_H)
    content:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -TITLE_H - BANNER_H - 4)
    content:Hide()
    UI.tabFrames[key] = content
    UI.tabDefs[key].build(content, UI.T[key])
  end

  f:SetScript("OnShow", function()
    if ns.App and ns.App.OnShow then
      ns.App.OnShow()
    end
    UI.Refresh()
  end)
  UI.SetStatus(UI.lastStatus, UI.lastStatusIsError)
  for _, k in ipairs(UI.tabOrder) do
    UI.tabFrames[k]:SetShown(k == UI.state.tab)
    UI.SetActive(UI.tabButtons[k], k == UI.state.tab)
  end
  return f
end

function UI.Toggle()
  local f = UI.Create()
  if f:IsShown() then
    f:Hide()
  else
    f:Show()
  end
end

--- Repaint the open window; does nothing while it is closed or not yet built.
function UI.Refresh()
  local f = UI.frame
  if not f or not f:IsShown() then
    return
  end
  local ctx = UI.Ctx()
  UI.cur = ctx
  if ctx.inGuild then
    UI.guildText:SetText(format("<%s>  %d online  |  %d running the addon (v%s)", ctx.guildName or "?",
      ctx.online or 0, ctx.addonUsers or 0, ctx.version or "?"))
  else
    UI.guildText:SetText("Not in a guild: nothing is shared until you join one")
  end
  local outdated = ctx.newest and not UI.state.bannerDismissed
  UI.banner:SetShown(outdated and true or false)
  if outdated then
    UI.bannerText:SetText(format("New version %s is out (%s runs it). You have %s. Update with the CurseForge app, then /reload.",
      ctx.newest, ctx.newestWho or "a guildie", ctx.version or "?"))
  end
  for _, k in ipairs(UI.tabOrder) do
    local def = UI.tabDefs[k]
    local n = ctx.inGuild and def.badge and def.badge(ctx) or 0
    UI.SetLabel(UI.tabButtons[k], n > 0 and format("%s (%d)", def.label, n) or def.label)
  end
  local def = UI.tabDefs[UI.state.tab]
  if def and ctx.inGuild then
    def.refresh(ctx, UI.T[UI.state.tab])
  end
end
