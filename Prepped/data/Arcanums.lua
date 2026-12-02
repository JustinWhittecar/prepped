-- Libram arcanums: a libram plus reagents, turned in for an arcanum that enchants a head or leg item.
-- Lorekeeper Lydros (Dire Maul West, the library) makes the three full arcanums at level 60; Mathredis
-- Firestar (Burning Steppes) makes the lesser ones for 30 gold (quests 4463 and 4481-4484). SimGear's enchant table is Enchanting recipes only
-- (skill line 333), so head and legs had no enchant rows at all; this adds both slots and the arcanums,
-- in EnchantData's row shape, so Enchants.forSlot scores them like any other enchant.
--
-- Sources, all read 2026-12-02:
--   enchant IDs: Forever client SpellEffect (effect 53, enchant item; misc value) for each arcanum's use
--     spell, and SpellItemEnchantment for the stat, build 1.60.1.71139 via wago.tools.
--   items, spells, librams: Wowhead Forever tooltips (nether.wowhead.com/forever/tooltip/item/<id>).
-- Values match Classic 1.12, except that Forever names Rapidity's effect "Attack Speed +1%".
-- Unscored on purpose (no SimGear weight): Rapidity (attack speed), Constitution (flat health),
-- Rumination (flat mana), Resilience (fire resistance). Enchants.forSlot lists them by name as utility.
local _, ns = ...

local LYDROS = "Lorekeeper Lydros, Dire Maul West"
local MATHREDIS = "Mathredis Firestar, Burning Steppes"

-- item: the arcanum; libram: the libram turned in for it; from: who makes it; spell: the arcanum's use spell.
local ARCANUMS = {
  { enchant = 2543, spell = 22840, item = 18329, libram = 18332, from = LYDROS, name = "Arcanum of Rapidity", text = "Attack Speed +1%" },
  { enchant = 2544, spell = 22844, item = 18330, libram = 18333, from = LYDROS, name = "Arcanum of Focus", text = "Healing and Spell Damage +8", stats = { SpellPower = 8, HealingPower = 8 } },
  { enchant = 2545, spell = 22846, item = 18331, libram = 18334, from = LYDROS, name = "Arcanum of Protection", text = "Dodge +1%", stats = { Dodge = 1 } },
  { enchant = 1483, spell = 15340, item = 11622, libram = 11732, from = MATHREDIS, name = "Lesser Arcanum of Rumination", text = "Mana +150" },
  { enchant = 1503, spell = 15389, item = 11642, libram = 11733, from = MATHREDIS, name = "Lesser Arcanum of Constitution", text = "HP +100" },
  { enchant = 1504, spell = 15391, item = 11643, libram = 11734, from = MATHREDIS, name = "Lesser Arcanum of Tenacity", text = "Armor +125", stats = { Armor = 125 } },
  { enchant = 1505, spell = 15394, item = 11644, libram = 11736, from = MATHREDIS, name = "Lesser Arcanum of Resilience", text = "+20 Fire Resistance" },
  { enchant = 1506, spell = 15397, item = 11645, libram = 11737, from = MATHREDIS, name = "Lesser Arcanum of Voracity (Strength)", text = "Strength +8", stats = { Strength = 8 } },
  { enchant = 1507, spell = 15400, item = 11646, libram = 11737, from = MATHREDIS, name = "Lesser Arcanum of Voracity (Stamina)", text = "Stamina +8", stats = { Stamina = 8 } },
  { enchant = 1508, spell = 15402, item = 11647, libram = 11737, from = MATHREDIS, name = "Lesser Arcanum of Voracity (Agility)", text = "Agility +8", stats = { Agility = 8 } },
  { enchant = 1509, spell = 15404, item = 11648, libram = 11737, from = MATHREDIS, name = "Lesser Arcanum of Voracity (Intellect)", text = "Intellect +8", stats = { Intellect = 8 } },
  { enchant = 1510, spell = 15406, item = 11649, libram = 11737, from = MATHREDIS, name = "Lesser Arcanum of Voracity (Spirit)", text = "Spirit +8", stats = { Spirit = 8 } },
}
ns.Arcanums = ARCANUMS

local SLOTS = {
  { key = "head", inv = 1, label = "Head", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head", before = "back" },
  { key = "legs", inv = 7, label = "Legs", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Legs", before = "feet" },
}

local function hasSlot(key)
  for _, s in ipairs(ns.Enchants.SLOTS) do if s.key == key then return true end end
  return false
end

-- Head goes first and legs before feet, matching the character pane's top-to-bottom order.
for _, add in ipairs(SLOTS) do
  if not hasSlot(add.key) then
    local at = #ns.Enchants.SLOTS + 1
    for i, s in ipairs(ns.Enchants.SLOTS) do if s.key == add.before then at = i; break end end
    table.insert(ns.Enchants.SLOTS, at, { key = add.key, inv = add.inv, label = add.label, icon = add.icon })
  end
end

-- One row per slot: Enchants.forSlot takes a slot's candidates by row.slot.
local rows = ns.EnchantData.rows
local present = false
for _, r in ipairs(rows) do if r.arcanum then present = true; break end end
if not present then
  for _, slot in ipairs({ "head", "legs" }) do
    for _, a in ipairs(ARCANUMS) do
      rows[#rows + 1] = { spell = a.spell, enchant = a.enchant, name = a.name, slot = slot, text = a.text,
        stats = a.stats, utility = a.stats == nil or nil,
        arcanum = { item = a.item, libram = a.libram, from = a.from } }
    end
  end
end
