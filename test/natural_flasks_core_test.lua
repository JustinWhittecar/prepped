-- The Natural flasks (owner 2026-12-14): in the catalog, and Flask of Natural Accuracy's 2% hit counted on top of BiS's
-- against the spec's cap (Core.consumableScore, HitCaps.onTop), in the plan and the options window alike. Through
-- tools/smoke.lua's stubs and real SimGear Warrior data, a dual-wielding Fury, Fury's exported cap added as in
-- hitcaps_everywhere_core_test.lua. Custom weights (SimGear's, weights only).
local T = dofile("test/lib.lua")
local realPrint, getenv = print, os.getenv
print = function() end
os.getenv = function(k) if k == "PREPPED_KNOWN" then return "674" end return getenv(k) end
arg = { [0] = "tools/smoke.lua", "Warrior", "-", "-", "FURY" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print, os.getenv = realPrint, getenv
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, SPEC = ns.Core, "FURY"
local FURY_HIT = { pool = "melee", base = 0, caps = { 8, 27 }, past = { 0.3373 }, twoHand = { caps = { 8 }, past = {} } }
local run = ns.SimRankings[SPEC].preraid.single

local byId = {}
for _, e in ipairs(ns.ConsumableCatalog) do byId[e.id] = e end
for id, name in pairs({ [274273] = "Flask of Natural Accuracy", [274274] = "Flask of Natural Aggression",
  [274275] = "Flask of Natural Precision", [274276] = "Flask of Natural Swiftness" }) do
  local e = byId[id]
  T.eq(name .. ": listed", e and e.name, name)
  T.eq(name .. ": a flask through death", e and e.family == "flask" and e.persists and e.duration, 7200)
  T.eq(name .. ": 30 Stamina", e and e.stats.Stamina, 30)
end
T.eq("Accuracy: 2% hit", byId[274273].stats.MeleeHit == 2 and byId[274273].stats.SpellHit, 2)
T.eq("Aggression: 2% crit", byId[274274].stats.MeleeCrit == 2 and byId[274274].stats.SpellCrit, 2)
T.eq("Precision: 2% expertise (20 rating)", byId[274275].stats.Expertise, 20)

for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = false end
ns.cdb.filters.pvp, ns.cdb.filters.profession, ns.cdb.filters.darkmoon = true, true, true
local function view(hit)
  ns.cdb.weights[SPEC] = "custom"
  run.hit = hit
  Core.changed(true)
  local v = Core.compute()
  Core.view = v
  return v
end

local ACC = byId[274273].stats
local v = view(nil)
local linear = ns.Score.value(ACC, v.set.ws)
T.eq("Accuracy: Fury weighs hit", linear > 0, true)
T.near("no cap: the flask's hit is linear", Core.consumableScore(SPEC, v.set)(ACC), linear, 1e-9)

-- With the cap, BiS is picked to it: the flask's 2% falls past it and is worth less.
v = view(FURY_HIT)
local capped = Core.consumableScore(SPEC, v.set)(ACC)
T.eq("capped: the flask's hit is worth less on top of BiS", capped < ns.Score.value(ACC, v.set.ws) - 1e-6, true)
-- A flask with no hit is scored as before.
T.near("capped: Aggression is linear", Core.consumableScore(SPEC, v.set)(byId[274274].stats),
  ns.Score.value(byId[274274].stats, v.set.ws), 1e-9)
-- The plan scores its flask row with the same capped score.
local row
for _, r in ipairs(v.consumableRows or {}) do if r.slot == "flask" then row = r end end
T.eq("capped: a flask planned", row ~= nil, true)
_G.NF_FLASK = row and row.item.name
if row and row.item.id == 274273 then T.near("plan: Accuracy at its capped score", row.max, capped, 1e-9) end
arg = { [0] = "test/natural_flasks_core_test.lua" }
T.done()
