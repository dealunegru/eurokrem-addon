-- Loads addon files into the fake WoW world the way the client does: every file gets
-- ("Eurokrem", ns) as its varargs, with one shared ns per load.
--
--   local Addon = require("support.addon")
--   Stub.reset()
--   local ns = Addon.load({ "Constants.lua", "Core/DB.lua" })
--   local all = Addon.load(Addon.tocFiles())      -- the whole addon, libs included
--
-- Paths are relative to the Eurokrem/ folder; the tests run from the repository root.
local Addon = {}

Addon.NAME = "Eurokrem"
Addon.DIR = "Eurokrem"
Addon.TOC = "Eurokrem.toc"

local function slash(p)
  return (p:gsub("\\", "/"))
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

local function normalize(p)
  local out = {}
  for part in slash(p):gmatch("[^/]+") do
    if part == ".." then
      out[#out] = nil
    elseif part ~= "." then
      out[#out + 1] = part
    end
  end
  return table.concat(out, "/")
end

local function loadOne(rel, ns, loaded)
  rel = normalize(rel)
  local path = Addon.DIR .. "/" .. rel
  if rel:match("%.[Xx][Mm][Ll]$") then
    local text = readFile(path)
    if not text then
      error("addon file not found: " .. path, 3)
    end
    local dir = rel:match("^(.*)/[^/]*$")
    for tag, ref in text:gmatch('<%s*(%a+)%s[^>]-file%s*=%s*"([^"]*)"') do
      if tag == "Script" or tag == "Include" then
        loadOne((dir and (dir .. "/") or "") .. ref, ns, loaded)
      end
    end
    return
  end
  local chunk, err = loadfile(path)
  if not chunk then
    error("cannot load " .. path .. ": " .. tostring(err), 3)
  end
  chunk(Addon.NAME, ns)
  loaded[#loaded + 1] = rel
end

--- Load files (xml files are followed) into one fresh ns, or into `ns` when given. Returns ns, loadedLuaFiles.
function Addon.load(files, ns)
  ns = ns or {}
  local loaded = {}
  for _, rel in ipairs(files) do
    loadOne(rel, ns, loaded)
  end
  return ns, loaded
end

--- Load embeds.xml's libraries. Returns the list of lua files loaded, in order.
function Addon.loadLibs()
  local _, loaded = Addon.load({ "embeds.xml" })
  return loaded
end

--- The file list of the TOC, forward slashes.
function Addon.tocFiles()
  local text = readFile(Addon.DIR .. "/" .. Addon.TOC)
  if not text then
    error("cannot read " .. Addon.DIR .. "/" .. Addon.TOC, 2)
  end
  local files = {}
  for line in (text:gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("^%s+", ""):gsub("%s+$", "")
    if line ~= "" and line:sub(1, 1) ~= "#" then
      files[#files + 1] = slash(line)
    end
  end
  return files
end

return Addon
