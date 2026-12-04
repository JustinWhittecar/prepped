-- tools/simexport_lib.lua: Prepped's candidates for prepped-sim, in upstream wowsims/forever's terms.
-- Expected values are upstream's own records (assets/database/db.json at v1.0.25), not recomputed here.
local T = dofile("test/lib.lua")
local X = dofile("tools/simexport_lib.lua")

-- "StatA=1 StatB=2", sorted: a stat table in one comparable line.
local function line(stats)
  local out = {}
  for k, v in pairs(stats or {}) do out[#out + 1] = k .. "=" .. tostring(v) end
  table.sort(out)
  return table.concat(out, " ")
end

-- Cape of the Black Baron (13340): SimGear has AttackPower 20; upstream stores it as melee and ranged.
T.eq("cape", line(X.stats({ Agility = 15, Armor = 45, AttackPower = 20 })),
  "StatAgility=15 StatArmor=45 StatAttackPower=20 StatRangedAttackPower=20")

-- Bonecrusher (18420): one crit rating is both MeleeCrit and SpellCrit in Prepped (1% = 14 rating); its weapon
-- DPS is weapon damage, not a stat.
T.eq("bonecrusher", line(X.stats({ MeleeCrit = 1, SpellCrit = 1, Strength = 26, TwoHandDps = 53.833332061768 })),
  "StatCritRating=14 StatStrength=26")

-- One real item per remaining stat: Prepped's (SimGear's) stats, and upstream's record for the same item.
for _, c in ipairs({
  { 1447, "Ring of Saviors", { Stamina = 15 }, "StatStamina=15" },
  { 4984, "Skull of Impending Doom", { Intellect = 7 }, "StatIntellect=7" },
  { 744, "Thunderbrew's Boot Flask", { Spirit = 8 }, "StatSpirit=8" },
  { 10510, "Mithril Heavy-bore Rifle", { RangedDps = 20.17241287231445, RangedAttackPower = 14 }, "StatRangedAttackPower=14" },
  { 4130, "Smotts' Compass", { Dodge = 1 }, "StatDodgeRating=12" },
  { 12469, "Mutilator", { TwoHandDps = 41.2, Parry = 1 }, "StatParryRating=15" },
  { 7963, "Steel Breastplate", { Block = 2, Armor = 231, Stamina = 12 }, "StatArmor=231 StatBlockRating=10 StatStamina=12" },
  { 18466, "Royal Seal of Eldre'Thalas", { BlockValue = 30 }, "StatBlockValue=30" },
  { 10779, "Demon's Blood", { Defense = 4 }, "StatDefenseRating=4" },
  { 10659, "Shard of the Splithooves", { Mp5 = 6 }, "StatMP5=6" },
  { 12984, "Skycaller", { RangedDps = 21.5625, ArcanePower = 6 }, "StatArcaneDamage=6" },
  { 2565, "Rod of Molten Fire", { FirePower = 13 }, "StatFireDamage=13" },
  { 942, "Freezing Band", { FrostPower = 13 }, "StatFrostDamage=13" },
  { 20006, "Circle of Hope", { HolyPower = 21 }, "StatHolyDamage=21" },
  { 19989, "Tome of Devouring Shadows", { ShadowPower = 20 }, "StatShadowDamage=20" },
  { 11302, "Uther's Strength", { SpellPower = 6, HealingPower = 18 }, "StatHealingPower=18 StatSpellDamage=6" },
  { 13213, "Smolderweb's Eye", { SpellHit = 1, MeleeHit = 1 }, "StatHitRating=10" },
  { 754, "Shortsword of Vengeance", { MainHandDps = 31.66666603088379 }, "" },
  { 13399, "Gargoyle Shredder Talons", { OffHandDps = 40.83333206176758 }, "" },
}) do
  local ok, got = pcall(X.stats, c[3])
  T.eq(c[1] .. " " .. c[2], ok and line(got) or got, c[4])
end

-- A Prepped stat with no rule fails closed, named: never dropped quietly.
local ok, err = pcall(X.stats, { Agility = 3, Haste = 1 })
T.eq("unknown stat fails", ok, false)
T.eq("unknown stat named", tostring(err):match("no upstream rule for stat Haste") ~= nil, true)

T.done()
