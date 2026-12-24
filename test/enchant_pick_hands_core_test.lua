-- Enchant picks (#215) on the hands and the ranged slot, where what fits depends on the target item: a shield, a held
-- off-hand item, a dual-wielder's off-hand weapon and a scope. A pick that doesn't go on the target item waits for one it does.
-- Each class through tools/smoke.lua's stubs and its real data, weights only (no sim rankings).
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint, getenv = print, os.getenv

local function load(class, spec, known)
  _G.PreppedDB, _G.PreppedCharDB = nil, nil
  local env = { PREPPED_SMOKE_SETUP = "1", PREPPED_KNOWN = known }
  os.getenv = function(k) return env[k] or getenv(k) end
  print = function() end
  arg = { [0] = "tools/smoke.lua", class, "-", "-", spec }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print, os.getenv = realPrint, getenv
  assert(ok, err)
  local ns = _G.PREPPED_SMOKE.ns
  ns.SimRankings = {}
  ns.Core.changed(true)
  local P = { ns = ns, S = _G.PREPPED_SMOKE }
  function P.todo(inv)
    for _, s in ipairs(ns.Core.measure(spec).readiness.steps) do if s.kind == "enchant" and s.inv == inv then return s.label end end
  end
  -- The lowest-ID item of an equip location that can be the slot's target.
  function P.item(loc, inv)
    local best
    for id, item in pairs(ns.Core.data().items) do
      if item.slot == loc and (not best or id < best) and ns.Core.pickable(spec, inv, id) then best = id end
    end
    return assert(best, class .. " has no " .. loc)
  end
  function P.lists(inv, id)
    for _, c in ipairs((ns.Core.enchantChoices(spec, inv) or {}).list or {}) do if c.id == id then return true end end
    return false
  end
  function P.pick(inv, id) ns.Core.setEnchantPick(spec, inv, id) end
  function P.gear(inv, id) ns.Core.setPick(spec, inv, id) end
  function P.wear(inv, id, ench) P.S.worn[inv], P.S.enchants[inv] = id, ench; ns.Core.changed(true) end
  return P
end
local CRUSADER, FIERY, SHIELD_STA = 1900, 803, 929

-- Fury, dual-wielding: the off-hand weapon has its own pick, apart from the main hand's.
local P = load("Warrior", "FURY", "674")
P.gear(16, P.item("INVTYPE_WEAPON", 16))
P.gear(17, P.item("INVTYPE_WEAPON", 17))
P.pick(17, FIERY)
T.eq("off-hand weapon: its pick", P.todo(17), "Fiery Weapon on off hand")
T.eq("main hand: not picked", P.ns.Core.enchantChoices("FURY", 16).current, nil)
P.wear(17, P.ns.cdb.picks.FURY[17], FIERY)
T.eq("off-hand weapon: worn", P.todo(17), nil)
P.wear(17, nil, nil)
-- A two-hander takes the off hand away: no row, no menu, the pick saved.
P.gear(16, P.item("INVTYPE_2HWEAPON", 16))
T.eq("two-hander: no off-hand to-do", P.todo(17), nil)
T.eq("two-hander: no off-hand menu", P.ns.Core.enchantChoices("FURY", 17), nil)
T.eq("two-hander: pick saved", P.ns.Core.enchantPickFor("FURY", 17), FIERY)

-- Protection: a shield doesn't take the weapon enchant, and takes its own.
P = load("Warrior", "PROTECTION", "674")
P.gear(17, P.item("INVTYPE_SHIELD", 17))
P.pick(17, CRUSADER)
T.eq("shield: a weapon enchant isn't the target", P.todo(17) ~= "Crusader on shield", true)
T.eq("shield: nor listed", P.lists(17, CRUSADER), false)
T.eq("shield: Stamina listed", P.lists(17, SHIELD_STA), true)
P.pick(17, SHIELD_STA)
T.eq("shield: its own", P.todo(17), "Stamina on shield")

-- A held off-hand item: neither the shield's nor the weapon's.
P = load("Mage", "FROST")
P.gear(16, P.item("INVTYPE_WEAPON", 16))
P.gear(17, P.item("INVTYPE_HOLDABLE", 17))
P.pick(17, CRUSADER)
T.eq("held item: a weapon enchant isn't listed", P.lists(17, CRUSADER), false)
local own = P.ns.Core.enchantChoices("FROST", 17).list[1]
T.eq("held item: has its own", own ~= nil, true)
P.pick(17, own.id)
T.eq("held item: its pick", P.todo(17), own.name .. " on off hand")

-- A Hunter's scope.
P = load("Hunter", "MARKSMANSHIP", "674")
local c = P.ns.Core.enchantChoices("MARKSMANSHIP", 18)
T.eq("scopes: two or more", #c.list >= 2, true)
local last = c.list[#c.list]
P.pick(18, last.id)
T.eq("scope: the pick", P.todo(18), last.name .. " on ranged")
P.wear(18, P.item("INVTYPE_RANGED", 18), last.id)
T.eq("scope: worn", P.todo(18), nil)
P.pick(18, CRUSADER)
T.eq("scope: a weapon enchant isn't one", P.ns.Core.enchantChoices("MARKSMANSHIP", 18).current, nil)

-- A slot where Prepped ranks nothing (a Mage's cloak): a pick there is still a to-do until it's worn.
P = load("Mage", "FROST")
P.wear(15, nil, nil)
T.eq("nothing ranked: Prepped's pick is none", P.ns.Core.enchantChoices("FROST", 15).auto, nil)
T.eq("nothing ranked: no to-do", P.todo(15), nil)
P.pick(15, 2621)
T.eq("nothing ranked: the pick's", P.todo(15), "Subtlety on back")
P.wear(15, P.item("INVTYPE_CLOAK", 15), 2621)
T.eq("nothing ranked: worn", P.todo(15), nil)

arg = { [0] = testName }
T.done()
