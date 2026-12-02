-- EUROKREM TOC consistency check (taken from Guild Ledger).
-- Usage: lua scripts/toccheck.lua [repo root]    (default: current directory)
-- Also loadable as a module: dofile("scripts/toccheck.lua").check(root) -> problems
local lfs = require("lfs")

local M = {}

M.ADDON = "Eurokrem"
M.TOCS = {
  { file = "Eurokrem.toc", interface = "16001" }, -- WoW Forever
}
M.SAVED_VARIABLES = "EurokremDB"

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function slash(p)
  return (p:gsub("\\", "/"))
end

-- Collapse "a/b/../c" and "./" segments; returns nil if the path escapes its root.
local function normalize(p)
  local out = {}
  for part in slash(p):gmatch("[^/]+") do
    if part == ".." then
      if #out == 0 then
        return nil
      end
      out[#out] = nil
    elseif part ~= "." then
      out[#out + 1] = part
    end
  end
  return table.concat(out, "/")
end

local function dirnames(path)
  local names = {}
  local ok, iter, dir = pcall(lfs.dir, path)
  if not ok then
    return names
  end
  for name in iter, dir do
    if name ~= "." and name ~= ".." then
      names[name] = true
    end
  end
  return names
end

-- True when every path component exists with exactly this case (Windows would not tell).
local function existsExact(base, rel)
  local cur = base
  for part in rel:gmatch("[^/]+") do
    if not dirnames(cur)[part] then
      return false
    end
    cur = cur .. "/" .. part
  end
  return lfs.attributes(cur, "mode") == "file"
end

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end

local function parseToc(text)
  local meta, files = {}, {}
  for line in (text:gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
    line = trim(line)
    local key, value = line:match("^##%s*([^:]+):%s*(.*)$")
    if key then
      meta[trim(key)] = trim(value)
    elseif line ~= "" and line:sub(1, 1) ~= "#" then
      files[#files + 1] = slash(line)
    end
  end
  return meta, files
end

local function sameList(a, b)
  if #a ~= #b then
    return false
  end
  for i = 1, #a do
    if a[i] ~= b[i] then
      return false
    end
  end
  return true
end

-- Add every .lua reachable from an xml file (relative path under the addon dir) to `loaded`.
local function walkXml(addonDir, rel, loaded, problems, seen)
  if seen[rel] then
    return
  end
  seen[rel] = true
  local text = readFile(addonDir .. "/" .. rel)
  if not text then
    return
  end
  local dir = rel:match("^(.*)/[^/]*$")
  for tag, ref in text:gmatch('<%s*(%a+)%s[^>]-file%s*=%s*"([^"]*)"') do
    if tag == "Script" or tag == "Include" then
      local target = normalize((dir and (dir .. "/") or "") .. ref)
      if not target then
        problems[#problems + 1] = rel .. ": " .. tag .. " file escapes the addon folder: " .. ref
      elseif not existsExact(addonDir, target) then
        problems[#problems + 1] = rel .. ": " .. tag .. " file missing: " .. target
      elseif target:match("%.[Xx][Mm][Ll]$") then
        loaded[target] = true
        walkXml(addonDir, target, loaded, problems, seen)
      else
        loaded[target] = true
      end
    end
  end
end

local function allLua(dir, prefix, out)
  for name in pairs(dirnames(dir)) do
    local path = dir .. "/" .. name
    local rel = prefix and (prefix .. "/" .. name) or name
    local mode = lfs.attributes(path, "mode")
    if mode == "directory" then
      allLua(path, rel, out)
    elseif mode == "file" and name:match("%.[Ll][Uu][Aa]$") then
      out[#out + 1] = rel
    end
  end
  return out
end

function M.check(root)
  root = slash(root or ".")
  local addonDir = root .. "/" .. M.ADDON
  local problems = {}
  local function problem(msg)
    problems[#problems + 1] = msg
  end

  local reference, referenceName
  local loaded = {}
  local seenXml = {}
  for _, toc in ipairs(M.TOCS) do
    local text = readFile(addonDir .. "/" .. toc.file)
    if not text then
      problem(toc.file .. ": missing")
    else
      local meta, files = parseToc(text)
      if meta.Interface ~= toc.interface then
        problem(toc.file .. ": Interface is " .. tostring(meta.Interface) .. ", expected " .. toc.interface)
      end
      if meta.SavedVariables ~= M.SAVED_VARIABLES then
        problem(toc.file .. ": SavedVariables is " .. tostring(meta.SavedVariables) .. ", expected " .. M.SAVED_VARIABLES)
      end
      if not reference then
        reference, referenceName = files, toc.file
      elseif not sameList(reference, files) then
        problem(toc.file .. ": file list differs from " .. referenceName)
      end
      for _, f in ipairs(files) do
        local target = normalize(f)
        if not target then
          problem(toc.file .. ": path escapes the addon folder: " .. f)
        elseif not existsExact(addonDir, target) then
          problem(toc.file .. ": listed file missing (exact case): " .. f)
        else
          loaded[target] = true
          if target:match("%.[Xx][Mm][Ll]$") then
            walkXml(addonDir, target, loaded, problems, seenXml)
          end
        end
      end
    end
  end

  for _, rel in ipairs(allLua(addonDir, nil, {})) do
    if not loaded[rel] then
      problem(rel .. ": .lua file is not loaded by any TOC or XML")
    end
  end
  table.sort(problems)
  return problems
end

function M.run(root)
  local problems = M.check(root)
  for _, p in ipairs(problems) do
    print("toccheck: " .. p)
  end
  print(("toccheck: %d problem(s)"):format(#problems))
  return #problems == 0
end

if arg and arg[0] and arg[0]:match("toccheck%.lua$") then
  os.exit(M.run(arg[1] or ".") and 0 or 1)
end

return M
