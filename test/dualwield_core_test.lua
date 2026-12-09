-- A dual-wielder's off-hand weapon in readiness (#85): its own enchant row and its own weapon buff. Through
-- tools/smoke.lua's stubs and real SimGear Warrior data, Fury with Dual Wield (674) known, so BiS puts a one-hand
-- weapon in the off hand. No sim rankings: weights decide, so the test doesn't move with a new sim run.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Warrior", "-", "-", "FURY" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
_G.IsPlayerSpell = function(s) return s == 674 end -- Dual Wield
ns.SimRankings = {}
ns.Core.changed(true)

local SPEC = "FURY"
local function steps(kind, inv)
  local out = {}
  for _, s in ipairs(ns.Core.measure(SPEC).readiness.steps) do
    if s.kind == kind and (not inv or s.inv == inv) then out[#out + 1] = s end
  end
  return out
end
local function enchRow(key)
  for _, e in ipairs(ns.Core.measure(SPEC).enchants) do if e.key == key then return e end end
end

-- BiS off hand is a weapon here (the premise: without it the test proves nothing).
local ctx = ns.Core.specContext(SPEC)
local oh = ctx and ctx.bisIDs[17]
local ohItem = oh and ns.Core.data().items[oh]
T.eq("premise: BiS off hand is a one-hand weapon", ohItem and (ohItem.slot == "INVTYPE_WEAPON" or ohItem.slot == "INVTYPE_WEAPONOFFHAND"), true)

-- An enchant row for the off-hand weapon, with a to-do on inventory slot 17, as the main hand has on 16.
T.eq("off-hand weapon enchant row", enchRow("offweapon") ~= nil, true)
local ohEnch = steps("enchant", 17)
T.eq("off-hand enchant to-do", #ohEnch, 1)
T.eq("off-hand enchant to-do names the off hand", ohEnch[1] and ohEnch[1].label:match(" on off hand$") ~= nil, true)
T.eq("main-hand enchant to-do still there", #steps("enchant", 16), 1)

-- Sim rankings: until prepped-sim ranks enchants on the off hand (enchants[17]), the off hand takes the main hand's
-- sim ranking (same Enchant Weapon recipes), so the proc the sim values (Crusader) isn't lost to a stat enchant the
-- weights prefer. Once the run has enchants[17], those decide.
local function simWith(enchants)
  ns.SimRankings = { FURY = { preraid = { single = {
    upstream = "v1.0.30", run = "2026-12-09", seed = 1, tier = "Pre-raid", encounter = "single target",
    dps = 900, cases = { { filters = { "profession+pvp" }, best = {} } }, slots = {}, enchants = enchants,
    consumables = {}, estimated = {} } } } }
  ns.Core.changed(true)
end
simWith({ [16] = { { 1900, 35.4 }, { 2563, 10.3 }, { 2564, 8.5 } } })
local ohSim = steps("enchant", 17)
T.eq("sim, no slot 17: off hand follows the main hand's ranking", ohSim[1] and ohSim[1].label, "Crusader on off hand")
T.eq("sim, no slot 17: main hand Crusader", steps("enchant", 16)[1] and steps("enchant", 16)[1].label, "Crusader on one-hand")
T.eq("sim, no slot 17: off-hand row has the sim's options", enchRow("offweapon") and enchRow("offweapon").options
  and enchRow("offweapon").options[1].id, 1900)
simWith({ [16] = { { 1900, 35.4 }, { 2563, 10.3 } }, [17] = { { 2564, 9 }, { 1900, 6 } } })
ohSim = steps("enchant", 17)
T.eq("sim ranks slot 17: its own ranking", ohSim[1] and ohSim[1].label, "Agility on off hand")
ns.SimRankings = {}
ns.Core.changed(true)
T.eq("no sim: weights again", steps("enchant", 17)[1] and steps("enchant", 17)[1].label, ohEnch[1].label)

-- Weapon buffs per hand: a main-hand row and an off-hand row, each a night's worth (6 for 3 hours).
local function plan(stock)
  local set = ns.Core.weightSetFor(SPEC)
  local catalog = ns.Core.consumablesFor(SPEC)
  return ns.Consumables.plan({ catalog = catalog, stock = stock or {}, raidHours = 3, filters = ns.cdb.filters,
    critStacks = ns.ConsumableRules.critStacks, classBuffs = ns.ClassBuffs,
    score = function(stats) return ns.Score.value(stats, set.ws) end })
end
local function slotRow(p, slot) for _, r in ipairs(p.rows) do if r.slot == slot then return r end end end
local p = plan()
local mh, ohRow = slotRow(p, "weapon"), slotRow(p, "offweapon")
T.eq("main-hand weapon buff", mh ~= nil, true)
T.eq("off-hand weapon buff", ohRow ~= nil, true)
T.eq("off-hand buff: a night's worth", ohRow and ohRow.need, 6)
T.eq("off-hand buff scores (OffHandDps)", ohRow and ohRow.max > 0, true)
-- One stack of stones serves both hands: 8 Dense Sharpening Stones cover the main hand's 6, then 2 of the off hand's.
if mh and ohRow and mh.item.id == ohRow.item.id then
  local p8 = plan({ [mh.item.id] = 8 })
  T.eq("stock split: main hand first", slotRow(p8, "weapon").have, 6)
  T.eq("stock split: off hand the rest", slotRow(p8, "offweapon").have, 2)
end

-- In a raid the off hand's own temporary enchant counts (GetWeaponEnchantInfo's 5th value).
_G.GetWeaponEnchantInfo = function() return true, 1000, 0, 1, false end
ns.Core.changed(true)
_G.IsInInstance = function() return true, "raid" end
local view = ns.Core.compute()
local up = {}
for _, r in ipairs(view.buffSlots or {}) do up[r.slot] = r.have end
T.eq("raid: main hand stone up", up.weapon, 1)
T.eq("raid: off hand stone missing", up.offweapon, 0)

arg = { [0] = testName }
T.done()
