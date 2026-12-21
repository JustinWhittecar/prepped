-- Ranged scopes as an enchant row (issue #92): Engineering scopes on a bow, gun or crossbow, slot 18.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local ns = T.load({}, "vendor/SimGear/Stats.lua", "vendor/SimGear/Score.lua", "vendor/SimGear/Enchants.lua",
  "vendor/SimGear/EnchantData.lua", "data/Arcanums.lua", "data/Scopes.lua")

-- A ranged row on inventory slot 18, for bows (INVTYPE_RANGED) and guns and crossbows (INVTYPE_RANGEDRIGHT).
local bySlot = {}
for _, s in ipairs(ns.Enchants.SLOTS) do bySlot[s.key] = s end
T.eq("ranged row", bySlot.ranged and bySlot.ranged.inv, 18)
T.eq("ranged row label", bySlot.ranged and bySlot.ranged.label, "Ranged")
T.eq("bow fits", ns.Enchants.LOCS.ranged and ns.Enchants.LOCS.ranged.INVTYPE_RANGED, true)
T.eq("gun fits", ns.Enchants.LOCS.ranged and ns.Enchants.LOCS.ranged.INVTYPE_RANGEDRIGHT, true)
T.eq("relic doesn't fit", ns.Enchants.LOCS.ranged and ns.Enchants.LOCS.ranged.INVTYPE_RELIC, nil)
T.eq("head row kept", bySlot.head and bySlot.head.inv, 1)

-- A worn scope reads from the link's enchant ID (wowsims Forever db effectId).
T.eq("664 is Sniper Scope", ns.Enchants.byEnchantID(664) and ns.Enchants.byEnchantID(664).name, "Sniper Scope")
T.eq("663 is Deadly Scope", ns.Enchants.byEnchantID(663) and ns.Enchants.byEnchantID(663).name, "Deadly Scope")
T.eq("33 is Accurate Scope", ns.Enchants.byEnchantID(33) and ns.Enchants.byEnchantID(33).name, "Accurate Scope")
T.eq("Sniper on ranged", ns.Enchants.byEnchantID(664) and ns.Enchants.byEnchantID(664).slot, "ranged")
-- Biznicks takes Lava Core (Molten Core); SAF-T's schematic source isn't known yet: neither is listed.
T.eq("no Biznicks", ns.Enchants.byEnchantID(2523), nil)
T.eq("no SAF-T", ns.Enchants.byEnchantID(8720), nil)

-- Weapon damage per shot as ranged DPS at the assumed speed: Sniper's +7 at 3.0 sec is 2.33 DPS.
local sniper = ns.Enchants.byEnchantID(664)
T.near("Sniper DPS", sniper and sniper.stats.RangedDps, 7 / 3, 1e-6)

local src = { kind = "test" }
local hunter = { source = src, weights = { AttackPower = 1, Agility = 2.36, RangedDps = 12.3, MeleeHit = 6.66 } }
local caster = { source = src, weights = { SpellPower = 1, Intellect = 0.5 } }
local r = ns.Enchants.forSlot("ranged", hunter)
T.eq("hunter ranged best", r.best and r.best.row.name, "Sniper Scope")
T.near("hunter Sniper points", r.best and r.best.value, 7 / 3 * 12.3, 1e-6)
T.eq("hunter ranked: Sniper, Deadly", r.list[2] and r.list[2].row.name, "Deadly Scope")
T.eq("caster: nothing on ranged", ns.Enchants.forSlot("ranged", caster).best, nil)

-- Loading twice doesn't add the row or the scopes again.
T.load(ns, "data/Scopes.lua")
local slots, rows = 0, 0
for _, s in ipairs(ns.Enchants.SLOTS) do if s.key == "ranged" then slots = slots + 1 end end
for _, row in ipairs(ns.EnchantData.rows) do if row.slot == "ranged" then rows = rows + 1 end end
T.eq("ranged row once", slots, 1)
T.eq("scope rows once", rows, 5)

-- The sim export names the slot "ranged" (prepped-sim's profile slot name).
local X = dofile("tools/simexport_lib.lua")
local out = X.enchants({ slots = { bySlot.ranged }, rank = function(k) return ns.Enchants.forSlot(k, hunter) end,
  rows = ns.EnchantData.rows })
T.eq("export: ranged slot", out[1] and out[1].slot, "ranged")
T.eq("export: Sniper first", out[1] and out[1].id, 664)

-- In the addon: a Hunter with an unscoped bow has a Sniper Scope to-do; a Mage (wand) has no ranged enchant.
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Hunter", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
T.simgearWeights(_G.PREPPED_NS)
local core = _G.PREPPED_NS.Core
local function rangedTodo(spec)
  for _, s in ipairs(core.measure(spec).readiness.steps) do
    if s.kind == "enchant" and s.inv == 18 then return s.label end
  end
end
T.eq("BM: scope to-do", rangedTodo("BEAST_MASTERY"), "Sniper Scope on ranged")
T.eq("MM: scope to-do", rangedTodo("MARKSMANSHIP"), "Sniper Scope on ranged")
T.eq("melee Survival: no scope (no ranged weight)", rangedTodo("SURVIVAL_MELEE"), nil)

-- A scope is valued at the speed of the ranged weapon it goes on (owner, PR #114): the BiS weapon by default, or the
-- speed given (the equipped weapon's, in the enchant to-dos). Sniper's +7 per shot is 7 / speed ranged DPS.
local pns = _G.PREPPED_NS
local w = core.weightSetFor("BEAST_MASTERY").ws.weights.RangedDps
local bisID = core.specContext("BEAST_MASTERY").bisIDs[18]
local speed = bisID and core.data().speeds[bisID]
T.eq("BM BiS ranged speed known", type(speed), "number")
local r = core.enchantRanking("BEAST_MASTERY", "ranged")
T.eq("BiS speed: Sniper best", r.best and r.best.row.name, "Sniper Scope")
T.near("BiS speed: Sniper points", r.best and r.best.value, 7 / (speed or 1) * w, 1e-6)
local fast = core.enchantRanking("BEAST_MASTERY", "ranged", nil, 2.0)
T.near("given speed: Sniper points", fast.best and fast.best.value, 7 / 2.0 * w, 1e-6)
T.near("given speed: Deadly points", fast.list[2] and fast.list[2].value, 5 / 2.0 * w, 1e-6)
-- Other slots don't take a speed.
T.eq("other slots unchanged", core.enchantRanking("BEAST_MASTERY", "hands", nil, 2.0).best.row.name,
  core.enchantRanking("BEAST_MASTERY", "hands").best.row.name)

-- Marksmanship plans Flask of Distilled Wisdom (owner, PR #114); Beast Mastery doesn't weigh Intellect enough to.
-- Natural flasks are planned (owner 2026-12-14) with Accuracy's hit capped against the BiS: Beast Mastery's sims
-- (SimGear 0.24.0 reruns) export its 8% ranged cap and its BiS reaches it, so Accuracy's hit is worth nothing on top
-- and Flask of Natural Aggression's 2% crit wins.
local function flaskOf(spec)
  local set = core.weightSetFor(spec)
  local p = pns.Consumables.plan({ catalog = core.consumablesFor(spec), stock = {}, raidHours = 3, filters = pns.cdb.filters,
    classBuffs = pns.ClassBuffs, score = core.consumableScore(spec, set) })
  for _, row in ipairs(p.rows) do if row.slot == "flask" then return row.item.name end end
end
T.eq("MM flask", flaskOf("MARKSMANSHIP"), "Flask of Distilled Wisdom")
T.eq("BM flask: hit-capped BiS takes crit", flaskOf("BEAST_MASTERY"), "Flask of Natural Aggression")

arg = { [0] = testName }
T.done()
