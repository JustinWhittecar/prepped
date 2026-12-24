-- Prepped never recommends a consumable players can't get: every one the addon knows the gear side can't offer
-- (Core.unavailableItems: raid-only sources, no source on Forever) is in data/Excluded.lua, all the consumables side
-- reads. Dirge's Kickin' Chimaerok Chops (Ahn'Qiraj reputation recipe) was Protection Paladins' food until 0.18.14.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Paladin", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
arg = { [0] = testName }
local ns = _G.PREPPED_NS
local Core, CHOPS = ns.Core, 21023

local unavailable, n = Core.unavailableItems(), 0
for _, e in ipairs(ns.ConsumableCatalog) do
  n = n + 1
  if unavailable[e.id] then T.eq(e.name .. ": excluded for consumables too", ns.Excluded[e.id] ~= nil, true) end
end
T.eq("the catalog was read", n > 40, true)
T.eq("the Chops are known to be out of reach", unavailable[CHOPS], true)

Core.setSpec("PROTECTION")
Core.changed(true)
local food
for _, r in ipairs(Core.compute().consumableRows) do
  if r.item.family == "food" and not food then food = r.item.name end
  T.eq("Protection Paladin: no Chimaerok Chops", r.item.id == CHOPS, false)
end
T.eq("Protection Paladin: a food to eat", food ~= nil, true)
print("Protection Paladin's food: " .. tostring(food))
T.done()
