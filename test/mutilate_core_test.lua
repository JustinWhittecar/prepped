-- #211: Mutilate needs a dagger in each hand (wowsims/forever sim/rogue/talents_assassination.go registerMutilate:
-- HasDagger(MainHand) && HasDagger(OffHand)), so for an Assassination rogue who knows it no other weapon goes in either
-- hand: in BiS, the pick menu, /prep pick and the tooltip. Through tools/smoke.lua's stubs and real SimGear Rogue data.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Rogue", "-", "-", "ASSASSINATION" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core = ns.Core
local known = { [674] = true, [1329] = true } -- Dual Wield, Mutilate
_G.IsPlayerSpell = function(s) return known[s] == true end

local function isDagger(id)
  local d = Core.data()
  return ns.Score.isDagger(ns.Bis.scored(id, d.items[id], d))
end
local function others(spec, inv) -- the pick menu's weapons that aren't daggers, and how many it lists
  local n, list = 0, Core.pickChoices(spec, inv, 1000)
  for _, c in ipairs(list) do if not isDagger(c.id) then n = n + 1 end end
  return n, #list
end

local SWORD -- a one-hand sword the class can use
for _, rankings in ipairs({ ns.SimRankings, {} }) do
  local mode = next(rankings) and "sim" or "weights"
  ns.SimRankings = rankings
  for _, raid in ipairs({ false, true }) do
    for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = nil end
    for _, r in ipairs(ns.Sim.RAIDS) do ns.cdb.filters[r] = raid or nil end
    Core.changed(true)
    local at = mode .. (raid and ", raids" or ", no filters")
    local slots = Core.bisReport("ASSASSINATION").slots
    for _, inv in ipairs({ 16, 17 }) do
      T.eq(at .. ": BiS dagger in slot " .. inv, slots[inv] ~= nil and isDagger(slots[inv].id), true)
      local n, total = others("ASSASSINATION", inv)
      T.eq(at .. ": the menu lists only daggers in slot " .. inv, total > 0 and n, 0)
    end
    T.eq(at .. ": Combat's off hand still takes other weapons", others("COMBAT", 17) > 0, true)
  end
end
for _, c in ipairs(Core.pickChoices("COMBAT", 17, 1000)) do
  if not isDagger(c.id) and Core.data().items[c.id].slot == "INVTYPE_WEAPON" then SWORD = SWORD or c.id end
end
T.eq("/prep pick: refused in the off hand", (Core.pickable("ASSASSINATION", 17, SWORD)), false)
T.eq("/prep pick: Combat's off hand takes it", (Core.pickable("COMBAT", 17, SWORD)), true)
local ctx = Core.specContext("ASSASSINATION")
T.eq("tooltip: barred from the off hand", ctx.barredOff and ctx.barredOff(SWORD, Core.data().items[SWORD]), true)

-- A rogue without Mutilate: the rule is off, as it is for the main hand.
known[1329] = nil
Core.changed(true)
T.eq("no Mutilate: the off hand takes other weapons", others("ASSASSINATION", 17) > 0, true)

arg = { [0] = testName }
T.done()
