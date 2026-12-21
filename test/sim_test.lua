-- Sim.lua: reading prepped-sim's rankings (data/sim/<SPEC>.lua) for the slot panel, tooltips and Equip best.
-- Values come from test/fixtures/FERAL_CAT.lua (made up, best set 600 DPS).
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua")
assert(loadfile("test/fixtures/FERAL_CAT.lua"))("Prepped", ns)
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

-- The tooltip's scale (#81, owner 2026-12-09): the item as a share of its slot BiS's worth (ref), (ref + diff) / ref,
-- in whole percent; one decimal where whole would read 100% for an item that isn't BiS, never 100% itself.
T.eq("share", S.shareText(-12, 600), "98%")
T.eq("share decimal near BiS", S.shareText(-1.2, 600), "99.8%")
T.eq("share never 100% below BiS", S.shareText(-0.1, 600), "99.9%")
T.eq("share BiS", S.shareText(0, 600), "100%")
T.eq("share above BiS (against a pick)", S.shareText(6, 600), "101%")
T.eq("share just above BiS", S.shareText(0.1, 600), "100.1%")
T.eq("share estimated", S.shareText(-18, 600, true), "~97%")
T.eq("share estimated near BiS", S.shareText(-3, 600, true), "~99.5%")
T.eq("share never below 0%", S.shareText(-700, 600), "0%")
T.eq("share without a worth", S.shareText(-12, nil), nil)
-- A slot panel cell (and the pick menu's note) on that scale, every metric: Sim.cellText.
T.eq("cell dps", S.cellText(-12, false, false, nil, false, 60), "80%")
T.eq("cell estimated", S.cellText(-15, false, true, nil, false, 60), "~75%")
T.eq("cell tie", S.cellText(-0.6, true, false, nil, false, 60), "≈ BiS")
-- The slot BiS's worth: its weight points at the run's DPS per point; nil without either.
T.eq("slot ref", S.slotRef({ perPoint = 1.5 }, 40), 60)
T.eq("slot ref: no per point", S.slotRef({}, 40), nil)
T.eq("slot ref: no points", S.slotRef({ perPoint = 1.5 }, 0), nil)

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
-- Raid loot (owner 2026-12-10): each raid is its own filter, ticked to count its drops. The key holds them like any
-- gear filter. With any raid ticked the raid case ranks (prepped-sim sims every raid ticked): the one for the ticked
-- filters plus every raid, else the reference's filters plus every raid. The unticked raids' pieces of its best set are
-- hidden by their filters (Sim.locked), and weights fill those slots. A run with no raid case: none, weights.
T.eq("key with raids", S.filterKey({ pvp = true, hyjal = true, onyxia = true, barrow = true }), "barrow+hyjal+onyxia+pvp")
T.eq("raid case: picked up when its filters are ticked", S.case(run, { darkmoon = true, profession = true, pvp = true,
  onyxia = true, hyjal = true, barrow = true }).best[1], 106)
T.eq("raid case: each of the reference's filter states, plus every raid", S.case(run, { profession = true, pvp = true,
  onyxia = true, hyjal = true, barrow = true }).best[1], 106)
T.eq("raid case: another filter state's own", S.case(run, { pvp = true, onyxia = true, hyjal = true, barrow = true }).best[1], 107)
T.eq("one raid ticked: the raid case for its other filters", S.case(run, { pvp = true, hyjal = true }).best[1], 107)
T.eq("two raids ticked: the same", S.case(run, { pvp = true, hyjal = true, onyxia = true }).best[1], 107)
T.eq("raid ticked, no raid case for its other filters: the reference's", S.case(run, { darkmoon = true, profession = true,
  pvp = true, hyjal = true }).best[1], 106)
T.eq("raid ticked alone: the raid case with no other filters", S.case(run, { onyxia = true }).best[1], 107)
T.eq("raid ticked, reputation: the reference's raid case", S.case(run, { reputation = true, barrow = true }).best[1], 106)
T.eq("raid unticked (false): the reference again", S.case(run, { reputation = true, onyxia = false }).best[1], 101)
T.eq("no raid ticked never reads a raid case", S.case(run, { pvp = true }).best[1], 102)
local oldRun = { cases = { run.cases[1], run.cases[2] } }
T.eq("a run with no raid case, raid ticked: none", S.case(oldRun, { pvp = true, hyjal = true }), nil)
T.eq("a run with no raid case, no raid: as before", S.case(oldRun, { pvp = true }).best[1], 102)
T.eq("no cases at all, raid ticked: none", S.case({}, { hyjal = true }), nil)

-- DPS per weight point, to turn a weight score into the sim's unit: the slope (through 0) of each ranked row's
-- DPS difference on its weight points less its slot's best item's. Head only here: x = 0, -1, -8; y = 0, -0.6, -12.
local headPts = { [101] = 40, [103] = 39, [104] = 32 }
local k = S.perPoint(run, function(inv, id) return inv == 1 and headPts[id] or nil end)
T.near("per point", k, 96.6 / 65)
T.eq("no points: no slope", S.perPoint(run, function() return nil end), nil)

-- A main hand row is a whole weapon setup (its off hand in the 4th field, none for a two-hander), raced against the
-- best set's setup: its weight points are the setup's (main hand plus off hand) less the best setup's, not the main
-- hand's alone. Best: 501 + 701 (50 + 30); 502 + 702 (50 + 20) loses 10, the two-hander 503 (75) loses 5: slope 1.
local wPts = { [16] = { [501] = 50, [502] = 50, [503] = 75 }, [17] = { [701] = 30, [702] = 20 } }
local function wOf(inv, id) return wPts[inv] and wPts[inv][id] end
local setups = { slots = { [16] = { { 501, 0, true, 701 }, { 502, -10, nil, 702 }, { 503, -5 } } } }
T.near("per point: main hand rows are setups", S.perPoint(setups, wOf), 1, 1e-9)
-- The reverse: a best two-hander (75) against a main hand and off hand (80) that gains 5.
local twoHand = { slots = { [16] = { { 503, 0 }, { 501, 5, nil, 701 } } } }
T.near("per point: a pair against a best two-hander", S.perPoint(twoHand, wOf), 1, 1e-9)
-- An off hand without points leaves its setup unmeasured.
local unknownOff = { slots = { [16] = { { 501, 0, true, 701 }, { 502, -10, nil, 702 }, { 503, -5 }, { 502, -1, nil, 799 } } } }
T.near("per point: an unweighed off hand's setup is skipped", S.perPoint(unknownOff, wOf), 1, 1e-9)
-- setupOf(main, off), when given, weighs a whole setup itself (Core's: hit capped on top of the rest of the best set);
-- here it takes 5 off the two-hander (70: -10 for -5 DPS), so the slope is 150 / 200.
T.near("per point: setupOf weighs setups", S.perPoint(setups, wOf, function(main, off)
  return wOf(16, main) + (off and wOf(17, off) or 0) + (main == 503 and -5 or 0)
end), 150 / 200, 1e-9)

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
-- An unraced item never reads better than a raced target: SimGear's weights can move on from the ones the run raced
-- by, and a trinket the sim never saw sorted above its BiS. Capped at 0 (still estimated); against an unraced target
-- (or none raced) the estimate stands.
r = vs(1, 999, 50, 101, 40)
T.eq("unraced above a raced target: capped at 0", r.diff, 0)
T.eq("capped: still estimated", r.estimated, true)
T.eq("capped: says so", r.capped, true)
r = vs(1, 999, 0, 101, 0)
T.eq("unraced beside a raced target the weights see nothing in: capped too", r.diff == 0 and r.capped, true)
T.eq("cell without a worth: an unraced item reads below", S.cellText(0, nil, true), "below BiS")
T.eq("cell without a worth: a raced gain still reads above", S.cellText(6.7, nil, nil), "above BiS")
r = vs(1, 999, 50, 998, 40)
T.eq("unraced against unraced: not capped", r.diff, 15)
T.eq("unraced against unraced: no cap flag", r.capped, nil)
T.eq("below a raced target: not capped", vs(1, 999, 30, 101, 40).capped, nil)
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
-- Unique-equipped groups (unique: { [id] = group }, issue #83): a best set from before the rule can wear two of a
-- group (Watcher's and Warden's Signet). The sim's items that break a group are left out, so weights fill those
-- slots with the best of the group and the best ring outside it. A pick holds its group: the sim's item gives way.
local ringBest = { [1] = 101, [11] = 275976, [12] = 275981 } -- Watcher's and Warden's Signet of Ferocity
local watchers = { [275976] = 710, [275981] = 710, [275968] = 710 }
locked, fromSim = S.locked(ringBest, {}, items, nil, watchers)
T.eq("unique: both signets left out (ring 1)", locked[11], nil)
T.eq("unique: both signets left out (ring 2)", locked[12], nil)
T.eq("unique: not the sim's", fromSim[11] == nil and fromSim[12] == nil, true)
T.eq("unique: other slots kept", locked[1], 101)
locked, fromSim = S.locked(ringBest, { [11] = 275968 }, items, nil, watchers)
T.eq("unique: picked signet kept", locked[11], 275968)
T.eq("unique: the sim's signet gives way to it", locked[12], nil)
locked = S.locked({ [11] = 275976, [12] = 301 }, {}, items, nil, watchers)
T.eq("unique: one of a group is fine", locked[11], 275976)
T.eq("unique: beside a ring outside it", locked[12], 301)
locked = S.locked(ringBest, {}, items)
T.eq("unique: no groups, no change", locked[12], 275981)

-- Points for Bis.pick from the sim (Equip best, the pick menu): the best set's DPS plus the item's difference from
-- the case's best item in its slot, a tie counting as 0; twice the DPS for a two-hander, which fills both hands.
-- weigh(id, item, offHand): weight points, for items the sim didn't rank.
local weights = { [101] = 40, [999] = 30, [301] = 20, [304] = 14 }
local score = S.score(sim, best, function(id) return weights[id] end)
local HEAD, RING, TWO = { slot = "INVTYPE_HEAD" }, { slot = "INVTYPE_FINGER" }, { slot = "INVTYPE_2HWEAPON" }
T.eq("score ranked", score(104, HEAD), 588)
T.eq("score tie", score(103, HEAD), 600)
T.eq("score estimated", score(999, HEAD), 585)
weights[997] = 55
T.near("score capped estimate: just under the raced ties", score(997, HEAD), 599.99)
T.eq("score capped estimate: below a raced tie", score(997, HEAD) < score(103, HEAD), true)
T.eq("score ring tie", score(303, RING), 600)
T.eq("score ring", score(304, RING), 591)
T.eq("score two-hander", score(502, TWO), 1170)
-- An off hand when the best set has a two-hander: what it adds by weights over an empty hand (the main hand is
-- weighed against the two-hander), so a main hand plus off hand weighs as their weight points against it.
weights[701] = 8
T.eq("score off hand against a two-hand best", S.score(sim, { [16] = 501 }, function(id) return weights[id] end)(701, { slot = "INVTYPE_HOLDABLE" }, true), 612)
T.eq("score with no best item in the slot: weights over an empty slot", S.score(sim, {}, function(id) return weights[id] end)(999, HEAD), 645)
T.eq("score unknown: nothing", S.score({ run = run }, best, function() return nil end)(999, HEAD), 0)
-- A raid case's trinket the sim didn't rank (998, off the reference set) beside one it did (402): a ranked trinket
-- reads its row against the ranked one, as the tooltip's arrow does, not weights against the unranked one. So Equip
-- best keeps the sim's order between ranked trinkets (a weights favourite ranked last isn't kept over a better one).
weights[998], weights[403] = 60, 70
local raidTrinkets = S.score(sim, { [13] = 998, [14] = 402 }, function(id) return weights[id] end)
local TRINKET = { slot = "INVTYPE_TRINKET" }
T.eq("score ranked trinket beside an unranked raid BiS: its row", raidTrinkets(403, TRINKET), 585)
T.eq("score the unranked raid BiS itself: the best set's", raidTrinkets(998, TRINKET), 600)
T.eq("score an unranked trinket: weights against the raid BiS", raidTrinkets(997, TRINKET), 592.5)

-- Enchant values (prepped-sim's enchants section): each enchant's DPS gain against no enchant in the slot, on the
-- best set's item, best first; rings under 11. nil for a slot or enchant the sim didn't value.
local hands = S.enchants(run, 10)
T.eq("hands values", hands and #hands, 5)
T.eq("hands best", hands[1].id, 2564)
T.eq("hands best gain", hands[1].gain, 10.5)
T.eq("hands tie", hands[4].tie, true)
T.eq("not a tie", hands[1].tie, nil)
T.eq("ring 2 reads ring 1's values", S.enchants(run, 12)[1].id, 2929)
T.eq("no head values", S.enchants(run, 1), nil)
T.eq("no run", S.enchants(nil, 10), nil)
T.eq("run without enchants", S.enchants({ slots = {} }, 10), nil)

-- A gain as the Enchants rows word it: "+6.2 DPS"; "≈ 0 DPS" within the tie group (no gain the sim can tell from
-- none); "~+6 DPS", whole, estimated from weights.
T.eq("enchant text", S.enchantText(10.5), "+10.5 DPS")
T.eq("enchant text whole", S.enchantText(20), "+20 DPS")
T.eq("enchant text tie", S.enchantText(1.8, true), "≈ 0 DPS")
T.eq("enchant text loss", S.enchantText(-2.26), "-2.3 DPS")
T.eq("enchant text estimated", S.enchantText(6.4, false, true), "~+6 DPS")
T.eq("enchant text estimated small", S.enchantText(0.3, false, true), "~0 DPS")

-- A slot's enchant options: cands (Prepped's enchants for the slot row: { id, name, value = weight points or nil,
-- nexus }) with the sim's gain where it has one, else estimated from weights at perPoint DPS per point (no text
-- when it can't be). Best gain first; unvalued last, in Prepped's order.
local cands = {
  { id = 1887, name = "Agility", value = 7 }, { id = 2564, name = "Superior Agility", value = 15, nexus = true },
  { id = 8206, name = "Greater Agility", value = 10 }, { id = 2613, name = "Threat", value = 0 },
  { id = 2563, name = "Superior Strength", value = 9, nexus = true }, { id = 4444, name = "Riding Skill" },
}
local opts = S.enchantOptions(run, 10, cands, 0.5)
local order = {}
for i, o in ipairs(opts) do order[i] = o.id end
T.eq("options order", table.concat(order, ","), "2564,2563,1887,8206,2613,4444")
T.eq("option simmed text", opts[1].text, "+10.5 DPS")
T.eq("option nexus", opts[1].nexus, true)
T.eq("option name", opts[1].name, "Superior Agility")
T.eq("option tie text", opts[5].text, "≈ 0 DPS")
T.eq("option tie", opts[5].tie, true)
T.eq("option estimated", opts[4].estimated, true)
T.eq("option estimated gain", opts[4].gain, 5)
T.eq("option estimated text", opts[4].text, "~+5 DPS")
T.eq("option unvalued", opts[6].gain, nil)
T.eq("option unvalued text", opts[6].text, nil)
T.eq("option unvalued estimated", opts[6].estimated, true)
T.eq("only simmed enchants Prepped lists", #opts, 6)
-- Without perPoint, an unsimmed enchant has no number.
local noPer = {}
for _, o in ipairs(S.enchantOptions(run, 10, cands)) do noPer[o.id] = o end
T.eq("no perPoint: no estimate", noPer[8206].text, nil)
T.eq("no perPoint: unvalued", noPer[8206].gain, nil)
T.eq("no values for the slot: nil", S.enchantOptions(run, 1, cands, 0.5), nil)

-- The to-do target: the simmed option with the highest gain, Nexus Crystal enchants skipped when skipNexus; nil
-- when no simmed option is left (weights decide, as without sim data).
T.eq("target", S.enchantTarget(opts).id, 2564)
T.eq("target without Nexus", S.enchantTarget(opts, true).id, 1887)
T.eq("target ignores estimated", S.enchantTarget({ { id = 1, gain = 9, estimated = true }, { id = 2, gain = 3 } }).id, 2)
T.eq("no simmed target", S.enchantTarget({ { id = 1, gain = 9, estimated = true } }), nil)
T.eq("only Nexus simmed, skipped", S.enchantTarget({ { id = 1, gain = 9, nexus = true } }, true), nil)

-- Provenance (About, the legend's hover) and the header's short line.
T.eq("provenance", S.provenance(run), "Rankings: wowsims/forever v1.0.25, run 2026-12-06, Pre-raid, single target")
T.eq("provenance without a run", S.provenance(nil), "Rankings: estimated from weights")
T.eq("short provenance", S.provenanceShort(run), "wowsims v1.0.25 · 2026-12-06 · Pre-raid")
T.eq("short provenance without a run", S.provenanceShort(nil), "Rankings: estimated from weights")
-- An AoE setup with no AoE run falls back to weights and says why (#88), in the header too.
T.eq("provenance: no aoe run", S.provenance(nil, nil, nil, "aoe"), "Rankings: estimated from weights (no AoE sim yet)")
T.eq("short provenance: no aoe run", S.provenanceShort(nil, nil, "aoe"), "Rankings: estimated from weights (no AoE sim yet)")
T.eq("set aside wins over no aoe run", S.provenance(nil, "Custom", nil, "aoe"), "Rankings: estimated from Custom weights (sim set aside)")
-- prepped-sim#26: a run names the prepped-sim commit that made it (pipeline). The reader goes by field name, so the
-- new field changes nothing a player sees.
local stamped = {}
for k, v in pairs(run) do stamped[k] = v end
stamped.pipeline = "9ab4cb5f0e1d2c3b4a5968778695a4b3c2d1e0f9"
T.eq("provenance ignores pipeline", S.provenance(stamped), S.provenance(run))
T.eq("short provenance ignores pipeline", S.provenanceShort(stamped), S.provenanceShort(run))
T.eq("best ignores pipeline", S.best(stamped), S.best(run))
local stampedAll = { FERAL_CAT = { preraid = { single = stamped } } }
T.eq("a stamped run reads", S.run(stampedAll, "FERAL_CAT"), stamped)
T.eq("a stamped spec has a run", S.has(stampedAll, "FERAL_CAT"), true)
-- A preset or Custom weights chosen for a simmed spec set the sim aside, and the header says so.
T.eq("provenance set aside", S.provenance(nil, "MythicSim"), "Rankings: estimated from MythicSim weights (sim set aside)")

-- Near ties (a case's near list: alternatives to its best set within 0.5% of its figure, 2 DPS on 400, each { diff = its DPS minus best's,
-- swap = { [inv] = id }, only the slots that differ }). Like a tie, a near tie goes to what you wear: the
-- alternative applies when you wear every item in its swap, a ring or trinket in either of its slots. Several:
-- the highest diff. One past Sim.NEAR_SHARE of the run's best figure (data with a wider bound) never applies; the
-- share is the owner's, one for every role (2026-12-07).
local nearCase = { best = { [3] = 151, [8] = 152, [9] = 153, [11] = 301, [12] = 302, [13] = 401, [14] = 402 }, near = {
  { diff = -0.4, swap = { [11] = 303 } },
  { diff = -1.8, swap = { [3] = 161, [8] = 162, [9] = 163 } },
  { diff = -1.9, swap = { [3] = 161 } },
  { diff = -2.5, swap = { [13] = 403 } },
} }
T.eq("near share", S.NEAR_SHARE, 0.005)
local run400 = { dps = 400 }
T.eq("near window: 0.5% of the best set's DPS", S.nearWindow(run400), 2)
T.eq("near window: of a healer's HPS", S.nearWindow({ metric = "hps", hps = 466 }), 2.33)
T.eq("near window: of a tank's TMI", S.nearWindow({ metric = "tmi", tmi = 1405 }), 7.025)
T.eq("near window: no run, none", S.nearWindow(nil), 0)
local near0 = S.near
-- hidden(id): an item the filters hide (an unticked raid's loot in the raid case): a swap holding one never applies.
T.eq("near: a swap with a hidden item doesn't apply", near0(nearCase, { [3] = 161, [8] = 162, [9] = 163 }, run400,
  function(id) return id == 162 end).diff, -1.9)
T.eq("near: nothing hidden, as before", near0(nearCase, { [3] = 161, [8] = 162, [9] = 163 }, run400,
  function() return false end).diff, -1.8)
S = setmetatable({ near = function(c, w) return near0(c, w, run400) end }, { __index = S })
local alt = S.near(nearCase, { [3] = 161, [8] = 162, [9] = 163 })
T.eq("near: wearing the whole swap", alt and alt.diff, -1.8)
T.eq("near: its swap", alt and alt.swap[8], 162)
T.eq("near: wearing part of a swap, the one it covers", S.near(nearCase, { [3] = 161, [8] = 162 }).diff, -1.9)
T.eq("near: wearing none", S.near(nearCase, { [3] = 151 }), nil)
T.eq("near: nothing worn", S.near(nearCase, {}), nil)
T.eq("near: no near list", S.near({ best = {} }, { [3] = 161 }), nil)
T.eq("near: no case", S.near(nil, { [3] = 161 }), nil)
T.eq("near: a ring in the other slot", S.near(nearCase, { [12] = 303 }).diff, -0.4)
T.eq("near: several apply, the highest diff", S.near(nearCase, { [3] = 161, [8] = 162, [9] = 163, [11] = 303 }).diff, -0.4)
T.eq("near: past 2 DPS (0.5% of 400) never applies", S.near(nearCase, { [14] = 403 }), nil)
T.eq("near: on 600 DPS the window is 3", near0(nearCase, { [14] = 403 }, { dps = 600 }).diff, -2.5)
T.eq("near: an empty swap never applies", S.near({ near = { { diff = 0, swap = {} } } }, {}), nil)
S = getmetatable(S).__index

-- The best set with a near tie's swap over it (for Sim.locked); a two-hander swapped into the main hand empties
-- the off hand (a swap can't list an empty slot). No alternative: best as it is.
local withNear = S.withNear(nearCase.best, nearCase.near[2], items)
T.eq("with near: swapped shoulder", withNear[3], 161)
T.eq("with near: swapped wrist", withNear[9], 163)
T.eq("with near: the rest kept", withNear[11], 301)
T.eq("with near: best untouched", nearCase.best[3], 151)
T.eq("without near: best", S.withNear(nearCase.best, nil, items), nearCase.best)
withNear = S.withNear({ [16] = 506, [17] = 701 }, { diff = -1, swap = { [16] = 505 } }, items)
T.eq("with near: a two-hander", withNear[16], 505)
T.eq("with near: empties the off hand", withNear[17], nil)

-- With a near tie in force (sim.near, the alternative in BiS, and sim.best, the case's best set): in a slot it
-- swaps, its item and the best set's item it replaced both read ≈ BiS, each at its DPS against the best set (the
-- alternative's diff, and 0), whichever of them is the target. Others measure against the swapped-in item as a ≈
-- row at the alternative's diff.
local nearSim = { run = run, perPoint = 1.5, best = { [1] = 101, [11] = 301, [12] = 302 },
  near = { diff = -1.8, swap = { [1] = 104, [11] = 304 } } }
local function nvs(inv, id, pts, tid, tpts) return S.versus(nearSim, inv, { id = id, points = pts }, { id = tid, points = tpts }) end
r = nvs(1, 104, 30, 104, 30)
T.eq("near: swapped-in item against itself", r.diff, -1.8)
T.eq("near: swapped-in item ≈", r.tie, true)
r = nvs(1, 101, 40, 104, 30)
T.eq("near: the best's item", r.diff, 0)
T.eq("near: the best's item ≈", r.tie, true)
r = nvs(1, 104, 30, 101, 40)
T.eq("near: swapped-in item against the best's", r.diff, -1.8)
T.eq("near: swapped-in item against the best's ≈", r.tie, true)
r = nvs(1, 103, 39, 104, 30)
T.near("near: a ≈ row against the swapped-in item", r.diff, 1.2)
T.eq("near: a ≈ row stays ≈", r.tie, true)
r = nvs(1, 999, 30, 104, 30)
T.eq("near: unranked still estimated", r.estimated, true)
r = nvs(12, 304, 14, 304, 14)
T.eq("near: a ring in the other slot", r.diff, -1.8)
T.eq("near: ring ≈", r.tie, true)
T.eq("near: the best's ring it replaced", nvs(12, 301, 20, 304, 14).tie, true)
r = nvs(1, 104, 30, 104, 30)
T.eq("near: dps text", S.dpsText(r.diff), "-1.8 DPS")
-- Points for Equip best and the pick menu: the swapped-in item ties the best's, so what you wear wins.
local nearScore = S.score(nearSim, nearSim.best, function(id) return weights[id] end)
T.eq("near: score the swapped-in item", nearScore(104, HEAD), 600)
T.eq("near: score the best's item", nearScore(101, HEAD), 600)

-- A swap value of 0 leaves the slot empty (the off hand beside a two-hander): it applies only when that slot is
-- empty, and withNear clears it.
local zeroCase = { best = { [16] = 506, [17] = 701 }, near = { { diff = -1, swap = { [16] = 505, [17] = 0 } } } }
T.eq("near 0: the slot empty", S.near(zeroCase, { [16] = 505 }, run400).diff, -1)
T.eq("near 0: something in the slot", S.near(zeroCase, { [16] = 505, [17] = 701 }, run400), nil)
T.eq("near 0: the rest not worn", S.near(zeroCase, {}, run400), nil)
withNear = S.withNear(zeroCase.best, zeroCase.near[1], {})
T.eq("with near 0: the slot cleared", withNear[17], nil)
T.eq("with near 0: the rest swapped", withNear[16], 505)

-- The raid case's own rows (prepped-sim#51, cases[n].slots, raced against its own best set): Sim.caseRun reads them in
-- place of the reference's rows while that case is in force; everything else is the run's. A run whose raid case has
-- no slots (files from before #51), or the reference case, reads the run as it is.
do
  local raidRun = { dps = 700, slots = { [1] = { { 101, 0 }, { 102, -5 } }, [13] = { { 401, 0 }, { 402, -2 } } },
    cases = { { filters = { "profession+pvp" }, best = { [1] = 101, [13] = 401 } },
      { filters = { "barrow+hyjal+onyxia+profession+pvp" }, best = { [1] = 901, [13] = 902 },
        slots = { [1] = { { 901, 0 }, { 101, -12.3 } }, [13] = { { 902, 0 }, { 401, -3.2, true } } } } },
    estimated = { [555] = true } }
  local raids = { barrow = true, hyjal = true, onyxia = true, profession = true, pvp = true }
  local v = S.caseRun(raidRun, raids)
  T.eq("raid case: its own head row", S.row(v, 1, 101).delta, -12.3)
  T.eq("raid case: its best at 0", S.row(v, 1, 901).delta, 0)
  T.eq("raid case: trinket tie", S.row(v, 14, 401).tie, true)
  T.eq("raid case: a reference-only row is gone", S.row(v, 1, 102), nil)
  T.eq("raid case: the rest is the run's", v.dps, 700)
  T.eq("raid case: estimated is the run's", v.estimated[555], true)
  T.eq("raid case: the case still resolves", S.case(v, raids).best[1], 901)
  T.eq("raid case view: the same table each time", S.caseRun(raidRun, raids), v)
  T.eq("a partial raid mix reads the raid case too", S.row(S.caseRun(raidRun, { hyjal = true, profession = true, pvp = true }), 1, 101).delta, -12.3)
  T.eq("reference: the run itself", S.caseRun(raidRun, { profession = true, pvp = true }), raidRun)
  raidRun.cases[2].slots = nil
  T.eq("a raid case without slots: the run itself", S.caseRun(raidRun, raids), raidRun)
  T.eq("no run", S.caseRun(nil, raids), nil)
end

-- A case whose best set names an item the data doesn't have goes (the reference stands in); the reference and the raid
-- case stay; an empty slot (0) is no item.
do
  local function case(key, id) return { filters = { key }, best = { [1] = id, [17] = 0 } } end
  local run = { cases = { case("profession+pvp", 9), case("", 9), case("pvp", 1), case("barrow+hyjal+onyxia+pvp", 9) } }
  ns.Sim.dropUnknown(run, function(id) return id == 1 end)
  local keys = {}
  for i, c in ipairs(run.cases) do keys[i] = c.filters[1] end
  T.eq("unknown item: case dropped", table.concat(keys, " "), "profession+pvp pvp barrow+hyjal+onyxia+pvp")
  T.eq("no run: nothing", ns.Sim.dropUnknown(nil, function() return false end), nil)
end

T.done()
