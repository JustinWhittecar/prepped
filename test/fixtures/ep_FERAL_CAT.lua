-- Real prepped-sim output (JustinWhittecar/prepped-sim ep-tank-threat: cmd/ep's EP written by emit.Lua, wowsims/forever v1.0.111) for
-- test/sim_ep_test.lua's contract check. Few iterations and no gear search: the EP lines are real, the ranking is a stub.
local _, ns = ...
ns.SimRankings = ns.SimRankings or {}
ns.SimRankings.FERAL_CAT = {
    preraid = {
      single = {
        upstream = "v1.0.111", run = "2026-12-21", seed = 1, tier = "Pre-raid", encounter = "single target",
        dps = 1,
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
        ep = { PseudoStatFeralCombatSkill = 6.3261, PseudoStatMainHandDps = 3.4586, StatAgility = 1.1453, StatArmorPenetration = 0.1264, StatAttackPower = 0.4001, StatCritRating = 0.8888, StatExpertiseRating = 0.6507, StatHasteRating = 0.4238, StatHitRating = 0.6574, StatPhysicalDamage = 2.7328, StatStrength = 1, },
        epStdev = { PseudoStatFeralCombatSkill = 0.4414, PseudoStatMainHandDps = 0.0034, StatAgility = 0.0262, StatArmorPenetration = 0.0002, StatAttackPower = 0.0003, StatCritRating = 0.024, StatExpertiseRating = 0.0959, StatHasteRating = 0.0738, StatHitRating = 0.0957, StatPhysicalDamage = 0.0029, StatStrength = 0.0015, },
        epGear = "ui/specs/druid/feralcat/gear_sets/cat.gear.siml", epMetric = "dps", epReference = "StatStrength", epUpstream = "v1.0.111",
        epDrift = { PseudoStatFeralCombatSkill = { ours = 6.3261, upstream = 8.0941, pct = -21.8 }, StatHasteRating = { ours = 0.4238, upstream = 0.3464, pct = 22.3 }, },
      },
    },
}
