-- Item effects SimGear doesn't value, for the specs it has no simmed value for (bear has none).
-- Used only where SimGear gives no effect for the item and spec: its own simmed values win.
--   ap     attack power equivalent per spec, turned into points by that spec's AttackPower weight
--   stats  extra stats for every spec (an on-use effect as its average); drop: listed stats that don't count
--   forStat  the stat ap stands for: with the spec's run measured (Worth.effects), ap yields once the item lists it
-- Values from Raid Ready, calibrated to MythicSim's trinket boards (cat 20 Nov, bear 22 Nov 2026):
-- sim DPS gain / DPS per AP, minus what the item's plain stats already score.
local _, ns = ...
ns.EffectOverrides = {
  [11815] = { ap = { FERAL_CAT = 14, FERAL_BEAR = 24 } }, -- Hand of Justice: extra-attack proc
  [22321] = { ap = { FERAL_CAT = 34, FERAL_BEAR = 77 } }, -- Heart of Wyrmthalak: fire proc (bear: threat)
  -- Adaptive Combat Assistant: +1.1% expertise, a stat SimGear doesn't have. MythicSim's
  -- November weights put 1% expertise at 77.15 AP for bear and 18.3 AP for cat.
  [272437] = { ap = { FERAL_CAT = 20.1, FERAL_BEAR = 84.9 }, forStat = "Expertise" },
  -- Blackhand's Breadth: its on-use +5% crit for 20 s every 5 min, as its 0.33% average. Its +1% crit
  -- is in SimGear's item stats from 0.19 (it listed none before, and this said 1.33).
  [13965] = { stats = { MeleeCrit = 0.33 } },
  -- Vigilance Charm: on-use +20% dodge for 20 s or 3 dodges, every 6 min, counted as ~0.5% dodge.
  [18370] = { stats = { Dodge = 0.5 } },
  -- The feral idols. SimGear lists no stats or sims for idols, so both scored 0 and the first in its
  -- list won for both forms. No sim prices them: these are Prepped's estimates, sized as cheaper
  -- core abilities (Claw and Rake -2 energy; Maul and Swipe -2 rage), each only in its own form.
  [22397] = { ap = { FERAL_CAT = 20 } }, -- Idol of Ferocity
  [23198] = { ap = { FERAL_BEAR = 30 } }, -- Idol of Brutality
  -- Two more cat idols, from wowsims v1.0.75 (2026-12-21, 3 min, 20,000 iterations, a level 63 boss that isn't a Demon):
  -- +22.4 and +17.1 DPS over an empty relic slot, against Ferocity's +5.7, at Ferocity's AP per DPS. At 0 points they
  -- read "~0%" of BiS and fell behind the items the sim's search starts from.
  [278969] = { ap = { FERAL_CAT = 79 } }, -- Idol of Primal Attraction (Ravus and Darlissa): Shred extends Rake
  [220606] = { ap = { FERAL_CAT = 60 } }, -- Idol of the Dream (Enchanting): Rip lasts 2 s longer
  -- Restoration's idols, as healing power: Prepped's estimates, assuming a 1,000-point Regrowth and
  -- Swiftmend and about 0.4 healing per second per point of healing power. Idol of Synthesis (Pix
  -- Xizzix): ~2 heal-over-time effects take ~2 s off each Swiftmend's cooldown, ~10 more healing
  -- per second. Idol of Rejuvenation (Mor Grayhoof): 5% more Regrowth every ~10 s, ~5.
  [22398] = { specStats = { RESTORATION = { HealingPower = 12 } } }, -- Idol of Rejuvenation
  [272429] = { specStats = { RESTORATION = { HealingPower = 25 } } }, -- Idol of Synthesis
}

-- Shaman totems (issue #16). SimGear lists no stats or sims for totems, so every one scored 0 and the Relic
-- slot's BiS was the tie-break's pick. These are Prepped's estimates, not sims of the totem in Prepped's own data.
-- Effects: the Forever tooltip texts that wowsims/forever v1.0.30 (the engine prepped-sim pins) quotes in
-- sim/shaman/items.go, item_totems.go and the generated stat_bonus_procs list.
-- Model, for the damage specs: the effect on the spells it touches, times those spells' share of the spec's damage,
-- times the reference DPS; then into the spec's own weights (SimGear's are DPS per point). Shares and reference DPS
-- are from a wowsims Forever v1.0.30 run of SimGear's reference builds (TestElemental and TestEnhancement defaults,
-- full buffs, one level-63 target, 180 s, 3,000 iterations, 2026-12-07), each rounded down:
--   Elemental, 897 DPS: Lightning Bolt 57% (66% with overloads), Chain Lightning 19%, Flame Shock (the only shock
--     it casts) 10%.
--   Enhancement (two-hander, Windfury), 1,019 DPS: Lightning Bolt 13%, Earth Shock + Flame Shock 20%.
-- A flat "+X damage" to spells counts as X x their share in spell power, as the issue's model asks (this sits below
-- what the same run measured for the totem: 18.7 DPS for Elemental, 4.4 for Enhancement). Enhancement's weights have
-- no spell crit: a Lightning Bolt crit counts as half a bolt's damage again. Where no share model fits (a
-- longer Flame Shock, a Maelstrom Weapon proc), the value is the gain that run measured with the totem against an
-- empty relic slot, rounded down to whole DPS; gains under 1 DPS are within its noise (two mana totems measured
-- -0.3 and -0.4), so they count as 0.
-- The dungeon variants and dual-wield Enhancement take the same stat equivalents, but for Totem of the Maelstrom,
-- measured per variant (below).
-- Restoration has no sim: as the druid idols, about 400 healing per second while healing and 0.4 per point of
-- healing power; Lesser Healing Wave 30% of the healing, a heal crit worth half a heal; a 4-minute fight spending
-- 6,000 mana, Healing Wave 40% of it; Spirit regeneration 15 mana per second outside the five-second rule, casting
-- 60% of the fight; 1 Intellect = 15 mana.
-- No Shaman spec gains from Totem of Sustaining (+1 Water Shield charge: charges are spent when you're hit), Totem of
-- Ancestral Protection (Grounding Totem cooldown) or Totem of Charged Flames (-5 mana on two spells: no measurable
-- gain), so they stay 0. Totem of Tides and Firestorm Totem aren't candidates (no source in SimGear's data).
local function forSpecs(specs, stats)
  local out = {}
  for _, spec in ipairs(specs) do out[spec] = stats end
  return out
end
local ELE = { "ELEMENTAL", "ELEMENTAL_DUNGEON" }
local ENH = { "ENHANCEMENT", "ENHANCEMENT_DUNGEON", "ENHANCEMENT_DW", "ENHANCEMENT_DW_DUNGEON" }
local function merge(a, b)
  local out = {}
  for k, v in pairs(a) do out[k] = v end
  for k, v in pairs(b) do out[k] = v end
  return out
end
-- Totem of the Storm (classic, 23199): +33 damage to Lightning Bolt, Chain Lightning and their overloads.
-- Elemental 33 x 85% = 28 spell power; Enhancement 33 x 13% (no Chain Lightning) = 4.3.
ns.EffectOverrides[23199] = { specStats = merge(forSpecs(ELE, { SpellPower = 28 }), forSpecs(ENH, { SpellPower = 4.3 })) }
-- Burning Totem: Flame Shock lasts 3 sec longer. Elemental measured +5.9 DPS: 5 DPS / 0.496 = 10 spell power.
-- Enhancement measured +0.6: 0.
ns.EffectOverrides[272433] = { specStats = forSpecs(ELE, { SpellPower = 10 }) }
-- Totem of Thunder: +1% crit on Lightning Bolt. Elemental: 1% x 57% (bolts, without overloads), counted as 0.55%
-- spell crit.
-- Enhancement: 1% x 13% x 1,019 DPS x 0.5 = 0.66 DPS = 3 attack power (0.196 per AP).
ns.EffectOverrides[228176] = { specStats = forSpecs(ELE, { SpellCrit = 0.55 }), ap = forSpecs(ENH, 3) }
-- Totem of Rage: +2% damage on Shock spells. Elemental: 2% x 10% x 897 DPS = 1.8 DPS = 3.5 spell power.
-- Enhancement: 2% x 20% x 1,019 DPS = 4.1 DPS = 20 attack power.
ns.EffectOverrides[22395] = { specStats = forSpecs(ELE, { SpellPower = 3.5 }), ap = forSpecs(ENH, 20) }
-- Totem of the Maelstrom (272432; SimGear names it Totem of the Storm, ns.ForeverNames below): Lightning Bolt can
-- also trigger Maelstrom Weapon, at half the chance, priced on the main hand's speed (wowsims v1.0.30
-- item_totems.go). Enhancement only (the talent). The rotation casts Lightning Bolt at 5 stacks, so the gain is the
-- extra bolts the procs bring; a slower main hand brings more (two-handers, 10,000 iterations each: 2.7 s ~4.9 DPS,
-- 3.6 s ~6.7, 3.8 s ~7.2, 4.0 s ~8.2), and race and talents don't change it. Measured per variant (issue #32) with
-- wowsims v1.0.30 on the Default build, Windfury, against an empty relic slot; each value is the gain over the DPS
-- that +100 attack power adds in the same run (0.195-0.201 for every two-hander), rounded down to whole attack power.
-- A single run's gain is noisy: the totem's rolls shift every later random roll, so melee damage moves by up to
-- +-0.9 DPS at 10,000 iterations, and 3,000 iterations aren't enough (#28's +6.4 and a later +8.1 were both noise
-- around ~8 and ~6.6). wowsims seeds iteration i with RandomSeed + i, so nearby seeds repeat the same iterations:
-- only seeds 1,000,000 apart count as independent runs.
--   two-hander: SimGear's reference weapon, The Unstoppable Force (3.6 s), also Prepped's two-hander BiS with PvP
--     gear filtered; one level-63 target, 180 s, full buffs: +6.6 DPS (mean of 4 independent 10,000-iteration runs,
--     Dwarf and Orc) at 0.201 DPS per AP = 33.
--   dual wield: Persuader (2.8 s) and Frostbite (2.7 s), Windfury on the main hand only. wowsims has Enhancement
--     swing the main hand alone, so the run swung the off hand too (a one-line change, scratch only): +5.7 DPS at
--     0.196 = 29 (3,000 iterations: within about +-1.5 DPS).
--   dungeon (each variant's weapons): SimGear's dungeon mix, packs of 4, 5 and 7 level-62 humanoids for 19 s each,
--     solo (no buffs, debuffs or consumables), 24,000 iterations a pack, the Default build's rotation: two-hander
--     +2.0 DPS at 0.162 = 12; dual wield +1.9 at 0.167 = 11. The same runs measured Totem of Rage at +2.3 DPS
--     (14 AP), so in a dungeon Rage is the better totem.
ns.EffectOverrides[272432] = { ap = { ENHANCEMENT = 33, ENHANCEMENT_DW = 29, ENHANCEMENT_DUNGEON = 12,
  ENHANCEMENT_DW_DUNGEON = 11 } }
-- Totem of Urgency: +4% crit on Lesser Healing Wave: 4% x 0.5 x 30% = 0.6% more healing, 2.4 per second = 6
-- healing power. Never a Pre-raid target (data/Excluded.lua: a raid reagent), but valued for a player's own pick.
ns.EffectOverrides[279249] = { specStats = { RESTORATION = { HealingPower = 6 } } }
-- Polished Driftwood Icon: 8% of mana regeneration continues while casting: 8% x 15 x 144 s = 173 mana a fight =
-- 11 Intellect. (Elemental measured -0.4 DPS: its mana lasts the fight anyway.)
ns.EffectOverrides[249398] = { specStats = { RESTORATION = { Intellect = 11 } } }
-- Tidal Totem: Healing Wave costs 5% less: 5% x 40% x 6,000 = 120 mana a fight = 8 Intellect.
ns.EffectOverrides[272431] = { specStats = { RESTORATION = { Intellect = 8 } } }

-- Paladin librams (issue #94), the way the totems are done. SimGear lists no stats or sims for librams, so for Holy
-- and Protection (no sim rankings) every one scored 0 and the Relic slot's BiS was the tie-break's pick, Libram of
-- Truth. These are Prepped's estimates, not sims. Retribution is sim-ranked: prepped-sim picks its libram.
-- Effects: the Forever tooltip texts wowsims/forever v1.0.30 quotes in sim/paladin/item_librams.go; for the three
-- it has no code for, the Forever spell texts in its generated sim/common/forever/stat_bonus_procs_auto_gen.go
-- (spells 27850, 27848 and 1302540, the item effects db.json lists for 22400, 22401 and 23201). Forever changed
-- those three: Libram of Truth no longer adds Devotion Aura armor, and Libram of Divinity no longer adds Flash
-- of Light healing.
--   Libram of Truth (22400): Purify and Cleanse cost 10% less mana.
--   Libram of Hope (22401): Seal spells last 4 sec longer.
--   Libram of Divinity (23201): Judgement heals all nearby party members for 25.
--   Libram of Fervor (23203): +48 attack power on Seal of the Crusader, +33 to Judgement of the Crusader.
--   Libram of Holy Alacrity (228175): Holy Shock makes the next Holy Light within 10 sec 0.2 sec faster to cast.
--   Tenets of the Silver Hand (249397): 1% more damage against Undead.
--   Libram of Invocation (249442): Seals cost 5% less mana.
--   Sentinel's Libram (272434): Swift Judgement's cooldown is 10 sec shorter.
--   Libram of Law (272435): Judgement does 4% more damage.
--   Libram of Economy (272436): Holy Light costs 5% less mana.
--   Steadfast Libram (279247): 30% more shield block value while Holy Shield is active.
--   Libram of Infusion (279248): Holy Shock has 6% more crit chance.
-- Holy: SimGear's Holy weights are placeholders (healing power 1, Intellect 0.5), so the model is Restoration's
-- above: about 400 healing per second while healing, 0.4 per point of healing power, casting 60% of the fight, a
-- 4-minute fight spending 6,000 mana, 1 Intellect = 15 mana, a heal crit worth half a heal. Holy Shock (10 sec
-- cooldown in Forever's spell data) is assumed cast every 15 sec, healing ~600; Holy Light takes 70% of the mana;
-- Holy judges about once a minute.
-- Protection: SimGear's level-60 weights are threat per second (828 TPS reference) plus damage taken, 0.134 per
-- attack power. Judgement and Swift Judgement are assumed 12% of Protection's threat. The prepped-sim Retribution
-- run (wowsims v1.0.30, 2026-12-08) measured Libram of Law at +3.3 DPS over an empty relic slot, so its judgements
-- are ~10% of its damage. Protection's holy damage carries Righteous Fury, so its share of threat is a little
-- higher. The APL judges every 10 sec (Judgement's cooldown) and Swift Judgement every 60 sec.
-- No Holy or Protection value: Truth (Cleanse costs too little to matter), Hope and Invocation (seal upkeep: a few
-- recasts' mana; Protection's weights don't count mana at all), Fervor (Protection opens with Seal of the Crusader
-- but then keeps Seal of Fury up, so Judgement of the Crusader only lasts the first seconds), Tenets (the Pre-raid
-- targets aren't undead).
local HOLY, PROT = "HOLY", "PROTECTION"
-- Libram of Holy Alacrity: 0.2 sec more casting per Holy Shock, at 400 healing per second = 80 healing each 15 sec,
-- 60% of it wanted = 3.2 healing per second = 8 healing power.
ns.EffectOverrides[228175] = { specStats = { [HOLY] = { HealingPower = 8 } } }
-- Libram of Economy: 5% x 70% x 6,000 = 210 mana a fight = 14 Intellect.
ns.EffectOverrides[272436] = { specStats = { [HOLY] = { Intellect = 14 } } }
-- Libram of Infusion: 6% x Holy Shock's ~40 healing per second x half a heal = 1.2 per second = 3 healing power.
-- Never a Pre-raid target (data/Excluded.lua: a raid reagent), but valued for a player's own pick.
ns.EffectOverrides[279248] = { specStats = { [HOLY] = { HealingPower = 3 } } }
-- Libram of Divinity: 25 healing x 5 party members a Judgement, half of it overhealing.
--   Holy, a Judgement a minute: ~1 healing per second = 2 healing power.
--   Protection, 7 Judgements a minute (Swift Judgement counted): 14.6 healing per second, 75% of it overhealing (the
--   party is mostly full) = 3.6, at half threat per point of healing = 1.8 TPS = 13 attack power.
ns.EffectOverrides[23201] = { specStats = { [HOLY] = { HealingPower = 2 } }, ap = { [PROT] = 13 } }
-- Libram of Law: 4% x 12% x 828 TPS = 4.0 TPS = 29 attack power.
ns.EffectOverrides[272435] = { ap = { [PROT] = 29 } }
-- Sentinel's Libram: Swift Judgement every 50 sec instead of 60, 20% more of them. It is 1 of 7 Judgements a minute,
-- 12% / 7 = 1.7% of threat; 20% of that x 828 TPS = 2.8 TPS = 21 attack power.
ns.EffectOverrides[272434] = { ap = { [PROT] = 21 } }
-- Steadfast Libram: Holy Shield is kept up (the APL casts it on cooldown), so about +25 block value on a ~85-point
-- shield and Strength block. Never a Pre-raid target (a raid reagent), but valued for a player's own pick.
ns.EffectOverrides[279247] = { specStats = { [PROT] = { BlockValue = 25 } } }

-- Forever's tier 0.5 sets are the classic sets under new IDs, keeping the classic 2-piece (+8 all
-- resistances) and 4-piece (a proc) word for word, so they borrow SimGear's sims of the classic
-- set's same bonuses: { [Forever set] = { [pieces] = { set = SimGear set, n = pieces } } }. Texts
-- compared 2026-11-23 (harvested tooltips vs SimGear's extras); only bonuses SimGear sims get a value.
local function classic(id) return { [2] = { set = id, n = 2 }, [4] = { set = id, n = 4 } } end
ns.SetBonusSameAs = {
  [1667] = classic(513), -- Feralheart Raiment
  [1669] = classic(515), -- Beastmaster Armor
  [1671] = classic(517), -- Sorcerer's Regalia
  [1673] = classic(516), -- Soulforge Armor
  [1675] = classic(514), -- Vestments of the Virtuous
  [1676] = classic(512), -- Darkmantle Armor
  [1679] = classic(519), -- The Five Thunders
  [1681] = classic(518), -- Deathmist Raiment
  [1778] = classic(511), -- Battlegear of Heroism
}

-- Set bonus sims Prepped doesn't trust, valued by hand instead: { [SimGear set] = { [pieces] = { ap =
-- { [spec] = attack power equivalent } } } }, turned into points by the spec's AttackPower weight.
ns.SetBonusOverrides = {
  -- Stormshroud Armor 3-piece (3% chance on melee hit to restore 18 energy): SimGear sims it at ~44
  -- points for cat (~200 AP), the same as wowsims; Raid Ready's estimate (2026-11-20) is 80-100 AP,
  -- below the ~140 AP where three Stormshroud pieces pay. Unverified in game, so the estimate stands.
  [142] = { [3] = { ap = { FERAL_CAT = 90 } } },
}

-- Forms that turn flat weapon damage into attack power: { [spec] = AP per point of weapon damage }
-- (Effects.formEnchants for Impact and Striking, Consumables.forSpec for stones). Combat log
-- 2026-11-29: a Dense Weightstone (+8 damage) on Unyielding Maul raised Cat Form AP 1467 -> 1579, +112,
-- 14 per point, and white hits rose to match. SimGear's sims have the paw swing the weapon's damage
-- instead. Weapon DPS itself is ~14 AP per DPS (swaps 18 and 20 Nov; Bonecrusher vs Maul 29 Nov fits),
-- so flat damage counts more than its DPS would. Measured in cat only; bear is assumed the same.
ns.FormWeaponDamage = { FERAL_CAT = 14, FERAL_BEAR = 14 }

-- Area damage SimGear doesn't value: { [item] = { dps = average damage per second on each enemy it
-- reaches } }. Counted on your target only, or on AREA_TARGETS enemies for a setup with AoE on (a
-- dungeon pack), at AREA_AP AP per DPS: a form's ~14 AP per DPS. In a form the same threat modifiers
-- apply to the item's damage and to the AP it stands for, so this holds for threat as well. Forever's
-- tooltips (seen in game 2026-11-29; both differ from classic). Prepped's estimates, not sims:
--   Seeping Willow: chance on hit, 56 Nature every 2 s for 10 s to all enemies within 8 yards of you
--     (28 DPS each while up). Proc rate unknown: assumed 1 per minute, so ~15% uptime, 4.3 DPS.
--   Chained Essence of Eranikus: use, a 6-yard cloud, 154 Nature every 2 s for 20 s (double to
--     trolls), 10 min cooldown: 1540 per enemy per 10 min, 2.6 DPS averaged.
ns.AreaEffects = {
  [12969] = { dps = 4.3 }, -- Seeping Willow
  [10455] = { dps = 2.6 }, -- Chained Essence of Eranikus
}
ns.AREA_TARGETS = 4
ns.AREA_AP = { FERAL_CAT = 14, FERAL_BEAR = 14 }

-- Forever's names for items SimGear calls something else, for items no harvest covers (a harvested record's name,
-- the game's own, wins over these): { [item] = name }. Every view reads the name from Prepped's item table
-- (Core.withForeverItems), so BiS, tooltips, the pick menu and to-dos all follow. Checked 2026-12-07 against the
-- names in wowsims/forever v1.0.30's item database: of the ~6,800 items SimGear and it share, only 272432 differs.
ns.ForeverNames = {
  [272432] = "Totem of the Maelstrom", -- SimGear: "Totem of the Storm", the classic 23199's name (issue #30)
}
