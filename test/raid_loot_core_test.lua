-- Raid loot in the addon (owner 2026-12-10): each raid its own filter, off by default. Its drops are in the class's
-- items, hidden like a filtered item until ticked; with a raid ticked the sim ranks only the exact mix it ran (the
-- reference case's filters plus every raid), any other mix by stat weights alone. Through tools/smoke.lua's stubs, real
-- SimGear Druid data and the shipped Feral cat sim rankings.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, Sim = ns.Core, ns.Sim
local SPEC = "FERAL_CAT"
local HAMMER = 280206 -- Abysswalker Greathammer (Hyjal Summit): a two-hand mace, which Druids wear
assert(Sim.run(ns.SimRankings, SPEC), "Feral cat ships a single-target run")

local f = ns.cdb.filters
T.eq("raids off by default", f.onyxia or f.hyjal or f.barrow or nil, nil)

-- In the class's items, with its raid and boss; something a Druid can't use isn't.
local items = Core.data().items
local hammer = items[HAMMER]
T.eq("hammer in the Druid's items", hammer and hammer.raid, "hyjal")
T.eq("hammer's source", hammer and ns.SlotPanel.sourcesText(hammer), "Boss: Gharalis the Abyssal (Hyjal Summit)")
T.eq("plate isn't", items[272403], nil)
T.eq("not unavailable: the filter decides", Core.unavailableItems()[HAMMER], nil)

local function choice(inv, id)
  for _, c in ipairs(Core.pickChoices(SPEC, inv, 1000) or {}) do if c.id == id then return c end end
end

-- Unticked: hidden by its raid, but in the pick menu; the sim ranks.
local c = choice(16, HAMMER)
T.eq("unticked: in the pick menu", c ~= nil, true)
T.eq("unticked: named by its raid", c and c.filtered, "hyjal")
T.eq("unticked: the sim ranks", Core.weightSetFor(SPEC).sim ~= nil, true)
T.eq("unticked: nothing missing", Core.weightSetFor(SPEC).simMissing, nil)

-- Ticked, a mix the sim didn't run: stat weights alone, and the set says why.
f.hyjal = true
Core.settingsChanged()
local set = Core.weightSetFor(SPEC)
T.eq("hyjal: no sim", set.sim, nil)
T.eq("hyjal: no case for the mix", set.simMissing, "raid")
T.eq("hyjal: no sim rankings for the panel", Core.simFor(SPEC, set), nil)
c = choice(16, HAMMER)
T.eq("hyjal: counted", c and c.filtered, nil)
T.eq("hyjal: no sim text", c and c.simText, nil)
Core.view = Core.compute()
T.eq("hyjal: the view computes", Core.view.state ~= nil, true)
T.eq("hyjal: panel header", ns.SlotPanel.build(Core.view).provenance, "Rankings: estimated from weights (no sim for this raid mix)")
local report = Core.bisReport(SPEC)
T.eq("hyjal: BiS still has every slot", report.slots[1] ~= nil and report.slots[16] ~= nil, true)

-- The raid case the sim publishes: the reference case's filters plus every raid. Picked when exactly that is ticked.
local run = Sim.run(ns.SimRankings, SPEC)
local ref = run.cases[1]
local key = "barrow+darkmoon+hyjal+onyxia+profession+pvp"
T.eq("the reference case's filters", ref.filters[1], "darkmoon+profession+pvp")
local best = {}
for inv, id in pairs(ref.best) do best[inv] = id end
best[16] = HAMMER
table.insert(run.cases, { filters = { key }, best = best })
f.onyxia, f.barrow, f.darkmoon, f.profession, f.pvp = true, true, true, true, true
Core.settingsChanged()
set = Core.weightSetFor(SPEC)
T.eq("every raid and the reference's filters: the sim", set.sim ~= nil, true)
T.eq("raid case: nothing missing", set.simMissing, nil)
report = Core.bisReport(SPEC)
T.eq("raid case: its best set is BiS", report.slots[16] and report.slots[16].id, HAMMER)
-- One filter off that mix: weights again.
f.darkmoon = false
Core.settingsChanged()
T.eq("raid mix without its case: weights", Core.weightSetFor(SPEC).sim, nil)
table.remove(run.cases)

-- BiS is cached by the ticked filters, the raids included: ticking one without a full refresh still changes it.
f.onyxia, f.barrow, f.hyjal, f.darkmoon, f.profession = nil, nil, nil, nil, nil
ns.cdb.weights[SPEC] = "mythicsim" -- weights only, so the sim's best set doesn't hold the slots
Core.settingsChanged()
local before = Core.bisReport(SPEC).slots[16]
T.eq("weights, no raid: no raid weapon", before and items[before.id].raid, nil)
f.hyjal, f.onyxia, f.barrow = true, true, true
local after = Core.bisReport(SPEC)
local raidPick = false
for _, s in pairs(after.slots) do if items[s.id] and items[s.id].raid then raidPick = true end end
T.eq("raids ticked: raid loot in BiS without a refresh", raidPick, true)
ns.cdb.weights[SPEC] = nil
f.hyjal, f.onyxia, f.barrow = nil, nil, nil

arg = { [0] = testName }
T.done()
