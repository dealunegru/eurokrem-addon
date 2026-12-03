local _, ns = ...
local UI, U = ns.UI, ns.U
local COLOR = UI.COLOR

-- Guild tab. Left: members with the addon version each runs. Right: message of the day, rules,
-- welcome whisper and boost price cap (officers edit), and this player's own settings.

local ROW_H = 22
local LEFT_W, RIGHT_W = 430, 434

----------------------------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------------------------

--- discord is optional: nil keeps the saved link.
function UI.SaveInfo(rules, welcome, priceCap, discord)
  local ctx = UI.Ctx()
  if not ctx.officer then
    return UI.Result(false, "Only officers can change the guild info")
  end
  local rec, err = ns.Info.Make(ctx.me, { rules = rules, welcome = welcome, priceCap = priceCap, discord = discord },
    ctx.gdb, ctx.now)
  if not rec then
    return UI.Result(false, err)
  end
  ns.App.Commit(rec)
  return UI.Result(true, "Guild info saved and shared")
end

function UI.ToggleSetting(key)
  local s = EurokremDB.settings
  s[key] = not s[key]
  if key == "showMinimap" and UI.minimap then
    UI.minimap:SetShown(s.showMinimap)
  end
  return UI.Result(true, nil)
end

----------------------------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------------------------

local function build(content, T)
  local H = UI.CONTENT_H
  local left = UI.Panel(content, LEFT_W, H, 0, 0)
  T.rosterHead = UI.Heading(left, "Members", 10, -6)
  UI.Columns(left, -24, { { 12, "Name" }, { 122, "Lvl" }, { 152, "Rank" }, { 262, "Addon" }, { 322, "Seen" } })
  T.roster = UI.List(left, {
    x = 8, y = -38, width = LEFT_W - 16, rows = 19, rowH = ROW_H,
    create = function(row)
      row.name = UI.Text(row, { x = 4, y = -4, w = 108, h = 14 })
      row.level = UI.Text(row, { x = 114, y = -4, w = 28, h = 14, color = COLOR.dim })
      row.rank = UI.Text(row, { x = 144, y = -4, w = 104, h = 14, color = COLOR.dim })
      row.ver = UI.Text(row, { x = 254, y = -4, w = 56, h = 14 })
      row.seen = UI.Text(row, { x = 314, y = -4, w = 90, h = 14, color = COLOR.dim })
    end,
    set = function(row, m)
      local cur = UI.Cur()
      row.name:SetText(m.online and UI.NameText(m.name, m) or ("|cff808080" .. m.name .. "|r"))
      row.level:SetText(tostring(m.level))
      row.rank:SetText(m.rankName or "")
      local v = cur.gdb.versions[m.name]
      if m.name == cur.me then
        v = { v = cur.version, t = cur.now }
      end
      if not v then
        row.ver:SetText("|cffe65a4dnone|r")
        row.seen:SetText("")
      else
        local newest = U.VersionCmp(v.v, cur.newest or cur.version) >= 0
        row.ver:SetText((newest and "|cff59d959" or "|cffffd04d") .. v.v .. "|r")
        row.seen:SetText(m.online and "online" or UI.Ago((cur.now - v.t) / 86400))
      end
    end,
  })

  local right = UI.Panel(content, RIGHT_W, H, LEFT_W + 12, 0)
  UI.Heading(right, "Message of the day", 10, -6)
  T.motd = UI.Text(right, { x = 10, y = -24, w = RIGHT_W - 20, h = 30 })
  T.motd:SetWordWrap(true)
  T.motd:SetJustifyV("TOP")

  UI.Heading(right, "Guild rules", 10, -60)
  T.rules = UI.Input(right, RIGHT_W - 20, 20, { max = 230 })
  T.rules:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -78)
  T.rulesText = UI.Text(right, { x = 10, y = -102, w = RIGHT_W - 20, h = 44 })
  T.rulesText:SetWordWrap(true)
  T.rulesText:SetJustifyV("TOP")

  UI.Heading(right, "Welcome whisper (%s = their name)", 10, -152, RIGHT_W - 20)
  T.welcome = UI.Input(right, RIGHT_W - 20, 20, { max = 200 })
  T.welcome:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -170)

  UI.Heading(right, "Boost price cap (gold)", 10, -200)
  T.cap = UI.Input(right, 50, 20, { numeric = true, max = 4 })
  T.cap:SetPoint("TOPLEFT", right, "TOPLEFT", 174, -198)
  local dl = UI.Text(right, { x = 234, y = -202, w = 50, h = 14, color = COLOR.dim })
  dl:SetText("Discord")
  T.discord = UI.Input(right, RIGHT_W - 296, 20, { max = 60, placeholder = "discord.gg/..." })
  T.discord:SetPoint("TOPLEFT", right, "TOPLEFT", 286, -198)
  T.save = UI.Button(right, "Save and share", 120, 22, function()
    UI.SaveInfo(T.rules:GetText(), T.welcome:GetText(), T.cap:GetText(), T.discord:GetText())
  end)
  T.save:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -228)
  T.infoBy = UI.Text(right, { x = 140, y = -232, w = RIGHT_W - 150, h = 14, color = COLOR.dim })

  UI.Heading(right, "My settings", 10, -270)
  local function toggle(key, text, y)
    local b = UI.Button(right, text, RIGHT_W - 20, 20, function()
      UI.ToggleSetting(key)
    end)
    b:SetPoint("TOPLEFT", right, "TOPLEFT", 10, y)
    b.ekKey = key
    T.toggles[#T.toggles + 1] = b
    b.ekText = text
  end
  T.toggles = {}
  toggle("notifyHelp", "Tell me when someone needs help I offer", -290)
  toggle("showMinimap", "Show the minimap button", -314)
  toggle("welcome", "Send the welcome whisper to new members (officers)", -338)

  -- text size and window size (also: drag the grip in the window's bottom-right corner)
  local ts = UI.Text(right, { x = 10, y = -370, w = 80, h = 14, color = COLOR.dim })
  ts:SetText("Text size")
  T.sizes = {}
  for i, name in ipairs(ns.C.TEXT_SIZE_ORDER) do
    local b = UI.Button(right, name, 70, 22, function()
      UI.SetTextSize(name)
    end)
    b:SetPoint("TOPLEFT", right, "TOPLEFT", 96 + (i - 1) * 74, -366)
    T.sizes[name] = b
  end
  local ws = UI.Text(right, { x = 10, y = -400, w = 80, h = 14, color = COLOR.dim })
  ws:SetText("Window")
  local smaller = UI.Button(right, "-", 26, 22, function()
    UI.SetWindowScale(UI.frame:GetScale() - 0.05)
    UI.Refresh()
  end)
  smaller.ekTip = "Smaller window"
  smaller:SetPoint("TOPLEFT", right, "TOPLEFT", 96, -396)
  T.scaleText = UI.Text(right, { x = 126, y = -400, w = 50, h = 14, justify = "CENTER", color = COLOR.gold })
  local bigger = UI.Button(right, "+", 26, 22, function()
    UI.SetWindowScale(UI.frame:GetScale() + 0.05)
    UI.Refresh()
  end)
  bigger.ekTip = "Bigger window (or drag the corner grip)"
  bigger:SetPoint("TOPLEFT", right, "TOPLEFT", 178, -396)
  local reset = UI.Button(right, "Reset position", 110, 22, function()
    UI.ResetPosition()
  end)
  reset.ekTip = "Put the window back in the middle of the screen"
  reset:SetPoint("TOPLEFT", right, "TOPLEFT", 214, -396)

  local note = UI.Text(right, { x = 10, y = -428, w = RIGHT_W - 20, h = 30, color = COLOR.dim })
  note:SetWordWrap(true)
  note:SetJustifyV("TOP")
  note:SetText("Key binding: Esc > Options > Key Bindings > AddOns > EUROKREM. /ekr help lists the slash commands.")
end

local function refresh(ctx, T)
  local list = ns.Roster.List()
  T.roster:SetData(list)
  T.rosterHead:SetText(format("Members (%d, %d online, %d with the addon)", #list, ctx.online or 0, ctx.addonUsers or 0))
  local motd = GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
  T.motd:SetText(motd ~= "" and motd or "|cff808080No message of the day.|r")

  local info = ctx.info
  T.rulesText:SetText(info.rules)
  -- fill the inputs only while nobody is typing in them
  if not T.rules.ekFocused then
    UI.SetInput(T.rules, info.rules)
  end
  if not T.welcome.ekFocused then
    UI.SetInput(T.welcome, info.welcome)
  end
  if not T.cap.ekFocused then
    UI.SetInput(T.cap, tostring(info.priceCap))
  end
  if not T.discord.ekFocused then
    UI.SetInput(T.discord, info.discord)
  end
  T.rules:SetShown(ctx.officer)
  T.rulesText:SetShown(not ctx.officer)
  T.welcome:EnableMouse(ctx.officer)
  T.cap:EnableMouse(ctx.officer)
  T.discord:EnableMouse(ctx.officer)
  UI.SetEnabled(T.save, ctx.officer, "Only officers can change the guild info")
  T.infoBy:SetText(info.by and format("Last saved %s", date("%d %b %H:%M", info.t)) or "Defaults (never saved)")

  local s = EurokremDB.settings
  for _, b in ipairs(T.toggles) do
    UI.SetLabel(b, (s[b.ekKey] and "[x] " or "[ ] ") .. b.ekText)
    UI.SetActive(b, s[b.ekKey] and true or false)
    if b.ekKey == "welcome" then
      UI.SetEnabled(b, ctx.officer, "Officers only")
    end
  end
  for name, b in pairs(T.sizes) do
    UI.SetActive(b, s.textSize == name)
  end
  T.scaleText:SetText(format("%d%%", math.floor((s.scale or 1) * 100 + 0.5)))
end

UI.RegisterTab("guild", "Guild", { build = build, refresh = refresh })
