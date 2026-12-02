local _, ns = ...
local C, U, Store = ns.C, ns.U, ns.Store

-- Crafters: when a member opens a profession window, its recipe names are read and shared as one
-- "craft" record per player and profession. The directory is searched by recipe name.
-- Which profession API the Forever client has is unverified, so all three are feature-detected.
local Crafters = {}
ns.Crafters = Crafters

--- Classic trade skills (everything but Enchanting in Era): GetTradeSkillLine / GetTradeSkillInfo.
function Crafters.ScanTradeClassic()
  if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo) then
    return nil
  end
  local prof, rank, maxRank = GetTradeSkillLine()
  if not prof or prof == "" or prof == "UNKNOWN" then
    return nil
  end
  local recipes = {}
  for i = 1, GetNumTradeSkills() or 0 do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind ~= "header" and kind ~= "subheader" then
      recipes[#recipes + 1] = name
    end
  end
  return { prof = prof, rank = rank or 0, maxRank = maxRank or 0, recipes = recipes }
end

--- Classic craft window (Enchanting in Era): GetCraftDisplaySkillLine / GetCraftInfo.
function Crafters.ScanCraftClassic()
  if not (GetCraftDisplaySkillLine and GetNumCrafts and GetCraftInfo) then
    return nil
  end
  local prof, rank, maxRank = GetCraftDisplaySkillLine()
  if not prof or prof == "" then
    return nil
  end
  local recipes = {}
  for i = 1, GetNumCrafts() or 0 do
    local name, _, kind = GetCraftInfo(i)
    if name and kind ~= "header" then
      recipes[#recipes + 1] = name
    end
  end
  return { prof = prof, rank = rank or 0, maxRank = maxRank or 0, recipes = recipes }
end

--- Retail-style client: C_TradeSkillUI. Skips other people's linked or guild windows.
function Crafters.ScanModern()
  local T = C_TradeSkillUI
  if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then
    return nil
  end
  if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
    or (T.IsNPCCrafting and T.IsNPCCrafting()) then
    return nil
  end
  local info = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo() or nil
  if type(info) ~= "table" or not info.professionName or info.professionName == "" then
    return nil
  end
  local recipes = {}
  for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
    local r = T.GetRecipeInfo(id)
    if r and r.learned and r.name then
      recipes[#recipes + 1] = r.name
    end
  end
  return { prof = info.professionName, rank = info.skillLevel or 0, maxRank = info.maxSkillLevel or 0, recipes = recipes }
end

--- Tidy a scan: unique names, sorted, cleaned, capped. nil when it holds no recipe.
function Crafters.Normalize(scan)
  if not scan or type(scan.recipes) ~= "table" then
    return nil
  end
  local seen, list = {}, {}
  for _, name in ipairs(scan.recipes) do
    name = U.Clean(name, 60)
    if name ~= "" and not seen[name] then
      seen[name] = true
      list[#list + 1] = name
    end
  end
  if #list == 0 then
    return nil
  end
  table.sort(list)
  while #list > C.MAX_RECIPES do
    list[#list] = nil
  end
  return { prof = U.Clean(scan.prof, 40), rank = scan.rank, maxRank = scan.maxRank, recipes = list }
end

--- The record to share for a scan, or nil when nothing changed since `old`.
function Crafters.Record(by, scan, old, now)
  scan = Crafters.Normalize(scan)
  if not scan then
    return nil
  end
  local id = "craft:" .. by .. ":" .. scan.prof
  if old and not old.del and old.rank == scan.rank and old.maxRank == scan.maxRank
    and table.concat(old.recipes, "\n") == table.concat(scan.recipes, "\n") and old.exp - now > 30 * C.DAY then
    return nil
  end
  return Store.New("craft", by, scan, now, id)
end

--- All professions anyone shared, sorted.
function Crafters.Professions(gdb, now)
  local seen, out = {}, {}
  for _, r in ipairs(Store.List(gdb, "craft", now)) do
    if not seen[r.prof] then
      seen[r.prof] = true
      out[#out + 1] = r.prof
    end
  end
  table.sort(out)
  return out
end

--- Recipes matching `query` (substring, any case) in profession `prof` (or all), each with its
--- crafters: { recipe, prof, crafters = { {name, rank} } }. At most `limit` rows, by recipe name.
function Crafters.Search(gdb, now, query, prof, limit)
  query = U.Trim(query):lower()
  local rows, index = {}, {}
  for _, r in ipairs(Store.List(gdb, "craft", now)) do
    if not prof or prof == "" or r.prof == prof then
      for _, name in ipairs(r.recipes) do
        if query == "" or name:lower():find(query, 1, true) then
          local key = r.prof .. "\n" .. name
          local row = index[key]
          if not row then
            row = { recipe = name, prof = r.prof, crafters = {} }
            index[key] = row
            rows[#rows + 1] = row
          end
          row.crafters[#row.crafters + 1] = { name = r.by, rank = r.rank }
        end
      end
    end
  end
  table.sort(rows, function(a, b)
    if a.recipe ~= b.recipe then
      return a.recipe < b.recipe
    end
    return a.prof < b.prof
  end)
  for _, row in ipairs(rows) do
    table.sort(row.crafters, function(a, b)
      return a.name < b.name
    end)
  end
  limit = limit or 300
  local total = #rows
  while #rows > limit do
    rows[#rows] = nil
  end
  return rows, total
end
