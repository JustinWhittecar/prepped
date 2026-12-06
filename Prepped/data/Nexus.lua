-- Hand-kept: the Enchanting recipes that need Nexus Crystal (item 20725), by recipe spell ID, with the crystals
-- each cast takes. They stay BiS; the "Exclude Nexus Crystal enchants" filter (filters.nexus) leaves them out, for
-- players who'd rather not pay for a few points. Keyed by spell, not enchant: one enchant can come from recipes
-- with different reagents (2563, Strength +15: gloves need Nexus, the weapon recipe doesn't).
--
-- Sources, read 2026-12-06 (the client tables SimGear's EnchantData comes from carry no reagents):
--   wow.gg/professions/forever/enchanting (Forever's recipe list, reagents named): every row but the six below.
--   method.gg/wow-forever/all-enchanting-recipes-and-best-enchants-in-wow-forever: agrees on all of those, and
--     alone lists the Grand weapon enchants and the two off-hand ones (wow.gg doesn't have those recipes).
-- Non-enchant crafts with Nexus Crystal (idols, librams, totems, Torch of Light) aren't enchant rows.
local _, ns = ...

local Nexus = {}
ns.Nexus = Nexus

Nexus.spells = {
  [25081] = 3, -- Enchant Cloak - Greater Fire Resistance
  [25082] = 2, -- Enchant Cloak - Greater Nature Resistance
  [25083] = 3, -- Enchant Cloak - Stealth
  [25084] = 4, -- Enchant Cloak - Subtlety
  [25086] = 3, -- Enchant Cloak - Dodge
  [25072] = 4, -- Enchant Gloves - Threat
  [25073] = 3, -- Enchant Gloves - Shadow Power
  [25074] = 3, -- Enchant Gloves - Frost Power
  [25078] = 2, -- Enchant Gloves - Fire Power
  [25079] = 3, -- Enchant Gloves - Healing Power
  [25080] = 3, -- Enchant Gloves - Superior Agility
  [1213622] = 2, -- Enchant Gloves - Holy Power
  [1213626] = 2, -- Enchant Gloves - Arcane Power
  [1248640] = 4, -- Enchant Gloves - Superior Strength
  [1248645] = 2, -- Enchant Gloves - Natural Power
  [1219577] = 2, -- Enchant Off-Hand - Superior Intellect (method.gg only)
  [1219578] = 2, -- Enchant Off-Hand - Excellent Spirit (method.gg only)
  [1219580] = 3, -- Enchant 2H Weapon - Spellblasting
  [1231139] = 4, -- Enchant 2H Weapon - Grand Arcanist (method.gg only)
  [1232172] = 4, -- Enchant 2H Weapon - Grand Inquisitor (method.gg only)
  [1248607] = 4, -- Enchant 2H Weapon - Mighty Spell Power
  [1248636] = 4, -- Enchant 2H Weapon - Mighty Healing Power
  [1231128] = 2, -- Enchant Weapon - Grand Crusader (method.gg only)
  [1231164] = 2, -- Enchant Weapon - Grand Sorcerer (method.gg only)
}

-- Whether an enchant row (EnchantData's shape) needs Nexus Crystal.
function Nexus.needs(row)
  return row ~= nil and Nexus.spells[row.spell] ~= nil
end

-- Enchants.forSlot's result without the Nexus Crystal enchants: the next best leads.
function Nexus.skip(r)
  local kept = {}
  for _, e in ipairs(r.list) do if not Nexus.needs(e.row) then kept[#kept + 1] = e end end
  r.list, r.best = kept, kept[1]
  r.nothing = r.best == nil
  return r
end
