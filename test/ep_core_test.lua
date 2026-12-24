-- wowsims' stat weights (EP) in the addon (prepped#271 Phase 2). Without EP in the data every spec scores with SimGear's
-- own table, untouched; with it (test/fixtures/ep_*.lua, prepped-sim's real output) the default weights are the EP's, in
-- SimGear's points, and everything else counted in those points keeps its worth. Each class in its own process.
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }
if not arg[1] then
  local failed, specs = false, 0
  for _, class in ipairs(CLASSES) do
    local p, done = assert(io.popen("PREPPED_KNOWN=674 luajit test/ep_core_test.lua " .. class)), nil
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

-- No EP, whatever the shipped data has.
local shipped = L.fields(ns.SimRankings)
L.apply(ns.SimRankings, nil)
Core.changed(true)
local n = 0
for _, spec in ipairs(ns.Spec.specsOf(class:upper())) do
  local set = Core.weightSetFor(spec)
  T.eq(spec .. ": SimGear's own table", set.ws.weights, set.raw.weights)
  T.eq(spec .. ": and nothing over it", rawget(set.ws, "weights"), nil)
  T.eq(spec .. ": its source", set.ws.source, set.raw.source)
  T.eq(spec .. ": Custom starts from it", set.base, set.raw.weights)
  T.eq(spec .. ": no EP", set.ep, nil)
  n = n + 1
end

if class == "Druid" then
  local SPEC, IDOL = "FERAL_CAT", 22397 -- Idol of Ferocity: 20 attack power (data/Overrides.lua)
  ns.cdb.customWeights[SPEC] = { AttackPower = 1, Agility = 2.5, Strength = 2.4, MeleeCrit = 30 }
  local before, custom = Core.weightSetFor(SPEC), Core.weightSetFor(SPEC, "custom", SPEC)
  L.apply(ns.SimRankings, L.read("test/fixtures/ep_FERAL_CAT.lua"))
  Core.changed(true)
  local after = Core.weightSetFor(SPEC)
  T.eq("EP: the default weights", after.ws.weights ~= before.raw.weights and after.ep ~= nil, true)
  T.eq("EP: named for its source", after.ws.source.name, "wowsims/forever v1.0.111")
  T.near("EP: attack power as before", after.ws.weights.AttackPower, before.ws.weights.AttackPower, 1e-9)
  T.near("EP: agility over attack power is upstream's", after.ws.weights.Agility / after.ws.weights.AttackPower, 1.1453 / 0.4001, 1e-6)
  T.eq("EP: still sim-ranked", after.sim ~= nil and after.simSetAside == nil, true)
  T.near("EP: an attack-power equivalent keeps its points", after.ws.effects[IDOL], before.ws.effects[IDOL], 1e-9)
  T.near("EP: a simmed trinket keeps its points", after.ws.effects[next(before.raw.effects)], before.ws.effects[next(before.raw.effects)], 1e-9)
  T.eq("EP: DPS per point still fits", (Core.simFor(SPEC, after).perPoint or 0) > 0, true)
  local mine = Core.weightSetFor(SPEC, "custom", SPEC)
  for stat, v in pairs(custom.ws.weights) do T.near("Custom " .. stat .. " as before", mine.ws.weights[stat], v, 1e-9) end
  T.eq("Custom: the sim set aside, as before", mine.sim == nil and mine.simSetAside == custom.simSetAside, true)
  ns.cdb.customWeights[SPEC] = nil
  Core.changed(true)
  local new = Core.weightSetFor(SPEC, "custom", SPEC)
  T.near("Custom not set yet: starts from the EP", new.ws.weights.Agility, after.ws.weights.Agility, 1e-9)
  -- An AoE setup has no AoE run: the single-target run's EP.
  ns.cdb.setups = { { id = 1, name = "aoe", spec = SPEC, weights = "simgear", aoe = true } }
  Core.changed(true)
  T.eq("AoE setup: EP", Core.weightSetFor(SPEC, "simgear", "setup:1").ep ~= nil, true)
  T.eq("AoE setup: still says no AoE sim", Core.weightSetFor(SPEC, "simgear", "setup:1").simMissing, "aoe")
  -- Specs whose run has none keep SimGear's; so does one whose EP can't be read.
  T.eq("bear without EP: SimGear's", Core.weightSetFor("FERAL_BEAR").base, Core.weightSetFor("FERAL_BEAR").raw.weights)
  ns.SimRankings[SPEC].preraid.single.epStdev = nil
  Core.changed(true)
  T.eq("unreadable EP: SimGear's", Core.weightSetFor(SPEC).base, Core.weightSetFor(SPEC).raw.weights)
elseif class == "Paladin" then
  L.apply(ns.SimRankings, L.read("test/fixtures/ep_PALADIN_PROTECTION.lua"))
  Core.changed(true)
  local set = Core.weightSetFor("PROTECTION")
  T.eq("tank: EP", set.ep ~= nil, true)
  T.near("tank: stamina over attack power is the mix's", set.base.Stamina / set.base.AttackPower,
    (1.15 - 0.1 * 0.0178) / (0.1 * 0.453), 1e-6)
  T.eq("the other specs keep SimGear's", Core.weightSetFor("RETRIBUTION").ep == nil and Core.weightSetFor("HOLY").ep == nil, true)
end

-- The shipped data: every spec whose run has EP scores with it, but the ones EP.KEEP holds back; the same for its worths, and Worth.KEEP.
local HELD = { ARCANE = true, FIRE = true, RETRIBUTION = true, SHADOW = true }
local TANKS = { FERAL_BEAR = true, PROTECTION = true } -- Worth.KEEP: tanks score effects, sets and enchants as before
L.apply(ns.SimRankings, shipped)
Core.changed(true)
for _, spec in ipairs(ns.Spec.specsOf(class:upper())) do
  local set, has = Core.weightSetFor(spec), shipped[class:upper() .. "_" .. spec] or shipped[spec]
  T.eq(spec .. ": shipped EP used", set.ep ~= nil, has ~= nil and not HELD[spec])
  T.eq(spec .. ": shipped worths used", set.measured ~= nil, has ~= nil and not HELD[spec] and not TANKS[spec])
  if HELD[spec] then T.eq(spec .. ": has EP to hold back", has ~= nil, true) end
end
T.done()
print("SPECS " .. n)
