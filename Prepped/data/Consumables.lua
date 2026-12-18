-- Consumables: Prepped's own hand-kept list (SimGear has no consumable data). Pull requests welcome.
-- Values and durations are Forever's as RankedBoost's consumables guide gives them (updated 2026-11-20);
-- item IDs from ProfPlanner's Forever recipe data, Classic IDs for what nobody crafts (Jujus, Winterfall,
-- Rumsey, scrolls; 12820, 21151 and 10310 seen in a Forever character's bags).
--
-- Each entry: id, name, family, stats (SimGear keys and units), duration (seconds), and optionally:
--   claims  the stats it blocks, when that differs from what it scores (health scores as Stamina,
--           10 health = 1 Stamina; mana as Intellect, 15 mana = 1 Intellect)
--   roles   only these roles get it (none = everyone), so a tiny spell weight never puts a caster
--           buff on a melee spec
--   specs   hybrid specs that get it beyond their role ({ ["CLASS_SPEC"] = true }): what the spec's own
--           SimGear weights rank highest, where the role would hide it (issue #91)
--   source  an Obtainable filter that leaves it out of the defaults while it's ticked ("juju":
--           Winterspring Jujus, Winterfall furbolg drops, ticked by default; seen on Forever 2026-11-29)
--   always  planned for every spec even when the weights give it nothing (no sim weighs health
--           regen): it scores what the weights say (0 for every preset), so it never moves readiness.
--           A role table ({ healer = true }) makes it so for those roles only (Consumables.forSpec).
--   persists  the buff stays through death (Forever client SpellMisc, death-persistent attribute, build
--           1.60.1.71139, read 2026-12-02): flasks and Forever's own foods. Elixirs, scrolls, Jujus,
--           Firewater, chili, Rumsey Rum and the Classic foods are lost, so on a prog night each wipe
--           costs one (Consumables.plan). Weapon oils and stones are item enchants and always stay.
--   perPull  potions only: the share of the potion cooldown it takes per boss pull (a number, or by role
--           with a default); a night needs pulls x share (Consumables.pulls: one pull every 10 minutes).
--           A spec's shares add up to at most 1, one potion per pull (test/consumables_test.lua checks).
--   pool     potions with a cooldown of their own, shared within the pool (runes): one row counts them all,
--           named by the first member's poolLabel
--   damage  weapon stones: flat weapon damage, turned into stats per spec (Consumables.forSpec)
--   edge    weapon stones: "sharp" (sharpening stones) or "blunt" (weightstones), matched to the worn weapon
--   imbue   weapon buffs: the class's own imbue (Rogue poisons, with `classes`); for that class it takes the
--           temporary-enchant slot from every stone and oil
--   hand    weapon buffs: the hand it goes on when it ties with another for both ("main" or "off")
-- Families: flask (one), buff (one per stat: elixirs, scrolls, Jujus, Firewater; a scroll and an elixir
-- of one stat conflict, seen in game 2026-11-23), food (one Well Fed), extra (one food with no Well Fed:
-- Dragonbreath Chili), weapon (one oil, stone or poison per hand: a dual-wielder's off hand gets its own row,
-- Consumables.forSpec), potion (stock only).
-- The Natural flasks' 2% counts only in Mount Hyjal, Hyjal Summit and The Barrow Deeps (not Onyxia's Lair): it is
-- listed as always there, as prepped-sim's reference fight is in Hyjal Summit (owner 2026-12-14). Values from
-- upstream wowsims/forever v1.0.52 (spells 1293740-1293743; 10 expertise rating = 1%). Swiftness's 2% haste has no
-- SimGear stat, so it scores its Stamina only.
-- Not listed yet: the Blasted Lands buffs (not confirmed on Forever).
local _, ns = ...

local H, M = 3600, 60
local CASTER, HEALER = { caster = true }, { healer = true }
local SPELL = { caster = true, healer = true }
local PHYSICAL = { melee = true, tank = true, ranged = true }
local MELEE = { melee = true, tank = true }  -- melee attack power only (Firewater's tooltip says so)
local TANK = { tank = true }                 -- armor and health: what only a tank (bear too) is simmed for
-- Hybrid specs by class and spec (Consumables.forSpec's `specs`). SimGear's own weights, AP = 1: Prot Paladin
-- SpellPower 4.86, HolyPower 4.63; Ret 2.52, 2.31; Enhancement SpellPower 1.03, dual wield 1.14 (issue #91).
-- What the owner chose on PR #114 for the open questions there: Ret's flask, food and oil, mana potions and runes for
-- Ret and Enhancement too, and Flask of Distilled Wisdom for Marksmanship (Intellect 1.6 per AP).
local RET = { PALADIN_RETRIBUTION = true }
local PALADIN_SPELL = { PALADIN_PROTECTION = true, PALADIN_RETRIBUTION = true }
local HYBRID_SPELL = { PALADIN_PROTECTION = true, PALADIN_RETRIBUTION = true, SHAMAN_ENHANCEMENT = true,
  SHAMAN_ENHANCEMENT_DW = true }
local HYBRID_MANA = HYBRID_SPELL -- mana potions and runes
local MM = { HUNTER_MARKSMANSHIP = true }
-- Per-pull shares for the hybrids that drink mana: Ret and Enhancement split the cooldown as a cat does (mana 0.35,
-- Frenzy 0.2), Prot Paladin gives mana what its tank potions leave (0.3); a rune about every other pull for all.
local MELEE_MANA = { PALADIN_RETRIBUTION = true, SHAMAN_ENHANCEMENT = true, SHAMAN_ENHANCEMENT_DW = true }
local function shares(t, specs, v)
  for k in pairs(specs) do t[k] = v end
  return t
end

ns.ConsumableCatalog = {
  -- Flasks: 2 hours, stay on through death
  { id = 13510, name = "Flask of the Titans", family = "flask", stats = { Stamina = 120 }, duration = 2 * H, persists = true },
  { id = 13512, name = "Flask of Supreme Power", family = "flask", stats = { SpellPower = 150 }, duration = 2 * H, persists = true, roles = CASTER, specs = RET },
  { id = 13511, name = "Flask of Distilled Wisdom", family = "flask", stats = { Intellect = 133 }, duration = 2 * H, persists = true, roles = SPELL, specs = MM },
  { id = 274273, name = "Flask of Natural Accuracy", family = "flask", stats = { Stamina = 30, MeleeHit = 2, SpellHit = 2 }, duration = 2 * H, persists = true },
  { id = 274274, name = "Flask of Natural Aggression", family = "flask", stats = { Stamina = 30, MeleeCrit = 2, SpellCrit = 2 }, duration = 2 * H, persists = true },
  { id = 274275, name = "Flask of Natural Precision", family = "flask", stats = { Stamina = 30, Expertise = 20 }, duration = 2 * H, persists = true, roles = MELEE },
  { id = 274276, name = "Flask of Natural Swiftness", family = "flask", stats = { Stamina = 30 }, duration = 2 * H, persists = true },

  -- Agility
  { id = 13452, name = "Elixir of the Mongoose", family = "buff", stats = { Agility = 25, MeleeCrit = 2 }, duration = 30 * M },
  { id = 9187, name = "Elixir of Greater Agility", family = "buff", stats = { Agility = 25 }, duration = H },
  { id = 250328, name = "Elixir of Cunning", family = "buff", stats = { Agility = 25, Intellect = 25 }, duration = 30 * M, roles = PHYSICAL },
  { id = 10309, name = "Scroll of Agility IV", family = "buff", stats = { Agility = 17 }, duration = 30 * M },
  -- Strength
  { id = 9206, name = "Elixir of Greater Strength", family = "buff", stats = { Strength = 25 }, duration = H },
  { id = 250351, name = "Elixir of the Grizzly", family = "buff", stats = { Strength = 25, MeleeCrit = 2 }, duration = 30 * M },
  { id = 250350, name = "Elixir of Ferocity", family = "buff", stats = { Strength = 18, Agility = 18 }, duration = 30 * M },
  { id = 13453, name = "Elixir of Brute Force", family = "buff", stats = { Strength = 18, Stamina = 18 }, duration = H, roles = PHYSICAL },
  { id = 12451, name = "Juju Power", family = "buff", stats = { Strength = 30 }, duration = 30 * M, source = "juju" },
  { id = 10310, name = "Scroll of Strength IV", family = "buff", stats = { Strength = 17 }, duration = 30 * M },
  -- Attack power
  { id = 246948, name = "Distilled Firewater", family = "buff", stats = { AttackPower = 35 }, duration = 20 * M, roles = MELEE },
  { id = 12820, name = "Winterfall Firewater", family = "buff", stats = { AttackPower = 35 }, duration = 20 * M, roles = MELEE },
  { id = 12460, name = "Juju Might", family = "buff", stats = { AttackPower = 40 }, duration = 10 * M, source = "juju" },
  -- Armor, health, stamina
  { id = 13445, name = "Elixir of Greater Defense", family = "buff", stats = { Armor = 450 }, duration = H, roles = TANK },
  { id = 250329, name = "Elixir of the Phalanx", family = "buff", stats = { Armor = 500, Stamina = 40 }, claims = { "Armor", "Health" }, duration = 30 * M, roles = TANK },
  { id = 250335, name = "Elixir of Greater Fortitude", family = "buff", stats = { Stamina = 40 }, claims = { "Health" }, duration = 30 * M, roles = TANK },
  { id = 10305, name = "Scroll of Protection IV", family = "buff", stats = { Armor = 240 }, duration = 30 * M, roles = TANK },
  { id = 10307, name = "Scroll of Stamina IV", family = "buff", stats = { Stamina = 16 }, duration = 30 * M, roles = TANK },
  { id = 21151, name = "Rumsey Rum Black Label", family = "buff", stats = { Stamina = 15 }, duration = 15 * M, roles = TANK },
  -- Shadow resistance: no sim weighs it, so it's planned at 0 points like health regen (`always`). Its
  -- other half (an attacker that strikes you has a 30% chance to take +8 damage per hit for 3 min) helps
  -- the raid, which is why tanks take it (Forever tooltip, 2026-12-02).
  { id = 9088, name = "Gift of Arthas", family = "buff", stats = { ShadowResistance = 10 }, duration = 30 * M, roles = TANK, always = true },
  -- Health regen: no sim weighs it, so these are always planned at 0 points (`always`). They are elixirs
  -- on Forever (ProfPlanner names them so), not potions: no potion cooldown. Major's 20 per 5 sec for an
  -- hour is RankedBoost's (2026-11-24); the plain one's 12 per 5 sec for an hour is its Forever tooltip
  -- (2026-11-30). Major isn't in the game yet (data/Excluded.lua), so everyone gets the plain one.
  -- RankedBoost says Elixir of Wicked Regeneration shares the stat (not listed yet).
  { id = 20004, name = "Major Troll's Blood Elixir", family = "buff", stats = { Hp5 = 20 }, duration = H, always = true },
  { id = 3826, name = "Troll's Blood Elixir", family = "buff", stats = { Hp5 = 12 }, duration = H, always = true },
  -- Spell power, healing, mana. Greater Arcane Elixir raises spell damage only ("Increases spell damage by up to
  -- 35", Forever tooltip 13454, read 2026-12-09), and SimGear's SpellPower is damage and healing, so it's for
  -- casters, not healers (issue #90). Prot and Ret Paladins and Enhancement Shamans weigh spell power (#91).
  { id = 13454, name = "Greater Arcane Elixir", family = "buff", stats = { SpellPower = 35 }, duration = H, roles = CASTER, specs = HYBRID_SPELL },
  { id = 9264, name = "Elixir of Shadow Power", family = "buff", stats = { ShadowPower = 40 }, duration = 30 * M, roles = CASTER },
  { id = 250343, name = "Elixir of Nature Power", family = "buff", stats = { NaturePower = 40 }, duration = 30 * M, roles = CASTER },
  { id = 21546, name = "Elixir of Holy Power", family = "buff", stats = { HolyPower = 40 }, duration = 30 * M, roles = CASTER, specs = PALADIN_SPELL },
  { id = 17708, name = "Elixir of Frost Power", family = "buff", stats = { FrostPower = 15 }, duration = 30 * M, roles = CASTER },
  { id = 6373, name = "Elixir of Fire Power", family = "buff", stats = { FirePower = 10 }, duration = 30 * M, roles = CASTER },
  { id = 250333, name = "Greater Cleric's Elixir", family = "buff", stats = { HealingPower = 40 }, duration = 30 * M, roles = HEALER },
  { id = 250337, name = "Elixir of the Owl", family = "buff", stats = { Intellect = 25, SpellCrit = 2 }, duration = 30 * M, roles = SPELL },
  { id = 9179, name = "Elixir of Greater Intellect", family = "buff", stats = { Intellect = 25 }, duration = H, roles = SPELL },
  { id = 13447, name = "Elixir of the Sages", family = "buff", stats = { Intellect = 18, Spirit = 18 }, duration = H, roles = SPELL },
  { id = 10308, name = "Scroll of Intellect IV", family = "buff", stats = { Intellect = 16 }, duration = 30 * M, roles = SPELL },
  { id = 250348, name = "Elixir of the Whale", family = "buff", stats = { Spirit = 25, SpellCrit = 2 }, duration = 30 * M, roles = SPELL },
  -- Mana regen: SimGear's healer weights are placeholders with no Mp5 (no healing sim yet, #29), so Mageblood
  -- would score 0 and never be planned. Healers take it like Troll's Blood: always, at 0 points (issue #90).
  -- Forever tooltips (read 2026-12-09): Greater "regenerate 20 mana every 5 sec ... 30 min" (250341), plain
  -- "12 mana per 5 sec for 1 hour" (20007).
  { id = 250341, name = "Greater Mageblood Elixir", family = "buff", stats = { Mp5 = 20 }, duration = 30 * M, roles = SPELL, always = HEALER },
  { id = 20007, name = "Mageblood Elixir", family = "buff", stats = { Mp5 = 12 }, duration = H, roles = SPELL, always = HEALER },

  -- Food: one Well Fed buff, 15 minutes. Forever's foods keep Well Fed through death; Dirge's Chops (Classic) don't.
  { id = 20452, name = "Smoked Desert Dumplings", family = "food", stats = { Strength = 20 }, duration = 15 * M, persists = true },
  { id = 250072, name = "Swiftstrike Steak", family = "food", stats = { Agility = 20 }, duration = 15 * M, persists = true },
  { id = 250068, name = "Savory Turtle Stew", family = "food", stats = { Stamina = 20 }, duration = 15 * M, persists = true },
  -- Same Well Fed spell as Savory Turtle Stew (1248398, ItemEffect build 1.60.1.71139).
  { id = 250081, name = "Clam Linguine", family = "food", stats = { Stamina = 20 }, duration = 15 * M, persists = true },
  { id = 21023, name = "Dirge's Kickin' Chimaerok Chops", family = "food", stats = { Stamina = 25 }, duration = 15 * M },
  -- Spell damage only ("gain 28 Spell Damage", Forever tooltip 13933, read 2026-12-09): casters', not healers'.
  { id = 13933, name = "Lobster Stew", family = "food", stats = { SpellPower = 28 }, duration = 15 * M, persists = true, roles = CASTER, specs = RET },
  { id = 249870, name = "Sage's Tea", family = "food", stats = { HealingPower = 44 }, duration = 15 * M, persists = true, roles = HEALER },

  -- Extra food: no Well Fed, so it stacks with the food above (seen in game 2026-11-29: chili procced in
  -- Cat Form with Swiftstrike Steak up). A fire-damage proc, scored as an attack power equivalent: two procs
  -- of ~98 in 71 cat swings, ~2.7 DPS, x14 AP per DPS = ~39 AP. Rough: two procs is a tiny sample.
  -- Duration is Classic's 10 minutes, not yet timed on Forever.
  { id = 12217, name = "Dragonbreath Chili", family = "extra", stats = { AttackPower = 39 }, duration = 10 * M, roles = { melee = true, tank = true } },

  -- Weapon oils and stones: 30 minutes. Feral forms take them too: a Dense Weightstone's +8 damage raised
  -- Cat Form attack power by 112 (combat log 2026-11-29, Unyielding Maul), so damage scores per spec.
  -- Elemental Sharpening Stone's plans drop in Molten Core (data/Excluded.lua).
  { id = 12404, name = "Dense Sharpening Stone", family = "weapon", stats = {}, damage = 8, edge = "sharp", duration = 30 * M, roles = PHYSICAL },
  { id = 12643, name = "Dense Weightstone", family = "weapon", stats = {}, damage = 8, edge = "blunt", duration = 30 * M, roles = PHYSICAL },
  { id = 18262, name = "Elemental Sharpening Stone", family = "weapon", stats = { MeleeCrit = 2 }, duration = 30 * M, roles = PHYSICAL },
  -- Damage and healing, so both stats: SimGear's Score.weightOf counts the SpellPower only for a set that doesn't
  -- weigh HealingPower. Prot and Ret Paladins take it (#91). Healers take Brilliant Mana Oil instead (owner, PR
  -- #114), always planned as Mageblood is, since no healer weight values its mana.
  { id = 20749, name = "Brilliant Wizard Oil", family = "weapon", stats = { SpellPower = 36, HealingPower = 36, SpellCrit = 1 }, duration = 30 * M, roles = CASTER, specs = PALADIN_SPELL },
  { id = 20748, name = "Brilliant Mana Oil", family = "weapon", stats = { Mp5 = 15, HealingPower = 30 }, duration = 30 * M, roles = HEALER, always = HEALER },
  -- The Brilliant oils are Zandalar Tribe recipes, not in game yet (data/Excluded.lua); the vendor oils stand in, as
  -- upstream's presets do (wowsims/forever #1533). Stats are upstream's (v1.0.52): Wizard Oil 24 spell damage and
  -- healing, Lesser Mana Oil 20 healing and 10 mana per 5 sec.
  { id = 20750, name = "Wizard Oil", family = "weapon", stats = { SpellPower = 24, HealingPower = 24 }, duration = 30 * M, roles = CASTER, specs = PALADIN_SPELL },
  { id = 20747, name = "Lesser Mana Oil", family = "weapon", stats = { Mp5 = 10, HealingPower = 20 }, duration = 30 * M, roles = HEALER, always = HEALER },
  -- Rogue poisons: a poison is the weapon's temporary enchant, as a stone is, so a Rogue's hands take poisons
  -- and no stone. Forever tooltips (nether.wowhead.com/forever/tooltip/item/<id>, read 2026-12-09): Instant
  -- Poison VI "lasts for 30 minutes", 20% a strike, 91-121 Nature, 250 charges; Deadly Poison IV 30 minutes, 30% a
  -- strike, 96 over 12 sec stacking to 5, 240 charges. Counted by duration like a stone (a fast weapon could spend
  -- the charges sooner). Instant on the main hand and Deadly on the off hand: upstream wowsims' default Rogue
  -- consumables (prepped-sim's specmap, prepped-sim#19). No SimGear weight scores a poison, so they're planned at
  -- 0 points (`always`) until a sim scores them.
  { id = 8928, name = "Instant Poison VI", family = "weapon", stats = {}, duration = 30 * M, classes = { ROGUE = true }, imbue = true, always = true, hand = "main" },
  { id = 8985, name = "Deadly Poison IV", family = "weapon", stats = {}, duration = 30 * M, classes = { ROGUE = true }, imbue = true, always = true, hand = "off" },

  -- Potions: stock only (one shared 2-minute cooldown, Forever item category 4), counted per prog pull,
  -- never reminded. Shares: a mana user drinks on most pulls that last; a tank splits the cooldown between
  -- rage (openers), healing and Stoneshield; melee spend what's left on Frenzy (cat less: it shifts on
  -- mana); everyone keeps Free Action for the fights that root or stun. Greater Stoneshield (item
  -- category 4) and Major Frenzy (spell category 4, 2 min) share the cooldown: Forever client tables,
  -- build 1.60.1.71139, read 2026-12-02. Major Frenzy is Forever's own: +80 attack power for 30 sec.
  { id = 13446, name = "Major Healing Potion", family = "potion", stats = {}, perPull = 0.3, roles = { melee = true, tank = true, ranged = true, feral = true } },
  -- Paladins and Enhancement Shamans (`specs`) cast on mana; a share by spec beats the role's (forSpec).
  { id = 13444, name = "Major Mana Potion", family = "potion", stats = {}, perPull = shares({ default = 0.8, PALADIN_PROTECTION = 0.3 }, MELEE_MANA, 0.35), roles = SPELL, specs = HYBRID_MANA },
  { id = 5634, name = "Free Action Potion", family = "potion", stats = {}, perPull = 0.15 },
  { id = 13442, name = "Mighty Rage Potion", family = "potion", stats = {}, perPull = 0.3, roles = { tank = true }, classes = { WARRIOR = true, DRUID = true } },
  { id = 13455, name = "Greater Stoneshield Potion", family = "potion", stats = {}, perPull = 0.25, roles = TANK },
  { id = 250943, name = "Major Frenzy Potion", family = "potion", stats = {}, perPull = shares({ default = 0.55, feral = 0.2 }, MELEE_MANA, 0.2), roles = { melee = true } },
  -- Runes: their own 2-minute cooldown (item category 1153), shared by both, so a mana user takes one
  -- beside a potion. Each costs 600-1000 health.
  { id = 12662, name = "Demonic Rune", family = "potion", pool = "rune", poolLabel = "Demonic or Dark Rune", stats = {}, perPull = shares({ default = 0.8 }, HYBRID_MANA, 0.5), roles = SPELL, specs = HYBRID_MANA },
  { id = 20520, name = "Dark Rune", family = "potion", pool = "rune", stats = {}, perPull = shares({ default = 0.8 }, HYBRID_MANA, 0.5), roles = SPELL, specs = HYBRID_MANA },
}

-- Each spec's role. A spec name some classes share (PROTECTION, HOLY, RESTORATION) gets one role; an
-- entry's `classes` splits them where it matters (Mighty Rage Potion: rage classes only). Cat takes the melee items plus a mana potion for shifting; bear takes the tank items.
ns.ConsumableRoles = {
  FERAL_CAT = "feral", FERAL_BEAR = "bear", BALANCE = "caster", RESTORATION = "healer",
  BEAST_MASTERY = "ranged", MARKSMANSHIP = "ranged", SURVIVAL = "ranged", SURVIVAL_MELEE = "melee",
  ARCANE = "caster", FIRE = "caster", FROST = "caster",
  HOLY = "healer", PROTECTION = "tank", RETRIBUTION = "melee",
  DISCIPLINE = "healer", SHADOW = "caster", SMITE = "caster",
  ASSASSINATION = "melee", COMBAT = "melee", SUBTLETY = "melee",
  ELEMENTAL = "caster", ENHANCEMENT = "melee", ENHANCEMENT_DW = "melee",
  AFFLICTION = "caster", DEMONOLOGY = "caster", DESTRUCTION = "caster",
  ARMS = "melee", FURY = "melee",
}
-- A school SimGear has no stat for, scored as spell power for a spec whose damage is that school.
-- Elemental: Lightning Bolt and Chain Lightning are nature. Balance isn't listed: Starfire is arcane.
ns.ConsumableStatAs = { ELEMENTAL = { NaturePower = "SpellPower" } }
-- Specs whose own weapon imbue fills the temporary-enchant slot a stone or oil would take, so no weapon buff is
-- planned for either hand: Enhancement's Windfury Weapon (prepped-sim's Enhancement profile uses it). A shaman imbue
-- replaces a stone in Classic; on Forever that's not checked in game yet, so this keeps the plan from asking for
-- stones the imbue would wipe.
ns.ConsumableNoWeapon = { ENHANCEMENT = "Windfury Weapon", ENHANCEMENT_DW = "Windfury Weapon" }
-- A role that takes another role's items as well.
ns.ConsumableRoleAlso = { feral = "melee", bear = "tank" }
-- A weapon's edge by item subclass: sharpening stones go on sharp weapons, weightstones on blunt ones.
-- Fist weapons (13) aren't listed: which stone they take isn't checked, so both are offered.
ns.WeaponEdge = { [0] = "sharp", [1] = "sharp", [4] = "blunt", [5] = "blunt", [6] = "sharp", [7] = "sharp",
  [8] = "sharp", [10] = "blunt", [15] = "sharp" }
-- Extra potions for a role beyond the catalog's own roles, as per-pull shares (feral shifts on mana;
-- hunters shoot on it): a rune about every other pull, and a mana potion as often as the cooldown allows
-- (cat leaves a share for Major Frenzy).
ns.ConsumableExtraPotions = {
  feral = { [13444] = 0.35, [12662] = 0.5, [20520] = 0.5 },
  ranged = { [13444] = 0.5, [12662] = 0.5, [20520] = 0.5 },
}

-- Untested on Forever: whether two buffs' crit both count (Mongoose with Grizzly). Until tested,
-- shared crit is a conflict; set to true once confirmed.
ns.ConsumableRules = { critStacks = false }

-- Class buffs the raid is assumed to cast (Consumables.plan's classBuffs) that clash with consumables,
-- tested in game 2026-12-02. Arcane Intellect doesn't stack with Intellect elixirs or scrolls, so it takes
-- the stat; Power Word: Fortitude doesn't stack with Scroll of Stamina but does with elixirs, so it blocks
-- only the scroll (`blocks`). Values are Forever's top ranks from Wowhead Forever tooltips: Arcane
-- Intellect 10157 / Arcane Brilliance 23028 (+31), Power Word: Fortitude 10938 / Prayer of Fortitude 21564
-- (+70, Classic's was 54). Divine Spirit stacks with elixirs, and there's no Scroll of Spirit here to
-- clash with. Not listed (stack in Classic, untested here): Mark of the Wild, Blessings, Battle Shout.
ns.ClassBuffs = {
  { id = "intellect", name = "Arcane Intellect", class = "mage", stats = { Intellect = 31 } },
  { id = "fortitude", name = "Power Word: Fortitude", class = "priest", stats = { Stamina = 70 }, blocks = { 10307 } },
}
