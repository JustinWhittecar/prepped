-- Issue #94: Paladin librams. SimGear gives no libram any stats or sims, so for Holy and Protection (no sim rankings)
-- each scored 0 and the Relic slot's BiS was the tie-break's pick, Libram of Truth (Protection has been sim-ranked since #203). data/Overrides.lua values each
-- libram's Forever effect per spec (its comments give the model). These checks run through the addon
-- (Core.bisReport, tools/smoke.lua's stubs) on real SimGear Paladin data, or Prepped's snapshot with
-- PREPPED_TEST_DATA=backup.
local T = dofile("test/lib.lua")
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Paladin", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS

local LIBRAMS = {
  [22400] = "Libram of Truth", [22401] = "Libram of Hope", [23201] = "Libram of Divinity", [23203] = "Libram of Fervor",
  [228175] = "Libram of Holy Alacrity", [249397] = "Tenets of the Silver Hand", [249442] = "Libram of Invocation",
  [272434] = "Sentinel's Libram", [272435] = "Libram of Law", [272436] = "Libram of Economy",
  [279247] = "Steadfast Libram", [279248] = "Libram of Infusion",
}
local ids = {}
for id in pairs(LIBRAMS) do ids[#ids + 1] = id end

-- The best libram per spec, and the order of the ones that count (Steadfast and Infusion take a raid reagent: never
-- BiS, but valued for a player's own pick, so they are checked apart).
local WANT = {
  HOLY = { 228175, 272436, 23201 },
  PROTECTION = { 272435, 272434, 23201 },
}
local PICK_ONLY = { HOLY = { [279248] = true }, PROTECTION = { [279247] = true } }
-- Protection is sim-ranked since #203: its BiS relic is the sim's pick (checked like Retribution's below), and the
-- order above is Overrides' weights, what the slot falls back to where the sim doesn't rank.
local SIM_RANKED = { PROTECTION = true }
local excluded = ns.Core.unavailableItems()
T.eq("Steadfast Libram excluded as a raid reagent", excluded[279247], true)
T.eq("Libram of Infusion excluded as a raid reagent", excluded[279248], true)

for spec, order in pairs(WANT) do
  local r = ns.Core.bisReport(spec, ids)
  local pts = {}
  for id in pairs(LIBRAMS) do pts[id] = r.items[id] and r.items[id].points or 0 end
  local bis = r.slots[18]
  if SIM_RANKED[spec] then
    local run = ns.SimRankings.PALADIN_PROTECTION.preraid.single
    local _, bisID = ns.Core.pickChoices(spec, 18, 20)
    T.eq(spec .. ": BiS relic is the sim's (reference case)", bis and bis.id, run.cases[1].best[18])
    T.eq(spec .. ": pick menu's BiS agrees", bisID, bis and bis.id)
  else
    T.eq(spec .. ": BiS relic", bis and bis.id, order[1])
    T.eq(spec .. ": BiS relic isn't a 0-point tie", bis and bis.points > 0, true)
  end
  for i = 2, #order do
    T.eq(spec .. ": " .. LIBRAMS[order[i - 1]] .. " above " .. LIBRAMS[order[i]], pts[order[i - 1]] > pts[order[i]], true)
  end
  T.eq(spec .. ": " .. LIBRAMS[order[#order]] .. " scores", pts[order[#order]] > 0, true)
  for id in pairs(PICK_ONLY[spec]) do T.eq(spec .. ": " .. LIBRAMS[id] .. " scores for a pick", pts[id] > 0, true) end
  -- Every libram not listed for the spec stays at 0 (Libram of Truth among them: Purify and Cleanse cost).
  local listed = {}
  for _, id in ipairs(order) do listed[id] = true end
  for id, name in pairs(LIBRAMS) do
    if not listed[id] and not PICK_ONLY[spec][id] then T.eq(spec .. ": " .. name .. " stays 0", pts[id], 0) end
  end
end

-- Retribution is sim-ranked: its relic is the sim's pick, scored by the sim (the pick menu's points), not a tie.
local choices, bisID = ns.Core.pickChoices("RETRIBUTION", 18, 20)
T.eq("RETRIBUTION: BiS relic is the sim's top choice", choices and choices[1] and choices[1].id, bisID)
T.eq("RETRIBUTION: and scores", choices and choices[1] and choices[1].points > 0, true)

T.done()
