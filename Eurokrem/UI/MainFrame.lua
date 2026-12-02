local _, ns = ...
local UI = ns.UI
local COLOR = UI.COLOR

-- The one movable window: logo title bar, guild line, close button, the update banner,
-- five bottom tabs and a status line. Tab files call UI.RegisterTab at load time; the frame
-- itself is built on the first Toggle. Actions go through ns.App (Eurokrem.lua).

local FRAME_W, FRAME_H = 900, 600
local BANNER_H = 24
UI.CONTENT_W, UI.CONTENT_H = FRAME_W - 24, FRAME_H - 106 - BANNER_H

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

function UI.SetStatus(msg, isError)
  UI.lastStatus = msg
  UI.lastStatusIsError = isError and true or false
  if UI.statusText then
    local c = isError and COLOR.red or COLOR.green
    UI.statusText:SetTextColor(c[1], c[2], c[3])
    UI.statusText:SetText(msg or "")
  end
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
  local f = UI.NewFrame("Frame", UIParent, FRAME_W, FRAME_H)
  _G.EurokremFrame = f -- named so Escape can close it
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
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
  end)
  UI.Backdrop(f, COLOR.bg, COLOR.border)
  f:Hide()
  UI.frame = f
  if UISpecialFrames and not tContains(UISpecialFrames, "EurokremFrame") then
    tinsert(UISpecialFrames, "EurokremFrame")
  end

  -- the EUROKREM logo (Media/logo.tga, 512x128 with the wordmark centred) in the title bar
  local logo = f:CreateTexture(nil, "ARTWORK")
  logo:SetTexture("Interface\\AddOns\\Eurokrem\\Media\\logo")
  logo:SetSize(160, 40)
  logo:SetPoint("TOPLEFT", f, "TOPLEFT", 2, 0)
  UI.logo = logo
  UI.guildText = UI.Text(f, { x = 168, y = -16, w = 600, h = 14, color = COLOR.dim })
  UI.closeButton = UI.Button(f, "X", 24, 20, function()
    f:Hide()
  end)
  UI.closeButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)

  -- update banner: shown only when a guildie runs a newer version
  local banner = UI.NewFrame("Frame", f, FRAME_W - 24, BANNER_H)
  banner:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -40)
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
  UI.statusText = UI.Text(f, { w = 250, h = 14, justify = "RIGHT" })
  UI.statusText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 16)

  for _, key in ipairs(UI.tabOrder) do
    local content = CreateFrame("Frame", nil, f)
    content:SetSize(UI.CONTENT_W, UI.CONTENT_H)
    content:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -44 - BANNER_H - 6)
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
