-- Sim.ep: a run's stat weights (prepped-sim's ep, prepped#271 Phase 1). Prepped reads them; nothing uses them yet.
-- The shape is prepped-sim's emit: ep and epStdev keyed by upstream stat name, epGear, epMetric, epReference,
-- epUpstream. Values made up.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua")
local S = ns.Sim

local function catRun()
  return {
    upstream = "v1.0.57", dps = 600,
    ep = { StatStrength = 1, StatAgility = 1.1332, StatIntellect = -0.01, PseudoStatMainHandDps = 3.6278 },
    epStdev = { StatStrength = 0.0101, StatAgility = 0.012, StatIntellect = 0.005, PseudoStatMainHandDps = 0.04 },
    epGear = "ui/specs/druid/feralcat/gear_sets/cat.gear.siml", epMetric = "dps", epReference = "StatStrength",
    epUpstream = "v1.0.57",
  }
end

local e = S.ep(catRun())
T.eq("weights", e and e.weights.StatAgility, 1.1332)
T.eq("a stat that costs DPS stays negative", e and e.weights.StatIntellect, -0.01)
T.eq("pseudo stat", e and e.weights.PseudoStatMainHandDps, 3.6278)
T.eq("reference reads 1", e and e.weights[e.reference], 1)
T.eq("stdev", e and e.stdev.PseudoStatMainHandDps, 0.04)
T.eq("reference", e and e.reference, "StatStrength")
T.eq("metric", e and e.metric, "dps")
T.eq("gear", e and e.gear, "ui/specs/druid/feralcat/gear_sets/cat.gear.siml")
T.eq("upstream", e and e.upstream, "v1.0.57")
local n = 0
for _ in pairs(e and e.weights or {}) do n = n + 1 end
T.eq("every weighed stat", n, 4)
T.eq("no drift: an empty table", e and next(e.drift), nil)

-- Drift past 15% from upstream's preset (owner 2026-12-14): a warning kept beside the EP, not a block.
local drifted = catRun()
drifted.epDrift = { StatAgility = { ours = 1.1332, upstream = 1.1333, pct = 28.3 } }
local d = S.ep(drifted)
T.eq("drift: EP still read", d and d.weights.StatAgility, 1.1332)
T.eq("drift ours", d and d.drift.StatAgility.ours, 1.1332)
T.eq("drift upstream", d and d.drift.StatAgility.upstream, 1.1333)
T.eq("drift pct", d and d.drift.StatAgility.pct, 28.3)
d.drift.StatAgility.pct = 0
T.eq("drift is a copy", drifted.epDrift.StatAgility.pct, 28.3)

-- Its own tables: changing them leaves the run alone.
local run = catRun()
S.ep(run).weights.StatAgility = 9
T.eq("a copy", run.ep.StatAgility, 1.1332)

-- A tank's: TMI over Stamina, with its threat (TPS) weights beside it.
local function bearRun()
  return { ep = { StatStamina = 1, StatArmor = 0.02 }, epStdev = { StatStamina = 0.03, StatArmor = 0.003 },
    epGear = "ui/specs/druid/feralbear/gear_sets/bear.gear.siml", epMetric = "tmi", epReference = "StatStamina",
    epUpstream = "v1.0.111", epThreat = { StatStrength = 1, StatAgility = 0.8 },
    epThreatStdev = { StatStrength = 0.01, StatAgility = 0.02 }, epThreatReference = "StatStrength" }
end
local b = S.ep(bearRun())
T.eq("tank metric", b and b.metric, "tmi")
T.eq("tank armor", b and b.weights.StatArmor, 0.02)
T.eq("threat agility", b and b.threat and b.threat.weights.StatAgility, 0.8)
T.eq("threat stdev", b and b.threat and b.threat.stdev.StatAgility, 0.02)
T.eq("threat reference", b and b.threat and b.threat.reference, "StatStrength")
local noThreat = bearRun()
noThreat.epThreat, noThreat.epThreatStdev, noThreat.epThreatReference = nil, nil, nil
T.eq("a tank without threat EP still has TMI's", S.ep(noThreat) and S.ep(noThreat).weights.StatArmor, 0.02)
T.eq("no threat: nil", S.ep(noThreat) and S.ep(noThreat).threat, nil)
for name, breakIt in pairs({
  ["threat reference not 1"] = function(r) r.epThreat.StatStrength = 2 end,
  ["threat stdev missing"] = function(r) r.epThreatStdev.StatAgility = nil end,
  ["threat not a table"] = function(r) r.epThreat = 1 end,
}) do
  local r = bearRun()
  breakIt(r)
  T.eq(name .. ": none", S.ep(r), nil)
end

-- The contract with prepped-sim, on its real output (test/fixtures/ep_*.lua): Sim.ep reads every ep* field a run
-- carries and no other, and keeps every stat.
local emitted, read = {}, {}
for _, key in ipairs({ "FERAL_CAT", "PALADIN_PROTECTION" }) do
  local data = {}
  assert(loadfile("test/fixtures/ep_" .. key .. ".lua"))("Prepped", data)
  local sample = data.SimRankings[key].preraid.single
  for k in pairs(sample) do
    if k:match("^ep") then emitted[k] = true end
  end
  local got = S.ep(setmetatable({}, { __index = function(_, k)
    read[k] = true
    return sample[k]
  end }))
  T.eq(key .. " sample reads", type(got), "table")
  local stats, kept = 0, 0
  for k, v in pairs(sample.ep) do
    stats = stats + 1
    if got and got.weights[k] == v and got.stdev[k] == sample.epStdev[k] then kept = kept + 1 end
  end
  T.eq(key .. " keeps every stat", kept, stats)
  T.eq(key .. " has stats", stats > 8, true)
end
for k in pairs(emitted) do T.eq("emitted " .. k .. " is read", read[k], true) end
for k in pairs(read) do T.eq("read " .. k .. " is emitted", emitted[k], true) end

-- None: no run, a run without ep (healers, runs before Phase 1), or an ep that isn't the shape: read as none.
T.eq("no run", S.ep(nil), nil)
T.eq("no ep", S.ep({ dps = 600 }), nil)
local bad = {
  ["reference not 1"] = function(r) r.ep.StatStrength = 0.9 end,
  ["reference missing"] = function(r) r.epReference = nil end,
  ["unknown metric"] = function(r) r.epMetric = "hps" end,
  ["no gear"] = function(r) r.epGear = nil end,
  ["no upstream"] = function(r) r.epUpstream = nil end,
  ["a value not a number"] = function(r) r.ep.StatAgility = "1.1" end,
  ["NaN"] = function(r) r.ep.StatAgility = 0 / 0 end,
  ["no stdev table"] = function(r) r.epStdev = nil end,
  ["a stdev missing"] = function(r) r.epStdev.StatAgility = nil end,
  ["a negative stdev"] = function(r) r.epStdev.StatAgility = -1 end,
  ["a key not a stat name"] = function(r) r.ep.agility, r.epStdev.agility = 1, 0 end,
  ["ep not a table"] = function(r) r.ep = 1 end,
  ["epDrift not a table"] = function(r) r.epDrift = 1 end,
  ["drift on a stat with no EP"] = function(r) r.epDrift = { StatHasteRating = { ours = 1, upstream = 1, pct = 0 } } end,
  ["drift pct not a number"] = function(r) r.epDrift = { StatAgility = { ours = 1, upstream = 1, pct = "28" } } end,
}
for name, breakIt in pairs(bad) do
  local r = catRun()
  breakIt(r)
  T.eq(name .. ": none", S.ep(r), nil)
end

-- Nothing in Prepped reads Sim.ep yet (Phase 1 is data only): only Sim.lua defines it.
for _, file in ipairs({ "Core.lua", "Weights.lua", "SlotPanel.lua", "Tooltip.lua", "Bis.lua", "Rank.lua", "Readiness.lua" }) do
  local f = assert(io.open("Prepped/" .. file))
  local src = f:read("*a")
  f:close()
  T.eq(file .. " doesn't use Sim.ep", src:find("Sim%.ep%f[%W]") == nil and src:find("%.epStdev") == nil, true)
end

T.done()
