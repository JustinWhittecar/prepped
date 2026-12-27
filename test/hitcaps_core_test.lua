-- Hit caps in the addon (prepped-sim#48): a run's hit cap reaches Bis.pick and the sim's weight estimates, and the raid
-- case's own rows (prepped-sim#51) are read in the raid case. Through tools/smoke.lua's stubs, real SimGear Warrior
-- data and a frozen FURY run (test/fixtures/FURY.lua), with the cap prepped-sim exports for Fury added to it
-- (upstream v1.0.37: melee hit soft cap at 8 and 27, 0.3373 of the pre-cap value between, a hard cap at 8 with a two-hander; no hit without gear).
local T = dofile("test/lib.lua")
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Warrior", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
assert(loadfile("test/fixtures/FURY.lua"))("Prepped", ns) -- a frozen run: a rerun's picks don't move these tests
T.simgearWeights(ns)
local Core, SPEC = ns.Core, "FURY"
local FURY_HIT = { pool = "melee", base = 0, caps = { 8, 27 }, past = { 0.3373 }, twoHand = { caps = { 8 }, past = {} } }
local run = ns.SimRankings[SPEC].preraid.single
local TRUESTRIKE = 12927 -- Truestrike Shoulders: 1.5% hit, Prepped's weights-only pick at 2026-12-11

ns.cdb.weights = {}
for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = false end
ns.cdb.filters.pvp, ns.cdb.filters.profession, ns.cdb.filters.darkmoon = true, true, true

local function gearHit(bis)
  local t = 0
  for inv = 1, 18 do if bis[inv] then t = t + (bis[inv].item.stats.MeleeHit or 0) end end
  return t
end

-- Weights-only BiS (the setrace's pick): without a cap, the 2026-12-11 pick stacks hit; with one, it doesn't.
run.hit = nil
Core.changed(true)
T.eq("a run without hit: no cap", Core.hitCapFor(SPEC), nil)
local linear = ns.Bis.pick(Core.bisOptions(SPEC))
T.eq("linear: Truestrike Shoulders", linear[3].id, TRUESTRIKE)
T.eq("linear: no hit record", linear.hit, nil)
run.hit = FURY_HIT
Core.changed(true)
T.eq("the run's cap is read", Core.hitCapFor(SPEC), FURY_HIT)
local capped = ns.Bis.pick(Core.bisOptions(SPEC))
T.eq("capped: hit record", capped.hit ~= nil, true)
T.eq("capped: the gear needs 8%", capped.hit and capped.hit.need, 8)
T.eq("capped: less gear hit than linear", gearHit(capped) < gearHit(linear), true)
T.eq("capped: recorded hit is the outfit's", capped.hit and math.abs(capped.hit.gear - gearHit(capped)) < 1e-9, true)
T.eq("capped: Truestrike Shoulders go", capped[3].id ~= TRUESTRIKE, true)

-- A malformed cap is no cap: BiS as linear.
run.hit = { pool = "melee", caps = { 8, 27 }, past = {} }
Core.changed(true)
T.eq("malformed: no cap", Core.hitCapFor(SPEC), nil)
T.eq("malformed: linear BiS", ns.Bis.pick(Core.bisOptions(SPEC))[3].id, TRUESTRIKE)

-- With the sim's rankings (the default weights choice) BiS is the sim's best set, whatever the cap: every slot the sim
-- fills stays; only a slot the weights fill (an item the filters or rules keep out, here the off hand) may move.
run.hit = nil
Core.changed(true)
local before = Core.bisReport(SPEC)
run.hit = FURY_HIT
Core.changed(true)
local after = Core.bisReport(SPEC)
local same, simSlots = true, 0
for inv, id in pairs(run.cases[1].best) do
  if before.slots[inv] and before.slots[inv].id == id then
    simSlots = simSlots + 1
    if not (after.slots[inv] and after.slots[inv].id == id) then same = false end
  end
end
T.eq("sim BiS: the sim's slots stay", same, true)
T.eq("sim BiS: most slots are the sim's", simSlots >= 15, true)

-- The weights estimate (Sim.score's weigh): an unranked hit item counts its hit on top of the best set's, capped. The
-- reference best set already carries past 8%, so Truestrike Shoulders are estimated lower with the cap than without.
local set = Core.weightSetFor(SPEC)
local sim = Core.simFor(SPEC, set)
local withCap = sim.perPoint
run.hit = nil
Core.changed(true)
set = Core.weightSetFor(SPEC)
local noCapPerPoint = Core.simFor(SPEC, set).perPoint
T.eq("perPoint is fitted either way", withCap ~= nil and noCapPerPoint ~= nil, true)
local linearPts = Core.weigher(SPEC, Core.weightSetFor(SPEC))(TRUESTRIKE)
run.hit = FURY_HIT
Core.changed(true)
set = Core.weightSetFor(SPEC)
local cappedPts = Core.weigher(SPEC, set)(TRUESTRIKE)
local w = set.ws.weights.MeleeHit * set.ws.hitParts.MeleeHit / (set.ws.hitParts.MeleeHit + set.ws.hitParts.SpellHit)
-- The best set wears more than 8% melee hit, so the shoulders' 1.5% counts at the past share (0.3373) instead of 1.
T.near("estimate: Truestrike's hit at the past share", linearPts - cappedPts, 1.5 * w * (1 - 0.3373), 1e-6)
local plain = run.cases[1].best[5] -- the best chest has no hit: no change
T.near("estimate: an item without hit is unchanged", Core.weigher(SPEC, set)(plain), (function()
  run.hit = nil; Core.changed(true); local v = Core.weigher(SPEC, Core.weightSetFor(SPEC))(plain); run.hit = FURY_HIT; Core.changed(true); return v end)(), 1e-9)

-- Sim.perPoint's setupOf: a main hand row's whole weapon setup. Without a cap, the main hand's points plus the off
-- hand's; with one, the setup's hit counts on top of the rest of the best set (both hands off), so it isn't the sum.
local best = run.cases[1].best
local sumOf = function(s) local wf = Core.weigher(SPEC, s); return wf(best[16]) + wf(best[17], nil, true) end
run.hit = nil
Core.changed(true)
set = Core.weightSetFor(SPEC)
T.near("setup: no cap, main plus off hand", Core.setupWeigher(SPEC, set)(best[16], best[17]), sumOf(set), 1e-9)
T.near("setup: a two-hander alone", Core.setupWeigher(SPEC, set)(12592), Core.weigher(SPEC, set)(12592), 1e-9)
T.eq("setup: an unknown off hand", Core.setupWeigher(SPEC, set)(best[16], 999999), nil)
run.hit = FURY_HIT
Core.changed(true)

-- The raid case's own rows: read while the raid case is in force; the reference's otherwise.
run.hit = nil
-- Every raid case gets them: the filters pick which one is in force (one more hides reputation items).
local raidCases = {}
for _, c in ipairs(run.cases) do
  if c.filters[1] and c.filters[1]:find("hyjal") then
    raidCases[#raidCases + 1] = c
    c.slots = { [1] = { { c.best[1], 0 }, { 99999, -7.5 } } }
  end
end
assert(raidCases[1], "FURY has a raid case")
ns.cdb.filters.hyjal, ns.cdb.filters.barrow, ns.cdb.filters.onyxia = true, true, true
Core.changed(true)
set = Core.weightSetFor(SPEC)
T.eq("raid case: the set reads its rows", ns.Sim.row(set.sim, 1, 99999) and ns.Sim.row(set.sim, 1, 99999).delta, -7.5)
local raidHead -- of the raid case in force
for _, c in ipairs(raidCases) do if ns.Sim.row(set.sim, 1, c.best[1]) then raidHead = c.best[1] end end
T.eq("raid case: its best at 0", ns.Sim.row(set.sim, 1, raidHead) and ns.Sim.row(set.sim, 1, raidHead).delta, 0)
ns.cdb.filters.hyjal, ns.cdb.filters.barrow, ns.cdb.filters.onyxia = false, false, false
Core.changed(true)
set = Core.weightSetFor(SPEC)
T.eq("reference: the run's own rows", set.sim, run)
for _, c in ipairs(raidCases) do c.slots = nil end

T.done()
