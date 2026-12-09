-- Near ties in the addon (prepped-sim's near lists, Sim.near): a filter case's alternative within 0.5% (3 DPS on 600) of its best
-- set takes BiS when you wear its swap, as a tie goes to what you wear. Through tools/smoke.lua's stubs and real
-- SimGear Druid data, Feral cat; the run is made up in prepped-sim's run format, its items the two best
-- unfiltered items by weights in shoulder, feet and wrist (each slot's first is the sim's best, the second the
-- near tie's swap).
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local SPEC = "FERAL_CAT"

-- Each slot's best unfiltered items by weights, before any sim data.
ns.SimRankings = {}
ns.Core.changed(true)
local SLOTS = { 3, 8, 9 }
local best, swap, third = {}, {}, {}
for _, inv in ipairs(SLOTS) do
  local got = {}
  for _, c in ipairs(ns.Core.pickChoices(SPEC, inv, 15)) do if not c.filtered then got[#got + 1] = c.id end end
  assert(#got >= 3, "slot " .. inv .. " needs three unfiltered items")
  best[inv], swap[inv], third[inv] = got[1], got[2], got[3]
end

local function rankings(near)
  local rows = {}
  for _, inv in ipairs(SLOTS) do rows[inv] = { { best[inv], 0 }, { swap[inv], -10 }, { third[inv], -20 } } end
  ns.SimRankings = { [SPEC] = { preraid = { single = {
    upstream = "v1.0.25", run = "2026-12-06", seed = 20261204, tier = "Pre-raid", encounter = "single target",
    dps = 600, cases = { { filters = { "" }, best = best, near = near } }, slots = rows, enchants = {},
    consumables = {}, estimated = {} } } } }
  ns.Core.changed(true)
end

-- Worn gear: { [inv] = id } over the smoke run's empty slots.
local itemID, itemLink = _G.GetInventoryItemID, _G.GetInventoryItemLink
local function wear(t)
  _G.GetInventoryItemID = function(u, inv) if t[inv] then return t[inv] end return itemID(u, inv) end
  _G.GetInventoryItemLink = function(u, inv) if t[inv] then return "item:" .. t[inv] .. "::::::::60" end return itemLink(u, inv) end
  ns.Core.changed() -- as PLAYER_EQUIPMENT_CHANGED: no full reset
end
local function bis(inv) return ns.Core.bisReport(SPEC).slots[inv].id end

rankings({ { diff = -1.8, swap = { [3] = swap[3], [8] = swap[8], [9] = swap[9] } } })
wear({})
T.eq("nothing worn: the best set", bis(3), best[3])
wear({ [3] = swap[3], [8] = swap[8] })
T.eq("part of the swap worn: the best set", bis(8), best[8])
wear({ [3] = swap[3], [8] = swap[8], [9] = swap[9] })
T.eq("swap worn: shoulder", bis(3), swap[3])
T.eq("swap worn: feet", bis(8), swap[8])
T.eq("swap worn: wrist", bis(9), swap[9])
-- An equipment change alone (no full reset) changes the choice: the worn gear is part of the BiS cache key.
wear({ [3] = swap[3] })
T.eq("swap taken off: the best set again", bis(3), best[3])
wear({ [3] = swap[3], [8] = swap[8], [9] = swap[9] })
T.eq("swap worn again", bis(3), swap[3])

-- Your own pick still wins its slot; the rest of the swap stays.
ns.Core.setPick(SPEC, 3, third[3])
T.eq("your pick over the near tie", bis(3), third[3])
T.eq("near tie in the other slots", bis(9), swap[9])
-- Prepped's own BiS (the pick menu's auto) has the near tie too.
local _, auto = ns.Core.pickChoices(SPEC, 3, 15)
T.eq("auto has the near tie", auto, swap[3])
ns.Core.setPick(SPEC, 3, nil)

-- The display reads the near tie in force: the sim info the slot panel and tooltips get carries it, and the pick
-- menu shows the best set's own item as ≈ BiS beside the swapped-in BiS (its own row, -10 DPS, would say -1.7%).
local sim = ns.Core.simFor(SPEC, ns.Core.weightSetFor(SPEC))
T.eq("sim info carries the near tie", sim.near and sim.near.diff, -1.8)
T.eq("and the best set", sim.best and sim.best[3], best[3])
local texts = {}
for _, c in ipairs(ns.Core.pickChoices(SPEC, 3, 15)) do texts[c.id] = c.simText end
T.eq("pick menu: the swapped-in BiS", texts[swap[3]], "BiS")
T.eq("pick menu: the best set's item", texts[best[3]], "≈ BiS")
-- Others read their share of the swapped-in BiS (Sim.cellText), measured from its -1.8.
T.eq("pick menu: others against the swapped-in item at its -1.8", texts[third[3]], "66%")
wear({})
sim = ns.Core.simFor(SPEC, ns.Core.weightSetFor(SPEC))
T.eq("swap not worn: no near tie in the sim info", sim.near, nil)
wear({ [3] = swap[3], [8] = swap[8], [9] = swap[9] })

-- A swapped-in item the filters hide is dropped, as a hidden best-set item is: weights fill the slot.
local hiddenBy = ns.Bis.hiddenBy
ns.Bis.hiddenBy = function(id, ...) if id == swap[9] then return "pvp" end return hiddenBy(id, ...) end
ns.Core.changed(true)
T.eq("hidden swap item dropped", bis(9) ~= swap[9], true)
T.eq("rest of the swap kept", bis(8), swap[8])
ns.Bis.hiddenBy = hiddenBy
ns.Core.changed(true)

-- Data with a wider bound than Prepped's: never applies.
rankings({ { diff = -3.1, swap = { [3] = swap[3], [8] = swap[8], [9] = swap[9] } } })
T.eq("past 0.5% of 600 DPS (3): the best set", bis(3), best[3])

_G.GetInventoryItemID, _G.GetInventoryItemLink = itemID, itemLink
ns.SimRankings = {}
ns.Core.changed(true)
arg = { [0] = testName }
T.done()
