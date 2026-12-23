-- Tank sim rankings (prepped-sim milestone 4, prepped-sim #12): Feral bear only. A tank run ranks sets by TMI (lower
-- takes less damage) among those at or above a threat floor; its figures are TMI differences against the best set
-- (best's TMI minus the item's: negative takes more damage). Warrior and Paladin tanks keep SimGear's weights.
-- Values come from test/fixtures/FERAL_BEAR.lua (made up) and test/fixtures/FERAL_CAT.lua (DPS, for what stays).
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua", "SlotPanel.lua", "Rank.lua", "Bis.lua", "Tooltip.lua")
assert(loadfile("test/fixtures/FERAL_CAT.lua"))("Prepped", ns)
assert(loadfile("test/fixtures/FERAL_BEAR.lua"))("Prepped", ns)
local S, all = ns.Sim, ns.SimRankings
local bear = S.run(all, "FERAL_BEAR", "preraid", "single", "DRUID")
local cat = S.run(all, "FERAL_CAT")

-- The run, its metric and its best set's figure: TMI.
T.eq("bear run", bear and bear.tmi, 2000)
T.eq("has: bear", S.has(all, "FERAL_BEAR", "DRUID"), true)
T.eq("tmi unit", S.metric(bear).unit, "TMI")
T.eq("best tmi", S.best(bear), 2000)
-- Warrior and Paladin tanks: no run, so weights.
T.eq("no warrior or paladin tank run", S.run(all, "PROTECTION", "preraid", "single", "WARRIOR"), nil)
T.eq("has: protection", S.has(all, "PROTECTION", "PALADIN"), false)
T.eq("protection provenance", S.provenance(S.run(all, "PROTECTION", "preraid", "single", "WARRIOR")),
  "Rankings: estimated from weights")
T.eq("a tank has the AoE switch", S.switch(all, "FERAL_BEAR", "DRUID"), "aoe")

-- The cells read as a share of the slot's BiS (#79, #81, owner 2026-12-09): ref, the slot BiS's worth in TMI (its
-- weight points at the run's TMI per point), here 80: -40 TMI is 50%; a gain reads "2% less damage taken".
T.eq("tmi cell", S.cellText(-40, false, false, bear, false, 80), "50%")
T.eq("tmi cell decimal", S.cellText(-0.3, false, false, bear, false, 80), "99.6%")
T.eq("tmi cell tie", S.cellText(-4.1, true, false, bear, false, 80), "≈ BiS")
local figures = { metric = "tmi", tmi = 20000 }
T.eq("menu tie with its gap", S.menuText(-80, true, false, figures, false, 80), "≈ BiS, -0.4%")
T.eq("menu tie ahead", S.menuText(40, true, false, figures, false, 80), "≈ BiS, +0.2%")
T.eq("menu tie that rounds to 0", S.menuText(-5, true, false, figures, false, 80), "≈ BiS")
T.eq("menu tie in HPS", S.menuText(-4.2, true, false, { metric = "hps", hps = 500 }), "≈ BiS, -4.2 HPS")
T.eq("menu: no tie, the cell's share", S.menuText(-40, false, false, figures, false, 80), "50%")
T.eq("menu: low threat", S.menuText(nil, false, false, figures, true), "Low threat")
T.eq("tmi cell estimated", S.cellText(-57, false, true, bear, false, 80), "~29%")
T.eq("tmi cell without a worth", S.cellText(-40, false, false, bear), "below BiS")
T.eq("tmi cell above BiS without a worth", S.cellText(5, false, false, bear), "above BiS")
-- The difference itself (a gain's figure): a share of the best set's TMI.
T.eq("tmi text", S.text(-40, 2000, false, false, bear), "-2%")
T.eq("tmi diff text", S.diffText(-40, bear), "-40 TMI")
T.eq("tmi gain text", S.gainText(40, 2000, bear), "2% less damage taken")
T.eq("dps gain text unchanged", S.gainText(18, 600, cat), "+3% DPS")

-- Enchant values as a share of the best set's TMI taken off, like the cells: no TMI outside the legend hover (#79);
-- DPS's unchanged.
T.eq("tmi enchant text", S.enchantText(31.2, false, false, bear), "+1.6%")
T.eq("tmi enchant tie", S.enchantText(0.4, true, false, bear), "≈ 0%")
T.eq("tmi enchant estimated", S.enchantText(57, false, true, bear), "~+3%")
T.eq("dps enchant text unchanged", S.enchantText(6.2, false, false), "+6.2 DPS")

-- Provenance: the boss model and the threat floor, in About and the legend's hover.
T.eq("tank provenance", S.provenance(bear),
  "Rankings: wowsims/forever v1.0.30, run 2026-12-08, Pre-raid, single target vs the UBRS pooled boss model "
  .. "(real boss kills), ranked by TMI (lower is better) above a 589 TPS threat floor")
-- A best set under the floor (nothing clears it): said in the provenance.
local low = setmetatable({ tps = 500 }, { __index = bear })
T.eq("best set below the floor", S.provenance(low):find("best set below the threat floor (500 TPS)", 1, true) ~= nil, true)

-- One faction per run (the reference profile's: Alliance, the owner's). A player of the other side reads it with that
-- side's items out of BiS (Bis.hiddenBy's "unavailable"), their slots filled by weights, and the header says so.
local allied = setmetatable({ faction = "Alliance" }, { __index = bear })
T.eq("same side: nothing added", S.provenance(allied, nil, "Alliance"), S.provenance(bear))
T.eq("other side: said", S.provenance(allied, nil, "Horde"), S.provenance(bear) .. ". Ranked for Alliance: "
  .. "Alliance-only items fall back to weights")
T.eq("a run naming no faction: nothing added", S.provenance(bear, nil, "Horde"), S.provenance(bear))

-- Below the floor: an item whose set falls under it is flagged, never ranked or estimated.
T.eq("below the floor", S.belowFloor(bear, 105), true)
T.eq("ranked item", S.belowFloor(bear, 104), false)
T.eq("a DPS run has no floor", S.belowFloor(cat, 105), false)
local v = S.versus({ run = bear, perPoint = 2 }, 1, { id = 105, points = 30 }, { id = 101, points = 40 })
T.eq("versus: below the floor", v and v.belowFloor, true)
T.eq("below-floor text", S.cellText(nil, false, false, bear, true), "Low threat")

-- Near ties: the shared window, 0.5% of the best set's figure (owner 2026-12-07): 10 TMI on 2000.
T.eq("tmi window", S.nearWindow(bear), 10)
local case = bear.cases[1]
local alt = S.near(case, { [1] = 102, [5] = 202 }, bear)
T.eq("near tie within the TMI window", alt and alt.diff, -8.5)
T.eq("a near tie past the window is cut", S.near(case, { [1] = 103, [5] = 203 }, bear), nil)
T.eq("the DPS window still applies to DPS", S.near(case, { [1] = 102, [5] = 202 }, cat), nil)

-- BiS from the sim scores TMI: the best set's figure plus the item's difference; below the floor scores 0.
local score = S.score({ run = bear }, case.best, function() return 10 end)
T.near("score in tmi", score(104, { slot = "INVTYPE_HEAD" }), 2000 - 40)
T.eq("below-floor score", score(105, { slot = "INVTYPE_HEAD" }), 0)

-- Slot panel: % of BiS, in words in the detail; TMI only in the legend hover (#79); the legend and provenance.
local SP = ns.SlotPanel
local function b(id, name, points) return { id = id, item = { name = name, slot = "INVTYPE_HEAD" }, points = points } end
local function headRow(wornID, wornPts)
  local panel = SP.build({ state = {}, slotData = { bis = { [1] = b(101, "Helm", 40) }, worn = { [1] = { id = wornID, name = "Worn", points = wornPts } },
    total = 200, sim = { run = bear, perPoint = 2 } } })
  for _, r in ipairs(panel.rows) do if r.inv == 1 then return r, panel end end
end
local head, panel = headRow(104, 30)
T.eq("panel: tmi difference", head.pctText, "50%")
T.eq("panel: detail", head.simHow, "50% of BiS, more damage taken")
T.eq("panel: readiness gain stays in weight points", head.gainText, "+5%")
T.eq("panel: legend", panel.legend, "★ BiS · ⚑ your pick · % of BiS · gain")
T.eq("panel: legend help", panel.legendHelp,
  "% of BiS: how much of the slot's BiS the worn item is worth, in TMI from the sim with the rest of the best set on, "
  .. "tanking a boss built from real boss kills, where the BiS counts as its weight points at the sim's TMI per point "
  .. "(TMI: a measure of the damage spikes a tank takes, net of healing; lower is better). 70% means 30% short: more "
  .. "damage taken. Low threat: a set that can't hold threat over the top DPS in those kills isn't ranked. ≈ BiS: "
  .. "within the sim's noise of the best item. ~N%: an item the sim didn't rank, estimated from SimGear's weights. "
  .. "Readiness gain (green) is in weight points, as Prep % is.")
T.eq("panel: provenance", panel.provenanceFull, S.provenance(bear))
head = headRow(105, 35)
T.eq("panel: below the floor", head.pctText, "Low threat")
T.eq("panel: below the floor detail", head.simHow, "too little threat to rank: needs 589 threat per second")

-- Tooltip: % of BiS with the sign in words (#79); an upgrade's gain in less damage taken.
local TT = ns.Tooltip
local function eval(id, points, wornID, wornPts)
  return TT.evaluate({ sim = { run = bear, perPoint = 2 }, id = id, bis = { [1] = 40 }, bisIDs = { [1] = 101 }, worn = { [1] = wornPts },
    wornIDs = { [1] = wornID }, places = { { inv = 1, points = points, worn = id == wornID or nil } } })
end
T.eq("tooltip: worn", TT.line(nil, eval(104, 30, 104, 30)), "Prepped: 50% of BiS (more damage taken) · worn")
T.eq("tooltip: upgrade", TT.line(nil, eval(101, 40, 104, 30), "^ "), "^ Prepped: BiS · 2% less damage taken")
T.eq("tooltip: below the floor", TT.line(nil, eval(105, 35, 104, 30)), "Prepped: too little threat to rank (needs 589 threat per second)")
T.eq("tooltip: clears the floor", TT.line(nil, eval(104, 30, 105, 35), "^ "), "^ Prepped: 50% of BiS (more damage taken) · holds threat, unlike your worn item")

T.eq("tooltip: estimated", TT.line(nil, eval(999, 20, 104, 30)),
  "Prepped: ~50% of BiS (more damage taken, estimated from weights)")
-- Against your pick, an item can take less damage than the target: said the other way round.
T.eq("tooltip: better than the target", TT.line(nil, { sim = true, diff = 40, ref = 400, dps = 2000, run = bear }),
  "Prepped: 110% of BiS (less damage taken)")
-- Slot panel, estimated: the same words.
head = headRow(999, 20)
T.eq("panel: estimated detail", head.simHow, "~50% of BiS, more damage taken, estimated from weights")

-- An unraced item is estimated from the raced items too, not only the best one (owner 2026-12-21: Drakefire Amulet, 10
-- Stamina, read as an upgrade over Horn of Ve'han, 10 Stamina, 5 Defense and 1.3% hit, which the sim had put further
-- behind the best neck than the weights do).
local neck = { role = "tank", metric = "tmi", tmi = 20000, slots = { [2] = { { 1, 0 }, { 2, -1000 }, { 3, -100, true } }, [16] = { { 4, 0 } } } }
local pts = { 50, 40, 30, 60 }
local sim = { run = neck, perPoint = 10, anchors = S.anchors(neck, function(id) return pts[id] end) }
local bestNeck = { id = 1, points = 50 }
T.eq("anchors: not the hands", sim.anchors[16], nil)
T.eq("estimate: under a raced item with better stats", S.versus(sim, 2, { id = 9, points = 10 }, bestNeck).diff, -1300)
T.eq("estimate: against that item, a loss", S.versus(sim, 2, { id = 9, points = 10 }, { id = 2, points = 40 }).diff, -300)
T.eq("estimate: fewer points, still lower", S.versus(sim, 2, { id = 8, points = 5 }, bestNeck).diff, -1350)
T.eq("estimate: more points than the raced item isn't held under it", S.versus(sim, 2, { id = 7, points = 45 }, bestNeck).diff, -50)
T.eq("raced items keep the sim's figures", S.versus(sim, 2, { id = 2, points = 40 }, bestNeck).diff, -1000)
local worn = TT.evaluate({ sim = sim, id = 9, places = { { inv = 2, points = 10 } }, bis = { [2] = 50 }, bisIDs = { [2] = 1 },
  worn = { [2] = 40 }, wornIDs = { [2] = 2 } })
T.eq("tooltip: not an upgrade over the raced item", worn.gain, nil)
T.eq("a DPS run has no anchors", S.anchors(cat, function() return 1 end), nil)

T.done()
