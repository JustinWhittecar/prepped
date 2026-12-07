-- Test fixture in prepped-sim's per-spec file format for a tank (data/sim/<SPEC>.lua, emit/tank.go): role "tank",
-- metric "tmi", the best set's tmi, tps, floor and boss, and belowFloor. Made-up values, not a sim run: the best set's
-- TMI is 2000 so differences read as round percentages (-40 TMI = -2%, 2% more damage taken).
local _, ns = ...
ns.SimRankings = ns.SimRankings or {}
ns.SimRankings.FERAL_BEAR = {
    preraid = {
      single = {
        upstream = "v1.0.30", run = "2026-12-08", seed = 20261204, tier = "Pre-raid", encounter = "single target",
        role = "tank", metric = "tmi", tmi = 2000, tps = 1823.4, floor = 589, boss = "UBRS pooled",
        cases = {
          { filters = { "darkmoon+profession+pvp", "profession+pvp" }, best = { [1] = 101, [5] = 201, [11] = 301, [12] = 302, [16] = 501, }, near = {
            { diff = -12.5, swap = { [1] = 102, [5] = 202 } },
            { diff = -60, swap = { [1] = 103, [5] = 203 } },
          } },
        },
        slots = {
          [1] = { { 101, 0 }, { 102, -4.1, true }, { 104, -40 }, },
          [5] = { { 201, 0 }, { 202, -8.4 }, },
          [11] = { { 301, 0 }, { 302, 0 }, { 303, -20 }, },
          [16] = { { 501, 0 }, { 502, -100 }, },
        },
        belowFloor = { [105] = true, },
        enchants = {
        },
        consumables = { [13455] = 380.2, [13446] = 25.1, },
        estimated = { },
      },
    },
}
