-- Libram arcanums as head and leg enchants: Lydros (Dire Maul) and Mathredis Firestar (Burning Steppes).
local T = dofile("test/lib.lua")
local ns = T.load({}, "vendor/SimGear/Stats.lua", "vendor/SimGear/Score.lua",
  "vendor/SimGear/Enchants.lua", "vendor/SimGear/EnchantData.lua", "data/Arcanums.lua")

-- Head and legs are enchant rows now, on their inventory slots.
local bySlot = {}
for _, s in ipairs(ns.Enchants.SLOTS) do bySlot[s.key] = s end
T.eq("head row", bySlot.head and bySlot.head.inv, 1)
T.eq("legs row", bySlot.legs and bySlot.legs.inv, 7)
T.eq("back row kept", bySlot.back and bySlot.back.inv, 15)

-- Every arcanum goes on both slots: 12 arcanums, a row each for head and legs.
local n = { head = 0, legs = 0 }
for _, r in ipairs(ns.EnchantData.rows) do
  if r.arcanum then n[r.slot] = n[r.slot] + 1 end
end
T.eq("arcanums on head", n.head, 12)
T.eq("arcanums on legs", n.legs, 12)

-- A worn arcanum is read from the item link's enchant ID (Forever SpellItemEnchantment).
T.eq("2544 is Focus", ns.Enchants.byEnchantID(2544).name, "Arcanum of Focus")
T.eq("1508 is Voracity Agility", ns.Enchants.byEnchantID(1508).name, "Lesser Arcanum of Voracity (Agility)")
T.eq("link with Voracity Agility", ns.Enchants.enchantOfLink("item:226792:1508:::"), 1508)
-- Existing enchants still read the same.
T.eq("Greater Stats still known", ns.Enchants.byEnchantID(1891).slot, "chest")

-- Each arcanum names its libram, so a player knows what to farm.
local focus = ns.Enchants.byEnchantID(2544)
T.eq("Focus libram", focus.arcanum.libram, 18333)
T.eq("Voracity libram", ns.Enchants.byEnchantID(1510).arcanum.libram, 11737)

-- Full arcanums come from Lydros in Dire Maul; lesser ones from Mathredis Firestar in Burning Steppes.
local LYDROS, MATHREDIS = "Lorekeeper Lydros, Dire Maul West", "Mathredis Firestar, Burning Steppes"
T.eq("Focus from Lydros", focus.arcanum.from, LYDROS)
T.eq("Rapidity from Lydros", ns.Enchants.byEnchantID(2543).arcanum.from, LYDROS)
T.eq("Tenacity from Mathredis", ns.Enchants.byEnchantID(1504).arcanum.from, MATHREDIS)
T.eq("Voracity from Mathredis", ns.Enchants.byEnchantID(1508).arcanum.from, MATHREDIS)
T.eq("Rumination from Mathredis", ns.Enchants.byEnchantID(1483).arcanum.from, MATHREDIS)

local src = { kind = "test" }
local cat = { source = src, weights = { Agility = 2.75, Strength = 2.43, Stamina = 0.1, AttackPower = 1, Dodge = 0, Armor = 0 } }
local bear = { source = src, weights = { Agility = 1.2, Strength = 1.0, Stamina = 3.0, AttackPower = 0.4, Dodge = 30, Armor = 0.2 } }
local caster = { source = src, weights = { Intellect = 0.5, SpellPower = 1, Stamina = 0.1 } }

-- Cat: +8 Agility is the best scored arcanum.
local r = ns.Enchants.forSlot("head", cat)
T.eq("cat head best", r.best and r.best.row.name, "Lesser Arcanum of Voracity (Agility)")
T.eq("cat legs best", ns.Enchants.forSlot("legs", cat).best.row.name, "Lesser Arcanum of Voracity (Agility)")
-- Attack speed, health, mana and fire resistance have no weight: listed by name, never ranked.
local util = {}
for _, name in ipairs(r.utility) do util[name] = true end
T.eq("Rapidity unscored", util["Arcanum of Rapidity"], true)
T.eq("Constitution unscored", util["Lesser Arcanum of Constitution"], true)
T.eq("Rumination unscored", util["Lesser Arcanum of Rumination"], true)
T.eq("Resilience unscored", util["Lesser Arcanum of Resilience"], true)

-- Bear with a heavy dodge weight: Protection's 1% dodge (30) beats 8 Stamina (24).
T.eq("bear head best", ns.Enchants.forSlot("head", bear).best.row.name, "Arcanum of Protection")
-- Caster: Focus's +8 spell damage and healing.
T.eq("caster head best", ns.Enchants.forSlot("head", caster).best.row.name, "Arcanum of Focus")

-- Loading twice (a /reload in tests) doesn't add the rows again.
T.load(ns, "data/Arcanums.lua")
local again = 0
for _, s in ipairs(ns.Enchants.SLOTS) do if s.key == "head" then again = again + 1 end end
T.eq("head row once", again, 1)
local rows = 0
for _, r2 in ipairs(ns.EnchantData.rows) do if r2.arcanum then rows = rows + 1 end end
T.eq("rows once", rows, 24)

T.done()
