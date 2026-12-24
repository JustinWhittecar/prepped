-- SimGear.lua: SimGear Forever's weights (PreppedData_<Class>/Weights.lua) in Bis's shape.
local T = dofile("test/lib.lua")
local S = T.load({}, "SimGear.lua").SimGear

-- SimGear's item sets in Bis's shape for one weight set: each bonus worth its simmed value where
-- SimGear sims it (a proc no stat covers), else its stats' value; bonuses worth nothing left out.
local function value(stats) local v = 0 for k, n in pairs(stats) do v = v + ({ AttackPower = 0.5, SpellPower = 0.1 })[k] * n end return v end
local bySet = {
  [184] = { name = "Shadowcraft Armor", items = { 16713, 16711 }, bonuses = {
    { n = 2, stats = { AttackPower = 40 } }, { n = 4, stats = {}, unscored = true }, { n = 6, stats = {}, unscored = true } } },
  [144] = { name = "Ironfeather Armor", items = { 15066, 15067 }, bonuses = { { n = 2, stats = { SpellPower = 20 } } } },
  [65] = { name = "Spider's Kiss", items = { 13218, 13183 }, bonuses = { { n = 2, stats = {}, unscored = true } } },
}
local sims = { [184] = { [4] = { v = 9.264, se = 0.27 } } }
local sets = S.setBonuses(bySet, sims, value)
T.eq("items as a lookup", sets[184] and sets[184].items[16711], true)
T.eq("name", sets[184] and sets[184].name, "Shadowcraft Armor")
T.eq("stat bonus and simmed proc", sets[184] and #sets[184].bonuses, 2)
T.eq("stat bonus points", sets[184] and sets[184].bonuses[1].points, 20)
T.eq("simmed bonus points", sets[184] and sets[184].bonuses[2].count, 4)
T.near("simmed value", sets[184] and sets[184].bonuses[2].points, 9.264)
T.near("another set's stats", sets[144] and sets[144].bonuses[1].points, 2)
T.eq("nothing scorable -> no set", sets[65], nil)
T.eq("no sims for the spec", S.setBonuses(bySet, nil, value)[184] and #S.setBonuses(bySet, nil, value)[184].bonuses, 1)
-- The sims for a weight set: the level and spec it was simmed on, as SimGear attaches them.
local raw = { [60] = { meta = {}, FERAL_CAT = sims } }
T.eq("sims for a sim set", S.setSims(raw, { spec = "FERAL_CAT", source = { kind = "sim", maxLevel = 60 } }, "FERAL_CAT"), sims)
T.eq("by the list's spec key", S.setSims(raw, { source = { kind = "sim", maxLevel = 60 } }, "FERAL_CAT"), sims)
T.eq("none for another level", S.setSims(raw, { source = { kind = "sim", maxLevel = 40 } }, "FERAL_CAT"), nil)
T.eq("none for a non-sim set", S.setSims(raw, { source = { kind = "guide", maxLevel = 60 } }, "FERAL_CAT"), nil)

-- A weight set's item effects as SimGear's Data.attachItemEffects layers them: the set's own, then the
-- effects simmed at its level for its spec, with each one's kind ("on hit": main hand only, Score.effectOf).
local raw = { spec = "FURY_DW", source = { kind = "sim", maxLevel = 60 }, effects = { [1] = 10 }, effectKinds = { [1] = "on use" } }
local sims = { [60] = { FURY_DW = { [1] = { v = 99, kind = "on hit" }, [2] = { v = 30, kind = "on hit" }, [3] = { v = 5 } },
  FURY = { [4] = { v = 7, kind = "equip" } } }, [50] = { FURY_DW = { [5] = { v = 1, kind = "equip" } } } }
local fx, kinds = S.effectsFor(raw, sims, "FURY")
T.eq("set's own effect kept", fx[1], 10)
T.eq("set's own kind kept", kinds[1], "on use")
T.eq("simmed effect added", fx[2], 30)
T.eq("simmed effect's kind", kinds[2], "on hit")
T.eq("simmed effect with no kind", fx[3] == 5 and kinds[3] == nil, true)
T.eq("set.spec names the sims, not the key", fx[4], nil)
T.eq("other levels left out", fx[5], nil)
T.eq("raw set untouched", raw.effects[2] == nil and raw.effectKinds[2] == nil, true)
local fx2, kinds2 = S.effectsFor({ source = { kind = "imported" } }, sims, "FURY_DW")
T.eq("not a sim set: no simmed effects", next(fx2) == nil and next(kinds2) == nil, true)
T.done()
