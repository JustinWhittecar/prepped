# Changelog

All notable changes to Prepped. Versions follow the release tags (`v0.1.0-beta` → `## [0.1.0-beta]`).

## [Unreleased]

## [0.18.21-beta] - 2026-12-28

### Changed

- Updated gear rankings for every spec from new sims. Melee Survival Hunter now dual-wields.

## [0.18.20-beta] - 2026-12-26

### Changed

- **Feral bear:** hit now counts in the gear rankings, for bosses where a missed taunt kills someone. Each 1% hit is worth about 1% less damage taken, until taunts can't miss.

## [0.18.19-beta] - 2026-12-24

### Removed

- **Enhancement Shaman:** dual wield is no longer supported, because the sims have no dual-wield build. Prepped treats every Enhancement Shaman as two-handed.

## [0.18.18-beta] - 2026-12-24

### Changed

- **Set bonuses, trinkets, procs and enchants** are now valued by wowsims for 17 damage specs. Default BiS picks stay the same; AoE setups and "~%" estimates move.
- Tanks, healers, Retribution, Arcane, Fire, Shadow and Smite keep their current values.

## [0.18.17-beta] - 2026-12-24

### Removed

- The MythicSim and Sixtysim stat weight presets (Feral cat and bear). Anything using one is back on the default; Custom weights are kept.

## [0.18.16-beta] - 2026-12-24

### Fixed

- Tanks: Winterfall Firewater, Dragonbreath Chili and weapon stones are recommended again. Only a better buff they conflict with replaces them.
- The "% of BiS" hover text no longer credits SimGear for estimates.

## [0.18.15-beta] - 2026-12-24

### Changed

- **New stat weights from wowsims** for 20 specs, so "~%" estimates on items that weren't simmed move. Default BiS picks stay the same.
- Retribution, Arcane, Fire, Shadow, Smite and healers keep their current weights.
- Recommended consumables change for most specs. Tanks now favor Stamina: Savory Turtle Stew and Elixir of Brute Force.

## [0.18.14-beta] - 2026-12-24

### Fixed

- Protection Paladin: no longer recommends Dirge's Kickin' Chimaerok Chops, which can't be made on Forever yet.

## [0.18.13-beta] - 2026-12-24

### Changed

- **New tank rankings** for Feral Druid, Protection Warrior and Protection Paladin, simmed with the corrected item data.
- Tanks: an item that beats its BiS now becomes the BiS, and fewer items read "≈ BiS".
- With PvP items allowed, tanks' best sets can include the Premier gear.

## [0.18.12-beta] - 2026-12-23

### Fixed

- Premier PvP gear only your own faction can get is suggested. Half of it was offered to both sides.
- Items nobody can get yet, like Band of the Cultist, no longer read "World drop or Auction House" or count as upgrades.

## [0.18.11-beta] - 2026-12-23

### Changed

- **Item data now comes from wowsims/forever.** SimGear Forever is no longer needed.
- Classic PvP rank gear isn't in the game yet, so it's no longer offered. The Premier sets are.
- Some items' stats and sources are corrected, so a few BiS picks change, mostly Horde trinkets.
- Text: sims are measured from real boss kills, not only UBRS.

### Fixed

- Quest rewards only the other faction can get are no longer suggested, like Nature's Cull for Alliance bears.

## [0.18.10-beta] - 2026-12-23

### Added

- **Filters per setup.** On the options' Gear tab, pick an equipment set under **Filters for** and untick **Use the All sets
  filters** to give it its own Leave out of BiS and Raid loot choices, so one set can count Onyxia's loot while another
  stays pre-raid.

## [0.18.9-beta] - 2026-12-23

### Changed

- New sim rankings for every spec, from wowsims v1.0.128.
- Far fewer items beat their own BiS: the sim now tries the items it ranks in the best set, and keeps the ones that win.
- Tanks: finer comparisons, so fewer items read "≈ BiS".
- With raid loot ticked, hiding reputation or Darkmoon items now has its own simmed best set.

## [0.18.8-beta] - 2026-12-22

### Changed

- Right-click item menu: items the sim calls a tie show the gap it measured, like "≈ BiS, -0.3%".

## [0.18.7-beta] - 2026-12-22

### Added

- Upgrade arrows in EllesmereUI's bags and bank.

## [0.18.6-beta] - 2026-12-21

### Added

- **Choose your own enchant.** Right-click a slot on the character sheet and open **Enchant**, or right-click an enchant on
  the to-do list. Your choice becomes the slot's target. Also `/prep pick <slot> enchant <name>`.

## [0.18.5-beta] - 2026-12-21

### Changed

- DPS specs: items the sim didn't rank are estimated from their slot's own ranked items, and never read above a ranked item
  they don't beat on any stat. BiS picks don't change; the ~% of unranked items does, most of all for casters.

## [0.18.4-beta] - 2026-12-21

### Fixed

- Tier 0.5: BiS can mix pieces from different reward packs of one hand-in quest, since Deliana and Mokvar sell the rest.
  Changes Enhancement and Elemental Shaman picks.
- Assassination: only daggers in the off hand too, since Mutilate needs one in each hand.
- Relics the sim didn't rank no longer read "above BiS", and the BiS relic comes first among ties.

## [0.18.3-beta] - 2026-12-21

### Added

- 78 missing raid drops: everything from Ravus and Darlissa, Del'lynar Songwood, Sonya Darkhallow and Umbrinoth in the
  Barrow Deeps, plus some from Nythus, the Council of Thorns, the Wild King and Onyxia. Tier 1 gloves and legs now name
  their bosses.
- The Head of Onyxia rewards (Dragonslayer's Signet, Onyxia Tooth Pendant, Onyxia Blood Talisman), under Onyxia's Lair.
- The new items are estimated from stat weights (marked ~) until this week's sim rerun ranks them.

### Fixed

- Quel'Serrar no longer counts as pre-raid gear: forging it needs Onyxia, so it's under Onyxia's Lair.
- Tanks and healers: an item the sim didn't rank no longer shows as an upgrade over a ranked item with better stats, such
  as Drakefire Amulet over Horn of Ve'han.
- Feral cat: Idol of Primal Attraction and Idol of the Dream no longer read as worth nothing.

## [0.18.2-beta] - 2026-12-21

### Changed

- Tank gear (Feral bear, Protection Warrior, Protection Paladin) is now ranked against Umbrinoth, wowsims' default
  tank fight, instead of a model of the UBRS bosses. Your raid's usual debuffs and Fire Resistance Aura are on.
  Many picks change. For bears in pre-raid gear, for example, Sentinel's Leather Pants and Highlander's Leather Boots
  now edge out the Feralheart pieces, and Heart of Wyrmthalak joins Adaptive Combat Assistant as a trinket.
- A tank's gear must still make enough threat to stay ahead of your top DPS: 932 threat per second, measured from
  public Umbrinoth kills since the December 16 hotfixes (was 589, from UBRS).

## [0.18.1-beta] - 2026-12-20

### Changed

- Enchants the sim can't tell apart (they differ by less than 0.05% of your DPS) share the to-do, e.g. "Agility or
  Strength on neck", and wearing any of them counts as done. Before, the to-do flipped between them from one sim
  rerun to the next.

## [0.18.0-beta] - 2026-12-20

### Added

- Tier 1: every class's raid and crafted Tier 1 pieces are in BiS, the pick menu and the sim's raid case. A token
  piece shows under the boss that drops its token.
- 84 more Hyjal Summit and Barrow Deeps drops that Wowhead's loot lists were missing.
- Holy Paladin gear is ranked by the sim (raid healing) instead of weights.
- The four Natural flasks (Accuracy, Aggression, Precision, Swiftness) are in the consumable plan. Their 2% bonus
  only works in Mount Hyjal, Hyjal Summit and the Barrow Deeps. Accuracy's hit counts only up to your spec's hit cap.

### Changed

- Sim rankings rerun for every spec on wowsims **v1.0.104** (was v1.0.37), so the raid case now sees the 12-14 raid
  item level raise and the 12-16 hotfixes. Example: Vest of the Lightless Sky (now +1% hit, +1.5% crit) replaces
  Timbermaw Tunic as the Feral cat raid chest.
- Raid item stats follow the 12-14 raid item level raise and the 12-16 hotfixes (Tier 1 heads ilvl 70, chests 72).
- Item data and weights follow SimGear Forever **0.24.0** (was 0.19.3). Random-suffix items that come in more than
  one size now score at their smallest size instead of the average, so some of them rank a little lower. Haste on
  items now counts in the sim. Sentinel's Libram now scores above Libram of Law for Protection, and Totem of the
  Storm edges Totem of Rage for Enhancement.
- Consumables: Brilliant Wizard Oil, Brilliant Mana Oil and Mageblood Elixir are no longer planned. They come from
  the Zandalar Tribe, which isn't in the game yet. Casters and Protection/Retribution Paladins get Wizard Oil instead,
  and healers get Lesser Mana Oil.

## [0.17.0-beta] - 2026-12-12

### Changed

- Hit past your spec's hit cap no longer counts as if it were under it. BiS, Equip best, Prep %, gear to-dos,
  tooltips and the pick menu use the sim's hit caps (upstream wowsims), so hit-heavy pieces score lower once you're
  capped. Shows once the sims are rerun.
- Raid items get the sim's own value when the raid case ranks them, instead of an estimate from weights. Also
  shows once the sims are rerun.

### Fixed

- The sim's DPS-per-point estimate scores two-handers and main hand + off hand pairs as whole setups. Fury and Fire
  "% of BiS" figures for items the sim doesn't rank move the most.
- To-dos that would gain +0.0% are hidden.
- Tier 0.5: hand-in quests now read done from Forever's own quests, and the old classic tier 0.5 pieces (which
  Forever doesn't give) no longer show in BiS or the pick menu.
- Equip best: trinkets and rings follow the sim's ranking when your BiS one is a raid drop the sim hasn't ranked
  yet, so it no longer keeps a trinket the upgrade arrows say to replace.

## [0.16.0-beta] - 2026-12-11

Sim rankings for raid gear, and for Prot Warrior and Prot Paladin.

### Added

- **Raid BiS from the sims:** with any raid ticked, BiS comes from a sim of all three raids' loot. Unticked raids'
  slots use weights.
- Sim rankings for **Protection Warrior** and **Protection Paladin**.

### Changed

- Sims rerun with raid buffs from Forever raid logs: no Moonkin Aura or Blood Pact; boss armor from Sunder Armor
  and Faerie Fire only. Feral cat example: pre-raid set unchanged.
- Tanks are simmed against Hyjal-sized hits (2.6× UBRS, was 1.68×).
- Bear uses wowsims' current talents and healing model.

### Known gaps

- Not every raid drop has been seen yet (Barrow Deeps' last bosses), so raid BiS may change as loot is found.
- Tier sets aren't ranked yet: their stats aren't out.

## [0.15.0-beta] - 2026-12-10

Raid loot.

### Added

- **Raid loot** (Options → Gear): tick Onyxia, Hyjal or Barrow Deeps to count that raid's drops toward BiS. All off
  by default.
- Raid items show their boss as the source.
- Ranked by stat weights for now; sim rankings for raids come in the next update.

## [0.14.2-beta] - 2026-12-10

Item data from SimGear Forever 0.19.3, and sim rankings for every spec rerun against it.

### Changed

- Item data and weights follow SimGear Forever **0.19.3** (was 0.19.2), the version you run in game.
- Sim rankings for all 24 specs are rerun against 0.19.3. Each slot's top 15 now matches the weights you see, so
  items 0.19.3 rates higher are raced by the sim instead of shown as estimates. Feral cat example: Heart of
  Wyrmthalak and Hand of Justice now sim within 1.1 DPS of BiS (≈ BiS).

## [0.14.1-beta] - 2026-12-09

A Flask row in the consumable picks for every spec, a Report a bug link in /prep debug, and two fixes from
0.14.0 that were missing from its notes.

### Added

- /prep debug: **Report a bug** gives a link to copy into your browser; it opens a GitHub bug report with your
  versions, spec and the first error already filled in (#149).
- Consumable picks: the **Flask** choice is always there, even for a spec no flask scores for (Feral cat: the sims
  give Stamina nothing), so you can still pick Flask of the Titans. A flask you pick is planned and listed even at
  0 points; it doesn't change your Prep %.

### Fixed

Two fixes that shipped in 0.14.0-beta but were missing from its notes:

- With sim rankings, an item the sim didn't test could be estimated from weights as better than the sim's BiS and
  sort to the top of the pick menu (Feral: Heart of Wyrmthalak above Hand of Justice). An untested item's
  estimate now reads no better than a tested one, and it lists after the items the sim tested at the same mark.
- A ring or trinket's "Prepped's BiS" (the pick menu's first entry, and the panel's line under your pick) named
  the other item of the pair when you wore them swapped; it now names the item the panel's row shows.

## [0.14.0-beta] - 2026-12-09

The v1.0 review release: a tabbed options window, "% of BiS" on every tooltip line and slot panel cell,
pre-raid planning from level 50, Horde and cross-faction fixes, dual-wield, poison, healer and hybrid
consumable fixes, one-click weapon buffs, non-English client fixes, and a copyable /prep debug report.

### Added

- Below level 60 Prepped plans your pre-raid BiS instead of scoring readiness. From level 50 the tracker reads
  "Pre-raid BiS 4/16 · Lv 55" (the targets you own, worn, in your bags or in the bank) and lists the ones you can
  use now with where to get them; below 50 it reads "Prepped · pre-raid planning from level 50". Tooltips mark
  targets ("pre-raid BiS · usable at 58"), the loot alert says to keep one, and the slot panel shows a status
  column in place of % and gain. No readiness %, gains, bag arrows, buff bar or Equip best until 60, then one
  chat line when you ding.
- The first login on an account prints one line saying where things are, and the tracker header has a [+]/[-]
  that opens and closes the to-do list, as clicking the title does.
- Dual-wielders get an off-hand weapon enchant and an off-hand stone or oil in readiness. Until the sims rank
  off-hand enchants, the off hand follows the main hand's simmed ranking (Crusader for Fury, Combat and
  Assassination).
- Rogues are planned Instant Poison on the main hand and Deadly Poison on the off hand instead of a sharpening
  stone.
- Hunters get a scope to-do (Sniper Scope and the other scopes), valued at the speed of their ranged weapon.
- Healers plan Brilliant Mana Oil and Greater Mageblood. Protection and Retribution Paladins, Enhancement
  Shamans and Marksmanship Hunters plan the consumables their own weights value: spell power elixirs, Wizard Oil,
  Retribution's Flask of Supreme Power and Lobster Stew, and the Marksmanship Hunter's Flask of Distilled
  Wisdom. Retribution and Protection Paladins and Enhancement Shamans also stock mana potions and runes.
- Issue forms on GitHub for bug reports and wrong BiS picks; the README says how to report a bug and how
  versions work from 1.0.

### Changed

- The options window has three tabs, Gear, Consumables and Display, and reopens on the last one you used. The
  gear filters are under "Leave out of BiS" on Gear (Reputation items, Darkmoon Faire items, Profession BoP items,
  PvP rank items, Nexus Crystal enchants). Winterspring Jujus are "Include Winterspring Jujus" on Consumables,
  with the same default. Consumable picks fold away under "Picks for <setup>". The buff bar setting is on
  Display, as Off, Dungeons and raids or Everywhere. The Custom weights panel follows the row you set to Custom.
  Restore defaults now also resets the Shift-only tooltip option.
- Every item tooltip line reads "% of BiS": how much of its slot's BiS the item is worth, higher is better, for
  every spec, simmed or not. The slot panel shows the same figure under the legend "% of BiS", and the DPS, HPS or
  damage-taken difference moves to the slot's detail line ("Worn: X (80% of BiS, -12 DPS vs BiS)"). Row colours
  follow the same figure.
- Bear lines say what they mean in words: "67% of BiS (more damage taken)", "too little threat to rank (needs 589
  threat per second)" and "holds threat, unlike your worn item". The slot panel reads "Low threat" in place of
  "Below floor", and bear enchant rows show a % in place of a raw figure.
- New characters leave PvP rank items out of BiS by default. Untick **PvP rank items** under "Leave out of BiS" in
  the options to bring them back. Characters that already use Prepped keep their current setting. A PvP rank
  item's source names the rank it needs ("· needs PvP Rank 14").
- The tracker badges are shorter ("Snapshot", "Est. weights"; the snapshot's date is in the hover), there is no
  badge in raids, and the header no longer wraps. The "Choose spec:" buttons sit on their own row.
- Buff bar: a sharpening stone, weightstone, oil or poison button applies it to the right weapon in one click,
  with no targeting cursor; its hover says which hand.
- A setup with AoE ticked says it ranks by stat weights until an AoE sim exists: the slot panel reads "Rankings:
  estimated from weights (no AoE sim yet)", `/prep setup` lists "AoE (weights, no sim yet)", and the AoE box's
  hover says so.
- `/prep debug` opens a window with the report already selected: press Ctrl+C and paste it into a bug report.
  The report starts with Prepped's, SimGear's and the client's versions and your class, faction and level, says
  where the class data came from, and keeps the first error with its stack trace. Chat gets one line instead of
  twenty.
- Sim rankings are rerun on the current item data for 18 specs (every simmed spec but Arms, Balance, Elemental,
  Frost, Marksmanship and melee Survival). Most best sets are unchanged; a few rings and trinkets moved
  (Affliction and Destruction take Channeler's Ring and Shadow Rune Band of Wizardry over Watcher's Signet of
  Brilliance, Beast Mastery and Survival take Behemoth Bones, Holy and Discipline Uther's Strength), and Combat
  takes Persuader over The Jaw Breaker.
- Enhancement Shamans are planned no weapon stone, since Windfury takes the weapon.
- Healers no longer plan Greater Arcane Elixir or Lobster Stew (spell damage only).
- Prepped is on CurseForge only; the README no longer mentions Wago.

### Fixed

- With sim rankings, an item the sim didn't test could be estimated from weights as better than the sim's BiS and
  sort to the top of the pick menu (Feral: Heart of Wyrmthalak above Hand of Justice). An untested item's
  estimate now reads no better than a tested one, and it lists after the items the sim tested at the same mark.
- A ring or trinket's "Prepped's BiS" (the pick menu's first entry, and the panel's line under your pick) named
  the other item of the pair when you wore them swapped; it now names the item the panel's row shows.
- BiS no longer puts two Watchers signets (or any two items of one unique-equipped ring or trinket group) in the
  ring or trinket slots; the groups now come from the Forever client data.
- Tier 0.5: Horde Paladins and Alliance Shamans now get their hand-in quests (Mokvar / Deliana): sources, to-dos
  and the hand-in tooltip line. A piece with no known source no longer shows "nil: dungeon mobs". BiS no longer
  mixes pieces from two reward packs of one hand-in quest.
- Horde characters now see the Alterac Valley rewards both quartermasters sell (Don Julio's Band, The
  Unstoppable Force, the AV tomes and more) as BiS candidates; they were treated as Stormpike-only.
- On non-English clients the buff bar always asked for food, and other classes' set pieces could get upgrade
  arrows (in bags on any client). Food is now found by spell ID and localized name, and class lines are read in
  the client's language. Equip best no longer puts on another class's set piece.
- Every Paladin libram scored 0 for Holy and Protection, so both were told to get Libram of Truth (which on
  Forever only cheapens Purify and Cleanse). Each libram's Forever effect is now valued per spec (Prepped's
  estimates; see data/Overrides.lua): Holy's BiS relic is Libram of Holy Alacrity, then Libram of Economy;
  Protection's is Libram of Law, then Sentinel's Libram.
- The same weapon in both hands (Grand Marshal's Dirk) keeps the second hand's to-do once you wear one.
- A Hunter's bow, gun or crossbow had no enchant row, so ranged enchants read as done.
- Saved settings now carry a schema version and upgrade through tested steps. A saved value that can't be read
  goes back to its default instead of stopping Prepped loading, and chat names it. A saved spec Prepped no longer
  knows falls back to your talents.
- Without SimGear Forever, the hovers say whether it isn't installed or couldn't be read, and what to do. "No
  gear data" names the class's backup addon and no longer says "Something went wrong".

## [0.13.0-beta] - 2026-12-09

Item tooltips cover every spec of your class, setups are scored against their own equipment sets, and
Fury's sim rankings count a stone on the off hand.

### Changed

- Item tooltips show a line for every spec of your class, beside your setups, without holding Shift. A new
  option, **Other specs and setups only while Shift is held**, brings back the old one-line tooltip.
- A setup's line compares the item against that setup's own equipment set, even while you wear another set:
  its upgrade arrow means an upgrade for that set, and **in set** marks the set's own piece. A spec without a
  setup shows only how the item compares with BiS, since what you wear is another spec's gear.
- Fury's sim rankings are rerun with a sharpening stone on the off-hand weapon as well as the main hand (the
  0.12 run left the off hand bare). The best set is unchanged and simulates at 921.4 DPS (was 917.7); some
  near-tie alternatives moved.

## [0.12.1-beta] - 2026-12-08

Names Prepped's BiS in the pick menu before the game has loaded the item.

### Fixed

- The pick menu's "Prepped's BiS" entry could read "item 22255" instead of the item's name when the game hadn't
  loaded that item yet. It now falls back to the name in Prepped's data, as the other entries do.

## [0.12.0-beta] - 2026-12-08

Simulated rankings for every DPS spec, Feral bear tanks and Holy and Discipline Priests, a shorter
slot panel header, and totem values for every Shaman spec.

### Added

- Sim rankings for every DPS spec: Arms and Fury Warriors; Assassination, Combat and Subtlety
  Rogues; Affliction, Demonology and Destruction Warlocks; Arcane, Fire and Frost Mages; Shadow
  Priests; Beast Mastery, Marksmanship and both Survival Hunters; Balance Druids; Elemental and
  Enhancement Shamans; and Retribution Paladins join Feral cat. BiS, tooltips and the slot panel
  rank their gear by a full combat simulation (prepped-sim, on wowsims Forever) and show each
  item's difference from BiS in DPS. Rogues are simmed with Instant and Deadly Poison on their
  weapons, alongside sharpening stones.
- Sim rankings for Holy and Discipline Priests: BiS, tooltips and
  the slot panel rank healer gear by its effective healing per second against healing demand
  measured from UBRS boss kills, and show each item's difference from BiS in HPS ("-4.2 HPS vs
  BiS"). It is a model of healing against measured demand, not a full healing sim, and the
  rankings header says so. Holy ranks for the group healer, Discipline for the tank healer; a
  setup's "Tank" box switches it. Holy Paladins and Restoration Shamans and Druids keep SimGear's
  weights.
- Sim rankings for Feral bear tanks: BiS, tooltips and the slot
  panel rank bear gear by how much damage it takes (TMI) tanking a boss model built from UBRS boss
  kills, among sets that hold enough threat, and show each item's difference from BiS as "% less
  damage taken". Gear whose set can't hold threat reads "Below floor". Boss swings are scaled to raid size
  (1.68× a UBRS boss), which values Defense more: Feralheart Legguards, Defender's Grip Stabilizer
  and Cloak of Warding make the bear's best set. Protection Warriors and
  Paladins keep SimGear's weights.

### Changed

- The slot panel's header is shorter and stays inside the window: the legend reads "★ BiS · ⚑ your pick · % DPS vs BiS
  · gain" (a bear's "% less dmg taken", a healer's "HPS vs BiS"), and the rankings line names just the engine, run date
  and tier. The full rankings line is in the legend's hover and in About.
- Item tooltips no longer carry the grey line under a sim ranking that said what it was measured against.
- Near ties: an alternative set within 0.5% of the sim's best set (was 2 DPS) goes to what you
  wear, the same share for DPS, healers and tanks (0.5% shared, owner 2026-12-07).
- Alterac Valley's Frostwolf rewards are no longer recommended to Alliance players, nor Stormpike
  rewards to Horde (Prepped only knew the side of SimGear's reputations). Sim rankings are ranked
  for Alliance; a Horde player's Alliance-only items in them fall back to weights, and the
  rankings header says so.

### Fixed

- Every Shaman totem scored 0, so the Relic slot's BiS was whichever totem the tie-break picked (Totem of Rage).
  Each totem's effect is now valued per spec (Prepped's estimates, with shares from a wowsims Forever run; see
  data/Overrides.lua): Elemental's BiS relic is the classic Totem of the Storm (+33 Lightning Bolt and Chain
  Lightning damage), then Burning Totem; Enhancement's is Totem of the Maelstrom, then Totem of Rage;
  Restoration's is Polished Driftwood Icon, then Tidal Totem. Totems no spec gains from (Totem of Sustaining,
  Totem of Ancestral Protection, Totem of Charged Flames) stay at 0.
- Item 272432 reads as Totem of the Maelstrom, Forever's name, in BiS, tooltips, the pick menu and to-dos. SimGear
  calls it Totem of the Storm, so Elemental's BiS (the classic Totem of the Storm) and Enhancement's read the same.
  Where Forever's own name for an item (from a harvest, or Prepped's hand-kept list) differs from SimGear's,
  Forever's now wins.
- Totem of the Maelstrom is valued per Enhancement variant, each from its own wowsims run, instead of all four
  sharing the two-hander's value: 33 attack power with a two-hander (was 30), 29 dual wielding (a faster main hand
  gets fewer procs), 12 and 11 in dungeons. In a dungeon Totem of Rage measured higher, so it becomes the BiS relic
  for Enhancement (dungeon) and dual-wield Enhancement (dungeon); Totem of the Maelstrom stays BiS for the other two.
- Totem of Urgency takes a raid reagent (Malleable Essence of Nature), as Idol of Swiftness and Idol of the Ursine
  Twins do, so Prepped no longer suggests it as a Pre-raid target.
- One rule for Forever's raid reagent Malleable Essence of Nature (disenchanted from Hyjal Summit and Barrow Deeps
  loot): every item crafted from it, 97 in all (the Grovekeeper, Wildstalker's, Manaflare, Justice, Conviction,
  Grimstitch, Spiritcaller, Demonheart and Glory sets, the Enchanting librams, idols, totems and Torch of Light, and
  the other epic crafts that take it), is no longer a Pre-raid target, as Idol of Swiftness, Idol of the Ursine
  Twins and Totem of Urgency already weren't. BiS changes: Restoration druid legs (Ghoul Skin Leggings over
  Elderwild Pants), Discipline and Holy priest wand (Bonecreeper Stylus over Torch of Light), Shadow (dungeon) back
  (Arcanoweave Cloak over Fel Cape), Elemental (dungeon) feet (Slippers of The Five Thunders over Spiritcaller Boots)
  and Protection warrior hands (Handguards of Heroism over Heavy Thorium Gauntlets).
- To-dos with exactly the same gain could swap places as other to-dos came and went (Lesser Arcanum of Voracity
  read "on legs" first for Feral cat and "on head" first for Beast Mastery). Equal to-dos now follow the same rule
  as every other ranking: an item before an enchant, then the lower item or spell ID, then the lower slot. The
  arcanum reads head first, and Agility on back comes before Agility on neck.

## [0.11.0-beta] - 2026-12-07

Simulated rankings for Feral cat, SimGear Forever 0.19.2-rc1, an option to skip Nexus Crystal
enchants, and fixes to off-hand weapons, Blackhand's Breadth and ranged hit.

### Added

- Sim rankings for Feral cat: BiS, tooltips and the slot panel rank cat gear by a full combat
  simulation (prepped-sim, on wowsims Forever) instead of stat weights, and show each item's
  difference from BiS in DPS ("-1.2% vs BiS (-11.1 DPS)"). Items within the simulation's noise read
  "≈ BiS". Items the simulator doesn't have yet are estimated from weights and say so. Choosing a
  weights preset or Custom weights sets the sim aside, as before.
- Enchant values from the same simulation: cat enchant to-dos follow the simmed ranking, and each
  enchant row lists its options with the DPS each one adds.
- Near ties in the sim rankings: when a set within 2 DPS of the sim's best keeps gear you already
  wear, BiS keeps your pieces, as an exact tie already goes to what you wear. Those pieces show as
  "≈ BiS (-x DPS)" and the sim's own picks for those slots as "≈ BiS", so neither reads as an
  upgrade on the other. Your own picks still win their slots.
- Option "Exclude Nexus Crystal enchants": enchant to-dos suggest the best enchant that needs no Nexus
  Crystal (Greater Agility on hands instead of Superior Agility, for example). A Nexus enchant you
  already wear still counts. Off by default, so BiS stays BiS.

### Changed

- A sim tie that rounds to 0 DPS reads plain "≈ BiS" in tooltips and the slot panel, without
  "(0 DPS)".
- Scoring follows SimGear Forever 0.19.2-rc1 (was 0.16.0), and the backup data that ships with
  Prepped, used when SimGear isn't installed, is rebuilt from it.
- A weapon's "on hit" or "equip" effect (Thrash Blade's extra swing, for example) counts in the main
  hand only, as in SimGear 0.19; in the off hand the weapon is worth its stats alone. Off-hand picks
  change for dual-wield Fury, Rogue and Enhancement.
- Weapon speed now counts, as in SimGear 0.19: a weapon's score includes what its speed is worth to
  your spec, for Hunter, Paladin, Rogue, Shaman and Warrior weapons. BiS changes for Arms (The
  Unstoppable Force over Treant's Bane) and dual-wield Enhancement (Persuader moves to the main hand),
  and weapon rankings in the pick menu reorder. Scores no longer depend on whether SimGear has
  finished setting up its data.
- Assassination's main hand is a dagger once you know Mutilate (and in the level-60 target below level
  60): a non-dagger is scored in the off hand only, in BiS, the pick menu and tooltips. The BiS main
  hand becomes Heartseeker.

### Fixed

- Rogues were offered Torch of Retribution, a two-hand quest torch, for the main hand (pick menu, tooltip,
  /prep pick). A class never gets an item for a hand it can't fill: a two-hander unless it wields a
  two-handed weapon type, a shield unless it wears shields, a held off-hand item if it can't hold one.
- Blackhand's Breadth's +1% crit was counted twice (SimGear now lists it, and Prepped added it on
  top), so the trinket was worth 2.33% crit and passed Hand of Justice for cat. It's now 1% plus its
  on-use as a 0.33% average.
- Ranged-only hit (Trueaim Gauntlets) now counts as hit for Hunters, and for every other spec but
  melee Survival, whose hit weight is for its swings.
- The four Grand weapon enchants (Grand Crusader, Grand Sorcerer, Grand Arcanist, Grand Inquisitor)
  are on Forever's PTR only, so Prepped no longer suggests, lists or counts them. Fire Mage's weapon
  to-do is Spell Power instead of Grand Sorcerer.
- Off-hand-only weapons (Left-Handed Claw, for example) are suggested for the off hand only to a class
  that can dual wield; Druids and Paladins no longer get one as BiS or in the pick menu.
- The same off-hand-only weapons no longer show a "% of BiS" tooltip line or a bag upgrade arrow
  for a class that can't dual wield.
- The off-hand pick menu now marks weapons your filters hide (PvP rank gear, for example), as the
  other slots' menus do.
- Items with exactly the same score could swap places as BiS between loads or after a data change
  (Rogue waist flipped between Darkmantle Belt and Darkmantle Waist). Ties now go to the lower item ID,
  everywhere Prepped ranks: BiS, ring and trinket pairs, weapons, the pick menu, Equip best (after
  what you already wear), enchants (lower spell ID) and consumables. Only exact ties change: for
  example Rogue waist is Darkmantle Belt, Protection Warrior's waist and wrists are the original Belt
  and Bracers of Heroism, Arcane and Frost Mage hands are the original Sorcerer's Gloves, Combat and
  Subtlety Rogue main hand is Grand Marshal's Longsword, and every point total is unchanged.

## [0.10.0-beta] - 2026-12-04

More consumables, a pick menu that lists filtered items, and tooltips that say when you already have an item.

### Added

- Greater Stoneshield Potion for tanks and Major Frenzy Potion (Forever's +80 attack power for 30 sec)
  for melee. Both share the potion cooldown, so the shares per pull move: a tank now splits it as
  Mighty Rage 0.3, Major Healing 0.3, Stoneshield 0.25 and Free Action 0.15; other melee spend what's
  left on Frenzy (0.55); a cat takes Frenzy on 0.2 of pulls and a mana potion on 0.35 (was 0.5).
- Gift of Arthas for tanks: +10 shadow resistance, and attackers can catch a disease that makes them
  take more damage. No sim weighs either, so like Troll's Blood it's planned at 0 points.
- Clam Linguine: +20 Stamina, the same Well Fed buff as Savory Turtle Stew.

### Changed

- A BiS item's tooltip says "In your bags" or "In your bank" when you already have it, in place of
  its source. A worn one shows no source (its Prepped line already says "worn").
- The slot panel's pick menu (right-click a slot) now lists the items your filters hide too, marked
  with the filter, e.g. "(85%, filtered: reputation)", so you can pick one without typing
  `/prep pick`. Prepped's own BiS still follows the filters. Items not in the game yet stay out.

## [0.9.0-beta] - 2026-12-02

Class buffs that clash with consumables: Arcane Intellect and Power Word: Fortitude.

### Added

- Class buffs: Prepped assumes your raid has a mage and a priest, and plans around the two buffs
  that clash with consumables. Arcane Intellect (+31) doesn't stack with Intellect elixirs or
  scrolls, so it competes for Intellect like any buff: a mage no longer gets Elixir of Greater
  Intellect on top of it. Power Word: Fortitude (+70 Stamina on Forever) doesn't stack with Scroll
  of Stamina but does with elixirs, so it only replaces the scroll. Neither is something to buy, so
  they add no to-dos and no points. In the options' consumable choices they're listed under their
  stat, named with their class; pick a scroll or elixir there instead when your raid has no mage or
  priest.

## [0.8.0-beta] - 2026-12-02

Consumable counts for prog nights, where wipes are expected, with Demonic and Dark Runes for mana
users. Head and leg enchants: the libram arcanums.

### Added

- Head and leg enchants: the libram arcanums. Lorekeeper Lydros in Dire Maul makes the Arcanums of
  Focus, Protection and Rapidity; Mathredis Firestar in Burning Steppes makes the Lesser Arcanums of
  Voracity, Tenacity, Constitution, Rumination and Resilience. They're scored like any enchant and count toward readiness, and a worn
  one is recognised. Rapidity (attack speed), Constitution (health), Rumination (mana) and Resilience
  (fire resistance) have no weight in any sim, so they're listed by name but never ranked.
- Demonic and Dark Runes for mana users (casters, healers, cat, hunters): one row for both, since
  they share a cooldown of their own, separate from potions.

### Changed

- Consumable counts are for a prog night, where wipes are expected: a boss pull every 10 minutes
  (18 in 3 hours). Potions are counted per pull as a share of the one potion cooldown, so a longer
  night needs more. Elixirs, scrolls, Jujus, Firewater, chili and Classic foods are lost on death,
  so each pull needs a fresh one; flasks, Forever's foods and weapon stones and oils stay through
  death and are still counted by duration. A 3-hour night now asks for, for example, 18 Elixirs of
  the Mongoose (was 6), 9 Major Mana Potions and 9 runes for a cat, 15 of each for a caster, and
  9 Mighty Rage and 7 Major Healing Potions for a tank.

### Fixed

- Troll's Blood Elixir (12 health per 5 sec) instead of Major Troll's Blood Elixir, which isn't in
  the game yet.

## [0.7.0-beta] - 2026-11-30

Consumables that fit the spec: no melee-only buffs for hunters, no rage potions for paladins, no
tank buffs for healers. Setups follow the equipment manager. Troll's Blood for everyone, optional Jujus.

### Added

- Troll's Blood for every spec: Major Troll's Blood Elixir (20 health per 5 sec, 1 hour), or the
  plain Troll's Blood Elixir. No sim weighs health regen, so it's planned and reminded at 0 points
  and never moves readiness; pick either, or none, under Health regen.
- Setups follow the equipment manager: the set you last equipped from it (or with `/equipset`) is
  the one scored, even with a piece swapped by hand or sets that share pieces. Before you've
  equipped one, the set with the most pieces on counts. Before, a setup counted only while its set
  was fully worn, else Prepped fell back to the talent group's spec.
- Winterspring Jujus (Juju Power, Juju Might) are optional: an "Exclude Winterspring Jujus" box,
  ticked by default. They're confirmed on Forever now.
- Hunters get Major Mana Potions (3 a night).
- Elemental gets Elixir of Nature Power: SimGear has no nature damage stat, so for Elemental it
  scores as spell power (Lightning Bolt is nature). It still stacks with Greater Arcane Elixir.

### Fixed

- Consumables no longer go to specs they don't help:
  - Winterfall and Distilled Firewater are melee attack power only (per their tooltips), so
    hunters no longer get them. Juju Might still counts for hunters.
  - Mighty Rage Potion is for warriors and bears only, not Protection Paladins.
  - Armor and stamina buffs (Elixir of the Phalanx, Greater Defense, Greater Fortitude, Scrolls of
    Protection and Stamina, Rumsey Rum) are for tanks only, so healers no longer get them.
  - Elixir of Cunning and Elixir of Brute Force are for physical specs only.
- Buffs worth almost nothing aren't planned: a buff or flask under 5% of the spec's best buff is
  left out unless you pick it. Fury no longer gets Flask of the Titans for a 0.001 Stamina weight.
- When two buffs score the same, the one that lasts longer and blocks fewer stats wins. Mages now
  get Elixir of Greater Intellect instead of Elixir of Cunning, whose Agility is wasted on them.

## [0.6.0-beta] - 2026-11-29

Setups: score each equipment set as its own spec, weights and picks (cat, bear, threat), with an AoE
switch. Weapon stones and Dragonbreath Chili for ferals.

### Added
- Setups: tie an equipment set to a spec and stat weights with `/prep setup <set> <spec> [weights]`
  (e.g. `/prep setup RAWRTHREAT bear mythicsim`). While a setup's set is worn, Prepped scores that
  spec and those weights everywhere: readiness, the slot panel, Equip best and tooltips. Shift on an
  item tooltip shows a line for each of your other setups. One talent group can now carry a cat set,
  a bear set and a bear threat set. Without setups nothing changes.
- The options window's Character section is now a setup table: a row per setup (equipment set, spec,
  stat weights, remove), a row for any other gear (the talent group's spec and weights, as before),
  and "Add setup from equipment set". The row being scored is marked.
- An AoE switch per setup: area damage (Seeping Willow's poison, Chained Essence of Eranikus) counts
  on a pack of 4 enemies instead of your target alone. Both items now have a value for ferals; SimGear
  had none. Prepped's estimates from Forever's tooltips (both differ from classic), not sims.
- Each setup keeps its own slot picks, consumable picks and Custom weights. A new setup starts from a
  copy of its spec's; changing a setup's spec starts it again from the new spec's.
- Dragonbreath Chili, as "Extra food": it gives no Well Fed buff, so it's planned beside your stat
  food rather than instead of it. Melee and tanks, cat and bear included.
- Dense Sharpening Stone and Dense Weightstone, matched to the weapon you wear (sharpening stones
  for swords, axes, daggers and polearms, weightstones for maces and staves; both for fist weapons).

### Changed
- Sixtysim weights for Feral cat follow its 28 Nov update: hit and crit are worth a little more
  against Agility than before. Bear's Sixtysim weights were re-checked and haven't changed.
- Cat and Bear Form get weapon stones. Forever's forms take the weapon's damage: in a combat log
  (29 Nov) a Dense Weightstone's +8 damage raised Cat Form attack power by 112, so flat weapon
  damage now counts as 14 attack power per point in forms. Wizard and mana oils still don't apply.

### Fixed
- Cat and Bear Form: weapon-damage enchants are recommended again, valued at 14 attack power per
  point of damage. 0.5.0-beta scored them at 0; Superior Impact (+9) is now cat's best two-hand
  enchant. Bear is assumed to match cat (only cat was measured).
- Elemental Sharpening Stone is no longer recommended before raids: its plans drop in Molten Core.

## [0.5.0-beta] - 2026-11-28

MythicSim and Sixtysim weights, item tooltips in the pick menu, and Equip best fixed.

### Added
- The slot panel's "your pick" menu shows each item's tooltip when you hover it.

### Changed
- Stat weights: the options are named for where they come from. SimGear's own weights are
  "SimGear Forever". The "Raid Ready (MythicSim)" preset is replaced by two sim sites, "MythicSim"
  and "Sixtysim", for Feral cat and bear, converted from their stat pages on 27 Nov 2026. If you had
  Raid Ready chosen, you're moved to MythicSim. Both sites' bear weights measure threat only
  (Stamina, Armor and Defense count for nothing there), so they pick damage gear for bear. Sixtysim
  leaves weapon damage out.

### Fixed
- Equip best did nothing on Forever: it called `EquipItemByName`, which the client no longer
  has as a global (it's `C_Item.EquipItemByName` now). A move that fails now stops the run and says
  why, instead of leaving the button stuck.
- Cat and Bear Form: weapon-damage enchants (Superior Impact, Striking) are no longer recommended.
  In forms your weapon's DPS turns into attack power, and nothing shows an enchant's extra damage
  doing the same; SimGear's sim valued Impact as if the paw swung the weapon.

## [0.4.0-beta] - 2026-11-26

Equip best, upgrade arrows, and the right idol for each druid form.

### Added
- Equip best: a button under the slot panel on the character sheet (or `/prep equip`) puts on the
  best gear in your bags for the spec Prepped is scoring, set bonuses included. A druid can switch
  between cat and bear gear in one click. Bind-on-equip items stay in your bags, so nothing gets
  bound by accident (the chat line names them). Out of combat only.
- Upgrade arrows: a green arrow on an item's Prepped tooltip line when it would raise your readiness
  (each spec's line with Shift held), and on the item's icon in your bags. Baganator shows it as a
  corner widget (and its Upgrades category can use Prepped); the game's own bags get it too.

### Fixed
- Druid idols: bear's BiS idol was the Idol of Ferocity, which does nothing in Bear Form. SimGear gives
  idols no value, so every idol scored 0 and the first one won for both forms. The Idol of Ferocity
  now counts for cat and the Idol of Brutality for bear, and Restoration gets the Idol of Synthesis
  (Pix Xizzix, 50 Reals) ahead of the Idol of Rejuvenation. These are Prepped's own estimates; no
  sim prices idols yet.
- The Idol of Swiftness and Idol of the Ursine Twins are never Pre-raid targets: their Enchanting
  recipes need Malleable Essence of Nature, which only comes from raid gear.

## [0.3.1-beta] - 2026-11-25

Tooltips say where to get your BiS.

### Changed
- Item tooltips name where to get any of your BiS targets, not only the items whose source Prepped
  supplies.
- A crafted item's source names the skill it takes and, when it can be traded, says it can be bought
  instead: "Crafted: Tailoring 280 · or Auction House".

## [0.3.0-beta] - 2026-11-25

A three-way buff reminder bar, back in 5-player dungeons, and tier 0.5 to-dos in quest-chain order.

### Changed
- The buff reminder bar has three settings: Never show, In instances only (the default) or Always
  show (anywhere out of combat). They replace the "Buff reminder in raids" check and its Test button,
  which also switched the tracker to the in-raid "Raid now" score. `/prep buffs never|instances|always`
  replaces `/prep buffs test`.
- The buff reminder bar works in 5-player dungeons again, without the flask.
- Tier 0.5 to-dos come in quest-chain order: the next quest's piece first, even when a later
  quest's piece (the head, say) would gain more. Other to-dos keep their places.

## [0.2.0-beta] - 2026-11-25

Fixes and polish from an in-game walkthrough, plus tier 0.5 hand-ins for every class.

### Added
- Your picks: choose your own target for any gear slot (a cheaper BoE in place of an expensive one,
  say). Right-click a row in the slot panel for the best options, or `/prep pick <slot> <item link>`.
  Readiness, to-dos and set bonuses then count your pick; the slot panel marks it with a lock and
  still names Prepped's BiS. Kept per character and spec.
- Tier 0.5 hand-ins, every class. A tier 0.5 BiS piece now says which quest gives it and what it
  takes; its to-do names the dungeon set pieces (and samples) you still need, says when everything
  is ready to turn in, or that the chain hasn't reached that quest yet. Hand-in items (Wildheart
  Kilt, Lightforge Breastplate...) get a tooltip line naming the quest and the BiS pieces they lead to,
  so they don't get vendored.

### Changed
- A slot's enchant to-do now always comes after that slot's BiS item, since the enchant goes on the
  new item.
- Options: the Consumables section has an on/off switch. Off, consumables leave the score, the
  tracker and the buff bar, and the section's settings hide. The raid night length moved into it.
- The "Exclude unconfirmed consumables (Jujus)" option is gone: Jujus stay out until they're
  confirmed on Forever.
- Options window: a cleaner header (icon, name, version), the stat weights dropdown matches the
  consumable dropdowns, the raid buff reminder moved into the Consumables section, the content
  target note is gone, and the window's height follows its contents. A Restore defaults button
  puts every option back (your slot picks and Custom weight values are kept).
- Item tooltips show where to get items whose source Prepped supplies and SimGear doesn't: Pix
  Xizzix's Undermine Reals stock, tier 0.5 quests and reputation vendors.
- The spec line in the options is a dropdown like the others; "Detect from talents" names what your
  talents point to.
- The loot alert also speaks up for tier 0.5 hand-ins: a Wildheart Kilt dropping says which of your
  BiS pieces it leads to and the quest (not when you already hold one).

### Removed
- Buff reminders in 5-player dungeons. Prepped is for raids.
- Leftovers from Raid Ready, Prepped's private predecessor: docking beside its panel and the one-time
  import of its spec choices.

### Fixed
- Tier 0.5 pieces showed no usable source in the slot panel.
- The profession filter missed gear that isn't crafted but needs a profession to use, such as the
  Glimmering Mithril Insignia (a quest reward that needs Blacksmithing 225).
- Raid loot could be picked as Pre-raid BiS: SimGear's stand-in items include a few raid drops
  (Onyxia's Eskhandar's Collar, Ring of Binding and Shard of the Scale; Sapphiron Drape). Items whose
  only source is a raid are never targets now.

## [0.1.0-beta] - 2026-11-24

The first public beta.

### Added
- Readiness score: gear, enchants and consumables against Pre-raid BiS, scored with SimGear Forever's
  scoring for your spec, plus a "Raid now" score from the buffs you have up inside a raid.
- Tracker with a to-do list sorted by gain: missing consumables, gear and enchant upgrades.
- Pre-raid BiS per slot, with Forever's server-only tier 0.5 items and set bonuses. Never targets raid
  or world boss loot, the Abyssal Council, the other faction's gear, or quests that aren't on Forever.
- Obtainable filters: reputation, profession bind-on-pickup (Forever's own crafts included), PvP rank,
  Darkmoon Faire and unconfirmed consumables.
- Slot panel on the character sheet: each slot's worn item against BiS, with where to get it.
- Item tooltip line: % of BiS and readiness gain; hold Shift for your other spec.
- Loot alert in chat when a BiS item for one of your specs drops or comes up for roll.
- Consumable plan sized to the raid night length, one buff per stat.
- Onyxia attunement blocker with quest-chain progress.
- Buff reminder bar in raids, optionally in 5-player dungeons.
- Stat weights per spec from a dropdown: SimGear's, the Raid Ready (MythicSim) preset, or Custom,
  edited in its own panel.
- Works without SimGear's class data: a snapshot of it ships with Prepped and loads when needed.
- Commands: `/prep`, `/prep options`, `/prep spec`, `/prep weights`, `/prep buffs test`,
  `/prep reset`, `/prep debug`.
