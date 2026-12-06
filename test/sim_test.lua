-- Sim.lua: reading prepped-sim's rankings (data/SimRankings.lua) for the slot panel, tooltips and Equip best.
-- Values come from test/fixtures/SimRankings.lua (made up, best set 600 DPS).
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua")
assert(loadfile("test/fixtures/SimRankings.lua"))("Prepped", ns)
local S = ns.Sim

-- A spec's run: Pre-raid, single target by default; nil for a spec, tier or encounter with no data.
local run = S.run(ns.SimRankings, "FERAL_CAT")
T.eq("cat run", run and run.dps, 600)
T.eq("no bear run", S.run(ns.SimRankings, "FERAL_BEAR"), nil)
T.eq("no aoe run", S.run(ns.SimRankings, "FERAL_CAT", "preraid", "aoe"), nil)
T.eq("no data at all", S.run(nil, "FERAL_CAT"), nil)

-- A slot's row by item: rings share 11's list and trinkets 13's; nil for an item the sim didn't rank there.
local r = S.row(run, 1, 103)
T.eq("head row delta", r and r.delta, -0.6)
T.eq("head row tie", r and r.tie, true)
T.eq("not a tie", S.row(run, 1, 104).tie, nil)
T.eq("ring 2 reads ring 1's list", S.row(run, 12, 304).delta, -9)
T.eq("trinket 2 reads trinket 1's list", S.row(run, 14, 403).delta, -15)
T.eq("unranked", S.row(run, 1, 999), nil)
-- A main hand row is a whole weapon setup: its off hand when it has one (4th field), absent otherwise.
T.eq("main hand row's off hand", S.row(run, 16, 502).offHand, 701)
T.eq("no off hand field", S.row(run, 16, 503).offHand, nil)

-- A difference as % of the best set's DPS: one decimal, none when whole; "≈ BiS" for a tie; "~N%" estimated.
T.eq("text whole", S.text(-12, 600), "-2%")
T.eq("text decimal", S.text(-9, 600), "-1.5%")
T.eq("text better", S.text(6, 600), "+1%")
T.eq("text zero", S.text(0, 600), "0%")
T.eq("text tie", S.text(-0.6, 600, true), "≈ BiS")
T.eq("text estimated", S.text(-17, 600, false, true), "~-3%")
T.eq("text estimated zero", S.text(-1, 600, false, true), "~0%")

-- Filter cases: the case whose filter combinations hold the ticked filters (sorted, joined by "+"), else the
-- reference case (cases[1]).
T.eq("key", S.filterKey({ pvp = true, profession = true, reputation = false }), "profession+pvp")
T.eq("key none", S.filterKey({}), "")
-- Only the gear filters prepped-sim cases on: the saved filters also hold consumable ones (juju, on by default).
T.eq("key ignores consumable filters", S.filterKey({ juju = true, pvp = true }), "pvp")
T.eq("juju alone: no gear filters", S.case(run, { juju = true }).best[1], 102)
T.eq("reference case", S.case(run, { pvp = true, profession = true }).best[1], 101)
T.eq("no filters: its own case", S.case(run, {}).best[1], 102)
T.eq("pvp only", S.case(run, { pvp = true }).best[1], 102)
T.eq("three filters", S.case(run, { pvp = true, profession = true, darkmoon = true }).best[1], 101)
T.eq("no case for it: the reference", S.case(run, { reputation = true }).best[1], 101)

-- DPS per weight point, to turn a weight score into the sim's unit: the slope (through 0) of each ranked row's
-- DPS difference on its weight points less its slot's best item's. Head only here: x = 0, -1, -8; y = 0, -0.6, -12.
local headPts = { [101] = 40, [103] = 39, [104] = 32 }
local k = S.perPoint(run, function(inv, id) return inv == 1 and headPts[id] or nil end)
T.near("per point", k, 96.6 / 65)
T.eq("no points: no slope", S.perPoint(run, function() return nil end), nil)

-- An item against a slot's target: both ranked, the difference of their rows; ≈ only against a best-set item;
-- either unranked, estimated from weight points.
local sim = { run = run, perPoint = 1.5 }
local function vs(inv, id, pts, tid, tpts) return S.versus(sim, inv, { id = id, points = pts }, { id = tid, points = tpts }) end
r = vs(1, 104, 30, 101, 40)
T.eq("ranked diff", r.diff, -12)
T.eq("ranked not estimated", r.estimated, nil)
r = vs(1, 103, 39, 101, 40)
T.eq("tie diff kept", r.diff, -0.6)
T.eq("tie", r.tie, true)
r = vs(1, 103, 39, 104, 32)
T.near("against a pick below the best set", r.diff, 11.4)
T.eq("no tie against a non-best target", r.tie, nil)
r = vs(1, 999, 30, 101, 40)
T.eq("estimated diff", r.diff, -15)
T.eq("estimated", r.estimated, true)
r = vs(1, 101, 40, 101, 40)
T.eq("itself", r.diff, 0)
T.eq("itself not estimated", r.estimated, nil)
T.eq("no slope: nothing for an unranked item", S.versus({ run = run }, 1, { id = 999, points = 30 }, { id = 101, points = 40 }), nil)

-- BiS from the sim: the case's best set takes its slots as Bis.pick's locked items, your picks over it. Returns the
-- locked items and the slots the sim filled. A picked off hand drops the sim's two-hander, a picked two-hander the
-- sim's off hand, and a picked ring or trinket the sim's same item in the other slot (weights fill those).
local items = { [501] = { slot = "INVTYPE_2HWEAPON" }, [505] = { slot = "INVTYPE_2HWEAPON" }, [506] = { slot = "INVTYPE_WEAPON" } }
local best = S.case(run, { pvp = true, profession = true }).best
local locked, fromSim = S.locked(best, {}, items)
T.eq("locked head", locked[1], 101)
T.eq("locked ring 2", locked[12], 302)
T.eq("head from the sim", fromSim[1], true)
locked, fromSim = S.locked(best, { [1] = 104 }, items)
T.eq("your pick wins", locked[1], 104)
T.eq("your pick isn't the sim's", fromSim[1], nil)
locked, fromSim = S.locked(best, { [17] = 701 }, items)
T.eq("picked off hand drops the sim's two-hander", locked[16], nil)
T.eq("and keeps the pick", locked[17], 701)
locked = S.locked({ [16] = 506, [17] = 701 }, { [16] = 505 }, items)
T.eq("picked two-hander drops the sim's off hand", locked[17], nil)
-- No case for the ticked filters: the reference best set, less what those filters hide (weights fill the slot).
locked, fromSim = S.locked(best, {}, items, function(id) return id == 101 end)
T.eq("hidden sim item left out", locked[1], nil)
T.eq("hidden sim item not the sim's", fromSim[1], nil)
T.eq("others kept", locked[11], 301)
locked = S.locked(best, { [11] = 302 }, items)
T.eq("picked ring drops the same ring from the other slot", locked[12], nil)
T.eq("picked ring kept", locked[11], 302)

-- Points for Bis.pick from the sim (Equip best, the pick menu): the best set's DPS plus the item's difference from
-- the case's best item in its slot, a tie counting as 0; twice the DPS for a two-hander, which fills both hands.
-- weigh(id, item, offHand): weight points, for items the sim didn't rank.
local weights = { [101] = 40, [999] = 30, [301] = 20, [304] = 14 }
local score = S.score(sim, best, function(id) return weights[id] end)
local HEAD, RING, TWO = { slot = "INVTYPE_HEAD" }, { slot = "INVTYPE_FINGER" }, { slot = "INVTYPE_2HWEAPON" }
T.eq("score ranked", score(104, HEAD), 588)
T.eq("score tie", score(103, HEAD), 600)
T.eq("score estimated", score(999, HEAD), 585)
T.eq("score ring tie", score(303, RING), 600)
T.eq("score ring", score(304, RING), 591)
T.eq("score two-hander", score(502, TWO), 1170)
-- An off hand when the best set has a two-hander: what it adds by weights over an empty hand (the main hand is
-- weighed against the two-hander), so a main hand plus off hand weighs as their weight points against it.
weights[701] = 8
T.eq("score off hand against a two-hand best", S.score(sim, { [16] = 501 }, function(id) return weights[id] end)(701, { slot = "INVTYPE_HOLDABLE" }, true), 612)
T.eq("score with no best item in the slot: weights over an empty slot", S.score(sim, {}, function(id) return weights[id] end)(999, HEAD), 645)
T.eq("score unknown: nothing", S.score({ run = run }, best, function() return nil end)(999, HEAD), 0)

-- Provenance (panel header, About) and the tooltip's scope line.
T.eq("provenance", S.provenance(run), "Rankings: wowsims/forever v1.0.25, run 2026-12-06, Pre-raid, single target")
T.eq("provenance without a run", S.provenance(nil), "Rankings: estimated from weights")
-- A preset or Custom weights chosen for a simmed spec set the sim aside, and the header says so.
T.eq("provenance set aside", S.provenance(nil, "MythicSim"), "Rankings: estimated from MythicSim weights (sim set aside)")
T.eq("scope", S.scope(run), "vs the best Pre-raid set, single target, 5-min boss, full raid buffs, no world buffs; "
  .. "assumes the rest of that set is worn, not your own picks")
T.eq("scope aoe", S.scope({ tier = "Pre-raid", encounter = "AoE" }), "vs the best Pre-raid set, 4 targets, 1 min, full raid buffs, "
  .. "no world buffs; assumes the rest of that set is worn, not your own picks")

T.done()
