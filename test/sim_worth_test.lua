-- Sim.worth: a run's set bonus and item effect worths, and Sim.itemSets: upstream's item sets (prepped-sim's setValues,
-- effects and cmd/sets, prepped#271 Phase 4). Prepped reads them; nothing uses them yet. Values made up, but for the
-- real samples in the contract checks.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua")
local S = ns.Sim

local function catRun()
  return {
    dps = 600, worthMetric = "dps", worthGear = "ui/specs/druid/feralcat/gear_sets/cat.gear.siml",
    worthUpstream = "v1.0.57", worthPerEP = 0.8,
    setValues = { [1667] = { [4] = { v = 11.61, se = 0.47 }, [5] = { v = 0, se = 0 } } },
    effects = { [11815] = { v = 3.6, se = 0.44 }, [9] = { v = -1.5, se = 0.2 } },
  }
end
local w = S.worth(catRun())
T.eq("a set bonus", w and w.sets[1667][4].v, 11.61)
T.eq("its standard error", w and w.sets[1667][4].se, 0.47)
T.eq("one that does nothing", w and w.sets[1667][5].v, 0)
T.eq("not measured", w and w.sets[1667][6], nil)
T.eq("an effect", w and w.effects[11815].v, 3.6)
T.eq("one that costs DPS", w and w.effects[9].v, -1.5)
T.eq("no threat for DPS", w and w.effects[11815].threat, nil)
T.eq("metric", w and w.metric, "dps")
T.eq("gear", w and w.gear, "ui/specs/druid/feralcat/gear_sets/cat.gear.siml")
T.eq("upstream", w and w.upstream, "v1.0.57")
T.eq("per EP", w and w.perEP, 0.8)
local noEP = catRun()
noEP.worthPerEP = nil
T.eq("no EP: worths still read", S.worth(noEP) and S.worth(noEP).effects[11815].v, 3.6)
T.eq("no EP: unknown", S.worth(noEP) and S.worth(noEP).perEP, nil)

-- Its own tables: changing them leaves the run alone.
local run = catRun()
local copy = S.worth(run)
copy.sets[1667][4].v, copy.effects[11815] = 99, nil
T.eq("sets are a copy", run.setValues[1667][4].v, 11.61)
T.eq("effects are a copy", run.effects[11815].v, 3.6)

local function bearRun()
  return { worthMetric = "tmi", worthGear = "bear.gear.siml", worthUpstream = "v1.0.57", worthPerEP = 12, worthPerThreatEP = 1.5,
    setValues = {}, effects = { [11815] = { v = 0, se = 0, threat = { v = 6.5, se = 0.3 } } } }
end
local b = S.worth(bearRun())
T.eq("a tank's threat", b and b.effects[11815].threat.v, 6.5)
T.eq("per threat EP", b and b.perThreatEP, 1.5)

T.eq("no run", S.worth(nil), nil)
T.eq("a run without them", S.worth({ dps = 600 }), nil)
for name, breakIt in pairs({
  ["unknown metric"] = function(r) r.worthMetric = "hps" end,
  ["no gear"] = function(r) r.worthGear = nil end,
  ["no upstream"] = function(r) r.worthUpstream = nil end,
  ["no effects"] = function(r) r.effects = nil end,
  ["no setValues"] = function(r) r.setValues = nil end,
  ["a bonus not a table"] = function(r) r.setValues[1667][4] = 11 end,
  ["a set not a table"] = function(r) r.setValues[1667] = 11 end,
  ["a set by name"] = function(r) r.setValues.Feralheart = {} end,
  ["an item by name"] = function(r) r.effects.HoJ = { v = 1, se = 1 } end,
  ["NaN"] = function(r) r.effects[11815].v = 0 / 0 end,
  ["no standard error"] = function(r) r.effects[11815].se = nil end,
  ["a negative one"] = function(r) r.effects[11815].se = -1 end,
  ["threat for DPS"] = function(r) r.effects[11815].threat = { v = 1, se = 1 } end,
  ["per EP 0"] = function(r) r.worthPerEP = 0 end,
}) do
  local r = catRun()
  breakIt(r)
  T.eq(name .. ": none", S.worth(r), nil)
end
local bare = bearRun()
bare.effects[11815].threat = nil
T.eq("a tank's without threat: none", S.worth(bare), nil)

-- The contract with prepped-sim, on its real output (test/fixtures/worth_*.lua): Sim.worth reads every worth field a run
-- carries and no other, and keeps every value.
local function isWorth(k) return k:match("^worth") or k == "setValues" or k == "effects" end
local emitted, read = {}, {}
for _, key in ipairs({ "FERAL_CAT", "FERAL_BEAR" }) do
  local data = {}
  assert(loadfile("test/fixtures/worth_" .. key .. ".lua"))("Prepped", data)
  local sample = data.SimRankings[key].preraid.single
  for k in pairs(sample) do if isWorth(k) then emitted[k] = true end end
  local got = S.worth(setmetatable({}, { __index = function(_, k) read[k] = true return sample[k] end }))
  T.eq(key .. " sample reads", type(got), "table")
  local n, kept = 0, 0
  local function same(x, y)
    n = n + 1
    if y and x.v == y.v and x.se == y.se and (x.threat and x.threat.v) == (y.threat and y.threat.v) then kept = kept + 1 end
  end
  for id, x in pairs(sample.effects) do same(x, got and got.effects[id]) end
  for id, s in pairs(sample.setValues) do for p, x in pairs(s) do same(x, got and got.sets[id] and got.sets[id][p]) end end
  T.eq(key .. " keeps every value", kept, n)
  T.eq(key .. " has values", n > 50, true)
end
for k in pairs(emitted) do T.eq("emitted " .. k .. " is read", read[k], true) end
for k in pairs(read) do T.eq("read " .. k .. " is emitted", emitted[k], true) end

-- Upstream's item sets: the committed file reads whole.
local file = {}
assert(loadfile("Prepped/data/wowsims/ItemSets.lua"))("Prepped", file)
local sets = S.itemSets(file.ItemSets)
T.eq("item sets read", type(sets), "table")
T.eq("their tag", sets and sets.upstream, file.ItemSets.upstream)
local n, kept, effects = 0, 0, 0
for id, s in pairs(file.ItemSets.sets) do
  for i, x in ipairs(s.bonuses) do
    n = n + 1
    local y = sets and sets.sets[id] and sets.sets[id].bonuses[i]
    local ok = y and y.n == x.n and y.effect == x.effect and #sets.sets[id].items == #s.items
    for k, v in pairs(x.stats or {}) do ok = ok and y.stats[k] == v end
    if ok then kept = kept + 1 end
    if x.effect then effects = effects + 1 end
  end
end
T.eq("every bonus kept", kept, n)
T.eq("bonuses", n > 400, true)
T.eq("some are effects", effects > 100, true)
local function small() return { upstream = "v1", sets = { [41] = { name = "Arms", items = { 1, 2 }, bonuses = { { n = 2, stats = { StatAttackPower = 50 } } } } } } end
T.eq("a small one", S.itemSets(small()) and S.itemSets(small()).sets[41].bonuses[1].stats.StatAttackPower, 50)
T.eq("no data", S.itemSets(nil), nil)
for name, breakIt in pairs({
  ["no tag"] = function(d) d.upstream = nil end,
  ["no sets"] = function(d) d.sets = {} end,
  ["no items"] = function(d) d.sets[41].items = {} end,
  ["no name"] = function(d) d.sets[41].name = nil end,
  ["no pieces"] = function(d) d.sets[41].bonuses[1].n = nil end,
  ["a stat not upstream's name"] = function(d) d.sets[41].bonuses[1].stats.AttackPower = 1 end,
  ["effect not true"] = function(d) d.sets[41].bonuses[1].effect = "yes" end,
}) do
  local d = small()
  breakIt(d)
  T.eq(name .. ": none", S.itemSets(d), nil)
end

-- Nothing in Prepped reads them yet (data only): only Sim.lua defines them.
for f in io.popen("ls Prepped/*.lua"):lines() do
  if f ~= "Prepped/Sim.lua" then
    local h = assert(io.open(f))
    local src = h:read("*a")
    h:close()
    T.eq(f .. " doesn't use them", src:find("Sim%.worth%f[%W]") == nil and src:find("Sim%.itemSets%f[%W]") == nil, true)
  end
end

T.done()
