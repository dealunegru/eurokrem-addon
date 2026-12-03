-- The window's artwork: textures exist on disk, and each tab's illustration shows only while its
-- list is empty.
local Stub = require("support.wowstub")
local World = require("support.world")

local MEDIA = { "background", "header", "logo", "icon", "empty-boosts", "empty-helpers", "empty-crafters",
  "empty-events", "empty-recruit" }

describe("artwork", function()
  local w, UI

  before_each(function()
    w = World.new("Krembot")
    World.drain(10)
    UI = w.ns.UI
  end)
  after_each(World.restore)

  it("ships every texture the code names", function()
    for _, name in ipairs(MEDIA) do
      local f = io.open("Eurokrem/Media/" .. name .. ".tga", "rb")
      assert.is_not_nil(f, name .. ".tga is missing")
      f:close()
    end
  end)

  it("points textures at the addon's Media folder with doubled backslashes", function()
    Stub.slash("/ekr")
    local calls = {}
    for _, c in ipairs(UI.background._calls) do
      if c[1] == "SetTexture" then
        calls[#calls + 1] = c[2]
      end
    end
    assert.same({ "Interface\\AddOns\\Eurokrem\\Media\\background" }, calls)
  end)

  it("shows the empty-tab illustration until the list has something", function()
    Stub.slash("/ekr")
    local art = UI.T.boosts.offersArt
    assert.is_true(art:IsShown())
    UI.PostOffer({ dungeon = "Maraudon", min = 46, max = 55, spots = 4, price = 10, start = Stub.now() }, false)
    assert.is_false(art:IsShown())

    UI.SelectTab("recruit")
    assert.is_true(UI.T.recruit.art:IsShown())
    UI.AddProspect("Kalgar", 34, "WARRIOR", "")
    assert.is_false(UI.T.recruit.art:IsShown())
  end)
end)
