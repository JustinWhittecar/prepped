-- Rogue weapons in readiness, through tools/smoke.lua's stubs and real SimGear Rogue data with Dual Wield (674) known:
-- poisons, not sharpening stones, on each hand (#86), and the same weapon twice in BiS keeps the second hand's to-do
-- once you wear one copy (#102).
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Rogue", "-", "-", "COMBAT" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
_G.IsPlayerSpell = function(s) return s == 674 end -- Dual Wield
ns.SimRankings = {}
ns.Core.changed(true)

local INSTANT, DEADLY = 8928, 8985

-- #86: the weapon buffs are poisons, Instant on the main hand and Deadly on the off hand; no stone is planned.
for _, spec in ipairs({ "COMBAT", "ASSASSINATION", "SUBTLETY" }) do
  local set = ns.Core.weightSetFor(spec)
  local catalog = ns.Core.consumablesFor(spec)
  local p = ns.Consumables.plan({ catalog = catalog, stock = {}, raidHours = 3, filters = ns.cdb.filters,
    critStacks = ns.ConsumableRules.critStacks, classBuffs = ns.ClassBuffs,
    score = function(stats) return ns.Score.value(stats, set.ws) end })
  local at = {}
  for _, r in ipairs(p.rows) do at[r.slot] = r.item.id end
  T.eq(spec .. ": main hand Instant Poison", at.weapon, INSTANT)
  T.eq(spec .. ": off hand Deadly Poison", at.offweapon, DEADLY)
  for _, e in ipairs(catalog) do
    if (e.family == "weapon" or e.family == "offweapon") and e.id ~= INSTANT and e.id ~= DEADLY then
      T.eq(spec .. ": no other weapon buff offered (" .. e.name .. ")", false, true)
    end
  end
end
-- The tracker shows them (0 points until a sim scores them, like the health-regen elixirs).
ns.Core.changed(true)
local view = ns.Core.compute()
local shown = {}
for _, r in ipairs(view.state.consumables or {}) do shown[r.item.id] = (shown[r.item.id] or 0) + 1 end
T.eq("tracker: Instant Poison shown", shown[INSTANT], 1)
T.eq("tracker: Deadly Poison shown", shown[DEADLY], 1)
T.eq("tracker: no sharpening stone", shown[12404], nil)

-- #102: BiS with one item in both hands (Assassination's daggers, picked here so it doesn't hang on the data).
local SPEC = "ASSASSINATION"
local ctx = ns.Core.specContext(SPEC)
local dagger = ctx.bisIDs[16]
ns.cdb.picks[ns.Core.weightSetFor(SPEC).pkey] = { [16] = dagger, [17] = dagger }
ns.Core.changed(true)
ctx = ns.Core.specContext(SPEC)
T.eq("premise: same weapon in both hands", ctx.bisIDs[16] == ctx.bisIDs[17] and ctx.bisIDs[16] ~= nil, true)
local function gearSteps(id)
  local out = {}
  for _, s in ipairs(ns.Core.measure(SPEC).readiness.steps) do
    if s.kind == "gear" and s.id == id then out[#out + 1] = s.inv end
  end
  table.sort(out)
  return table.concat(out, ",")
end
T.eq("none worn: a step per hand", gearSteps(dagger), "16,17")
local itemID, itemLink = _G.GetInventoryItemID, _G.GetInventoryItemLink
_G.GetInventoryItemID = function(u, inv) if inv == 16 then return dagger end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 16 then return "item:" .. dagger .. "::::::::60" end return itemLink(u, inv) end
ns.Core.changed(true)
T.eq("one worn: the other hand's step stays", gearSteps(dagger), "17")
_G.GetInventoryItemID = function(u, inv) if inv == 16 or inv == 17 then return dagger end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 16 or inv == 17 then return "item:" .. dagger .. "::::::::60" end return itemLink(u, inv) end
ns.Core.changed(true)
T.eq("both worn: no step", gearSteps(dagger), "")
-- Worn in the off hand only: the main hand still needs one.
_G.GetInventoryItemID = function(u, inv) if inv == 17 then return dagger end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 17 then return "item:" .. dagger .. "::::::::60" end return itemLink(u, inv) end
ns.Core.changed(true)
T.eq("off hand worn: the main hand's step stays", gearSteps(dagger), "16")
_G.GetInventoryItemID, _G.GetInventoryItemLink = itemID, itemLink

arg = { [0] = testName }
T.done()
