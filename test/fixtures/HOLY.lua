-- Test fixture in prepped-sim's per-spec file format for a healer (data/sim/<SPEC>.lua, emit.go): both demand
-- profiles as encounters, role, profile, metric "hps", demand and class. Made-up values, not a sim run.
local _, ns = ...
ns.SimRankings = ns.SimRankings or {}
ns.SimRankings.HOLY = {
    preraid = {
      group = {
        upstream = "v1.0.30", run = "2026-12-08", seed = 20261204, tier = "Pre-raid", encounter = "group healer",
        role = "healer", profile = "group", metric = "hps", demand = "466 HPS over 53 s, median of 46 UBRS boss kills",
        hps = 465.7,
        class = "PRIEST",
        cases = {
          { filters = { "darkmoon+profession+pvp", "profession+pvp" }, best = { [1] = 101, [11] = 301, [12] = 302, [13] = 401, [14] = 402, [16] = 501, } },
        },
        slots = {
          [1] = { { 101, 0, true }, { 103, -1.1, true }, { 104, -4.2 }, },
          [11] = { { 301, 0, true }, { 302, 0, true }, { 303, -0.6, true }, { 304, -1.8 }, },
          [13] = { { 401, 0, true }, { 402, 0, true }, { 403, -1.2 }, },
          [16] = { { 501, 0, true }, { 502, -7.1 }, },
        },
        enchants = {
        },
        consumables = { },
        estimated = { },
      },
      tank = {
        upstream = "v1.0.30", run = "2026-12-08", seed = 20261204, tier = "Pre-raid", encounter = "tank healer",
        role = "healer", profile = "tank", metric = "hps", demand = "370 HPS over 53 s, median of 46 UBRS boss kills",
        hps = 370.4,
        class = "PRIEST",
        cases = {
          { filters = { "darkmoon+profession+pvp", "profession+pvp" }, best = { [1] = 101, [11] = 301, [12] = 302, [13] = 401, [14] = 402, [16] = 501, } },
        },
        slots = {
          [1] = { { 101, 0, true }, { 103, -2.6 }, { 104, -3.5 }, },
          [11] = { { 301, 0, true }, { 302, 0, true }, { 303, -0.6 }, },
          [13] = { { 401, 0, true }, { 402, 0, true }, { 403, -1.3 }, },
          [16] = { { 501, 0, true }, { 502, -6 }, },
        },
        enchants = {
        },
        consumables = { },
        estimated = { },
      },
    },
}
