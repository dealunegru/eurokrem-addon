local _, ns = ...
local UI = ns.UI

-- A round minimap button (no library) showing the EK crest: left click opens the window, drag
-- moves it around the rim.

local RADIUS = 80
local ICON = "Interface\\AddOns\\Eurokrem\\Media\\icon"

local function place(b, angle)
  local r = math.rad(angle)
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", math.cos(r) * RADIUS, math.sin(r) * RADIUS)
end

function UI.CreateMinimapButton(settings)
  if UI.minimap or not Minimap then
    return UI.minimap
  end
  local b = CreateFrame("Button", "EurokremMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture(ICON)
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b:RegisterForClicks("LeftButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnClick", function()
    UI.Toggle()
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local scale = Minimap:GetEffectiveScale()
      local cx, cy = GetCursorPosition()
      settings.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
      place(self, settings.minimapAngle)
    end)
  end)
  b:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)
  b:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText("EUROKREM")
      GameTooltip:AddLine("Click: boosts, helpers, crafters, events", 1, 1, 1)
      GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  place(b, settings.minimapAngle or 200)
  b:SetShown(settings.showMinimap ~= false)
  UI.minimap = b
  return b
end
