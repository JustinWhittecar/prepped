-- The "Exclude Nexus Crystal enchants" filter in the addon: Prepped's enchant to-dos and the Enchants rows (Core.measure,
-- through tools/smoke.lua's stubs and real SimGear Druid data). Feral cat, nothing worn.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS

local function handsTodo()
  for _, s in ipairs(ns.Core.measure("FERAL_CAT").readiness.steps) do
    if s.kind == "enchant" and s.inv == 10 then return s.label end
  end
end

-- Off by default: Superior Agility (spell 25080, 3 Nexus Crystals) stays the BiS on hands.
T.eq("filter off by default", ns.cdb.filters.nexus, nil)
T.eq("hands to-do with Nexus", handsTodo(), "Superior Agility on hands")

-- On: Greater Agility (spell 20012) is the best without Nexus Crystal.
ns.cdb.filters.nexus = true
ns.Core.changed(true)
T.eq("hands to-do without Nexus", handsTodo(), "Greater Agility on hands")

-- Gloves already wearing Superior Agility (enchant 2564) count in full: nothing to do on hands, the row at 100%.
local gloves
for id, item in pairs(ns.Core.data().items) do
  if item.slot == "INVTYPE_HAND" and (not gloves or id < gloves) then gloves = id end
end
local itemID, itemLink = _G.GetInventoryItemID, _G.GetInventoryItemLink
_G.GetInventoryItemID = function(u, inv) if inv == 10 then return gloves end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 10 then return "item:" .. gloves .. ":2564:::::::60" end return itemLink(u, inv) end
ns.Core.changed(true)
T.eq("worn Superior Agility: no hands to-do", handsTodo(), nil)
local hands
for _, e in ipairs(ns.Core.measure("FERAL_CAT").enchants) do if e.key == "hands" then hands = e end end
T.eq("worn Superior Agility: hands row full", hands and hands.pct, 1)
_G.GetInventoryItemID, _G.GetInventoryItemLink = itemID, itemLink
ns.Core.changed(true)

-- Restore defaults turns it off again.
ns.Core.restoreDefaults()
T.eq("restore defaults: off", ns.cdb.filters.nexus, nil)
T.eq("hands to-do after restore", handsTodo(), "Superior Agility on hands")

arg = { [0] = testName }
T.done()
