local _, ns = ...
local UI = ns.UI
local COLOR = UI.COLOR

-- Crafters tab: search the guild's recipes. Each member's recipes are shared when they open a
-- profession window; the right column lists which professions this player has shared.

local ROW_H = 22
local LIST_W, SIDE_W = 620, 244
local ROWS = 17

local function build(content, T)
  local H = UI.CONTENT_H - 28
  T.search = UI.Input(content, 240, 20, { placeholder = "Search a recipe, e.g. Mooncloth", onChange = function()
    UI.Refresh()
  end })
  T.search:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -2)
  T.prof = UI.Dropdown(content, 170, 20, function()
    UI.Refresh()
  end)
  UI.DropdownItems(T.prof, { { value = "", text = "All professions" } })
  T.prof:SetPoint("TOPLEFT", content, "TOPLEFT", 248, -2)
  T.count = UI.Text(content, { x = 426, y = -5, w = 200, h = 14, color = COLOR.dim })

  local list = UI.Panel(content, LIST_W, H, 0, -28)
  UI.Columns(list, -8, { { 12, "Recipe" }, { 232, "Profession" }, { 342, "Crafters (online first)" } })
  T.list = UI.List(list, {
    x = 8, y = -24, width = LIST_W - 16, rows = ROWS, rowH = ROW_H,
    create = function(row)
      row.recipe = UI.Text(row, { x = 4, y = -4, w = 216, h = 14, color = COLOR.item })
      row.prof = UI.Text(row, { x = 224, y = -4, w = 104, h = 14, color = COLOR.dim })
      row.who = UI.Text(row, { x = 334, y = -4, w = 190, h = 14 })
      row.w = UI.Button(row, "Whisper", 60, 18, function(self)
        local item = self:GetParent().item
        if item and self.ekTarget then
          ns.App.Whisper(self.ekTarget, "Can you craft " .. item.recipe .. " for me?")
        end
      end)
      row.w:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -2)
      -- the row shows four crafters at most; hovering lists them all with their skill
      row:SetScript("OnEnter", function(self)
        local item = self.item
        if not (item and GameTooltip) then
          return
        end
        local cur = UI.Cur()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(item.recipe, COLOR.item[1], COLOR.item[2], COLOR.item[3])
        GameTooltip:AddLine(item.prof, 0.8, 0.8, 0.8)
        for _, c in ipairs(item.crafters) do
          local online = cur.isOnline(c.name)
          GameTooltip:AddDoubleLine(c.name, (online and "online, " or "") .. "skill " .. tostring(c.rank or "?"),
            1, 1, 1, online and 0.4 or 0.6, online and 0.9 or 0.6, online and 0.4 or 0.6)
        end
        GameTooltip:Show()
      end)
      row:SetScript("OnLeave", function()
        if GameTooltip then
          GameTooltip:Hide()
        end
      end)
    end,
    set = function(row, r)
      local cur = UI.Cur()
      table.sort(r.crafters, function(a, b)
        local oa, ob = cur.isOnline(a.name), cur.isOnline(b.name)
        if oa ~= ob then
          return oa
        end
        return a.name < b.name
      end)
      local names = {}
      for i, c in ipairs(r.crafters) do
        if i > 4 then
          names[#names + 1] = format("+%d", #r.crafters - 4)
          break
        end
        local online = cur.isOnline(c.name)
        names[#names + 1] = online and UI.NameText(c.name, cur.member(c.name)) or ("|cff808080" .. c.name .. "|r")
      end
      row.recipe:SetText(r.recipe)
      row.prof:SetText(r.prof)
      row.who:SetText(table.concat(names, ", "))
      local first = r.crafters[1]
      row.w.ekTarget = first and cur.isOnline(first.name) and first.name ~= cur.me and first.name or nil
      UI.SetEnabled(row.w, row.w.ekTarget ~= nil, "No other crafter of this is online")
    end,
  })
  T.empty = UI.Text(list, { x = 12, y = -30, w = LIST_W - 24, h = 30, color = COLOR.dim })
  T.empty:SetWordWrap(true)
  T.art = UI.Art(list, "empty-crafters", 200, -76)

  local side = UI.Panel(content, SIDE_W, H, LIST_W + 12, -28)
  UI.Heading(side, "Your shared professions", 10, -6)
  T.mine = UI.Text(side, { x = 10, y = -28, w = SIDE_W - 20, h = 120 })
  T.mine:SetWordWrap(true)
  T.mine:SetJustifyV("TOP")
  local how = UI.Text(side, { x = 10, y = -160, w = SIDE_W - 20, h = 140, color = COLOR.dim })
  how:SetWordWrap(true)
  how:SetJustifyV("TOP")
  how:SetText("Open each of your profession windows once (for example press K or click the spell in your spellbook). "
    .. "The addon reads the recipe names and shares them with the guild. Open it again after you learn new recipes.\n\n"
    .. "Shared lists are kept for 60 days.")
end

local function refresh(ctx, T)
  local profs = { { value = "", text = "All professions" } }
  for _, p in ipairs(ns.Crafters.Professions(ctx.gdb, ctx.now)) do
    profs[#profs + 1] = { value = p, text = p }
  end
  UI.DropdownItems(T.prof, profs)
  local rows, total = ns.Crafters.Search(ctx.gdb, ctx.now, T.search:GetText(), UI.DropdownGet(T.prof), 300)
  T.list:SetData(rows)
  T.count:SetText(total > #rows and format("%d recipes (first %d shown)", total, #rows) or format("%d recipes", total))
  T.art:SetShown(#rows == 0)
  local anyCrafts = #ns.Store.List(ctx.gdb, "craft", ctx.now) > 0
  if not anyCrafts then
    T.empty:SetText("No recipes shared yet. Crafters: open your profession window once and your recipes show up here for everyone.")
  elseif #rows == 0 then
    T.empty:SetText("Nobody in the guild has shared that recipe.")
  else
    T.empty:SetText("")
  end
  local lines = {}
  for _, r in ipairs(ns.Store.List(ctx.gdb, "craft", ctx.now, function(r)
    return r.by == ctx.me
  end)) do
    lines[#lines + 1] = format("%s %d/%d: %d recipes, %s", r.prof, r.rank, r.maxRank, #r.recipes, date("%d %b", r.t))
  end
  table.sort(lines)
  T.mine:SetText(#lines > 0 and table.concat(lines, "\n") or "None yet.")
end

UI.RegisterTab("crafters", "Crafters", { build = build, refresh = refresh })
