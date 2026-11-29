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

-- Adding: a new setup gets the next free id (picks and the like are stored under it, so it never
-- changes); adding a name that exists (any case) updates that setup and keeps its id.
local l = list()
S.migrate(l, function(spec) return spec == "FERAL_CAT" and "sixtysim" or "simgear" end)
T.eq("migrate gives ids", l[1].id .. "," .. l[2].id .. "," .. l[3].id, "1,2,3")
T.eq("migrate fills the spec's choice", l[1].weights, "sixtysim")
T.eq("migrate keeps named weights", l[3].weights, "mythicsim")
local again = S.add(l, { name = "rawrthreat", spec = "FERAL_BEAR", weights = "sixtysim" })
T.eq("existing name updated, not added", #l, 3)
T.eq("updated weights", l[3].weights, "sixtysim")
T.eq("kept its id", again.id, 3)
local pew = S.add(l, { name = "PEW", spec = "BALANCE", weights = "simgear" })
T.eq("added", #l, 4)
T.eq("next id", pew.id, 4)
T.eq("by id", S.byId(l, 4).name, "PEW")
local gone = S.remove(l, "meow")
T.eq("removed returns it", gone and gone.name, "MEOW")
T.eq("removed count", #l, 3)
T.eq("remove unknown", S.remove(l, "nope"), nil)
T.eq("ids never reused", S.add(l, { name = "NEW", spec = "FERAL_CAT", weights = "simgear" }).id, 5)
-- Migrating again changes nothing.
S.migrate(l, function() return "custom" end)
T.eq("migrate is idempotent", l[1].id .. l[1].weights, "2simgear")

-- A setup's key: where its picks, consumable choices and Custom weights are stored.
T.eq("key", S.key({ id = 3, spec = "FERAL_BEAR" }), "setup:3")

-- Equipment sets no setup uses yet (any case), in the game's order: the Add menu.
T.eq("unused sets", table.concat(S.unused({ "MEOW", "Fishing", "rawrbear", "PVP" }, list()), ","), "Fishing,PVP")

-- A new setup starts from a copy of what another key holds (the spec's picks); deleting one drops its own.
local stores = { picks = { FERAL_BEAR = { [1] = 13404 } }, consumables = {}, custom = { FERAL_BEAR = { Agility = 2 } } }
S.copyData(stores, "FERAL_BEAR", "setup:9")
T.eq("picks copied", stores.picks["setup:9"][1], 13404)
T.eq("custom copied", stores.custom["setup:9"].Agility, 2)
T.eq("nothing to copy -> nothing", stores.consumables["setup:9"], nil)
stores.picks["setup:9"][1] = 1
T.eq("a copy, not shared", stores.picks.FERAL_BEAR[1], 13404)
S.dropData(stores, "setup:9")
T.eq("dropped", stores.picks["setup:9"], nil)
T.eq("others kept", stores.picks.FERAL_BEAR[1], 13404)

T.done()
