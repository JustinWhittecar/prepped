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

-- Differences read as a share of the best set's TMI, as "% less damage taken": -40 TMI on 2000 is -2% (2% more
-- damage taken than BiS); a gain reads "2% less damage taken".
T.eq("tmi text", S.text(-40, 2000, false, false, bear), "-2%")
T.eq("tmi text decimal", S.text(-8.4, 2000, false, false, bear), "-0.4%")
T.eq("tmi text tie", S.text(-4.1, 2000, true, false, bear), "≈ BiS")
T.eq("tmi text estimated", S.text(-57, 2000, false, true, bear), "~-3%")
T.eq("tmi diff text", S.diffText(-40, bear), "-40 TMI")
T.eq("tmi gain text", S.gainText(40, 2000, bear), "2% less damage taken")
T.eq("dps gain text unchanged", S.gainText(18, 600, cat), "+3% DPS")

-- Enchant values in TMI taken off (the Enchants tab); DPS's unchanged.
T.eq("tmi enchant text", S.enchantText(31.2, false, false, bear), "+31.2 TMI")
T.eq("tmi enchant tie", S.enchantText(0.4, true, false, bear), "≈ 0 TMI")
T.eq("dps enchant text unchanged", S.enchantText(6.2, false, false), "+6.2 DPS")

-- Provenance: the boss model and the threat floor, in the header and About; the tooltip's scope line.
T.eq("tank provenance", S.provenance(bear),
  "Rankings: wowsims/forever v1.0.30, run 2026-12-08, Pre-raid, single target vs the UBRS pooled boss model "
  .. "(UBRS boss kills), ranked by TMI (lower is better) above a 589 TPS threat floor")
T.eq("tank scope", S.scope(bear),
  "vs the best Pre-raid set, tanking the UBRS pooled boss model (UBRS boss kills) with its logged healing; sets "
  .. "under the 589 TPS threat floor not ranked; full raid buffs, no world buffs; assumes the rest of that set is "
  .. "worn, not your own picks")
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
T.eq("below-floor text", S.text(nil, 2000, false, false, bear, true), "Below floor")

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

-- Slot panel: % less damage taken vs BiS, with the TMI after it; the legend and provenance.
local SP = ns.SlotPanel
local function b(id, name, points) return { id = id, item = { name = name, slot = "INVTYPE_HEAD" }, points = points } end
local function headRow(wornID, wornPts)
  local panel = SP.build({ state = {}, slotData = { bis = { [1] = b(101, "Helm", 40) }, worn = { [1] = { id = wornID, name = "Worn", points = wornPts } },
    total = 200, sim = { run = bear, perPoint = 2 } } })
  for _, r in ipairs(panel.rows) do if r.inv == 1 then return r, panel end end
end
local head, panel = headRow(104, 30)
T.eq("panel: tmi difference", head.pctText, "-2%")
T.eq("panel: detail", head.simHow, "-2% vs BiS, -40 TMI")
T.eq("panel: readiness gain stays in weight points", head.gainText, "+5%")
T.eq("panel: legend", panel.legend, "★ wearing BiS · ⚑ your pick · % less damage taken vs BiS · readiness gain")
T.eq("panel: legend help names TMI and the floor", panel.legendHelp:find("threat floor", 1, true) ~= nil
  and panel.legendHelp:find("TMI", 1, true) ~= nil, true)
T.eq("panel: provenance", panel.provenance, S.provenance(bear))
head = headRow(105, 35)
T.eq("panel: below the floor", head.pctText, "Below floor")
T.eq("panel: below the floor detail", head.simHow, "below the 589 TPS threat floor: not ranked")

-- Tooltip: % less damage taken vs BiS; an upgrade's gain in less damage taken.
local TT = ns.Tooltip
local function eval(id, points, wornID, wornPts)
  return TT.evaluate({ sim = { run = bear, perPoint = 2 }, id = id, bis = { [1] = 40 }, bisIDs = { [1] = 101 }, worn = { [1] = wornPts },
    wornIDs = { [1] = wornID }, places = { { inv = 1, points = points, worn = id == wornID or nil } } })
end
T.eq("tooltip: worn", TT.line(nil, eval(104, 30, 104, 30)), "Prepped: -2% vs BiS (-40 TMI) · worn")
T.eq("tooltip: upgrade", TT.line(nil, eval(101, 40, 104, 30), "^ "), "^ Prepped: BiS · 2% less damage taken")
T.eq("tooltip: below the floor", TT.line(nil, eval(105, 35, 104, 30)), "Prepped: below the 589 TPS threat floor (not ranked)")
T.eq("tooltip: clears the floor", TT.line(nil, eval(104, 30, 105, 35), "^ "), "^ Prepped: -2% vs BiS (-40 TMI) · clears the threat floor")

T.done()
