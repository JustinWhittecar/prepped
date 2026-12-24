-- wowsims/forever's stat weights (EP: a run's, Sim.ep) as Prepped's (prepped#271 Phase 2): its stat names turned into
-- Prepped's and the whole set scaled so one attack power (else spell power) is worth what SimGear's set gives it. The
-- points keep their unit, so everything else counted in them keeps its worth: SimGear's simmed trinkets, set bonuses,
-- enchants and weapon speeds, data/Overrides.lua's attack-power equivalents, and players' Custom weights. Pure.
local _, ns = ...
local EP = {}
ns.EP = EP

-- Prepped's stat -> the upstream stats a point of it is, each with its factor: tools/simexport_lib.lua's TO_UPSTREAM
-- read the other way, and weapon DPS. Prepped's crit, hit, dodge, parry and block are percent.
local STATS = {
  Strength = { StatStrength = 1 }, Agility = { StatAgility = 1 }, Stamina = { StatStamina = 1 },
  Intellect = { StatIntellect = 1 }, Spirit = { StatSpirit = 1 }, Armor = { StatArmor = 1 },
  AttackPower = { StatAttackPower = 1, StatRangedAttackPower = 1 }, RangedAttackPower = { StatRangedAttackPower = 1 },
  Dodge = { StatDodgeRating = 12 }, Parry = { StatParryRating = 15 }, Block = { StatBlockRating = 5 },
  BlockValue = { StatBlockValue = 1 }, Defense = { StatDefenseRating = 1 },
  Expertise = { StatExpertiseRating = 1 }, Haste = { StatHasteRating = 1 },
  Mp5 = { StatMP5 = 1 }, Hp5 = { StatHP5 = 1 },
  SpellPower = { StatSpellDamage = 1 }, HealingPower = { StatHealingPower = 1 },
  ArcanePower = { StatArcaneDamage = 1 }, FirePower = { StatFireDamage = 1 }, FrostPower = { StatFrostDamage = 1 },
  HolyPower = { StatHolyDamage = 1 }, NaturePower = { StatNatureDamage = 1 }, ShadowPower = { StatShadowDamage = 1 },
  MainHandDps = { PseudoStatMainHandDps = 1 }, TwoHandDps = { PseudoStatMainHandDps = 1 },
  OffHandDps = { PseudoStatOffHandDps = 1 }, RangedDps = { PseudoStatRangedDps = 1 },
}
-- One rating line on gear is melee and spell alike: it goes to the one of the pair SimGear's set prices, or it would
-- count twice.
local CRIT, HIT = { "MeleeCrit", "SpellCrit", StatCritRating = 14 }, { "MeleeHit", "SpellHit", StatHitRating = 10 }

-- A tank's one score: 0.1 x the threat weights (Strength = 1) + 1.15 x the TMI weights (Stamina = 1). Upstream's
-- presets (ui/specs/warrior/protection/presets.ts) take 0.6 x threat; 0.1 is the owner's call (2026-12-23): the sims
-- rank tank gear by TMI above a threat floor every tank clears about twice over, and 0.1 puts plain items in the
-- sims' own order far more often (v1.0.128: Protection Paladin 79% of pairs against 49%, Warrior 85/67, bear 86/77).
EP.TANK = { threat = 0.1, tmi = 1.15, threatReference = "StatStrength", tmiReference = "StatStamina" }

-- Specs that keep SimGear's weights though their run has EP: on wowsims v1.0.128 the EP puts items in the sims' own
-- order less well there. Retribution: 77% of pairs against 79%, estimates to 300% of the best neck. Arcane and Fire:
-- upstream's preset gear runs out of mana sooner than the best set, so Spirit and Mp5 are far over (Lei of Lilies: 91%
-- of Arcane's best neck by the EP, 29% simmed). Shadow: the preset gear is partly past the hit cap, so hit is half its
-- worth. Look again (tools/ep_report.lua) when a run's EP changes.
EP.KEEP = { RETRIBUTION = true, ARCANE = true, FIRE = true, SHADOW = true }

-- Standard errors from 0 a weight needs to count.
EP.NOISE = 2

-- { weights, stdev } to score with: a DPS spec's own, a tank's mix; nil when a tank's can't be mixed.
local function mixed(ep)
  if ep.metric ~= "tmi" then return ep.weights, ep.stdev end
  local t = ep.threat
  if not t or ep.reference ~= EP.TANK.tmiReference or t.reference ~= EP.TANK.threatReference then return nil end
  local w, sd = {}, {}
  for _, src in ipairs({ { ep, EP.TANK.tmi }, { t, EP.TANK.threat } }) do
    for k, v in pairs(src[1].weights) do
      w[k] = (w[k] or 0) + src[2] * v
      sd[k] = math.sqrt((sd[k] or 0) ^ 2 + (src[2] * (src[1].stdev[k] or 0)) ^ 2)
    end
  end
  return w, sd
end

local function positive(t, k) return (t[k] or 0) > 0 end

-- ep: Sim.ep's; base: SimGear's weights for the spec ({ [stat] = points }); hit: the spec's hit cap (HitCaps.of) or nil.
-- Returns { [stat] = points }, every stat of base included (0 where upstream doesn't weigh it), and { hit = "ep" or
-- "simgear": whose hit weight it is, scale = the points one EP is (EP.worth) }. nil without EP, or without a shared attack or spell power to scale by.
function EP.points(ep, base, hit)
  if not (ep and base) then return nil end
  local w, sd = mixed(ep)
  if not w then return nil end
  local out = {}
  local function add(stat, parts)
    local v, var, weighed = 0, 0, false
    for k, f in pairs(parts) do
      if type(k) == "string" and w[k] then
        v, var, weighed = v + w[k] * f, var + (sd[k] * f) ^ 2, true
      end
    end
    if weighed then out[stat] = v > EP.NOISE * math.sqrt(var) and v or 0 end
  end
  for stat, parts in pairs(STATS) do add(stat, parts) end
  for _, pair in ipairs({ CRIT, HIT }) do
    for i = 1, 2 do if positive(base, pair[i]) then add(pair[i], pair); break end end
  end
  local anchor = positive(base, "AttackPower") and positive(out, "AttackPower") and "AttackPower"
    or positive(base, "SpellPower") and positive(out, "SpellPower") and "SpellPower"
  if not anchor then return nil end
  local scale = base[anchor] / out[anchor]
  for stat, v in pairs(out) do out[stat] = v * scale end
  -- Upstream weighs a hand only where its own build holds a weapon in it.
  if out.OffHandDps == nil then out.OffHandDps = base.OffHandDps end
  -- HitCaps wants hit's worth below the cap, but upstream's preset gear can sit past it, where the EP is what hit is
  -- worth there: 0, or a soft cap's share. When the EP is nearer that share of SimGear's hit weight (measured at 5%,
  -- under every cap) than all of it, SimGear's stays.
  local info, key = { hit = "ep", scale = scale }, positive(base, "MeleeHit") and "MeleeHit" or "SpellHit"
  if hit and positive(base, key) and out[key] then
    local past = math.min(hit.past and hit.past[1] or 0, ns.HitCaps.MAX_PAST)
    if past < 1 and out[key] < base[key] * (1 + past) / 2 then out[key], info.hit = base[key], "simgear" end
  end
  for stat in pairs(base) do if out[stat] == nil then out[stat] = 0 end end
  return out, info
end

-- One of a run's worths (x: a value of Sim.worth's, w) in the points EP.points gives: over what one EP is worth in its metric,
-- a tank's two parts in EP.TANK's mix, times scale (EP.points' info). A part within NOISE standard errors of 0 counts 0, each
-- on its own: a tank's TMI is far noisier than its threat. nil when the run doesn't say what an EP is worth.
function EP.worth(x, w, scale)
  if not w.perEP then return nil end
  local function part(y, per) return math.abs(y.v) > EP.NOISE * y.se and y.v / per or 0 end
  if w.metric ~= "tmi" then return part(x, w.perEP) * scale end
  if not w.perThreatEP then return nil end
  return (EP.TANK.tmi * part(x, w.perEP) + EP.TANK.threat * part(x.threat, w.perThreatEP)) * scale
end

-- Upstream's stat -> { Prepped's stat, upstream points in one of it }, from STATS; the shared lines are EP.stats' own.
local FROM = { PseudoStatMeleeCritPercent = { "MeleeCrit", 1 }, PseudoStatSpellCritPercent = { "SpellCrit", 1 },
  PseudoStatMeleeHitPercent = { "MeleeHit", 1 }, PseudoStatSpellHitPercent = { "SpellHit", 1 },
  PseudoStatBlockPercent = { "Block", 1 }, PseudoStatExpertisePercent = { "Expertise", 0.1 }, -- 10 rating to a percent
  StatArmorNoMods = { "Armor", 1 } }
for stat, parts in pairs(STATS) do
  local k, f = next(parts)
  if next(parts, k) == nil and k:match("^Stat") then FROM[k] = { stat, f } end
end
FROM.StatRangedAttackPower, FROM.StatHealingPower = nil, nil

-- Stats by upstream's names (Sim.itemSets) as Prepped lists an item's: a rating line is melee and spell alike, attack power is
-- ranged attack power too, and equal healing and spell damage are one SpellPower. Stats Prepped doesn't have are left out.
function EP.stats(up)
  local out = {}
  local function add(stat, v) if v ~= 0 then out[stat] = (out[stat] or 0) + v end end
  for k, v in pairs(up) do if FROM[k] then add(FROM[k][1], v / FROM[k][2]) end end
  for _, pair in ipairs({ CRIT, HIT }) do
    for k, per in pairs(pair) do
      if type(k) == "string" then for i = 1, 2 do add(pair[i], (up[k] or 0) / per) end end
    end
  end
  add("AttackPower", up.StatAttackPower or 0)
  add("RangedAttackPower", math.max((up.StatRangedAttackPower or 0) - (up.StatAttackPower or 0), 0))
  if (up.StatHealingPower or 0) ~= (up.StatSpellDamage or 0) then add("HealingPower", up.StatHealingPower or 0) end
  return out
end
