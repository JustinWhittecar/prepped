-- What a class can hold in its hands, by SimGear's own rule (Enchants.slotsFor: a two-hand row only for a class
-- that wields a two-handed weapon type in Classes.equip, a shield row only with shields, a held off-hand row
-- unless noHoldable). An equip location the class never holds is never a candidate, BiS, pick, tooltip place or
-- sim export row. The case: Torch of Retribution (10515) is a quest torch in the two-hand slot whose client class
-- is armor (4, subclass 0: miscellaneous), so SimGear's armor filter keeps it in the Rogue data, though Rogues
-- wield no two-handed weapon type. Through tools/smoke.lua's stubs and real SimGear Rogue data.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]

local function load(class)
  local realPrint = print
  print = function() end
  arg = { [0] = "tools/smoke.lua", class, "-" }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print = realPrint
  assert(ok, err)
  return _G.PREPPED_NS
end

local TORCH = 10515
local ns = load("Rogue")
-- wowsims/forever's data has no Torch: put one in the Rogue data as SimGear's had it, and load again.
_G.PreppedItemData.ROGUE.items.items[TORCH] = { name = "Torch of Retribution", slot = "INVTYPE_2HWEAPON", req = 0, ilvl = 1,
  stats = {}, sources = { { type = "quest", id = 3481, name = "Trinkets..." } } }
ns.Core.resetItems()
ns.Core.changed(true)
T.eq("the Torch is in the Rogue data as a two-hander", ns.Core.data().items[TORCH] and ns.Core.data().items[TORCH].slot,
  "INVTYPE_2HWEAPON")

for _, spec in ipairs({ "ASSASSINATION", "COMBAT", "SUBTLETY" }) do
  local listed
  for _, c in ipairs(ns.Core.pickChoices(spec, 16, 100000)) do
    if c.id == TORCH then listed = true end
    T.eq(spec .. " main hand never lists a two-hander: " .. c.name,
      ns.Core.data().items[c.id].slot ~= "INVTYPE_2HWEAPON", true)
  end
  T.eq(spec .. ": Torch not a main-hand choice", listed, nil)
  T.eq(spec .. ": Torch not pickable", (ns.Core.pickable(spec, 16, TORCH)), false)
  local r = ns.Core.bisReport(spec)
  T.eq(spec .. ": BiS main hand is no two-hander", r.slots[16] and ns.Core.data().items[r.slots[16].id].slot ~= "INVTYPE_2HWEAPON", true)
  T.eq(spec .. ": tooltip skips the Torch", ns.ItemTooltip.evaluate(spec, TORCH, "item:" .. TORCH), "skip")
end

-- Classes that do wield two-handers keep them: Arms Warrior, Feral Druid (staves, maces, polearms on Forever).
local function twoHanders(class, spec)
  local n = load(class)
  local count = 0
  for _, c in ipairs(n.Core.pickChoices(spec, 16, 100000)) do
    if n.Core.data().items[c.id].slot == "INVTYPE_2HWEAPON" then count = count + 1 end
  end
  return count
end
T.eq("Arms Warrior still lists two-handers", twoHanders("Warrior", "ARMS") > 0, true)
T.eq("Feral cat still lists two-handers", twoHanders("Druid", "FERAL_CAT") > 0, true)

arg = { [0] = testName }
T.done()
