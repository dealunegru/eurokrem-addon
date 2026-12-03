local _, ns = ...

-- Small widget toolkit for the EUROKREM window (taken from Guild Ledger). Original art only: flat colours drawn with
-- the game's built-in white texture, and the stock fonts. Every method used on a frame is one the
-- client has without a template, so this file runs unchanged in the headless stub.
local UI = ns.UI or {}
ns.UI = UI

local floor = math.floor

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE

-- Horde palette: iron-dark panels, blood red edges and active states, gold text. Panels and rows
-- are a little see-through so the window's leather background shows behind them.
UI.COLOR = {
  bg = { 0.06, 0.045, 0.04, 0.97 },
  panel = { 0.095, 0.07, 0.06, 0.82 },
  border = { 0.58, 0.12, 0.09, 1 },
  gold = { 1, 0.82, 0.30 },
  text = { 0.90, 0.86, 0.76 },
  dim = { 0.62, 0.58, 0.50 },
  green = { 0.35, 0.85, 0.35 },
  red = { 0.90, 0.35, 0.30 },
  btn = { 0.20, 0.13, 0.09, 1 },
  btnOn = { 0.50, 0.11, 0.08, 1 },
  btnOff = { 0.13, 0.11, 0.08, 1 },
  row = { 0.115, 0.085, 0.07, 0.78 },
  rowAlt = { 0.09, 0.065, 0.055, 0.68 },
  sel = { 0.55, 0.12, 0.08, 0.55 },
  bar = { 0.75, 0.58, 0.18, 1 },
  ok = { 0.30, 0.62, 0.30, 1 },
  empty = { 0.16, 0.10, 0.08, 1 },
  banner = { 0.22, 0.13, 0.03, 1 }, -- update banner: dark amber, so it stands out from the red
  bannerEdge = { 0.85, 0.62, 0.18, 1 },
  blue = { 1, 0.84, 0.45 }, -- banner text and topic labels (amber in the Horde palette)
  item = { 0.12, 1, 0 }, -- uncommon item green, for recipe names
}
local COLOR = UI.COLOR

function UI.Fill(tex, c)
  tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
end

--- Create a frame; with the BackdropTemplate mixin when the client has one.
function UI.NewFrame(kind, parent, w, h)
  local f = CreateFrame(kind, nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if w then
    f:SetSize(w, h)
  end
  return f
end

--- Flat background and 1px border: a backdrop when the frame can have one, else a plain texture.
function UI.Backdrop(frame, bg, edge)
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    local e = edge or COLOR.border
    frame:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
  else
    local t = frame:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(frame)
    UI.Fill(t, bg)
  end
end

function UI.Panel(parent, w, h, x, y)
  local p = UI.NewFrame("Frame", parent, w, h)
  p:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, y or 0)
  UI.Backdrop(p, COLOR.panel, { 0.30, 0.24, 0.10, 1 })
  return p
end

--- A font string. opts: font (object name), w, h, justify, color, x, y, point (default TOPLEFT).
function UI.Text(parent, opts)
  opts = opts or {}
  local fs = parent:CreateFontString(nil, "OVERLAY", opts.font or "GameFontHighlightSmall")
  if opts.w then
    fs:SetWidth(opts.w)
  end
  if opts.h then
    fs:SetHeight(opts.h)
  end
  fs:SetJustifyH(opts.justify or "LEFT")
  if opts.h and fs.SetWordWrap then
    fs:SetWordWrap(false)
  end
  local c = opts.color or COLOR.text
  fs:SetTextColor(c[1], c[2], c[3])
  if opts.x then
    fs:SetPoint(opts.point or "TOPLEFT", parent, opts.point or "TOPLEFT", opts.x, opts.y or 0)
  end
  return fs
end

----------------------------------------------------------------------------------------------
-- Text helpers
----------------------------------------------------------------------------------------------

--- r, g, b for a class file name ("WARRIOR"); plain text colour when unknown.
function UI.ClassColor(classFile)
  local t = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[classFile]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile])
  if type(t) == "table" and t.r then
    return t.r, t.g, t.b
  end
  return COLOR.text[1], COLOR.text[2], COLOR.text[3]
end

function UI.Colored(str, r, g, b)
  return format("|cff%02x%02x%02x%s|r", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5), str)
end

--- A name in its class colour; rec is any table with classFile (a roster record), or nil.
function UI.NameText(name, rec)
  if rec and rec.classFile and rec.classFile ~= "" then
    return UI.Colored(name, UI.ClassColor(rec.classFile))
  end
  return name
end

--- "8 d ago", "5 h ago", "<1 h ago" from a number of days.
function UI.Ago(days)
  days = days or 0
  if days < 1 then
    local h = floor(days * 24)
    return h < 1 and "<1 h ago" or (h .. " h ago")
  end
  return floor(days) .. " d ago"
end

----------------------------------------------------------------------------------------------
-- Buttons
----------------------------------------------------------------------------------------------

local function paintButton(b)
  local c = COLOR.btn
  if not b.ekEnabled then
    c = COLOR.btnOff
  elseif b.ekActive then
    c = COLOR.btnOn
  end
  UI.Fill(b.ekBg, c)
  local t = COLOR.text
  if not b.ekEnabled then
    t = COLOR.dim
  elseif b.ekActive then
    t = COLOR.gold
  end
  b.ekLabel:SetTextColor(t[1], t[2], t[3])
end

--- A flat text button. The click handler never runs while the button is disabled.
function UI.Button(parent, label, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.ekBg = b:CreateTexture(nil, "BACKGROUND")
  b.ekBg:SetAllPoints(b)
  b.ekLabel = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.ekLabel:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.ekLabel:SetText(label)
  b:EnableMouse(true)
  b:RegisterForClicks("LeftButtonUp")
  local hl = b:CreateTexture(nil, "HIGHLIGHT") -- shown by the client while the mouse is over the button
  hl:SetAllPoints(b)
  hl:SetColorTexture(1, 1, 1, 0.12)
  b.ekEnabled = true
  b.ekActive = false
  b.ekOnClick = onClick
  b:SetScript("OnClick", function(self, ...)
    if self.ekEnabled and self.ekOnClick then
      self.ekOnClick(self, ...)
    end
  end)
  b:SetScript("OnEnter", function(self)
    if not self.ekEnabled and self.ekReason and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.ekReason)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  paintButton(b)
  return b
end

function UI.SetLabel(b, label)
  b.ekLabel:SetText(label)
end

function UI.SetActive(b, on)
  b.ekActive = on and true or false
  paintButton(b)
end

--- Enable or disable; a disabled button keeps `reason` for its tooltip and for tests.
function UI.SetEnabled(b, enabled, reason)
  b.ekEnabled = enabled and true or false
  b.ekReason = (not enabled) and (reason or "Not available") or nil
  paintButton(b)
end

----------------------------------------------------------------------------------------------
-- Command box: read-only text the officer copies with Ctrl+C
----------------------------------------------------------------------------------------------

function UI.CommandBox(parent, w, h)
  local box = CreateFrame("EditBox", nil, parent)
  box:SetSize(w, h or 18)
  if GameFontHighlightSmall then
    box:SetFontObject(GameFontHighlightSmall)
  elseif STANDARD_TEXT_FONT then
    box:SetFont(STANDARD_TEXT_FONT, 11, "")
  end
  box:SetAutoFocus(false)
  box:SetTextInsets(4, 4, 0, 0)
  UI.Backdrop(box, { 0.04, 0.05, 0.07, 1 }, { 0.20, 0.30, 0.40, 1 })
  box.ekText = ""
  function box.SetCommand(self, command)
    self.ekText = command or ""
    self:SetText(self.ekText)
    self:SetCursorPosition(0)
  end
  box:SetScript("OnEditFocusGained", function(self)
    self:HighlightText()
  end)
  box:SetScript("OnMouseUp", function(self)
    self:SetFocus()
    self:HighlightText()
  end)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  -- read-only: any edit is put back
  box:SetScript("OnTextChanged", function(self)
    if self:GetText() ~= self.ekText then
      self:SetText(self.ekText)
      self:HighlightText()
    end
  end)
  return box
end

----------------------------------------------------------------------------------------------
-- Bar
----------------------------------------------------------------------------------------------

function UI.Bar(parent, w, h, color)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(w, h)
  bar.ekBack = bar:CreateTexture(nil, "BACKGROUND")
  bar.ekBack:SetAllPoints(bar)
  UI.Fill(bar.ekBack, { 0.04, 0.035, 0.03, 1 })
  bar.ekFill = bar:CreateTexture(nil, "ARTWORK")
  bar.ekFill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
  bar.ekFill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
  UI.Fill(bar.ekFill, color or COLOR.bar)
  bar.ekW = w
  return bar
end

function UI.SetBar(bar, fraction)
  fraction = math.max(0, math.min(1, fraction or 0))
  bar.ekFraction = fraction
  if fraction <= 0 then
    bar.ekFill:Hide()
  else
    bar.ekFill:SetWidth(math.max(1, floor(bar.ekW * fraction)))
    bar.ekFill:Show()
  end
end

----------------------------------------------------------------------------------------------
-- Scrolling list over a fixed pool of row frames
----------------------------------------------------------------------------------------------

local List = {}
List.__index = List

function List:MaxOffset()
  return math.max(0, #self.data - self.nrows)
end

--- Show items offset+1 .. offset+nrows in the pooled rows; the rest of the pool is hidden.
function List:Update()
  for i = 1, self.nrows do
    local row = self.rows[i]
    local item = self.data[self.offset + i]
    if item then
      row.item = item
      row.ekIndex = self.offset + i
      row:Show()
      self.set(row, item, self.offset + i)
    else
      row.item = nil
      row.ekIndex = nil
      row:Hide()
    end
  end
  local max = self:MaxOffset()
  self.syncing = true
  self.slider:SetMinMaxValues(0, max)
  self.slider:SetValue(self.offset)
  self.syncing = false
  self.slider:SetShown(max > 0)
end

function List:SetOffset(n)
  n = math.max(0, math.min(self:MaxOffset(), floor(n or 0)))
  if n ~= self.offset then
    self.offset = n
    self:Update()
  end
end

function List:SetData(items)
  self.data = items or {}
  if self.offset > self:MaxOffset() then
    self.offset = self:MaxOffset()
  end
  self:Update()
end

--- Scroll just far enough for item `index` to be in the pool.
function List:ScrollTo(index)
  if index <= self.offset then
    self:SetOffset(index - 1)
  elseif index > self.offset + self.nrows then
    self:SetOffset(index - self.nrows)
  end
end

--- The pooled row currently showing item `index`, or nil.
function List:RowFor(index)
  local i = index - self.offset
  if i >= 1 and i <= self.nrows then
    return self.rows[i]
  end
  return nil
end

--- opts: x, y (TOPLEFT of parent), width, rows, rowH, create(row, i), set(row, item, index),
--- onClick(row, item) for clickable rows. The pool is created once and reused for any data size.
function UI.List(parent, opts)
  local list = setmetatable({ data = {}, offset = 0, nrows = opts.rows, set = opts.set, rows = {} }, List)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(opts.width, opts.rows * opts.rowH)
  holder:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x or 0, opts.y or 0)
  holder:EnableMouseWheel(true)
  local function wheel(_, delta)
    list:SetOffset(list.offset - delta * 3)
  end
  holder:SetScript("OnMouseWheel", wheel)
  list.holder = holder

  local slider = CreateFrame("Slider", nil, holder)
  slider:SetSize(10, opts.rows * opts.rowH)
  slider:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
  slider:SetOrientation("VERTICAL")
  slider:SetMinMaxValues(0, 0)
  slider:SetValueStep(1)
  if slider.SetObeyStepOnDrag then
    slider:SetObeyStepOnDrag(true)
  end
  local thumb = slider:CreateTexture(nil, "OVERLAY")
  thumb:SetSize(10, 28)
  thumb:SetColorTexture(COLOR.bar[1], COLOR.bar[2], COLOR.bar[3], 0.9)
  slider:SetThumbTexture(thumb)
  local track = slider:CreateTexture(nil, "BACKGROUND")
  track:SetAllPoints(slider)
  track:SetColorTexture(0, 0, 0, 0.35)
  slider:SetScript("OnValueChanged", function(_, value)
    if not list.syncing then
      list:SetOffset(value)
    end
  end)
  list.slider = slider

  for i = 1, opts.rows do
    local row = CreateFrame("Button", nil, holder)
    row:SetSize(opts.width - 14, opts.rowH)
    row:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * opts.rowH)
    row.ekBg = row:CreateTexture(nil, "BACKGROUND")
    row.ekBg:SetAllPoints(row)
    UI.Fill(row.ekBg, i % 2 == 1 and COLOR.row or COLOR.rowAlt)
    row.ekHL = row:CreateTexture(nil, "BORDER")
    row.ekHL:SetAllPoints(row)
    UI.Fill(row.ekHL, COLOR.sel)
    row.ekHL:Hide()
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", wheel)
    if opts.onClick then
      row:RegisterForClicks("LeftButtonUp")
      row:SetScript("OnClick", function(self)
        if self.item then
          opts.onClick(self, self.item)
        end
      end)
    end
    if opts.create then
      opts.create(row, i)
    end
    row:Hide()
    list.rows[i] = row
  end
  return list
end

----------------------------------------------------------------------------------------------
-- Text input
----------------------------------------------------------------------------------------------

--- A one-line text box. opts: max (letters), placeholder, numeric, onEnter(box), onChange(box, text).
function UI.Input(parent, w, h, opts)
  opts = opts or {}
  local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  box:SetSize(w, h or 20)
  if GameFontHighlightSmall then
    box:SetFontObject(GameFontHighlightSmall)
  elseif STANDARD_TEXT_FONT then
    box:SetFont(STANDARD_TEXT_FONT, 11, "")
  end
  box:SetAutoFocus(false)
  box:SetTextInsets(5, 5, 0, 0)
  box:SetMaxLetters(opts.max or 120)
  if opts.numeric then
    box:SetNumeric(true)
  end
  UI.Backdrop(box, { 0.035, 0.03, 0.025, 1 }, { 0.40, 0.31, 0.12, 1 })
  local hint = UI.Text(box, { w = w - 10, h = h or 20, color = COLOR.dim })
  hint:SetPoint("LEFT", box, "LEFT", 5, 0)
  hint:SetText(opts.placeholder or "")
  box.ekHint = hint
  local function paintHint(self)
    self.ekHint:SetShown((self:GetText() or "") == "" and not self.ekFocused)
  end
  box:SetScript("OnEditFocusGained", function(self)
    self.ekFocused = true
    paintHint(self)
  end)
  box:SetScript("OnEditFocusLost", function(self)
    self.ekFocused = false
    paintHint(self)
  end)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  box:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if opts.onEnter then
      opts.onEnter(self)
    end
  end)
  box:SetScript("OnTextChanged", function(self, userInput)
    paintHint(self)
    if userInput and opts.onChange then
      opts.onChange(self, self:GetText() or "")
    end
  end)
  return box
end

--- Set an input's text from code (the placeholder follows).
function UI.SetInput(box, text)
  box:SetText(text or "")
  box.ekHint:SetShown((text or "") == "" and not box.ekFocused)
end

----------------------------------------------------------------------------------------------
-- Cycle button: left click steps forward through a list of values, right click back
----------------------------------------------------------------------------------------------

--- values: a list; label(value) -> text (default tostring). onChange(value) after each step.
function UI.Cycle(parent, w, h, values, label, onChange)
  local b = UI.Button(parent, "", w, h)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.ekValues = values
  b.ekPos = 1
  b.ekLabelFn = label or tostring
  b.ekOnClick = function(self, mouse)
    local n = #self.ekValues
    if n == 0 then
      return
    end
    local step = mouse == "RightButton" and -1 or 1
    self.ekPos = ((self.ekPos - 1 + step) % n) + 1
    UI.CyclePaint(self)
    if onChange then
      onChange(self.ekValues[self.ekPos])
    end
  end
  UI.CyclePaint(b)
  return b
end

function UI.CyclePaint(b)
  local v = b.ekValues[b.ekPos]
  UI.SetLabel(b, v == nil and "-" or (b.ekLabelFn(v) .. " >"))
end

function UI.CycleGet(b)
  return b.ekValues[b.ekPos]
end

--- Select `value` (the first entry when it is not in the list).
function UI.CycleSet(b, value)
  b.ekPos = 1
  for i, v in ipairs(b.ekValues) do
    if v == value then
      b.ekPos = i
    end
  end
  UI.CyclePaint(b)
end

--- New values, keeping the current one when it is still there.
function UI.CycleValues(b, values)
  local cur = UI.CycleGet(b)
  b.ekValues = values
  UI.CycleSet(b, cur)
end

--- A gold section heading inside a panel.
function UI.Heading(parent, text, x, y, w)
  local fs = UI.Text(parent, { font = "GameFontNormal", x = x or 10, y = y or -8, w = w or 300, h = 16, color = COLOR.gold })
  fs:SetText(text)
  return fs
end

--- Column headings: cols = { {x, text}, ... } at height y, dim small text.
function UI.Columns(parent, y, cols)
  for _, c in ipairs(cols) do
    local fs = UI.Text(parent, { x = c[1], y = y, w = c[3] or 120, h = 12, color = COLOR.dim })
    fs:SetText(c[2])
  end
end

--- An illustration from Media/ (a 256x256 TGA), centred at the top of `parent`, `y` down from its
--- top edge. Hidden until the tab shows it (for example when its list is empty).
function UI.Art(parent, name, size, y)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture("Interface\\AddOns\\Eurokrem\\Media\\" .. name)
  t:SetSize(size, size)
  t:SetPoint("TOP", parent, "TOP", 0, y)
  t:Hide()
  return t
end
