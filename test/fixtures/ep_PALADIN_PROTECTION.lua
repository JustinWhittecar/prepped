-- Real prepped-sim output (JustinWhittecar/prepped-sim ep-tank-threat: cmd/ep's EP written by emit.Lua, wowsims/forever v1.0.111) for
-- test/sim_ep_test.lua's contract check. Few iterations and no gear search: the EP lines are real, the ranking is a stub.
local _, ns = ...
ns.SimRankings = ns.SimRankings or {}
ns.SimRankings.PALADIN_PROTECTION = {
    preraid = {
      single = {
        upstream = "v1.0.111", run = "2026-12-21", seed = 1, tier = "Pre-raid", encounter = "single target",
        role = "tank", metric = "tmi", tmi = -1, tps = 1, floor = 1, boss = "Umbrinoth",
        faction = "Alliance",
        cases = {
          { filters = { }, best = { [1] = 1, } },
        },
        slots = {
        },
        enchants = {
        },
        consumables = { },
        estimated = { },
        ep = { PseudoStatMainHandDps = 0, PseudoStatRangedHitPercent = 0, StatAgility = -0.1158, StatArmor = 0.0208, StatArmorNoMods = 0.0192, StatArmorPenetration = 0, StatAttackPower = 0, StatBlockRating = 0.2765, StatBlockValue = -0.0117, StatBonusArmor = 0.0208, StatCritRating = 0.0124, StatDefenseRating = 0.3422, StatDodgeRating = 0.2907, StatExpertiseRating = 0.3832, StatHP5 = 0.0113, StatHasteRating = 0.1298, StatHitRating = 0.0188, StatHolyDamage = 0.0155, StatParryRating = 0.1377, StatSpellDamage = 0.0155, StatStamina = 1, StatStrength = -0.0147, },
        epStdev = { PseudoStatMainHandDps = 0, PseudoStatRangedHitPercent = 0, StatAgility = 0.3183, StatArmor = 0.0027, StatArmorNoMods = 0.0027, StatArmorPenetration = 0, StatAttackPower = 0, StatBlockRating = 0.6906, StatBlockValue = 0.1967, StatBonusArmor = 0.0027, StatCritRating = 0.0054, StatDefenseRating = 0.3292, StatDodgeRating = 0.2673, StatExpertiseRating = 0.6592, StatHP5 = 0.0039, StatHasteRating = 0.3262, StatHitRating = 0.1456, StatHolyDamage = 0.0075, StatParryRating = 0.211, StatSpellDamage = 0.0075, StatStamina = 0.0455, StatStrength = 0.0169, },
        epGear = "ui/specs/paladin/protection/defaults.siml", epMetric = "tmi", epReference = "StatStamina", epUpstream = "v1.0.111",
        epThreat = { PseudoStatMainHandDps = 5.816, PseudoStatRangedHitPercent = 0, StatAgility = 0.5738, StatArmor = -0.0057, StatArmorNoMods = -0.0055, StatArmorPenetration = 0.0648, StatAttackPower = 0.453, StatBlockRating = 1.0921, StatBlockValue = -0.054, StatBonusArmor = -0.0057, StatCritRating = 1.6609, StatDefenseRating = -0.9011, StatDodgeRating = -0.2257, StatExpertiseRating = 5.5978, StatHP5 = 0.0035, StatHasteRating = 1.5977, StatHitRating = 1.6151, StatHolyDamage = 2.4888, StatParryRating = -0.1934, StatSpellDamage = 2.4888, StatStamina = -0.0178, StatStrength = 1, },
        epThreatStdev = { PseudoStatMainHandDps = 0.0168, PseudoStatRangedHitPercent = 0, StatAgility = 0.2902, StatArmor = 0.0028, StatArmorNoMods = 0.0028, StatArmorPenetration = 0.0003, StatAttackPower = 0.0012, StatBlockRating = 0.5258, StatBlockValue = 0.0915, StatBonusArmor = 0.0028, StatCritRating = 0.0292, StatDefenseRating = 0.298, StatDodgeRating = 0.2536, StatExpertiseRating = 0.4281, StatHP5 = 0.009, StatHasteRating = 0.3341, StatHitRating = 0.2495, StatHolyDamage = 0.0359, StatParryRating = 0.1937, StatSpellDamage = 0.0359, StatStamina = 0.0232, StatStrength = 0.012, },
        epThreatReference = "StatStrength",
      },
    },
}
