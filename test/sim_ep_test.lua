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

-- A tank's: TMI over Armor.
local bear = { ep = { StatArmor = 1, StatStamina = 5.2 }, epStdev = { StatArmor = 0.01, StatStamina = 0.3 },
  epGear = "ui/specs/druid/feralbear/gear_sets/bear.gear.siml", epMetric = "tmi", epReference = "StatArmor", epUpstream = "v1.0.57" }
T.eq("tank metric", S.ep(bear) and S.ep(bear).metric, "tmi")
T.eq("tank stamina", S.ep(bear) and S.ep(bear).weights.StatStamina, 5.2)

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
