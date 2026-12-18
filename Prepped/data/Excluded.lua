-- Hand-kept: items Prepped never picks as a Pre-raid target, whatever the filters.
-- [item] = why. Four kinds:
--   raid kill: a quest reward that needs a raid drop or a raid boss's head.
--   raid reagent: a craft that needs a material only raids give. Forever's raid reagents are listed in
--   RaidReagents below instead: every item whose every source is a craft taking one is left out by that rule.
--   raid recipe: a consumable whose recipe only a raid gives (Consumables.forSpec leaves it out).
--   not in game yet: on Forever's Wowhead but not obtainable in game yet (seen by a player).
--   not on Forever: AQ-war Silithus quests that SimGear found only in cMaNGOS, not in Forever's
--   own client (SimGear source origin "cmangos", not "client"). Forever has no Ahn'Qiraj. Also
--   Season of Discovery items whose recipes are in the client but that Forever doesn't have.
-- Seeded 2026-11-23 from cMaNGOS classic-db ec4f596146 and SimGear 0.16.0, then reviewed by hand:
-- quests that only need common trade goods also dropped in raids (Runecloth, Star Ruby...) are left out.
local _, ns = ...
ns.Excluded = {
  -- raid kill
  [18398] = "MC: Hydraxian quest needs Molten Core drops", -- Tidal Loop
  [18399] = "MC: Hydraxian quest needs Molten Core drops", -- Ocean's Breeze
  [18403] = "Onyxia: head quest", -- Dragonslayer's Signet
  [18404] = "Onyxia: head quest", -- Onyxia Tooth Pendant
  [18406] = "Onyxia: head quest", -- Onyxia Blood Talisman
  [19019] = "MC: Thunderfury needs Molten Core drops", -- Thunderfury, Blessed Blade of the Windseeker
  [19366] = "BWL: Nefarian head quest", -- Master Dragonslayer's Orb
  [19383] = "BWL: Nefarian head quest", -- Master Dragonslayer's Medallion
  [19384] = "BWL: Nefarian head quest", -- Master Dragonslayer's Ring
  [21200] = "AQ40: signet chain", -- Signet Ring of the Bronze Dragonflight
  [21205] = "AQ40: signet chain", -- Signet Ring of the Bronze Dragonflight
  [21210] = "AQ40: signet chain", -- Signet Ring of the Bronze Dragonflight
  [22347] = "AQ20: The Perfect Poison", -- Fahrad's Reloading Repeater
  [22348] = "AQ20: The Perfect Poison", -- Doomulus Prime
  [22377] = "AQ20: The Perfect Poison", -- The Thunderwood Poker
  [22378] = "AQ20: The Perfect Poison", -- Ravenholdt Slicer
  [22379] = "AQ20: The Perfect Poison", -- Shivsprocket's Shiv
  [22380] = "AQ20: The Perfect Poison", -- Simone's Cultivating Hammer
  [22589] = "Naxxramas: Atiesh", -- Atiesh, Greatstaff of the Guardian
  [22630] = "Naxxramas: Atiesh", -- Atiesh, Greatstaff of the Guardian
  [22631] = "Naxxramas: Atiesh", -- Atiesh, Greatstaff of the Guardian
  [22632] = "Naxxramas: Atiesh", -- Atiesh, Greatstaff of the Guardian
  -- raid recipe
  [18262] = "raid recipe: Plans: Elemental Sharpening Stone drop in Molten Core", -- Elemental Sharpening Stone
  -- not in game yet
  [20004] = "not in game yet (user 2026-11-30; Classic's recipe is Zandalar Tribe rep)", -- Major Troll's Blood Elixir
  -- Zul'Gurub / Zandalar Tribe: Forever's phase 1 holds neither (upstream wowsims/forever 4e7b2e4d38, PR #1533;
  -- owner 2026-12-13).
  [20007] = "not in game yet (Zandalar Tribe; owner 2026-12-13, upstream #1533)", -- Mageblood Elixir
  [20748] = "not in game yet (Zandalar Tribe; owner 2026-12-13, upstream #1533)", -- Brilliant Mana Oil
  [20749] = "not in game yet (Zandalar Tribe; owner 2026-12-13, upstream #1533)", -- Brilliant Wizard Oil
  -- not on Forever
  [20699] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Legplates
  [20700] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Legplates
  [20701] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Legguards
  [20702] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Legguards
  [20703] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Leggings
  [20704] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Leggings
  [20705] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Pants
  [20707] = "not on Forever: Armaments of War (Silithus)", -- Cenarion Reservist's Pants
  [20710] = "not on Forever: Armaments of War (Silithus)", -- Crystal Encrusted Greaves
  [20711] = "not on Forever: Armaments of War (Silithus)", -- Crystal Lined Greaves
  [20712] = "not on Forever: Armaments of War (Silithus)", -- Wastewalker's Gauntlets
  [20713] = "not on Forever: Armaments of War (Silithus)", -- Desertstalkers's Gauntlets
  [20714] = "not on Forever: Armaments of War (Silithus)", -- Sandstorm Boots
  [20715] = "not on Forever: Armaments of War (Silithus)", -- Dunestalker's Boots
  [20716] = "not on Forever: Armaments of War (Silithus)", -- Sandworm Skin Gloves
  [20717] = "not on Forever: Armaments of War (Silithus)", -- Desert Bloom Gloves
  [21178] = "not on Forever: Volunteer's Battlegear (Silithus)", -- Gloves of Earthen Power
  [21179] = "not on Forever: Volunteer's Battlegear (Silithus)", -- Band of Earthen Wrath
  [21180] = "not on Forever: Champion's Battlegear (Silithus)", -- Earthstrike
  [21181] = "not on Forever: Veteran's Battlegear (Silithus)", -- Grace of Earth
  [21182] = "not on Forever: Veteran's Battlegear (Silithus)", -- Band of Earthen Might
  [21183] = "not on Forever: Veteran's Battlegear (Silithus)", -- Earthpower Vest
  [21184] = "not on Forever: Stalwart's Battlegear (Silithus)", -- Deeprock Bracers
  [21185] = "not on Forever: Stalwart's Battlegear (Silithus)", -- Earthcalm Orb
  [21186] = "not on Forever: Stalwart's Battlegear (Silithus)", -- Rockfury Bracers
  [21187] = "not on Forever: Volunteer's Battlegear (Silithus)", -- Earthweave Cloak
  [21188] = "not on Forever: Champion's Battlegear (Silithus)", -- Fist of Cenarius
  [21189] = "not on Forever: Stalwart's Battlegear (Silithus)", -- Might of Cenarius
  [21190] = "not on Forever: Champion's Battlegear (Silithus)", -- Wrath of Cenarius
  [21520] = "not on Forever: Treasure of the Timeless One (Silithus)", -- Ravencrest's Legacy
  [21521] = "not on Forever: Treasure of the Timeless One (Silithus)", -- Runesword of the Red
  [21522] = "not on Forever: Treasure of the Timeless One (Silithus)", -- Shadowsong's Sorrow
  [21523] = "not on Forever: Treasure of the Timeless One (Silithus)", -- Fang of Korialstrasz
  [22725] = "not on Forever: A Humble Offering (Silithus)", -- Band of Cenarius
  -- Season of Discovery item, not in Forever; prepped-sim triage 2026-12-06 (SimGear has them as client Tailoring crafts)
  [210781] = "not on Forever: Season of Discovery Tailoring", -- Phoenix Bindings
  [215365] = "not on Forever: Season of Discovery Tailoring", -- Invoker's Mantle
  [215366] = "not on Forever: Season of Discovery Tailoring", -- Invoker's Cord
}

-- Raid reagents: materials only raids give. Every item whose every source is a craft taking one (any quantity) is
-- never a Pre-raid target (SimGear.needsReagent, from SimGear's recipe reagents). [item] = what it is.
-- Malleable Essence of Nature: an epic crafting reagent whose own tooltip reads "Acquired from disenchanting items
-- from Hyjal Summit or Barrow Deeps" (Wowhead Forever, 2026-12-07); no Prepped, SimGear or wowsims data gives
-- another source. 97 items take it (SimGear 0.19.2-rc1): the Forever profession sets (Grovekeeper, Justice,
-- Glory...), the Enchanting librams, idols and totems, and the Leatherworking, Blacksmithing, Tailoring and
-- Engineering epics in the 2792xx range. Issue #31.
ns.RaidReagents = {
  [274030] = "Malleable Essence of Nature: disenchanted from Hyjal Summit and Barrow Deeps loot",
}

-- Enchant recipes Prepped never recommends, lists or counts, by enchant spell ID (SimGear EnchantData's
-- `spell`): [spell] = why. Core filters its enchant table once, so every consumer inherits it.
-- The Grand weapon enchants are on Forever's PTR only: remove these once they reach live (SimGear may
-- promote them; data/Nexus.lua keeps their Nexus Crystal entries, harmless while they're excluded).
ns.ExcludedEnchants = {
  [1231128] = "not in game yet: PTR only (owner, 2026-12-06)", -- Enchant Weapon - Grand Crusader (formula 241191)
  [1231164] = "not in game yet: PTR only (owner, 2026-12-06)", -- Enchant Weapon - Grand Sorcerer (formula 241201)
  [1231139] = "not in game yet: PTR only (owner, 2026-12-06)", -- Enchant 2H Weapon - Grand Arcanist (formula 241195)
  [1232172] = "not in game yet: PTR only (owner, 2026-12-06)", -- Enchant 2H Weapon - Grand Inquisitor (formula 242361)
}

-- World bosses: their loot takes a raid group, so it's never a Pre-raid target. By NPC ID, so every
-- item they drop is covered (SimGear has their tables from cMaNGOS). Azuregos isn't in SimGear's data.
ns.WorldBosses = {
  [6109] = "Azuregos",
  [12397] = "Lord Kazzak",
  [14887] = "Ysondre",
  [14888] = "Lethon",
  [14889] = "Emeriss",
  [14890] = "Taerar",
}

-- Silithus's Abyssal Council summons aren't on Forever before raids (confirmed by the author, 24 Nov
-- 2026). Only the two SimGear has loot from are listed.
ns.AbyssalCouncil = {
  [15203] = "Prince Skaldrenox",
  [15305] = "Lord Skwol",
}
