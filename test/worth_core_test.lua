-- A run's own set bonus, item effect and enchant worths in the addon (Worth.lua, prepped#271 Phase 4). Without them every spec
-- of every class scores from the same sources as before; with them (test/fixtures/worth_FERAL_*.lua, prepped-sim's real
-- output) they come first and nothing counts twice. Each class in its own process.
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }
if not arg[1] then
  local failed, specs = false, 0
  for _, class in ipairs(CLASSES) do
    local p, done = assert(io.popen("PREPPED_KNOWN=674 luajit test/worth_core_test.lua " .. class)), nil
    for line in p:lines() do
      done = line:match("^SPECS (%d+)$") or done
      if line:match("^FAIL") or line:match(": %d+ passed") then print(line) end
      if line:match("^FAIL") then failed = true end
    end
    p:close()
    if not done then print("FAIL " .. class .. ": the child didn't finish"); failed = true end
    specs = specs + (tonumber(done) or 0)
  end
  if specs ~= 30 then print("FAIL every spec: got " .. specs .. ", want 30"); failed = true end
  os.exit(failed and 1 or 0)
end

local T = dofile("test/lib.lua")
local class = arg[1]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", class, "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, L = ns.Core, dofile("tools/ep_lib.lua")
ns.cdb.weights, ns.cdb.customWeights, ns.cdb.picks, ns.cdb.setups = {}, {}, {}, {}

-- Whether two effect or set tables say the same.
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b or (type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-9) end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- Without worths, whatever the shipped data has: SimGear's effects under the overrides, its sets and the harvested ones.
L.apply(ns.SimRankings, nil)
Core.changed(true)
local n = 0
for _, spec in ipairs(ns.Spec.specsOf(class:upper())) do
  local set, d = Core.weightSetFor(spec), Core.data()
  local function value(stats) return ns.Score.value(stats, set.ws) end
  local simgear, kinds = ns.SimGear.effectsFor(set.raw, d.itemEffects, set.key)
  local area = ns.Effects.area(ns.AreaEffects, spec, 1, ns.AREA_AP)
  T.eq(spec .. ": nothing measured", set.measured, nil)
  T.eq(spec .. ": item effects as before", same(set.ws.effects, ns.Effects.merge(simgear, ns.Effects.withArea(ns.EffectOverrides, area),
    spec, set.ws.weights, d.items, value)), true)
  T.eq(spec .. ": their kinds", same(set.ws.effectKinds, kinds), true)
  local sims = ns.Effects.setSims(ns.SimGear.setSims(d.setBonusSims, set.raw, set.key), ns.SetBonusOverrides, set.key, set.ws.weights)
  local sets = ns.SimGear.setBonuses(d.sets, sims, value)
  for id, s in pairs(ns.ForeverItems.setBonuses(Core.foreverSets, value, ns.SetBonusSameAs, sims)) do sets[id] = s end
  T.eq(spec .. ": item sets as before", same(Core.setsFor(set), sets), true)
  n = n + 1
end

if class == "Druid" then
  local EP, WORTH = "test/fixtures/ep_FERAL_CAT.lua", "test/fixtures/worth_FERAL_CAT.lua"
  local SPEC, AOE = "FERAL_CAT", "setup:1"
  local both = L.merge(L.read(EP), L.read(WORTH))
  local run = both[SPEC].single
  local function at(sets, id, pieces)
    for _, b in ipairs(sets[id] and sets[id].bonuses or {}) do if b.count == pieces then return b.points end end
  end
  local function use(fields)
    L.apply(ns.SimRankings, fields)
    Core.changed(true)
    return Core.weightSetFor(SPEC)
  end
  T.eq("worths without EP: not used", use(L.read(WORTH)).measured, nil)
  local before = use(L.read(EP))
  local after = use(both)
  local w = after.ws.weights
  local perDPS = w.AttackPower / (run.worthPerEP * run.ep.StatAttackPower) -- points in one DPS, through attack power
  T.near("an item effect: the run's", after.ws.effects[22397], run.effects[22397].v * perDPS, 1e-6)
  T.eq("not Overrides.lua's", math.abs(after.ws.effects[22397] - before.ws.effects[22397]) > 0.01, true)
  T.eq("measured at 0: none", before.ws.effects[272437] ~= nil and after.ws.effects[272437] == nil, true)
  local sets = Core.setsFor(after)
  T.near("Feralheart 4-piece: the run's", at(sets, 1667, 4), run.setValues[1667][4].v * perDPS, 1e-6)
  T.eq("Feralheart 5-piece: measured at 0", at(sets, 1667, 5), nil)
  T.near("Stormshroud 2-piece: the run's", at(sets, 142, 2), run.setValues[142][2].v * perDPS, 1e-6)
  T.near("Stormshroud 3-piece: still Prepped's 90 attack power", at(sets, 142, 3), 90 * w.AttackPower, 1e-9)
  T.near("Wildheart 3-piece: plain stats, once", at(sets, 185, 3) or 0, at(Core.setsFor(before), 185, 3) or 0, 1e-6)
  -- Taking one bonus out of the run: not measured, so SimGear's again.
  local partial = L.merge({}, both)
  partial[SPEC].single.setValues = { [142] = { [3] = run.setValues[142][3] } }
  partial[SPEC].single.effects = { [11815] = run.effects[11815] }
  local part = use(partial)
  T.eq("a partial run: an override fills what it lacks", part.ws.effects[22397], before.ws.effects[22397])
  T.near("a partial run: what it has", part.ws.effects[11815], run.effects[11815].v * perDPS, 1e-6)
  T.eq("a partial run: Expertise is the item's own stat, not the override too", part.ws.effects[272437], nil)
  T.near("a partial run: SimGear's set sim", at(Core.setsFor(part), 142, 2), at(Core.setsFor(before), 142, 2), 1e-9)
  use(both)
  -- Enchants, where weights rank them: the run raced a two-hander.
  local function values(key, set)
    local out = {}
    for _, e in ipairs(Core.enchantRanking(SPEC, key, set).list) do out[e.row.enchant] = e.value end
    return out
  end
  local raced = {}
  for _, e in ipairs(ns.Sim.run(ns.SimRankings, SPEC, "preraid", "single", "DRUID").enchants[16]) do if not e[3] then raced[#raced + 1] = e end end
  T.eq("weapon enchants raced", #raced > 5, true)
  local two, one, oneBefore = values("twohand", after), values("weapon", after), values("weapon", before)
  for _, e in ipairs(raced) do
    if two[e[1]] then T.near("two-hand enchant " .. e[1], two[e[1]], e[2] * perDPS, 1e-6) end
  end
  T.eq("the best is the run's", two[raced[1][1]] ~= nil, true)
  T.eq("a one-hander's weren't raced: as before", same(one, oneBefore), true)
  -- An AoE setup: the single-target worths, but not for area damage, which one target can't measure.
  ns.cdb.setups = { { id = 1, name = "aoe", spec = SPEC, weights = "simgear", aoe = true } }
  Core.changed(true)
  local aoe = Core.weightSetFor(SPEC, "simgear", AOE)
  T.near("AoE: a proc is the run's", aoe.ws.effects[22397], after.ws.effects[22397], 1e-9)
  T.near("AoE: a pack's area damage stays", aoe.ws.effects[10455], 2.6 * ns.AREA_TARGETS * 14 * aoe.ws.weights.AttackPower, 1e-6)
  T.near("one target: the run's", after.ws.effects[10455], run.effects[10455].v * perDPS, 1e-6)
  -- Custom weights keep the points' unit, and with it the worths.
  ns.cdb.setups, ns.cdb.customWeights[SPEC] = {}, { AttackPower = 1, Agility = 3, Strength = 2.2 }
  Core.changed(true)
  local custom = Core.weightSetFor(SPEC, "custom", SPEC)
  T.near("Custom: a proc is worth what it was", custom.ws.effects[22397], after.ws.effects[22397], 1e-6)
  T.eq("bear, without: as before", Core.weightSetFor("FERAL_BEAR").measured, nil)
end
T.done()
print("SPECS " .. n)
