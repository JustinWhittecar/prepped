-- Equip best's glue (Equip.lua): which game function it calls, and that one bad move never wedges the button.
local T = dofile("test/lib.lua")

local printed, calls
local function setup(api, level)
  printed, calls = {}, {}
  _G.InCombatLockdown = function() return false end
  _G.C_Timer = { After = function(_, f) f() end } -- run the next move at once
  _G.EquipItemByName = api.global
  _G.C_Item = { EquipItemByName = api.cItem }
  local ns = { Spec = { NAME = { FERAL_CAT = "Feral (cat)" } } }
  ns.Core = {
    view = { spec = "FERAL_CAT" },
    level = function() return level or 60 end,
    print = function(msg) printed[#printed + 1] = msg end,
    bestOwned = function() return { moves = { { inv = 1, link = "L1", name = "Hat" } }, skipped = {} } end,
  }
  return T.load(ns, "Leveling.lua", "Equip.lua")
end
local function record(link, inv) calls[#calls + 1] = link .. "@" .. inv end
local function last() return printed[#printed] or "" end

-- Retail 12.x clients (Forever among them) dropped the global: C_Item's is the one to call.
-- Below 60 (#73): nothing moves, and it says why.
local ns = setup({ cItem = record }, 59)
ns.Equip.best()
T.eq("below 60: nothing equipped", #calls, 0)
T.eq("below 60: says why", last(), "equip best: from level 60. For leveling gear, SimGear's Gear tab picks for your level.")

ns = setup({ cItem = record })
ns.Equip.best()
T.eq("C_Item.EquipItemByName used when the global is gone", calls[1], "L1@1")
T.eq("reports what it put on", last():find("Hat", 1, true) ~= nil, true)

-- The old global still works on a client that has only that.
ns = setup({ global = record })
ns.Equip.best()
T.eq("global used when C_Item has none", calls[1], "L1@1")

-- Neither: say so, and don't wedge.
ns = setup({})
ns.Equip.best()
T.eq("no equip function: says so", last():find("can't equip", 1, true) ~= nil, true)

-- A move that throws stops the run, says so, and the next click runs again.
ns = setup({ cItem = function(link, inv) record(link, inv); error("boom") end })
ns.Equip.best()
T.eq("error reported", last():find("stopped", 1, true) ~= nil, true)
ns.Equip.best()
T.eq("next click runs again after an error", #calls, 2)

T.done()
