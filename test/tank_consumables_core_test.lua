-- With the shipped data every tank is told to bring its small threat buffs too (owner 2026-12-24): Winterfall Firewater,
-- Dragonbreath Chili and a weapon buff conflict with none of its Stamina buffs. Each class in its own process.
local TANKS = { Druid = "FERAL_BEAR", Paladin = "PROTECTION", Warrior = "PROTECTION" }
if not arg[1] then
  local failed = false
  for class in pairs(TANKS) do
    local p, done = assert(io.popen("luajit test/tank_consumables_core_test.lua " .. class)), false
    for line in p:lines() do
      print(line)
      if line:match("^FAIL") then failed = true end
      if line == "DONE" then done = true end
    end
    p:close()
    if not done then print("FAIL " .. class .. ": the child didn't finish"); failed = true end
  end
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
local Core = _G.PREPPED_NS.Core
Core.setSpec(TANKS[class])
Core.changed(true)
local has, slot = {}, {}
for _, r in ipairs(Core.compute().consumableRows) do has[r.item.name], slot[r.slot] = true, true end
T.eq(class .. ": Winterfall Firewater", has["Winterfall Firewater"], true)
T.eq(class .. ": Dragonbreath Chili", has["Dragonbreath Chili"], true)
T.eq(class .. ": a weapon buff", slot.weapon, true)
T.done()
print("DONE")
