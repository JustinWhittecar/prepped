-- EP.points: a run's stat weights (Sim.ep, wowsims/forever's names) as Prepped's weights, in SimGear's points.
local T = dofile("test/lib.lua")
local ns = T.load({}, "HitCaps.lua", "Sim.lua", "EP.lua")
local EP = ns.EP

local function ep(weights, stdev, more)
  local out = { weights = weights, stdev = stdev or {}, metric = "dps", upstream = "v1", gear = "g", drift = {} }
  for k in pairs(weights) do out.stdev[k] = out.stdev[k] or 0 end
  for k, v in pairs(more or {}) do out[k] = v end
  return out
end

-- SimGear: 1 AP is 0.2 points. EP over Strength, where 1 AP is 0.4: every EP is halved.
local BASE = { AttackPower = 0.2, Strength = 0.5, Agility = 0.6, MeleeCrit = 6, MeleeHit = 3, Dodge = 0, Stamina = 0,
  MainHandDps = 2, TwoHandDps = 2, OffHandDps = 0, SpellPower = 0.05 }
local CAT = ep({ StatStrength = 1, StatAgility = 1.2, StatAttackPower = 0.4, StatCritRating = 0.9, StatHitRating = 0.8,
  StatExpertiseRating = 0.7, StatHasteRating = 0.4, PseudoStatMainHandDps = 3.6, PseudoStatFeralCombatSkill = 6 })
local w = EP.points(CAT, BASE, nil)
T.near("attack power keeps SimGear's worth, so attack-power equivalents do too", w.AttackPower, 0.2)
T.near("strength", w.Strength, 0.5)
T.near("agility", w.Agility, 0.6)
T.near("crit per 1% is 14 rating", w.MeleeCrit, 0.9 * 14 / 2)
T.near("hit per 1% is 10 rating", w.MeleeHit, 0.8 * 10 / 2)
T.near("weapon DPS", w.MainHandDps, 1.8)
T.near("a two-hander's DPS is the main hand's", w.TwoHandDps, 1.8)
T.near("expertise, which SimGear's set doesn't weigh", w.Expertise, 0.35)
T.near("haste", w.Haste, 0.2)
T.eq("a stat upstream doesn't weigh counts nothing", w.SpellPower, 0)
T.eq("one crit key: the one SimGear's set prices", w.SpellCrit, nil)
T.eq("EP's own tables untouched", CAT.weights.StatAttackPower, 0.4)
T.eq("SimGear's set untouched", BASE.Agility, 0.6)

-- A caster: spell power anchors, and one rating line is spell crit and spell hit.
local CASTER = { AttackPower = 0, SpellPower = 0.5, SpellCrit = 5, SpellHit = 6, Intellect = 0.2 }
w = EP.points(ep({ StatSpellDamage = 1, StatCritRating = 0.7, StatHitRating = 1.1, StatIntellect = 0.2, StatFireDamage = 0.6,
  StatMP5 = 0.3 }), CASTER, nil)
T.near("spell power", w.SpellPower, 0.5)
T.near("spell crit", w.SpellCrit, 0.7 * 14 * 0.5)
T.near("spell hit", w.SpellHit, 5.5)
T.near("a school's damage", w.FirePower, 0.3)
T.near("mana per 5", w.Mp5, 0.15)
T.eq("no melee crit", w.MeleeCrit, nil)

-- Attack power on gear is melee and ranged both; a ranged spec's EP is all in the ranged one.
w = EP.points(ep({ StatAgility = 1, StatAttackPower = 0, StatRangedAttackPower = 0.32, PseudoStatRangedDps = 3.2 }),
  { AttackPower = 0.16, RangedAttackPower = 0.16, Agility = 0.4, RangedDps = 1.7 }, nil)
T.near("attack power: ranged counted", w.AttackPower, 0.16)
T.near("ranged attack power", w.RangedAttackPower, 0.16)
T.near("ranged weapon", w.RangedDps, 1.6)

-- Noise: within 2 standard errors of 0, or below 0, counts nothing.
w = EP.points(ep({ StatStrength = 1, StatAttackPower = 0.4, StatAgility = 0.5, StatHasteRating = -0.3 }, { StatAgility = 0.3 }), BASE, nil)
T.eq("within its noise of 0", w.Agility, 0)
T.eq("below 0", w.Haste, 0)

-- Upstream's preset gear can sit past the hit cap: the EP is then hit's worth past it, not the worth HitCaps caps.
local function withHit(rating, hit)
  return EP.points(ep({ StatStrength = 1, StatAttackPower = 0.4, StatHitRating = rating }), BASE, hit)
end
local ONE = { pool = "melee", base = 0, caps = { 8 }, past = {} }
local TWO = { pool = "melee", base = 0, caps = { 8, 27 }, past = { 0.3 } }
T.near("below the cap: the EP", withHit(0.8, ONE).MeleeHit, 4)
local got, info = withHit(0.02, ONE)
T.near("past a hard cap: SimGear's pre-cap hit", got.MeleeHit, 3)
T.eq("and says so", info.hit, "simgear")
T.near("past a soft cap (a third of SimGear's)", withHit(0.2, TWO).MeleeHit, 3)
T.near("partly past it, nearer the pre-cap worth", withHit(0.5, TWO).MeleeHit, 2.5)
T.near("worth as much past the cap: nothing to tell apart", withHit(0.2, { pool = "melee", base = 0, caps = { 8, 27 }, past = { 1.26 } }).MeleeHit, 1)
_, info = withHit(0.8, ONE)
T.eq("the EP's own hit", info.hit, "ep")

-- Off-hand DPS upstream doesn't weigh (its Enhancement build swings a two-hander) keeps SimGear's worth.
local DW = { AttackPower = 0.2, MainHandDps = 2, OffHandDps = 0.6 }
T.near("off hand unweighed: SimGear's", EP.points(ep({ StatAttackPower = 1, PseudoStatMainHandDps = 14 }), DW, nil).OffHandDps, 0.6)
T.near("off hand weighed: EP's", EP.points(ep({ StatAttackPower = 1, PseudoStatOffHandDps = 2 }), DW, nil).OffHandDps, 0.4)

-- A tank: 0.6 x threat over Strength + 1.15 x TMI over Stamina, as upstream's Protection Warrior presets.
local function tank(threat)
  return ep({ StatStamina = 1, StatArmor = 0.06, StatStrength = 0, StatDodgeRating = 0.1 }, nil,
    { metric = "tmi", reference = "StatStamina", threat = threat })
end
local THREAT = { weights = { StatStrength = 1, StatAttackPower = 0.5, StatStamina = -0.01, StatDodgeRating = -0.4 },
  stdev = { StatStrength = 0, StatAttackPower = 0, StatStamina = 0, StatDodgeRating = 0 }, reference = "StatStrength" }
local TANK = { AttackPower = 0.3, Stamina = 1, Armor = 0.4, Dodge = 15, Strength = 0.6 }
w = EP.points(tank(THREAT), TANK, nil) -- 0.6 x 0.5 = 0.3 a point of AP: a scale of 1
T.near("tank: attack power is threat", w.AttackPower, 0.3)
T.near("tank: strength", w.Strength, 0.6)
T.near("tank: stamina", w.Stamina, 1.15 - 0.006)
T.near("tank: armor", w.Armor, 1.15 * 0.06)
T.eq("tank: a dodge that costs more threat than it saves counts nothing", w.Dodge, 0)
T.eq("tank without threat EP: none", EP.points(tank(nil), TANK, nil), nil)
local other = tank(THREAT)
other.reference = "StatArmor"
T.eq("tank over another reference: none (the shares are Stamina's and Strength's)", EP.points(other, TANK, nil), nil)

-- Nothing to put it on SimGear's points with: none, so SimGear's set stays.
T.eq("no EP", EP.points(nil, BASE, nil), nil)
T.eq("no anchor in the EP", EP.points(ep({ StatStrength = 1 }), BASE, nil), nil)
T.eq("no anchor in SimGear's set", EP.points(CAT, { Agility = 1 }, nil), nil)
T.done()
