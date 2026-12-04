-- Prepped's candidate items for prepped-sim (docs/prepped-sim-spec.md §3), in upstream wowsims/forever's terms.
-- Pure: tools/sim_export.lua feeds it Prepped's loaded data.
local X = {}

-- Prepped (SimGear) stat -> the upstream proto Stats it is, with the factor. Each rule is what upstream's
-- db.json does with the same items (checked against all 6840 items both have, 2026-12-04).
local TO_UPSTREAM = {
  Strength = { StatStrength = 1 }, Agility = { StatAgility = 1 }, Stamina = { StatStamina = 1 },
  Intellect = { StatIntellect = 1 }, Spirit = { StatSpirit = 1 },
  -- Prepped's armor is one number; upstream splits it into Armor and BonusArmor (prepped-sim compares the sum).
  Armor = { StatArmor = 1 },
  AttackPower = { StatAttackPower = 1, StatRangedAttackPower = 1 },
  RangedAttackPower = { StatRangedAttackPower = 1 },
  -- Prepped's crit and hit are percent; one rating line counts as Melee and Spell alike, so only one goes over.
  MeleeCrit = { StatCritRating = 14 }, SpellCrit = {},
  MeleeHit = { StatHitRating = 10 }, SpellHit = {},
  Dodge = { StatDodgeRating = 12 }, Parry = { StatParryRating = 15 }, Block = { StatBlockRating = 5 },
  BlockValue = { StatBlockValue = 1 }, Defense = { StatDefenseRating = 1 },
  Mp5 = { StatMP5 = 1 },
  -- SpellPower is "spell damage" or "spell damage and healing", which Prepped can't tell apart: only the damage
  -- is certain. HealingPower is healing alone.
  SpellPower = { StatSpellDamage = 1 }, HealingPower = { StatHealingPower = 1 },
  ArcanePower = { StatArcaneDamage = 1 }, FirePower = { StatFireDamage = 1 }, FrostPower = { StatFrostDamage = 1 },
  HolyPower = { StatHolyDamage = 1 }, ShadowPower = { StatShadowDamage = 1 },
  -- Weapon DPS is the weapon's damage, which upstream keeps outside its stats.
  MainHandDps = {}, OffHandDps = {}, TwoHandDps = {}, RangedDps = {},
}

function X.stats(stats)
  local out = {}
  for k, v in pairs(stats) do
    local rule = TO_UPSTREAM[k] or error("no upstream rule for stat " .. tostring(k), 2)
    for name, f in pairs(rule) do out[name] = (out[name] or 0) + v * f end
  end
  return out
end

return X
