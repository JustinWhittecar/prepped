local T = dofile("test/lib.lua")
local ns = T.load({}, "Rank.lua", "Effects.lua")
local E = ns.Effects

-- Weights as SimGear gives them, in its points; score is SimGear's stat scorer.
local WS = { AttackPower = 0.4, MeleeCrit = 10, Dodge = 15 }
local function score(stats) local s = 0 for k, v in pairs(stats or {}) do s = s + (WS[k] or 0) * v end return s end

-- An attack power equivalent for the spec, in SimGear's points through the spec's own AP weight.
local HEART = { ap = { FERAL_BEAR = 77, FERAL_CAT = 34 } }
T.near("bear AP equivalent", E.value(HEART, "FERAL_BEAR", WS, {}, score), 30.8)
T.eq("a spec it doesn't name gets nothing", E.value(HEART, "BALANCE", WS, {}, score), 0)

-- Stats for every spec (an on-use averaged), less stats the item lists that don't count.
local BREADTH = { stats = { MeleeCrit = 0.33 } }
T.near("averaged on-use crit", E.value(BREADTH, "FERAL_BEAR", WS, {}, score), 3.3)
local CHARM = { stats = { Dodge = 0.5 }, drop = { Dodge = true } }
T.near("listed dodge replaced by its average", E.value(CHARM, "FERAL_BEAR", WS, { Dodge = 20 }, score), 7.5 - 300)

-- Stats for one spec only (a healing idol is healing power for Restoration, nothing for Balance).
local HEAL = { specStats = { RESTORATION = { Dodge = 2 } } }
T.near("its spec's stats", E.value(HEAL, "RESTORATION", WS, {}, score), 30)
T.eq("another spec gets nothing", E.value(HEAL, "BALANCE", WS, {}, score), 0)

-- Into a weight set's effects: only where SimGear has no value for the item, never written into
-- SimGear's own table.
local simgear = { [11815] = 7.2 }
local overrides = { [11815] = { ap = { FERAL_BEAR = 24 } }, [22321] = HEART }
local items = { [11815] = { stats = {} }, [22321] = { stats = {} } }
local effects = E.merge(simgear, overrides, "FERAL_BEAR", WS, items, score)
T.eq("SimGear's simmed value wins", effects[11815], 7.2)
T.near("gap filled", effects[22321], 30.8)
T.eq("SimGear's table untouched", simgear[22321], nil)

-- Set bonus sims Prepped doesn't trust (Stormshroud's 3-piece for cat): its own attack power
-- equivalent, in place of SimGear's, for the specs it names; a new table, SimGear's untouched.
local sims = { [142] = { [2] = { v = 3.5 }, [3] = { v = 44.1 } }, [184] = { [5] = { v = 9.3 } } }
local setOverrides = { [142] = { [3] = { ap = { FERAL_CAT = 90 } } }, [999] = { [2] = { ap = { FERAL_CAT = 10 } } } }
local out = E.setSims(sims, setOverrides, "FERAL_CAT", WS)
T.near("overridden bonus", out[142][3].v, 36)
T.eq("other bonus of the set kept", out[142][2].v, 3.5)
T.eq("other sets kept", out[184][5].v, 9.3)
T.near("a set SimGear doesn't sim", out[999] and out[999][2].v, 4)
T.eq("SimGear's table untouched", sims[142][3].v, 44.1)
T.eq("a spec it doesn't name keeps SimGear's", E.setSims(sims, setOverrides, "FERAL_BEAR", WS)[142][3].v, 44.1)

-- The feral idols: SimGear has no value for either, so without these both score 0 and the first
-- idol in its list wins for both forms. Each is worth something only in its own form.
local data = T.load({}, "data/Overrides.lua").EffectOverrides
local FEROCITY, BRUTALITY = data[22397], data[23198]
T.eq("Idol of Ferocity: cat", FEROCITY and E.value(FEROCITY, "FERAL_CAT", WS, {}, score) > 0, true)
T.eq("Idol of Ferocity: nothing for bear", FEROCITY and E.value(FEROCITY, "FERAL_BEAR", WS, {}, score), 0)
for _, id in ipairs({ 278969, 220606 }) do -- Primal Attraction, the Dream: above Ferocity for cat, nothing for bear
  local idol = { slot = "INVTYPE_RELIC", stats = {} }
  T.eq("cat idol " .. id .. ": above Ferocity", E.value(data[id], "FERAL_CAT", WS, idol, score) > E.value(FEROCITY, "FERAL_CAT", WS, {}, score), true)
  T.eq("cat idol " .. id .. ": nothing for bear", E.value(data[id], "FERAL_BEAR", WS, idol, score), 0)
end
T.eq("Idol of Brutality: bear", BRUTALITY and E.value(BRUTALITY, "FERAL_BEAR", WS, {}, score) > 0, true)
T.eq("Idol of Brutality: nothing for cat", BRUTALITY and E.value(BRUTALITY, "FERAL_CAT", WS, {}, score), 0)
local HWS = { HealingPower = 1 }
local function hscore(stats) local v = 0 for k, n in pairs(stats or {}) do v = v + (HWS[k] or 0) * n end return v end
local REJUV, SYNTH = data[22398], data[272429]
local rv = REJUV and E.value(REJUV, "RESTORATION", HWS, {}, hscore) or 0
local sv = SYNTH and E.value(SYNTH, "RESTORATION", HWS, {}, hscore) or 0
T.eq("Idol of Rejuvenation: resto", rv > 0, true)
T.eq("Idol of Synthesis beats it", sv > rv, true)
T.eq("Idol of Synthesis: nothing for cat", SYNTH and E.value(SYNTH, "FERAL_CAT", HWS, {}, hscore), 0)

-- Blackhand's Breadth is worth 1.33% crit in all: its +1% crit, plus its on-use +5% crit for 20 s every 5
-- min (0.33% average). SimGear 0.19 lists the +1% in the item's stats, so the override adds only the on-use
-- part: counted once, whatever SimGear's data says. Checked against the real Druid data.
local druid = T.itemGlobal("Druid").DRUID.items.items[13965]
local own = score(druid and druid.stats)
T.near("Blackhand's Breadth: 1.33% crit, counted once", own + E.value(data[13965], "FERAL_CAT", WS, druid and druid.stats, score),
  score({ MeleeCrit = 1.33 }))
-- Forever's epic Enchanting idols take a raid reagent (Malleable Essence of Nature), as do the Grovekeeper sets
-- (issue #31): one rule (data/Excluded.lua's RaidReagents), checked against the real Druid data.
do
  local ex = T.load({}, "data/Excluded.lua")
  local s = T.load({}, "data/ItemFacts.lua", "Sources.lua")
  local raidCrafts = s.Sources.needsReagent(s.Sources.load(T.itemGlobal("Druid"), "DRUID", s.ItemFacts).items, ex.RaidReagents)
  T.eq("Malleable Essence of Nature is a raid reagent", type(ex.RaidReagents[274030]), "string")
  T.eq("Idol of Swiftness not a Pre-raid target", raidCrafts[279250], true)
  T.eq("Idol of the Ursine Twins not a Pre-raid target", raidCrafts[279251], true)
  T.eq("Grovekeeper Trousers not a Pre-raid target", raidCrafts[273884], true)
  T.eq("Cloak of Earth and Sky not a Pre-raid target", raidCrafts[279270], true)
  T.eq("no longer listed by hand", ex.Excluded[279250] or ex.Excluded[279251] or ex.Excluded[279249], nil)
end

-- Weapon-damage enchants in a form: flat weapon damage turns into form attack power, 14 AP per point
-- (Dense Weightstone +8 = +112 cat AP, combat log 2026-11-29), so they're valued through the AP weight
-- and the list is re-ranked. Others keep their value.
do
  local E = ns.Effects
  local FWS = { AttackPower = 1.5 }
  local fscore = function(stats) local s = 0 for k, v in pairs(stats or {}) do s = s + (FWS[k] or 0) * v end return s end
  local function r() return { list = {
    { row = { enchant = 2646, stats = { Agility = 25 } }, value = 40.0 },
    { row = { enchant = 1896, damage = 9 }, value = 19.6, sim = "corrected", se = 1 },
  } } end
  local rule = { FERAL_CAT = 14 }
  local out = E.formEnchants(r(), "FERAL_CAT", rule, FWS, fscore)
  T.eq("cat: Impact now best", out.best.row.enchant, 1896)
  T.near("cat: Impact = 9 x 14 AP x 1.5", out.best.value, 189)
  T.near("cat: worth follows value", out.best.worth, 189)
  T.eq("cat: both kept", #out.list, 2)
  T.eq("cat: Agility keeps its value", out.list[2].value, 40.0)
  T.eq("cat: sim note cleared", out.best.sim, "form")
  T.eq("other spec untouched", E.formEnchants(r(), "WARRIOR_ARMS", rule, FWS, fscore).list[1].row.enchant, 2646)
  T.near("a damage row's form value", E.formDamageValue({ damage = 5 }, "FERAL_CAT", rule, FWS, fscore), 105)
  T.eq("no form value outside forms", E.formDamageValue({ damage = 5 }, "FURY", rule, FWS, fscore), nil)
  T.eq("no form value without damage", E.formDamageValue({ stats = { Agility = 1 } }, "FERAL_CAT", rule, FWS, fscore), nil)
end

-- Area damage (Seeping Willow's poison, Chained Essence of Eranikus): its average damage per second on
-- each enemy, turned into AP at the form's AP per DPS, once per target counted.
local AREA = { [12969] = { dps = 3.3 }, [10455] = { dps = 0.5 } }
local RULE = { FERAL_BEAR = 14, FERAL_CAT = 14 }
local one = E.area(AREA, "FERAL_BEAR", 1, RULE)
T.near("single target: its target only", one[12969].ap.FERAL_BEAR, 46.2)
local four = E.area(AREA, "FERAL_BEAR", 4, RULE)
T.near("four targets", four[12969].ap.FERAL_BEAR, 184.8)
T.near("on-use averaged", four[10455].ap.FERAL_BEAR, 28)
T.eq("a spec without a rule gets none", next(E.area(AREA, "BALANCE", 4, RULE)), nil)
-- Merged over the plain overrides: an item in both keeps the plain one and adds the area AP.
local both = E.withArea({ [12969] = { stats = { MeleeCrit = 1 } }, [1] = { ap = { FERAL_BEAR = 5 } } }, four)
T.near("area added beside stats", both[12969].ap.FERAL_BEAR, 184.8)
T.eq("its stats kept", both[12969].stats.MeleeCrit, 1)
T.eq("others untouched", both[1].ap.FERAL_BEAR, 5)

T.done()
