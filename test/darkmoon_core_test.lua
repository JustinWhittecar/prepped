-- The "Darkmoon Faire items" filter hides every Darkmoon reward, the deck trinkets with them (Darkmoon Card: Maelstrom's
-- deck is on the auction house, so it is only ever hidden, never ruled out). Real data through tools/smoke.lua's stubs.
--   luajit test/darkmoon_core_test.lua            each class in its own process (smoke.lua loads one)
local T = dofile("test/lib.lua")
local class = arg and arg[1]
local MAELSTROM = 19289
if not class then
  local picked = 0
  for _, c in ipairs({ "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }) do
    local p = assert(io.popen("PREPPED_FACTION=Horde PREPPED_KNOWN=674 luajit test/darkmoon_core_test.lua " .. c .. " 2>&1; echo exit $?"))
    local out = p:read("*a")
    p:close()
    local ok = out:match("[1-9]%d* passed, 0 failed") ~= nil and out:match("exit 0%s*$") ~= nil
    T.eq(c .. ": all checks pass", ok, true)
    if not ok then io.stderr:write(out) end
    picked = picked + (tonumber(out:match("MAELSTROM (%d+)")) or 0)
  end
  -- Without this the checks above could pass on data that never offers the trinket.
  T.eq("filter off: some spec's BiS has Darkmoon Card: Maelstrom", picked > 0, true)
  T.done()
  return
end

local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", class, "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core = ns.Core

-- Upstream names the Faire in the quest (the decks, the ticket prizes): each such item is on the filter's list.
local fromFaire = 0
for id, item in pairs(Core.data().items) do
  for _, s in ipairs(type(item.sources) == "table" and item.sources or {}) do
    if s.type == "quest" and (tostring(s.name):find("Darkmoon", 1, true) or tostring(s.name):find("Tickets", 1, true)) then
      fromFaire = fromFaire + 1
      T.eq(item.name .. " (" .. s.name .. ") is on the filter's list", ns.Lists.darkmoon[id], true)
    end
  end
end
T.eq("the data has Faire rewards", fromFaire > 0, true)
if Core.data().items[MAELSTROM] then T.eq("Maelstrom is not ruled out", Core.unavailableItems()[MAELSTROM], nil) end

local maelstrom = 0
for _, on in ipairs({ false, true }) do
  local f = ns.cdb.filters
  for k in pairs(f) do f[k] = nil end
  for k, v in pairs(ns.SavedVars.defaultFilters()) do f[k] = v end
  f.darkmoon = on or nil
  Core.changed(true)
  for _, spec in ipairs(ns.Spec.specsOf(class:upper())) do
    for inv, b in pairs(Core.bisReport(spec).slots) do
      if on then T.eq(spec .. " slot " .. inv .. ": " .. b.id .. " is no Darkmoon item", ns.Lists.darkmoon[b.id], nil)
      elseif b.id == MAELSTROM then maelstrom = maelstrom + 1 end
    end
  end
end
print("MAELSTROM " .. maelstrom)
T.done()
