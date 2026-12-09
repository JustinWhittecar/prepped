-- A setup's tooltip line scores against its own equipment set (Core.specContext's setName): the set's items
-- count as worn, its ignored slots keep what you wear now, and a set the game doesn't have falls back to
-- your worn gear. Through tools/smoke.lua's stubs and real SimGear Druid data, Feral bear.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core = ns.Core
local SPEC = "FERAL_BEAR"

-- Two head items and a chest item from the bear's own pick lists.
local function picks(inv)
  local out = {}
  for _, c in ipairs(Core.pickChoices(SPEC, inv, 5)) do out[#out + 1] = c.id end
  return out
end
local heads, chests = picks(1), picks(5)
assert(#heads >= 2 and #chests >= 1, "need two heads and a chest")
local wornHead, setHead, setChest = heads[2], heads[1], chests[1]

-- Worn now: the second head only.
local itemID, itemLink = _G.GetInventoryItemID, _G.GetInventoryItemLink
_G.GetInventoryItemID = function(u, inv) if inv == 1 then return wornHead end return itemID(u, inv) end
_G.GetInventoryItemLink = function(u, inv) if inv == 1 then return "item:" .. wornHead .. "::::::::60" end return itemLink(u, inv) end

-- The game's sets: RAWRBEAR holds the best head and a chest; KEEPHEAD ignores the head slot.
local SETS = {
  [1] = { name = "RAWRBEAR", ids = { [1] = setHead, [5] = setChest }, ignored = {} },
  [2] = { name = "KEEPHEAD", ids = { [5] = setChest }, ignored = { [1] = true } },
  [3] = { name = "UNKNOWN", ids = { [1] = 999999999 }, ignored = {} },
}
_G.C_EquipmentSet = {
  GetEquipmentSetIDs = function() return { 1, 2, 3 } end,
  GetEquipmentSetInfo = function(id) return SETS[id].name, 0, id, false end,
  GetItemIDs = function(id) return SETS[id].ids end,
  GetIgnoredSlots = function(id) return SETS[id].ignored end,
}
Core.changed(true)

local p = Core.profileFor(SPEC)
local function ctx(setName) return Core.specContext(SPEC, p.choice, p.key, setName) end

T.eq("no set: worn head", ctx().wornIDs[1], wornHead)
T.eq("no set: no chest", ctx().wornIDs[5], nil)
local c = ctx("rawrbear") -- any case, as the equipment manager matches
T.eq("set: its head", c.wornIDs[1], setHead)
T.eq("set: its chest", c.wornIDs[5], setChest)
T.eq("set: its chest is scored", (c.worn[5] or 0) > 0, true)
T.eq("ignored slot keeps the worn head", ctx("KEEPHEAD").wornIDs[1], wornHead)
T.eq("ignored set's own chest", ctx("KEEPHEAD").wornIDs[5], setChest)
T.eq("set gone: worn gear", ctx("NOSUCHSET").wornIDs[1], wornHead)
local u = ctx("UNKNOWN")
T.eq("item the data lacks, unread: kept by ID", u.wornIDs[1], 999999999)
T.eq("item the data lacks, unread: no points", u.worn[1], 0)
-- The BiS side doesn't move with the set.
T.eq("same BiS total", c.total, ctx().total)

_G.GetInventoryItemID, _G.GetInventoryItemLink = itemID, itemLink
_G.C_EquipmentSet = nil
arg = { [0] = testName }
T.done()
