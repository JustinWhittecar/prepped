-- Healer sim rankings (prepped-sim milestone 5, issue #29): a healer spec's file holds a run per healing-demand
-- profile (tank healer, group healer), its figures effective HPS against the demand measured from UBRS boss kills.
-- Values come from test/fixtures/HOLY.lua (made up) and test/fixtures/FERAL_CAT.lua (DPS, for what stays the same).
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua", "SlotPanel.lua", "Rank.lua", "Bis.lua", "Tooltip.lua")
assert(loadfile("test/fixtures/FERAL_CAT.lua"))("Prepped", ns)
assert(loadfile("test/fixtures/HOLY.lua"))("Prepped", ns)
local S, all = ns.Sim, ns.SimRankings

-- A run is its class's only: HOLY (and RESTORATION) are two classes' spec keys, so a Holy Paladin never reads a
-- Holy Priest's run and keeps SimGear's weights. A DPS run names no class and reads for any.
local group = S.run(all, "HOLY", "preraid", "group", "PRIEST")
T.eq("priest group run", group and group.hps, 465.7)
T.eq("priest tank run", S.run(all, "HOLY", "preraid", "tank", "PRIEST").hps, 370.4)
T.eq("a paladin gets no priest run", S.run(all, "HOLY", "preraid", "group", "PALADIN"), nil)
T.eq("no single-target healer run", S.run(all, "HOLY", "preraid", "single", "PRIEST"), nil)
T.eq("a DPS run names no class", S.run(all, "FERAL_CAT", "preraid", "single", "DRUID").dps, 600)

-- Two classes' tank specs share the PROTECTION key, so prepped-sim files them as <CLASS>_<SPEC> (WARRIOR_PROTECTION,
-- PALADIN_PROTECTION; prepped-sim #39): the class's own key is read first, then the spec's.
local prot = { WARRIOR_PROTECTION = { preraid = { single = { tmi = 11 } } }, PALADIN_PROTECTION = { preraid = { single = { tmi = 22 } } } }
T.eq("warrior reads WARRIOR_PROTECTION", S.run(prot, "PROTECTION", "preraid", "single", "WARRIOR").tmi, 11)
T.eq("paladin reads PALADIN_PROTECTION", S.run(prot, "PROTECTION", "preraid", "single", "PALADIN").tmi, 22)
T.eq("no class: no class-keyed run", S.run(prot, "PROTECTION", "preraid", "single"), nil)
T.eq("has: warrior protection", S.has(prot, "PROTECTION", "WARRIOR"), true)
T.eq("has: druid protection", S.has(prot, "PROTECTION", "DRUID"), false)

-- Holy Paladin's runs are filed as PALADIN_HOLY (prepped-sim, owner 2026-12-14): a paladin reads them, a priest still
-- reads HOLY.
local holy = { HOLY = { preraid = { group = { class = "PRIEST", hps = 1 } } },
  PALADIN_HOLY = { preraid = { group = { class = "PALADIN", role = "healer", hps = 2 } } } }
T.eq("paladin reads PALADIN_HOLY", S.run(holy, "HOLY", "preraid", "group", "PALADIN").hps, 2)
T.eq("priest still reads HOLY", S.run(holy, "HOLY", "preraid", "group", "PRIEST").hps, 1)
T.eq("paladin healer profiles", table.concat(S.healerProfiles(holy, "HOLY", "PALADIN") or {}, ","), "group")

-- Restoration Shaman's run is filed as SHAMAN_RESTORATION and has the group profile alone (prepped-sim #37): a shaman reads
-- it whatever the setup's stored Tank switch says (a switch from another spec stays on the setup), a druid never does.
local resto = { SHAMAN_RESTORATION = { preraid = { group = { class = "SHAMAN", role = "healer", hps = 3 } } } }
T.eq("shaman reads SHAMAN_RESTORATION", S.run(resto, "RESTORATION", "preraid", "group", "SHAMAN").hps, 3)
T.eq("druid gets no shaman run", S.has(resto, "RESTORATION", "DRUID"), false)
T.eq("shaman healer profiles", table.concat(S.healerProfiles(resto, "RESTORATION", "SHAMAN") or {}, ","), "group")
T.eq("shaman encounter", S.encounter(resto, "RESTORATION", "SHAMAN", nil), "group")
T.eq("shaman encounter, Tank ticked", S.encounter(resto, "RESTORATION", "SHAMAN", { healProfile = "tank" }), "group")
T.eq("one profile: no switch", S.switch(resto, "RESTORATION", "SHAMAN"), "none")
T.eq("one profile: no switch text", S.switchText("RESTORATION", { healProfile = "tank", aoe = true }, "none"), "")
T.eq("druid keeps the AoE switch", S.switch(resto, "RESTORATION", "DRUID"), "aoe")

-- Whether a spec has sim rankings at all (any run its class may read), for the weights menu's default.
T.eq("has: priest holy", S.has(all, "HOLY", "PRIEST"), true)
T.eq("has: paladin holy", S.has(all, "HOLY", "PALADIN"), false)
T.eq("has: cat", S.has(all, "FERAL_CAT", "DRUID"), true)
T.eq("has: bear", S.has(all, "FERAL_BEAR", "DRUID"), false)

-- The healing-demand profiles a spec's data has, tank first; nil for a spec without healer runs.
local p = S.healerProfiles(all, "HOLY", "PRIEST")
T.eq("profiles", p and table.concat(p, ","), "tank,group")
T.eq("no profiles for a paladin", S.healerProfiles(all, "HOLY", "PALADIN"), nil)
T.eq("no profiles for cat", S.healerProfiles(all, "FERAL_CAT", "DRUID"), nil)

-- The profile a setup ranks against: its own choice, else the spec's default: Holy heals the group, Discipline the
-- tank (owner, 2026-12-07); any other healer spec the group.
T.eq("holy default", S.healerProfile("HOLY"), "group")
T.eq("disc default", S.healerProfile("DISCIPLINE"), "tank")
T.eq("other default", S.healerProfile("RESTORATION"), "group")
T.eq("holy switched to tank", S.healerProfile("HOLY", "tank"), "tank")
T.eq("disc switched to group", S.healerProfile("DISCIPLINE", "group"), "group")
T.eq("a stored value that isn't a profile", S.healerProfile("DISCIPLINE", "raid"), "tank")

-- The metric a run is in: DPS by default, HPS for a healer run; its best set's figure.
T.eq("dps unit", S.metric(S.run(all, "FERAL_CAT")).unit, "DPS")
T.eq("hps unit", S.metric(group).unit, "HPS")
T.eq("best dps", S.best(S.run(all, "FERAL_CAT")), 600)
T.eq("best hps", S.best(group), 465.7)

-- Units: a healer's differences read in HPS, as they are (not a share of the best set: its figure is the demand,
-- capped, while rows that cover the demand differ in headroom).
T.eq("hps text", S.text(-4.2, 465.7, false, false, group), "-4.2 HPS")
T.eq("hps text whole", S.text(-6, 465.7, false, false, group), "-6 HPS")
T.eq("hps text better", S.text(1.5, 465.7, false, false, group), "+1.5 HPS")
T.eq("hps text tie", S.text(-1.1, 465.7, true, false, group), "≈ BiS")
T.eq("hps text estimated", S.text(-5.6, 465.7, false, true, group), "~-6 HPS")
T.eq("dps text unchanged", S.text(-12, 600), "-2%")
T.eq("dps text with its run", S.text(-12, 600, false, false, S.run(all, "FERAL_CAT")), "-2%")
T.eq("diff text hps", S.diffText(-4.2, group), "-4.2 HPS")
T.eq("diff text dps", S.diffText(-12, S.run(all, "FERAL_CAT")), "-12 DPS")
T.eq("dpsText unchanged", S.dpsText(-0.6), "-0.6 DPS")
T.eq("gain text hps", S.gainText(2.5, 465.7, group), "+2.5 HPS")
T.eq("gain text dps", S.gainText(18, 600, S.run(all, "FERAL_CAT")), "+3% DPS")

-- Provenance: the demand, where it was measured and that it's a model, in the header and About.
T.eq("healer provenance", S.provenance(group),
  "Rankings: wowsims/forever v1.0.30, run 2026-12-08, Pre-raid, group healer vs 466 HPS over 53 s, median of 46 UBRS "
  .. "boss kills. Model: healing against measured demand, not a full healing sim")
T.eq("dps provenance unchanged", S.provenance(S.run(all, "FERAL_CAT")),
  "Rankings: wowsims/forever v1.0.25, run 2026-12-06, Pre-raid, single target")
T.eq("unsimmed healer", S.provenance(S.run(all, "HOLY", "preraid", "group", "PALADIN")), "Rankings: estimated from weights")

-- BiS from the sim scores in HPS: the best set's figure plus the item's difference.
local score = S.score({ run = group }, group.cases[1].best, function() return 10 end)
T.near("score in hps", score(104, { slot = "INVTYPE_HEAD" }), 465.7 - 4.2)

-- Slot panel: the worn item's share of the slot's BiS (its 40 points at 0.2 HPS: 8 HPS), the HPS in the detail, the
-- provenance with the demand.
local SP = ns.SlotPanel
local function b(id, name, points) return { id = id, item = { name = name, slot = "INVTYPE_HEAD" }, points = points } end
local panel = SP.build({ state = {}, slotData = { bis = { [1] = b(101, "Halo", 40) }, worn = { [1] = { id = 104, name = "Old Hood", points = 30 } },
  total = 200, sim = { run = group, perPoint = 0.2 } } })
local head
for _, r in ipairs(panel.rows) do if r.inv == 1 then head = r end end
T.eq("panel: hps share", head.pctText, "48%")
T.eq("panel: detail", head.simHow, "48% of BiS, -4.2 HPS vs BiS")
T.eq("panel: legend", panel.legend, "★ BiS · ⚑ your pick · % of BiS · gain")
T.eq("panel: legend help names the model", panel.legendHelp:find("not a full healing sim", 1, true) ~= nil, true)
T.eq("panel: best figure", panel.simBest, 465.7)
T.eq("panel: provenance", panel.provenanceFull, S.provenance(group))
panel = SP.build({ state = {}, slotData = { bis = { [1] = b(101, "Halo", 40) }, worn = { [1] = { id = 103, name = "Hood", points = 39 } },
  total = 200, sim = { run = group, perPoint = 0.2 } } })
for _, r in ipairs(panel.rows) do if r.inv == 1 then head = r end end
T.eq("panel: a tie", head.simHow, "≈ BiS, -1.1 HPS")
-- An unsimmed healer: weights, under the existing header.
panel = SP.build({ state = {}, slotData = { bis = { [1] = b(101, "Halo", 40) }, worn = {}, total = 200 } })
T.eq("panel: unsimmed healer", panel.provenance, "Rankings: estimated from weights")

-- Tooltip: the item as a share of its slot's BiS (#81: the BiS's 40 points at 0.2 HPS each, 8 HPS) and, for an upgrade, the HPS it gains over what you wear.
local TT = ns.Tooltip
local sim = { run = group, perPoint = 0.2 }
local function eval(id, points, wornID, wornPts)
  return TT.evaluate({ sim = sim, id = id, bis = { [1] = 40 }, bisIDs = { [1] = 101 }, worn = { [1] = wornPts },
    wornIDs = { [1] = wornID }, places = { { inv = 1, points = points, worn = id == wornID or nil } } })
end
local r = eval(103, 39, 104, 30)
T.eq("tooltip: tie upgrade", TT.line(nil, r, "^ "), "^ Prepped: ≈ BiS · +4.2 HPS")
r = eval(104, 30, 999, 10) -- worn: unranked, estimated (10 - 40) * 0.2 = -6 HPS
T.eq("tooltip: upgrade", TT.line(nil, r, "^ "), "^ Prepped: 48% of BiS · +1.8 HPS")
r = eval(104, 30, 104, 30)
T.eq("tooltip: worn", TT.line(nil, r), "Prepped: 48% of BiS · worn")
r = eval(999, 20, 104, 30) -- (20 - 40) * 0.2 = -4 HPS, estimated
T.eq("tooltip: estimated", TT.line(nil, r), "Prepped: ~50% of BiS (estimated from weights)")

-- The run a setup reads (Core's weight set): a healer spec with healer runs reads its profile's (the setup's
-- healProfile, else the spec's default); any other its AoE switch's run. The setup row's switch says which it is.
T.eq("encounter: holy default", S.encounter(all, "HOLY", "PRIEST", nil), "group")
T.eq("encounter: holy setup on tank", S.encounter(all, "HOLY", "PRIEST", { healProfile = "tank" }), "tank")
T.eq("encounter: holy setup, AoE ignored", S.encounter(all, "HOLY", "PRIEST", { aoe = true }), "group")
T.eq("encounter: paladin holy", S.encounter(all, "HOLY", "PALADIN", { aoe = true }), "aoe")
T.eq("encounter: cat", S.encounter(all, "FERAL_CAT", "DRUID", nil), "single")
T.eq("encounter: cat AoE", S.encounter(all, "FERAL_CAT", "DRUID", { aoe = true }), "aoe")
T.eq("switch: holy priest", S.switch(all, "HOLY", "PRIEST"), "tank")
T.eq("switch: holy paladin", S.switch(all, "HOLY", "PALADIN"), "aoe")
T.eq("switch: cat", S.switch(all, "FERAL_CAT", "DRUID"), "aoe")
-- A switch's words: the setup row's tick and the /prep setup listing.
T.eq("switch on: tank", S.switchText("HOLY", { healProfile = "tank" }, "tank"), ", tank healer")
T.eq("switch default: holy", S.switchText("HOLY", {}, "tank"), ", group healer")
T.eq("switch default: disc", S.switchText("DISCIPLINE", {}, "tank"), ", tank healer")
-- With no AoE run the setup ranks by weights, and /prep setup says so (#88); with one, just ", AoE".
T.eq("switch: aoe, no run", S.switchText("FERAL_CAT", { aoe = true }, "aoe"), ", AoE (weights, no sim yet)")
T.eq("switch: aoe with a run", S.switchText("FERAL_CAT", { aoe = true }, "aoe", true), ", AoE")
T.eq("switch: aoe off", S.switchText("FERAL_CAT", {}, "aoe"), "")

T.done()
