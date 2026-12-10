-- Test fixture in prepped-sim's per-spec file format (data/sim/<SPEC>.lua, emit.go). Made-up values, not a sim run:
-- the best set is 600 DPS so differences read as round percentages (-12 DPS = -2%).
local _, ns = ...
ns.SimRankings = ns.SimRankings or {}
ns.SimRankings.FERAL_CAT = {
    preraid = {
      single = {
        upstream = "v1.0.25", run = "2026-12-06", seed = 20261204, tier = "Pre-raid", encounter = "single target",
        dps = 600,
        cases = {
          { filters = { "darkmoon+profession+pvp", "profession+pvp" }, best = { [1] = 101, [11] = 301, [12] = 302, [13] = 401, [14] = 402, [16] = 501, [18] = 601, } },
          { filters = { "", "pvp" }, best = { [1] = 102, [11] = 301, [12] = 302, [13] = 401, [14] = 402, [16] = 501, [18] = 601, } },
          -- The raid cases: a case's filter states plus every raid ticked, the reference's first.
          { filters = { "barrow+darkmoon+hyjal+onyxia+profession+pvp", "barrow+hyjal+onyxia+profession+pvp" }, best = { [1] = 106, [11] = 301, [12] = 302, [13] = 401, [14] = 402, [16] = 501, [18] = 601, } },
          { filters = { "barrow+hyjal+onyxia", "barrow+hyjal+onyxia+pvp" }, best = { [1] = 107, [11] = 301, [12] = 302, [13] = 401, [14] = 402, [16] = 501, [18] = 601, } },
        },
        slots = {
          [1] = { { 101, 0 }, { 103, -0.6, true }, { 104, -12 }, },
          [11] = { { 301, 0 }, { 302, 0 }, { 303, -1.2, true }, { 304, -9 }, },
          [13] = { { 401, 0 }, { 402, 0 }, { 403, -15 }, },
          [16] = { { 501, 0 }, { 502, -30, nil, 701 }, { 503, -18 }, },
          [18] = { { 601, 0 }, },
        },
        enchants = {
          [10] = { { 2564, 10.5 }, { 2563, 9.5 }, { 1887, 5.1 }, { 931, 1.8, true }, { 2613, 0, true }, },
          [11] = { { 2929, 3 }, },
          [16] = { { 1896, 20.7 }, { 1900, 19.7 }, { 1894, -0.1, true }, },
        },
        consumables = { [13452] = 18.5, },
        estimated = { [105] = true, },
      },
    },
}
