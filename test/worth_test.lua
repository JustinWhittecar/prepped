-- Worth.lua: a run's own set bonus, item effect and enchant worths (Sim.worth, prepped#271 Phase 4) as Prepped's points,
-- and which source counts for each: measured, then data/Overrides.lua, then SimGear, then stats; one source, never two.
local T = dofile("test/lib.lua")
local ns = T.load({}, "SimGearShim.lua", "vendor/SimGear/HitCap.lua", "HitCaps.lua", "Sim.lua", "EP.lua", "Effects.lua", "Worth.lua")
local W, EP = ns.Worth, ns.EP

-- Points: 1 EP is 0.5 DPS and AP is 0.4 EP, so 1 AP = 0.2 DPS; SimGear's AP is 0.3 points, so 10 DPS = 50 AP = 15 points.
local BASE = { AttackPower = 0.3, Strength = 0.7, Agility = 0.8, MeleeHit = 3 }
local function catRun()
  return {
    dps = 600, ep = { StatStrength = 1, StatAttackPower = 0.4, StatAgility = 1.2 },
    epStdev = { StatStrength = 0, StatAttackPower = 0, StatAgility = 0 },
    epGear = "cat", epMetric = "dps", epReference = "StatStrength", epUpstream = "v1",
    worthMetric = "dps", worthGear = "cat", worthUpstream = "v1", worthPerEP = 0.5,
    setValues = { [142] = { [2] = { v = 2, se = 0.1 }, [3] = { v = 25, se = 0.4 } }, [7] = { [4] = { v = 0, se = 0 } },
      [8] = { [2] = { v = 10, se = 0.1 } } },
    effects = { [1] = { v = 10, se = 0.4 }, [2] = { v = 0, se = 0 }, [3] = { v = -2, se = 0.1 }, [4] = { v = 0.7, se = 0.4 },
      [5] = { v = 4, se = 0.1 } },
    enchants = { [16] = { { 1900, 20 }, { 803, 0.1, true } }, [5] = { { 1892, 4 }, { 1891, 0.2, true } } },
  }
end
local m = W.of(catRun(), BASE, nil)
T.near("DPS in points", m and m.effects[1], 15)
T.eq("measured at 0 is there, as 0", m and m.effects[2], 0)
T.near("one that costs DPS", m and m.effects[3], -3)
T.eq("within 2 standard errors of 0 is 0", m and m.effects[4], 0)
T.eq("not measured is not there", m and m.effects[99], nil)
T.near("a set bonus", m and m.sets[142][3], 37.5)
T.eq("the tag", m and m.upstream, "v1")
for name, breakIt in pairs({
  ["no worths"] = function(r) r.effects = nil end,
  ["no EP"] = function(r) r.ep = nil end,
  ["no worth per EP"] = function(r) r.worthPerEP = nil end,
}) do
  local r = catRun()
  breakIt(r)
  T.eq(name .. ": nothing measured, as before", W.of(r, BASE, nil), nil)
end
T.eq("no run", W.of(nil, BASE, nil), nil)

-- A tank: EP.TANK's mix of both metrics, each part within its noise left out.
local function bearRun()
  return {
    ep = { StatStamina = 1, StatAttackPower = 0 }, epStdev = { StatStamina = 0, StatAttackPower = 0 },
    epThreat = { StatStrength = 1, StatAttackPower = 0.5 }, epThreatStdev = { StatStrength = 0, StatAttackPower = 0 },
    epThreatReference = "StatStrength", epGear = "bear", epMetric = "tmi", epReference = "StatStamina", epUpstream = "v1",
    worthMetric = "tmi", worthGear = "bear", worthUpstream = "v1", worthPerEP = 50, worthPerThreatEP = 2, setValues = {},
    effects = { [1] = { v = 100, se = 5, threat = { v = 4, se = 0.1 } }, [2] = { v = -40, se = 39, threat = { v = 4, se = 0.1 } } },
    enchants = { [16] = { { 1900, 200 } } },
  }
end
local b = W.of(bearRun(), { AttackPower = 0.6 }, nil)
local scale = 0.6 / (EP.TANK.threat * 0.5) -- SimGear's AP over the mix's
T.near("a tank's mix", b and b.effects[1], (EP.TANK.tmi * 100 / 50 + EP.TANK.threat * 4 / 2) * scale)
T.near("noise in one part doesn't hide the other", b and b.effects[2], EP.TANK.threat * 4 / 2 * scale)
T.eq("a tank's enchants are TMI alone: not measured", b and next(b.enchants), nil)
local noThreat = bearRun()
noThreat.worthPerThreatEP = nil
T.eq("a tank's without the threat rate: nothing measured", W.of(noThreat, { AttackPower = 0.6 }, nil), nil)

-- Item effects: measured, then the override, then SimGear.
local WS = { weights = { AttackPower = 0.3, Expertise = 0.5, MeleeHit = 3 } }
local function score(stats) local s = 0 for k, v in pairs(stats or {}) do s = s + (WS.weights[k] or 0) * v end return s end
local items = { [1] = { slot = "INVTYPE_WEAPON" }, [2] = { slot = "INVTYPE_TRINKET" }, [5] = { slot = "INVTYPE_TRINKET" },
  [6] = { slot = "INVTYPE_TRINKET", stats = { Expertise = 11 } }, [9] = { slot = "INVTYPE_TRINKET" }, [10] = { slot = "INVTYPE_WEAPON" } }
local function effects(o)
  local args = { overrides = { [1] = { ap = { CAT = 100 } }, [2] = { ap = { CAT = 100 } }, [6] = { ap = { CAT = 20 }, forStat = "Expertise" },
      [9] = { ap = { CAT = 10 } }, [11] = { ap = { BEAR = 10 } } },
    simgear = { [1] = 9, [2] = 9, [9] = 9, [10] = 7, [11] = 8 }, kinds = { [1] = "use", [10] = "on hit" },
    spec = "CAT", ws = WS.weights, items = items, score = score }
  for k, v in pairs(o or {}) do args[k] = v end
  return W.effects(m, args)
end
local fx, kinds = effects()
T.near("measured wins over the override and SimGear", fx[1], 15)
T.eq("measured at 0: neither counts", fx[2], nil)
T.near("not measured: the override, before SimGear", fx[9], 3)
T.eq("not measured, an override for another spec: SimGear", fx[11], 8)
T.eq("not measured, no override: SimGear", fx[10], 7)
T.eq("SimGear's kind stays with its value", kinds[10], "on hit")
T.eq("a one-hander's effect was measured in the main hand", kinds[1], "on hit")
T.eq("nothing for it anywhere", fx[12], nil)
T.eq("an override for a stat the item lists and the weights price: once", fx[6], nil)
WS.weights.Expertise = 0
T.near("...counts where the weights don't price it", (effects())[6], 6)
T.near("AoE: a single-target measurement doesn't replace a pack's", (effects({ keep = { [1] = true } }))[1], 30)
fx = effects({ simgear = false, kinds = false })
T.eq("without SimGear: nothing to fall back to", fx[10], nil)
T.near("without SimGear: the rest stands", fx[1], 15)

-- Set bonuses.
local AP = { StatAttackPower = 40, StatRangedAttackPower = 40 }
local function sets(o)
  local args = {
    upstream = {
      [142] = { name = "Stormshroud", items = { 1 }, bonuses = { { n = 2, stats = {}, effect = true }, { n = 3, stats = {}, effect = true } } },
      [7] = { name = "Zero", items = { 2 }, bonuses = { { n = 4, stats = AP, effect = true } } },
      [8] = { name = "Both", items = { 5 }, bonuses = { { n = 2, stats = AP, effect = true }, { n = 4, stats = AP } } },
      [9] = { name = "Unmeasured", items = { 9 }, bonuses = { { n = 2, stats = {}, effect = true }, { n = 3, stats = AP, effect = true }, { n = 4, stats = {} } } },
      [10] = { name = "Other class", items = { 77 }, bonuses = { { n = 2, stats = AP } } },
      [11] = { name = "Hit", items = { 10 }, bonuses = { { n = 2, stats = { PseudoStatMeleeHitPercent = 2, PseudoStatSpellHitPercent = 2 } } } },
    },
    simgear = { [142] = { name = "Stormshroud Armor", items = { 1, 3 }, bonuses = { { n = 2 }, { n = 3 } } },
      [12] = { name = "SimGear's only", items = { 9 }, bonuses = { { n = 2, stats = { AttackPower = 10 } } } } },
    forever = { [7] = { name = "Harvested", items = { [2] = true, [4] = true }, lines = { { count = 4, text = "+40 Attack Power." } } } },
    sims = { [142] = { [2] = { v = 99 }, [3] = { v = 99 } }, [7] = { [4] = { v = 99 } }, [8] = { [2] = { v = 99 }, [4] = { v = 99 } }, [513] = { [2] = { v = 6 } } },
    sameAs = { [9] = { [2] = { set = 513, n = 2 } } },
    overrides = { [142] = { [3] = { ap = { CAT = 90 } } } },
    spec = "CAT", ws = WS.weights, items = items, score = score, lineStats = function() return { AttackPower = 40 } end }
  for k, v in pairs(o or {}) do args[k] = v end
  return W.sets(m, args)
end
local function at(all, id, n)
  for _, x in ipairs(all[id] and all[id].bonuses or {}) do if x.count == n then return x.points end end
end
local s = sets()
T.near("the owner's distrusted sim keeps its override over the measurement", at(s, 142, 3), 27)
T.near("measured, over SimGear's sim", at(s, 142, 2), 3)
T.eq("measured at 0: no SimGear, no stats", at(s, 7, 4), nil)
T.near("measured: its stats aren't added", at(s, 8, 2), 15)
T.near("plain stats: scored, over SimGear's sim of them", at(s, 8, 4), 12)
T.near("not measured: SimGear's sim of the same bonus", at(s, 9, 2), 6)
T.near("not measured or simmed: its stats", at(s, 9, 3), 12)
T.eq("nothing known for it", at(s, 9, 4), nil)
T.eq("a set none of the class's items are in", s[10], nil)
T.near("a set's hit, as SimGear's sets count it", at(s, 11, 2), 6)
T.near("a set only SimGear has", at(s, 12, 2), 3)
T.eq("both sources' pieces", s[142] and s[142].items[1] and s[142].items[3], true)
T.eq("named as before", s[142] and s[142].name, "Stormshroud Armor")
s = sets({ simgear = false, sims = false, forever = false })
T.near("without SimGear: measured stands", at(s, 142, 2), 3)
T.eq("without SimGear: an unmeasured effect is nothing", at(s, 9, 2), nil)
T.near("without SimGear: stats", at(s, 9, 3), 12)

-- Enchants: { [enchant] = { v, se, on } }, as Enchants.forSlot takes sims. v is what forSlot turns into the measured points:
-- it adds v - (the stats' points under raw) to the stats' points now, so v is moved by raw's difference from the default's.
local rows = { [1900] = { proc = true, slot = "weapon" }, [803] = { proc = true, slot = "weapon" },
  [1892] = { slot = "chest", stats = { AttackPower = 10 } }, [1891] = { slot = "chest", stats = { AttackPower = 1 } } }
local function enchants(o)
  local args = { inv = 16, on = "weapon", simgear = { [1900] = { v = 9, se = 1 }, [77] = { v = 5, se = 1 } }, rowOf = function(id) return rows[id] end,
    shift = function() return 0 end }
  for k, v in pairs(o or {}) do args[k] = v end
  return W.enchantSims(m, args)
end
local e, done = enchants()
T.near("a proc's gain in points", e[1900].v, 30)
T.eq("exact", e[1900].se, 0)
T.eq("for this row", e[1900].on, "weapon")
T.eq("a tied proc: no gain", e[803].v, 0)
T.eq("not raced: SimGear's", e[77].v, 5)
T.eq("which were measured", done[1900] and done[803] and not done[77], true)
e, done = enchants({ inv = 5, on = "chest", shift = function(row) return row.stats.AttackPower end })
T.near("a stat enchant, on forSlot's scale", e[1892].v, 6 + 10)
T.eq("a tied stat enchant keeps its stats' worth", e[1891], nil)
local sg = { [1900] = { v = 9, se = 1 } }
e, done = enchants({ inv = 1, simgear = sg })
T.eq("a slot the run didn't race: SimGear's own table", e, sg)
T.eq("nothing measured there", next(done), nil)

-- Upstream's stat names as Prepped's.
local st = EP.stats({ StatAttackPower = 40, StatRangedAttackPower = 40, StatHealingPower = 23, StatSpellDamage = 23, StatCritRating = 21,
  PseudoStatBlockPercent = 2, PseudoStatExpertisePercent = 2, StatDefenseRating = 7, StatFireResistance = 5, StatHitRating = 5 })
T.eq("attack power is ranged attack power too", st.AttackPower == 40 and st.RangedAttackPower == nil, true)
T.eq("spell damage and healing alike is one spell power", st.SpellPower == 23 and st.HealingPower == nil, true)
T.near("crit rating", st.MeleeCrit, 1.5)
T.near("for spells alike", st.SpellCrit, 1.5)
T.eq("block percent", st.Block, 2)
T.eq("expertise percent as rating", st.Expertise, 20)
T.eq("defense", st.Defense, 7)
T.near("hit rating", st.MeleeHit, 0.5)
T.eq("healing alone", EP.stats({ StatHealingPower = 44, StatSpellDamage = 15 }).HealingPower, 44)
T.eq("ranged attack power alone", EP.stats({ StatRangedAttackPower = 14 }).RangedAttackPower, 14)
-- Every stat the committed item sets use is known, or known to be worth nothing to Prepped's weights.
local file = {}
assert(loadfile("Prepped/data/wowsims/ItemSets.lua"))("Prepped", file)
local n, unknown = 0, {}
for _, set in pairs(file.ItemSets.sets) do
  for _, x in ipairs(set.bonuses) do
    for k in pairs(x.stats or {}) do
      n = n + 1
      if not next(EP.stats({ [k] = 1 })) and not k:match("Resistance$") and k ~= "StatSpellPiercing" then unknown[#unknown + 1] = k end
    end
  end
end
T.eq("item set stats read", n > 300, true)
T.eq("none unknown", table.concat(unknown, " "), "")

T.done()
