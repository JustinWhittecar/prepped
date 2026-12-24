-- Issue #16: Shaman totems. SimGear gives no totem any stats or sims, so each scored 0 and the Relic slot's BiS was
-- whichever the tie-break picked. data/Overrides.lua values each totem's effect per spec (its comments give the
-- model and the shares); these checks run through the addon (Core.bisReport, tools/smoke.lua's stubs) on the
-- real Shaman data.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Shaman", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS

local TOTEMS = {
  [22395] = "Totem of Rage", [23199] = "Totem of the Storm (classic)", [23200] = "Totem of Sustaining",
  [228176] = "Totem of Thunder", [249398] = "Polished Driftwood Icon", [249443] = "Totem of Ancestral Protection",
  [263412] = "Totem of Charged Flames", [272431] = "Tidal Totem", [272432] = "Totem of the Maelstrom",
  [272433] = "Burning Totem", [279249] = "Totem of Urgency",
}
local ids = {}
for id in pairs(TOTEMS) do ids[#ids + 1] = id end

local function report(spec)
  local r = ns.Core.bisReport(spec, ids)
  local pts = {}
  for id in pairs(TOTEMS) do pts[id] = r.items[id] and r.items[id].points or 0 end
  return r.slots[18] and r.slots[18].id, pts
end

-- The hand-set worths (data/Overrides.lua) first: without the runs' own, which go before them (Worth.lua).
local EPL = dofile("tools/ep_lib.lua")
local shipped = EPL.fields(ns.SimRankings)
EPL.apply(ns.SimRankings, EPL.epOnly(shipped))
ns.Core.changed(true)
-- The best totem per spec, and the order of the ones that count.
local WANT = {
  ELEMENTAL = { 23199, 272433, 228176, 22395 },
  ELEMENTAL_DUNGEON = { 23199, 272433, 228176, 22395 },
  -- SimGear 0.24 measures Totem of the Storm for Enhancement (4.10, se 0.45), and a measured value wins over Prepped's
  -- override (Effects.merge): it now edges Totem of Rage (3.90), inside its error.
  ENHANCEMENT = { 272432, 23199, 22395, 228176 },
  -- Issue #32: in a dungeon pack Totem of the Maelstrom measured below Totem of Rage (data/Overrides.lua).
  ENHANCEMENT_DUNGEON = { 22395, 272432, 23199, 228176 },
  ENHANCEMENT_DW = { 272432, 22395, 23199, 228176 },
  ENHANCEMENT_DW_DUNGEON = { 22395, 272432, 23199, 228176 },
  RESTORATION = { 249398, 272431 },
}
-- Totem of Urgency takes a raid reagent (274030, Malleable Essence of Nature), as the epic Enchanting idols do, so
-- it is never a Pre-raid target. Its override stays, so a player who picks it still sees its worth.
local excluded = ns.Core.unavailableItems()
T.eq("Totem of Urgency excluded as a raid reagent", excluded[279249], true)
-- Issue #31: one rule for the reagent. No Shaman spec's BiS is crafted from it (Spiritcaller Boots were Elemental's).
local raidCrafts = ns.Sources.needsReagent(ns.Core.data().items, ns.RaidReagents)
for _, spec in ipairs({ "ELEMENTAL", "ELEMENTAL_DUNGEON", "ENHANCEMENT", "ENHANCEMENT_DUNGEON", "ENHANCEMENT_DW",
  "ENHANCEMENT_DW_DUNGEON", "RESTORATION" }) do
  local bad = {}
  for slot, b in pairs(ns.Core.bisReport(spec).slots) do if raidCrafts[b.id] then bad[#bad + 1] = slot .. ":" .. b.name end end
  T.eq(spec .. ": no BiS needs a raid reagent", table.concat(bad, ", "), "")
end
T.eq("Urgency keeps its Restoration value", (ns.Core.bisReport("RESTORATION", { 279249 }).items[279249] or {}).points, 6)

for spec, order in pairs(WANT) do
  local bis, pts = report(spec)
  T.eq(spec .. ": BiS relic", bis, order[1])
  for i = 2, #order do
    T.eq(spec .. ": " .. TOTEMS[order[i - 1]] .. " above " .. TOTEMS[order[i]], pts[order[i - 1]] > pts[order[i]], true)
  end
  T.eq(spec .. ": " .. TOTEMS[order[#order]] .. " scores", pts[order[#order]] > 0, true)
  -- Every totem not listed for the spec stays at 0.
  local listed = {}
  for _, id in ipairs(order) do listed[id] = true end
  for id, name in pairs(TOTEMS) do
    if not listed[id] and not excluded[id] then T.eq(spec .. ": " .. name .. " stays 0", pts[id], 0) end
  end
end

-- Issue #30: SimGear names 272432 "Totem of the Storm", the classic 23199's name; Forever calls it Totem of the
-- Maelstrom. Every view reads the item's name from Prepped's item table (BiS, tooltips, the pick menu, to-dos).
T.eq("272432 reads as Forever's name", ns.Core.data().items[272432].name, "Totem of the Maelstrom")
T.eq("23199 keeps its name", ns.Core.data().items[23199].name, "Totem of the Storm")
local enh = ns.Core.bisReport("ENHANCEMENT", { 272432 })
T.eq("Enhancement BiS relic named Totem of the Maelstrom", enh.slots[18].name, "Totem of the Maelstrom")
T.eq("Elemental BiS relic named Totem of the Storm", ns.Core.bisReport("ELEMENTAL").slots[18].name, "Totem of the Storm")
local pickName
for _, c in ipairs(ns.Core.pickChoices("ENHANCEMENT", 18, 20) or {}) do if c.id == 272432 then pickName = c.name end end
T.eq("pick menu names it Totem of the Maelstrom", pickName, "Totem of the Maelstrom")

-- Issue #32: Totem of the Maelstrom is valued per Enhancement variant, from a wowsims run of each (attack power
-- equivalents in data/Overrides.lua). A dual wielder's faster main hand gets fewer procs per Lightning Bolt.
local mael = ns.EffectOverrides[272432].ap
T.eq("Maelstrom: two-hander", mael.ENHANCEMENT, 33)
T.eq("Maelstrom: dual wield", mael.ENHANCEMENT_DW, 29)
T.eq("Maelstrom: dungeon", mael.ENHANCEMENT_DUNGEON, 12)
T.eq("Maelstrom: dual-wield dungeon", mael.ENHANCEMENT_DW_DUNGEON, 11)
T.eq("Maelstrom: worth less dual wielding", report and select(2, report("ENHANCEMENT_DW"))[272432] < select(2, report("ENHANCEMENT"))[272432], true)

arg = { [0] = testName }
-- With the runs' own worths, as shipped: the best totem stays, and what a run measured counts.
EPL.apply(ns.SimRankings, shipped)
ns.Core.changed(true)
for _, spec in ipairs({ "ELEMENTAL", "ENHANCEMENT" }) do
  local bis, pts = report(spec)
  T.eq(spec .. ": the run's worths are used", ns.Core.weightSetFor(spec).measured ~= nil, true)
  T.eq(spec .. ": BiS relic with them", bis, WANT[spec][1])
  local v = shipped[spec].single.effects[249398] -- Polished Driftwood Icon: 0 by hand
  T.eq(spec .. ": Polished Driftwood Icon counts as measured", pts[249398] > 0, v.v > 2 * v.se)
end
T.done()
