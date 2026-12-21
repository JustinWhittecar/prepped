local T = dofile("test/lib.lua")
local ns = T.load({}, "Rank.lua", "Sim.lua", "Bis.lua", "Tooltip.lua")
local TT = ns.Tooltip

-- Where an item can go -----------------------------------------------------------------------------
local p = TT.placesFor("INVTYPE_HEAD")
T.eq("head: one place", #p, 1)
T.eq("head goes on 1", p[1].inv, 1)
p = TT.placesFor("INVTYPE_ROBE")
T.eq("robe goes on chest", p[1].inv, 5)
p = TT.placesFor("INVTYPE_FINGER")
T.eq("ring: two places", #p, 2)
T.eq("ring first place", p[1].inv, 11)
T.eq("ring second place", p[2].inv, 12)
p = TT.placesFor("INVTYPE_2HWEAPON")
T.eq("two-hander on 16", p[1].inv, 16)
T.eq("two-hander marked", p[1].twoHand, true)
p = TT.placesFor("INVTYPE_WEAPON", false)
T.eq("one-hander without dual wield: main hand only", #p, 1)
p = TT.placesFor("INVTYPE_WEAPON", true)
T.eq("one-hander with dual wield: either hand", #p, 2)
T.eq("second hand is the off hand", p[2].offHand, true)
-- The spec's main attack needs a dagger (SimGear's mainDagger) and this weapon isn't one: never the main hand.
p = TT.placesFor("INVTYPE_WEAPON", true, true)
T.eq("barred one-hander, dual wield: off hand only", #p == 1 and p[1].inv, 17)
T.eq("barred one-hander valued as an off hand", p[1].offHand, true)
T.eq("barred one-hander, no dual wield: nowhere", TT.placesFor("INVTYPE_WEAPON", false, true), nil)
T.eq("barred main-hand-only weapon: nowhere", TT.placesFor("INVTYPE_WEAPONMAINHAND", true, true), nil)
T.eq("barred from both hands: nowhere", TT.placesFor("INVTYPE_WEAPON", true, true, true), nil)
T.eq("barred off-hand-only weapon: nowhere", TT.placesFor("INVTYPE_WEAPONOFFHAND", true, false, true), nil)
T.eq("a dagger (not barred) still goes in the main hand", TT.placesFor("INVTYPE_WEAPON", true, false)[1].inv, 16)
-- An off-hand-only weapon (Left-Handed Claw) is only gear for a dual wielder, by Bis's own rule.
p = TT.placesFor("INVTYPE_WEAPONOFFHAND", true)
T.eq("off-hand weapon with dual wield: one place", #p, 1)
T.eq("off-hand weapon with dual wield goes on 17", p[1].inv, 17)
T.eq("off-hand weapon with dual wield is valued as an off hand", p[1].offHand, true)
T.eq("off-hand weapon without dual wield has no place", TT.placesFor("INVTYPE_WEAPONOFFHAND", false), nil)
T.eq("off-hand weapon, dual wield not given: no place", TT.placesFor("INVTYPE_WEAPONOFFHAND"), nil)
p = TT.placesFor("INVTYPE_HOLDABLE", false)
T.eq("held in off hand without dual wield still on 17", p[1].inv, 17)
p = TT.placesFor("INVTYPE_SHIELD")
T.eq("shield on 17", p[1].inv, 17)
T.eq("non-gear has no place", TT.placesFor("INVTYPE_TABARD"), nil)
T.eq("shirts aren't gear either", TT.placesFor("INVTYPE_BODY"), nil)
T.eq("an empty equip location isn't gear", TT.placesFor(""), nil)

-- Single slot: % of BiS against that slot's BiS, the gain capped at BiS as gearPart caps it --------------
local base = { bis = { [1] = 100 }, worn = { [1] = 60 }, total = 1000 }
local function with(t, extra) local o = {} for k, v in pairs(t) do o[k] = v end for k, v in pairs(extra) do o[k] = v end return o end

local r = TT.evaluate(with(base, { places = { { inv = 1, points = 87 } } }))
T.near("87 of 100 BiS points", r.pct, 0.87)
T.near("gain: 27 of 1000 readiness points", r.gain, 0.027)

r = TT.evaluate(with(base, { places = { { inv = 1, points = 130 } } }))
T.near("better than BiS shows above 100%", r.pct, 1.3)
T.near("but gains only up to BiS", r.gain, 0.04)

r = TT.evaluate(with(base, { places = { { inv = 1, points = 40 } } }))
T.near("a downgrade has its %", r.pct, 0.4)
T.eq("and no gain", r.gain, nil)

r = TT.evaluate(with(base, { places = { { inv = 1, points = 60, worn = true } } }))
T.eq("the worn item gains nothing", r.gain, nil)
T.eq("and says it is worn", r.worn, true)

r = TT.evaluate({ bis = { [1] = 100 }, worn = {}, total = 1000, places = { { inv = 1, points = 50 } } })
T.near("an empty slot gains the whole item", r.gain, 0.05)

r = TT.evaluate({ bis = {}, worn = {}, total = 1000, places = { { inv = 1, points = 50 } } })
T.eq("no BiS for the slot: nothing to compare", r, nil)

r = TT.evaluate(with(base, { places = { { inv = 1, points = 70, setGain = 10 } } }))
T.near("a set bonus it completes counts", r.gain, 0.02) -- 10 item + 10 set

r = TT.evaluate(with(base, { places = { { inv = 1, points = 80, setGain = -30 } } }))
T.eq("a set it breaks can make it no upgrade", r.gain, nil)

r = TT.evaluate(with(base, { total = 0, places = { { inv = 1, points = 80 } } }))
T.eq("no readiness total: no gain", r.gain, nil)

-- Pairs: against the weaker BiS piece (the bar to make the pair), replacing the weaker worn one -----------
local rings = { bis = { [11] = 50, [12] = 40 }, worn = { [11] = 45, [12] = 20 }, total = 1000 }
r = TT.evaluate(with(rings, { places = { { inv = 11, points = 36 }, { inv = 12, points = 36 } } }))
T.near("ring % of the weaker BiS ring", r.pct, 0.9)
T.near("replaces the weaker worn ring", r.gain, 0.016) -- min(36+45, 90) - 65
T.eq("the slot it replaces", r.inv, 12)

r = TT.evaluate(with(rings, { places = { { inv = 11, points = 60 }, { inv = 12, points = 60 } } }))
T.near("a pair caps at the BiS pair", r.gain, 0.025) -- min(60+45, 90) - 65

r = TT.evaluate(with(rings, { places = { { inv = 11, points = 30, setGain = 30 }, { inv = 12, points = 30 } } }))
T.eq("a set gain on one side picks that side", r.inv, 11)
T.near("its gain", r.gain, 0.015) -- min(30+20, 90) - 65 + 30

r = TT.evaluate(with(rings, { id = 7, bisIDs = { [11] = 7, [12] = 8 }, places = { { inv = 11, points = 50 }, { inv = 12, points = 50 } } }))
T.near("the stronger BiS ring is 100% of itself, not of the weaker", r.pct, 1)

-- Weapons: one group, BiS of both hands together ------------------------------------------------------------
local staff = { bis = { [16] = 200 }, worn = { [16] = 150 }, wornTwoHand = true, total = 1000 }
r = TT.evaluate(with(staff, { places = { { inv = 16, points = 180, twoHand = true } } }))
T.near("two-hander against a two-hand BiS", r.pct, 0.9)
T.near("two-hander gain", r.gain, 0.03)

local dual = { bis = { [16] = 120, [17] = 80 }, worn = { [16] = 100, [17] = 50 }, total = 1000 }
r = TT.evaluate(with(dual, { places = { { inv = 16, points = 180, twoHand = true } } }))
T.near("two-hander against the BiS pair", r.pct, 0.9)
T.near("it replaces both hands", r.gain, 0.03) -- 180 - 150

r = TT.evaluate(with(dual, { places = { { inv = 17, points = 60, offHand = true } } }))
T.near("off hand against the BiS off hand", r.pct, 0.75)
T.near("off hand gain keeps the main hand", r.gain, 0.01)

r = TT.evaluate(with(staff, { places = { { inv = 16, points = 120 } } }))
T.near("one-hander against a two-hand BiS", r.pct, 0.6)
T.eq("a one-hander alone loses to the staff", r.gain, nil)

r = TT.evaluate(with(staff, { places = { { inv = 17, points = 40, offHand = true } } }))
T.near("off hand with a two-hand BiS: against the two-hander", r.pct, 0.2)
T.eq("an off hand for a staff wearer drops the staff", r.gain, nil)

-- The line ---------------------------------------------------------------------------------------------------
T.eq("line with a gain", TT.line(nil, { pct = 0.874, gain = 0.04 }), "Prepped: 87% of BiS · +4% readiness")
T.eq("small gains keep a decimal", TT.line(nil, { pct = 0.5, gain = 0.004 }), "Prepped: 50% of BiS · +0.4% readiness")
T.eq("a gain under 0.05% shows none", TT.line(nil, { pct = 0.5, gain = 0.0004 }), "Prepped: 50% of BiS")
T.eq("no gain", TT.line(nil, { pct = 0.4 }), "Prepped: 40% of BiS")
T.eq("worn", TT.line(nil, { pct = 1, worn = true }), "Prepped: 100% of BiS · worn")
-- A setup's line, scored against its equipment set: "in set" in place of "worn".
T.eq("in set", TT.line("RAWRBEAR", { pct = 1, worn = true }, nil, "in set"), "Prepped (RAWRBEAR): 100% of BiS · in set")
T.eq("labelled spec", TT.line("Bear", { pct = 0.92, gain = 0.01 }), "Prepped (Bear): 92% of BiS · +1% readiness")
T.eq("never below 0%", TT.line(nil, { pct = -0.2 }), "Prepped: 0% of BiS")
T.eq("unscored", TT.line(nil, nil), "Not scored by Prepped")
T.eq("unscored for a spec", TT.line("Bear", nil), "Not scored by Prepped (Bear)")

-- The upgrade arrow: on a line with a readiness gain, and the same test marks bag icons.
T.eq("upgrade arrow on a gain", TT.line(nil, { pct = 0.874, gain = 0.04 }, "^ "), "^ Prepped: 87% of BiS · +4% readiness")
T.eq("no arrow without a gain", TT.line(nil, { pct = 0.4 }, "^ "), "Prepped: 40% of BiS")
T.eq("no arrow under the shown gain", TT.line(nil, { pct = 0.5, gain = 0.0004 }, "^ "), "Prepped: 50% of BiS")
T.eq("no arrow when worn", TT.line(nil, { pct = 1, worn = true, gain = 0.1 }, "^ "), "Prepped: 100% of BiS · worn")
T.eq("isUpgrade", TT.isUpgrade({ pct = 0.5, gain = 0.01 }), true)
T.eq("isUpgrade: tiny gain", TT.isUpgrade({ pct = 0.5, gain = 0.0004 }), false)
T.eq("isUpgrade: unscored", TT.isUpgrade(nil), false)

-- Sim rankings (opts.sim = { run, perPoint }; fixture best set 600 DPS): the item as a share of its slot's BiS, as a
-- weights line is (owner 2026-12-09, #81): (ref + diff) / ref, ref the slot BiS's worth (Sim.slotRef: its 40 weight
-- points at 1.5 DPS each, 60 DPS), and an upgrade's DPS gain over what you wear. A tie (≈ BiS)
-- counts as the best set's own, so it never gains on a BiS or another tie. Items the sim didn't rank are
-- estimated from weight points (perPoint DPS each).
assert(loadfile("test/fixtures/FERAL_CAT.lua"))("Prepped", ns)
local sim = { run = ns.Sim.run(ns.SimRankings, "FERAL_CAT"), perPoint = 1.5 }
local function simEval(id, points, wornID, wornPts, extra)
  local o = { sim = sim, id = id, bis = { [1] = 40 }, bisIDs = { [1] = 101 }, worn = { [1] = wornPts }, wornIDs = { [1] = wornID },
    total = 1000, places = { { inv = 1, points = points, worn = wornID == id } } }
  for k, v in pairs(extra or {}) do o[k] = v end
  return TT.evaluate(o)
end
r = simEval(104, 30, 999, 20) -- worn: unranked, estimated (20 - 40) * 1.5 = -30 DPS
T.eq("sim diff", r.diff, -12)
T.near("sim gain over the worn item", r.gain, 18 / 600)
T.eq("sim line", TT.line(nil, r, "^ "), "^ Prepped: 80% of BiS · +3% DPS")
T.eq("sim upgrade", TT.isUpgrade(r), true)
r = simEval(103, 39, 101, 40)
T.eq("tie line", TT.line(nil, r, "^ "), "Prepped: ≈ BiS")
T.eq("a tie over the worn BiS: no arrow", TT.isUpgrade(r), false)
r = simEval(103, 39, 104, 30)
T.eq("a tie over a worse worn item: an upgrade", TT.line(nil, r, "^ "), "^ Prepped: ≈ BiS · +2% DPS")
r = simEval(999, 38, 104, 30) -- (38 - 40) * 1.5 = -3 DPS, estimated
T.eq("estimated line", TT.line(nil, r, "^ "), "^ Prepped: ~95% of BiS (estimated from weights) · +1.5% DPS")
r = simEval(104, 30, 104, 30)
T.eq("worn sim line", TT.line(nil, r, "^ "), "Prepped: 80% of BiS · worn")
T.eq("worn: no arrow", TT.isUpgrade(r), false)
r = simEval(101, 40, 104, 30)
T.eq("the BiS itself", TT.line(nil, r, "^ "), "^ Prepped: BiS · +2% DPS")
-- Rings: replaces the worn ring it gains most on.
r = TT.evaluate({ sim = sim, id = 303, bis = { [11] = 20, [12] = 20 }, bisIDs = { [11] = 301, [12] = 302 },
  worn = { [11] = 20, [12] = 14 }, wornIDs = { [11] = 301, [12] = 304 }, total = 1000,
  places = { { inv = 11, points = 19 }, { inv = 12, points = 19 } } })
T.eq("ring replaces the weaker", r.inv, 12)
T.eq("ring line", TT.line(nil, r), "Prepped: ≈ BiS · +1.5% DPS")

-- A tie reads plain ≈ BiS, whatever its DPS.
T.eq("tie at 0 DPS", TT.line(nil, { sim = true, tie = true, diff = 0.02, dps = 600 }), "Prepped: ≈ BiS")

-- A near tie in force (sim.near: worn head 104 swapped in for the best set's 101 at -1.8 DPS as a set; its own row
-- is -12): the swapped-in item reads ≈ BiS with the alternative's DPS, the best set's own item plain ≈ BiS, and
-- neither is an upgrade on the other.
local nearSim = { run = sim.run, perPoint = 1.5, best = { [1] = 101 }, near = { diff = -1.8, swap = { [1] = 104 } } }
local function nearEval(id, points)
  return TT.evaluate({ sim = nearSim, id = id, bis = { [1] = 30 }, bisIDs = { [1] = 104 }, worn = { [1] = 30 }, wornIDs = { [1] = 104 },
    total = 1000, places = { { inv = 1, points = points, worn = id == 104 } } })
end
T.eq("near: the worn swapped-in item", TT.line(nil, nearEval(104, 30), "^ "), "Prepped: ≈ BiS · worn")
r = nearEval(101, 40)
T.eq("near: the best set's item", TT.line(nil, r, "^ "), "Prepped: ≈ BiS")
T.eq("near: the best set's item no arrow", TT.isUpgrade(r), false)
r = nearEval(103, 39)
T.eq("near: a ≈ row", TT.line(nil, r, "^ "), "Prepped: ≈ BiS")

-- Every spec's line on one scale: a weights line and a sim line both say "% of BiS", higher is better (#81).
T.eq("one scale: sim", TT.line("Cat", { sim = true, diff = -18, ref = 120, dps = 600 }), "Prepped (Cat): 85% of BiS")
T.eq("one scale: weights", TT.line("Resto", { pct = 0.14 }), "Prepped (Resto): 14% of BiS")
-- The same basis: an estimate reads exactly what the weights line would (38 of the BiS's 40 points: 95%).
r = simEval(999, 38, 104, 30)
T.eq("unraced item, a BiS with no worth: below",
  TT.line(nil, { sim = true, diff = 0, estimated = true, gainDPS = 0, dps = 600, run = {} }):match("%a+ BiS"), "below BiS")
T.eq("estimate = weights share", ns.Sim.shareText(r.diff, r.ref), TT.line(nil, { pct = 38 / 40 }):match("(%d+%%)"))
-- No worth to measure against (no DPS per point): the line says which side of BiS, with no figure.
T.eq("no slot worth: below", TT.line(nil, { sim = true, diff = -18, dps = 600 }), "Prepped: below BiS")
T.eq("no slot worth: above", TT.line(nil, { sim = true, diff = 5, dps = 600 }), "Prepped: above BiS")

-- An item you already have: where it is, in place of where it drops --------------------------------------
T.eq("in your bags", TT.ownedLine("bags"), "In your bags")
T.eq("in your bank", TT.ownedLine("bank"), "In your bank")
T.eq("worn: the Prepped line already says so", TT.ownedLine("worn"), nil)
T.eq("not owned: no line", TT.ownedLine(nil), nil)

-- Hit caps (prepped-sim#48): a place's bisHit (the item's hit on top of the rest of BiS's, beyond its linear points)
-- and opts.bisHit (BiS's own) price "% of BiS"; its wornHit (the hit past the cap the swap frees in what you wear) joins
-- the readiness gain. Shoulders worth 44 linear, 4 of it hit past the cap in BiS; BiS's shoulders 40, no hit.
local capped = TT.evaluate({ places = { { inv = 3, points = 44, bisHit = -4, wornHit = 2 } }, bis = { [3] = 40 }, worn = { [3] = 30 },
  bisHit = { [3] = 0 }, total = 100 })
T.near("capped: % of BiS on capped points", capped.pct, 40 / 40)
T.near("capped: the gain adds the hit it frees", capped.gain, (40 - 30 + 2) / 100)
local hitBis = TT.evaluate({ places = { { inv = 3, points = 40 } }, bis = { [3] = 44 }, worn = {}, bisHit = { [3] = -4 }, total = 100 })
T.near("capped: BiS's own hit past the cap lowers its bar", hitBis.pct, 1)
local pair = TT.evaluate({ places = { { inv = 11, points = 30, bisHit = -3 }, { inv = 12, points = 30, bisHit = -3 } },
  bis = { [11] = 30, [12] = 28 }, worn = {}, bisHit = { [11] = 0, [12] = -1 }, total = 100 })
T.near("capped pair: against the weaker capped BiS ring", pair.pct, 27 / 27)
local twoHand = TT.evaluate({ places = { { inv = 16, twoHand = true, points = 100, bisHit = -10 } }, bis = { [16] = 90 }, worn = {},
  bisHit = { [16] = 0 }, total = 100 })
T.near("capped two-hander", twoHand.pct, 1)
-- Sim estimates read their own weight points (Core.weigher's): simPoints, simBis and simWorn in place of the weights'.
r = simEval(999, 50, nil, 0, { places = { { inv = 1, points = 50, simPoints = 36 } }, simBis = { [1] = 40 }, simWorn = {} })
local plainEst = simEval(999, 36, nil, 0)
T.near("sim estimate on simPoints and simBis", r.diff, plainEst.diff)

T.done()
