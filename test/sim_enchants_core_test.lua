-- Sim enchant values in the addon (prepped-sim's enchants section, Sim.enchantOptions): the enchant to-dos follow the
-- simmed ranking and each enchant row lists its options with their simmed gain. Through tools/smoke.lua's stubs and
-- real SimGear Druid data, Feral cat; the run is made up in prepped-sim's run format (test/fixtures), with an
-- empty best set so weights fill the gear and only the enchant values come from the sim.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS

local function todo(inv)
  for _, s in ipairs(ns.Core.measure("FERAL_CAT").readiness.steps) do
    if s.kind == "enchant" and s.inv == inv then return s.label end
  end
end
local function row(key)
  for _, e in ipairs(ns.Core.measure("FERAL_CAT").enchants) do if e.key == key then return e end end
end
local function simWith(enchants)
  ns.SimRankings = { FERAL_CAT = { preraid = { single = {
    upstream = "v1.0.25", run = "2026-12-06", seed = 20261204, tier = "Pre-raid", encounter = "single target",
    dps = 600, cases = { { filters = { "profession+pvp" }, best = {} } }, slots = {}, enchants = enchants,
    consumables = {}, estimated = {} } } } }
  ns.Core.changed(true)
end

-- No sim data (whatever data/sim/FERAL_CAT.lua ships): exactly as before, Prepped's weights (Superior Agility, a Nexus Crystal recipe, leads hands) and
-- no options on the rows.
ns.SimRankings = {}
ns.Core.changed(true)
T.eq("no sim: hands to-do by weights", todo(10), "Superior Agility on hands")
T.eq("no sim: no options", row("hands").options, nil)
local before = row("hands").pct

-- An empty enchants section (a run without the enchant export) changes nothing either.
simWith({})
T.eq("empty section: hands to-do by weights", todo(10), "Superior Agility on hands")
T.eq("empty section: no options", row("hands").options, nil)
T.eq("empty section: same row", row("hands").pct, before)

-- The sim ranks Greater Agility (8206) over Superior Agility (2564): the to-do follows the sim.
simWith({ [10] = { { 8206, 12 }, { 2564, 10.5 }, { 2563, 9.5 }, { 2613, 0, true } },
  [2] = { { 904, 0.02, true } } })
T.eq("sim: hands to-do", todo(10), "Greater Agility on hands")
local hands = row("hands")
T.eq("sim: hands options, best first", hands.options and hands.options[1].id, 8206)
T.eq("sim: option text", hands.options[1].text, "+12 DPS")
T.eq("sim: option name", hands.options[1].name, "Greater Agility")
T.eq("sim: second", hands.options[2].id, 2564)
T.eq("sim: Nexus option flagged", hands.options[2].nexus, true)
local threat
for _, o in ipairs(hands.options) do if o.id == 2613 then threat = o end end
T.eq("sim: tie text", threat and threat.text, "≈ 0 DPS")
-- An enchant Prepped lists that the sim didn't value is estimated (no sim rows for gear here, so no DPS per point:
-- no number).
local est
for _, o in ipairs(hands.options) do if o.estimated then est = o break end end
T.eq("sim: unvalued enchant estimated", est ~= nil, true)
T.eq("sim: no number without DPS per point", est and est.text, nil)

-- Nothing the sim can measure on the neck (the best is a tie): no neck to-do, the row counts in full.
T.eq("sim: tie only, no neck to-do", todo(2), nil)
T.eq("sim: tie only, neck row full", row("neck") and row("neck").pct, 1)

-- Exclude Nexus Crystal enchants: Superior Agility and Superior Strength (gloves, Nexus) leave the options and can't
-- be the target.
simWith({ [10] = { { 2564, 10.5 }, { 2563, 9.5 }, { 8206, 7.3 } } })
T.eq("sim: Nexus on top", todo(10), "Superior Agility on hands")
ns.cdb.filters.nexus = true
ns.Core.changed(true)
T.eq("sim, no Nexus: hands to-do", todo(10), "Greater Agility on hands")
for _, o in ipairs(row("hands").options) do
  if o.nexus then T.eq("sim, no Nexus: option hidden " .. o.id, true, false) end
end
T.eq("sim, no Nexus: first option", row("hands").options[1].id, 8206)
ns.cdb.filters.nexus = nil
ns.Core.changed(true)

-- Wearing a simmed enchant: its share of the target's gain. Superior Agility (10.5) under a sim top of Greater
-- Agility (12): the to-do stays, the row at 10.5 / 12.
simWith({ [10] = { { 8206, 12 }, { 2564, 10.5 } } })
local gloves
for id, item in pairs(ns.Core.data().items) do
  if item.slot == "INVTYPE_HAND" and (not gloves or id < gloves) then gloves = id end
end
local itemID, itemLink = _G.GetInventoryItemID, _G.GetInventoryItemLink
_G.GetInventoryItemID = function(u, inv) if inv == 10 then return gloves end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 10 then return "item:" .. gloves .. ":2564:::::::60" end return itemLink(u, inv) end
ns.Core.changed(true)
T.eq("worn Superior Agility: to-do stays", todo(10), "Greater Agility on hands")
T.near("worn Superior Agility: share of the sim's top", row("hands").pct, 10.5 / 12, 1e-9)
-- Wearing the sim's top: nothing to do.
simWith({ [10] = { { 2564, 10.5 }, { 8206, 7.3 } } })
T.eq("worn sim top: no to-do", todo(10), nil)
T.eq("worn sim top: row full", row("hands").pct, 1)
_G.GetInventoryItemID, _G.GetInventoryItemLink = itemID, itemLink

-- Two enchants a row lists under one name get their stat amount: Forever's two "Enchant Bracer - Agility" recipes
-- (7656: +9 Agility, also sold as Superior Agility; 904: +5) and, on a two-hander's row, the 2H and 1H "Agility".
-- A name no other option shares stays as it is. The to-do names its target the same way.
simWith({ [9] = { { 7656, 8 }, { 904, 5 }, { 247, 1 } } })
local function optionName(key, id)
  for _, o in ipairs(row(key).options or {}) do if o.id == id then return o.name end end
end
T.eq("same name: +9 Agility bracer", optionName("wrist", 7656), "Agility +9")
T.eq("same name: +5 Agility bracer", optionName("wrist", 904), "Agility +5")
T.eq("unique name kept", optionName("wrist", 247), "Minor Agility")
T.eq("same name: to-do", todo(9), "Agility +9 on wrist")
-- Every row with sim values lists each name once (the weapon row is a two-hander's here, with the 1H recipes too).
simWith({ [9] = { { 7656, 8 } }, [15] = { { 849, 1 } }, [5] = { { 1891, 1 } }, [8] = { { 904, 1 } }, [10] = { { 2564, 1 } },
  [16] = { { 2646, 5 } } })
do
  local dup, n = nil, 0
  for _, e in ipairs(ns.Core.measure("FERAL_CAT").enchants) do
    local seen = {}
    for _, o in ipairs(e.options or {}) do
      n = n + 1
      if seen[o.name] then dup = e.key .. ": " .. o.name end
      seen[o.name] = true
    end
  end
  T.eq("rows with options", n > 100, true)
  T.eq("no row lists a name twice", dup, nil)
end

-- Enchants whose gap to the sim's top would read "+0.0%" of the run's DPS (under Readiness.MIN_GAIN, 0.3 DPS of 600
-- here) tie (owner 2026-12-20): the to-do names them all, alphabetically, so a rerun's noise can't flip it.
simWith({ [2] = { { 856, 3.2 }, { 904, 3.1 }, { 8218, 0.3 } } })
T.eq("tie: neck to-do names both", todo(2), "Agility or Strength on neck")
simWith({ [2] = { { 856, 3.2 }, { 904, 2.8 } } })
T.eq("no tie past +0.0%: the top alone", todo(2), "Strength on neck")
simWith({ [10] = { { 8206, 12 }, { 2564, 11.9 }, { 2563, 11.8 } } })
T.eq("three-way tie", todo(10), "Greater Agility, Superior Agility or Superior Strength on hands")
ns.cdb.filters.nexus = true
ns.Core.changed(true)
T.eq("tie, no Nexus: Nexus enchants left out", todo(10), "Greater Agility on hands")
ns.cdb.filters.nexus = nil
-- Wearing either tied enchant: the slot is done.
simWith({ [2] = { { 856, 3.2 }, { 904, 3.1 } } })
local neck
for id, item in pairs(ns.Core.data().items) do
  if item.slot == "INVTYPE_NECK" and (not neck or id < neck) then neck = id end
end
_G.GetInventoryItemID = function(u, inv) if inv == 2 then return neck end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 2 then return "item:" .. neck .. ":904:::::::60" end return itemLink(u, inv) end
ns.Core.changed(true)
T.eq("worn tied Agility: no to-do", todo(2), nil)
T.eq("worn tied Agility: row full", row("neck").pct, 1)
_G.GetInventoryItemID, _G.GetInventoryItemLink = itemID, itemLink

ns.SimRankings = {}
ns.Core.changed(true)
T.eq("data removed: weights again", todo(10), "Superior Agility on hands")

arg = { [0] = testName }
T.done()
