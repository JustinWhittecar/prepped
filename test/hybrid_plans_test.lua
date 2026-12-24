-- The consumable plan the export and the tracker build for Paladins (issues #90, #91), with SimGear's own weights
-- and no stock: what each spec would buy (tools/sim_export.lua's consumables mode does the same).
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Paladin", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
T.simgearWeights(ns)

local function planOf(spec)
  local set = ns.Core.weightSetFor(spec)
  local catalog = ns.Core.consumablesFor(spec)
  local p = ns.Consumables.plan({ catalog = catalog, stock = {}, raidHours = 3, filters = ns.cdb.filters,
    critStacks = ns.ConsumableRules.critStacks, classBuffs = ns.ClassBuffs,
    score = function(stats) return ns.Score.value(stats, set.ws) end })
  local by = {}
  for _, r in ipairs(p.rows) do
    by[r.slot] = by[r.slot] or {}
    by[r.slot][r.label or r.item.name] = r
  end
  return by
end
local function first(t) local k = next(t or {}) return k end

-- Ret (owner, PR #114): Flask of Supreme Power, Lobster Stew and Wizard Oil (Brilliant is Zandalar, not in game: owner 2026-12-13); mana potions and runes.
local ret = planOf("RETRIBUTION")
T.eq("ret flask", first(ret.flask), "Flask of Supreme Power")
T.eq("ret food", first(ret.food), "Lobster Stew")
T.eq("ret weapon", first(ret.weapon), "Wizard Oil")
T.eq("ret mana potions", ret.potion["Major Mana Potion"] and ret.potion["Major Mana Potion"].need, 7)
T.eq("ret runes", ret.potion["Demonic or Dark Rune"] and ret.potion["Demonic or Dark Rune"].need, 9)
T.eq("ret Frenzy cut to make room", ret.potion["Major Frenzy Potion"] and ret.potion["Major Frenzy Potion"].need, 4)

-- Prot: threat consumables, mana potions and runes beside them.
local prot = planOf("PROTECTION")
T.eq("prot weapon", first(prot.weapon), "Wizard Oil")
T.eq("prot GAE", prot.buff["Greater Arcane Elixir"] ~= nil, true)
T.eq("prot Holy Power", prot.buff["Elixir of Holy Power"] ~= nil, true)
T.eq("prot mana potions", prot.potion["Major Mana Potion"] and prot.potion["Major Mana Potion"].need, 6)
T.eq("prot runes", prot.potion["Demonic or Dark Rune"] and prot.potion["Demonic or Dark Rune"].need, 9)

-- Holy: Lesser Mana Oil (Brilliant is Zandalar, not in game) (always planned for healers), Mageblood, no Greater Arcane Elixir.
local holy = planOf("HOLY")
T.eq("holy weapon", first(holy.weapon), "Lesser Mana Oil")
T.eq("holy Mageblood", holy.buff["Greater Mageblood Elixir"] ~= nil, true)
T.eq("holy no GAE", holy.buff["Greater Arcane Elixir"], nil)

arg = { [0] = testName }
T.done()
