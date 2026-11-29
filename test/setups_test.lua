local T = dofile("test/lib.lua")
local ns = T.load({}, "Setups.lua")
local S = ns.Setups

-- A setup ties an equipment set (by name) to a spec and a weight choice: a feral druid's MEOW (cat),
-- RAWRBEAR (bear, SimGear's survival weights) and RAWRTHREAT (bear, MythicSim's threat weights).
local function list()
  return {
    { name = "MEOW", spec = "FERAL_CAT" },
    { name = "RAWRBEAR", spec = "FERAL_BEAR" },
    { name = "RAWRTHREAT", spec = "FERAL_BEAR", weights = "mythicsim" },
  }
end
local function worn(...)
  local w = {}
  for _, n in ipairs({ ... }) do w[n] = true end
  return function(name) return w[name] == true end
end

-- The active setup: the first whose equipment set is worn; none worn, or no setups, is nil.
T.eq("threat set worn", S.active(list(), worn("RAWRTHREAT")).name, "RAWRTHREAT")
T.eq("cat set worn", S.active(list(), worn("MEOW")).spec, "FERAL_CAT")
T.eq("nothing worn", S.active(list(), worn()), nil)
T.eq("no setups", S.active(nil, worn("MEOW")), nil)
-- Two sets can both count as worn when they share every piece; list order decides.
T.eq("first listed wins", S.active(list(), worn("RAWRTHREAT", "RAWRBEAR")).name, "RAWRBEAR")

-- The others: every setup but the active one, in list order (tooltip lines with Shift).
local others = S.others(list(), list()[2])
T.eq("others count", #others, 2)
T.eq("others order", others[1].name .. "," .. others[2].name, "MEOW,RAWRTHREAT")
T.eq("others without active", #S.others(list(), nil), 3)

-- Parsing /prep setup <equipment set> <spec> [weights]: the set name keeps its case and may have
-- spaces; spec and weights come off the end. parseSpec and weightIds are the class's own.
local function parseSpec(word)
  local m = { cat = "FERAL_CAT", bear = "FERAL_BEAR" }
  return m[word:lower()]
end
local function weightIds(spec) return { simgear = true, mythicsim = true, sixtysim = true, custom = true } end
local p = S.parse("RAWRTHREAT bear mythicsim", parseSpec, weightIds)
T.eq("name", p.name, "RAWRTHREAT")
T.eq("spec", p.spec, "FERAL_BEAR")
T.eq("weights", p.weights, "mythicsim")
p = S.parse("Big Cat Gear cat", parseSpec, weightIds)
T.eq("name with spaces", p.name, "Big Cat Gear")
T.eq("no weights -> the spec's own choice", p.weights, nil)
T.eq("simgear named, simgear kept", S.parse("RAWRBEAR bear SimGear", parseSpec, weightIds).weights, "simgear")
local bad, err = S.parse("RAWRBEAR moonkin", parseSpec, weightIds)
T.eq("unknown spec", bad, nil)
T.eq("unknown spec says so", err ~= nil, true)
T.eq("unknown weights", S.parse("RAWRBEAR bear fastest", parseSpec, weightIds), nil)
T.eq("no name", S.parse("bear", parseSpec, weightIds), nil)

-- Adding replaces a setup of the same name (any case); removing by name (any case).
local l = list()
S.upsert(l, { name = "rawrthreat", spec = "FERAL_BEAR", weights = "sixtysim" })
T.eq("replaced, not added", #l, 3)
T.eq("replaced weights", l[3].weights, "sixtysim")
S.upsert(l, { name = "PEW", spec = "BALANCE" })
T.eq("added", #l, 4)
T.eq("removed", S.remove(l, "meow"), true)
T.eq("removed count", #l, 3)
T.eq("remove unknown", S.remove(l, "nope"), false)

-- A setup's key for caches: its spec and weight choice.
T.eq("key", S.key({ spec = "FERAL_BEAR", weights = "mythicsim" }), "FERAL_BEAR:mythicsim")
T.eq("key default weights", S.key({ spec = "FERAL_BEAR" }), "FERAL_BEAR:")

T.done()
