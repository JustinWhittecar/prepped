## Know you're ready before raid night

**Prepped** turns everything you bring to a raid (gear, enchants and consumables) into **one readiness score**, then tells you exactly what to do next to raise it, biggest gain first.

Built for **World of Warcraft: Forever**, on top of [SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever)'s gear scores and item data, and, for Feral cat, a full combat simulation of the gear.

## New in 0.11.0-beta: sim rankings for Feral cat

Feral cat gear is now ranked by **simulating it**, not by stat weights. A separate public project, [prepped-sim](https://github.com/JustinWhittecar/prepped-sim), runs bulk combat simulations of real gear options with [wowsims/forever](https://github.com/wowsims/forever) against one reference raid: a level-63 boss, full raid buffs, no world buffs. The results ship inside Prepped's data, so nothing runs in your game.

- **BiS from the sim**: cat BiS, the pick menu, Equip best, tooltips and the slot panel follow the simulated ranking.
- **DPS differences in tooltips** and the slot panel: each item's difference from BiS, as in *-1.2% vs BiS (-11.1 DPS)*.
- **Near ties**: items within the simulation's noise read **≈ BiS**. When a set within 2 DPS of the sim's best keeps gear you already wear, BiS keeps your pieces, and neither set reads as an upgrade on the other.
- **Simmed enchant values**: cat enchant to-dos follow the simulated ranking, and each enchant row lists its options with the DPS each one adds.
- Items the simulator doesn't have yet are estimated from weights, and say so.

**Scope, honestly:** only **Feral cat** (Pre-raid, single target) is simmed so far. Every other spec still uses SimGear Forever's weights, as before. More DPS specs are coming; tanks and healers wait for logs from Forever's raids. Your Prep % stays in weight points for now, with BiS taken from the sim, so the tracker and the slot panel agree. Choosing the MythicSim, Sixtysim or Custom weights sets the sim aside for that spec or setup.

**Source code, issues and releases:** [github.com/JustinWhittecar/prepped](https://github.com/JustinWhittecar/prepped)

## Features

### One score, one to-do list

- **Prep %** in the tracker: your gear, enchants and consumables against Pre-raid best-in-slot for your spec.
- **Raid now %** inside a raid: the same score, counting the buffs you actually have up.
- A **to-do list sorted by gain**: each upgrade, enchant and missing consumable shows how much readiness it adds (*+3%*). A slot's enchant always comes after the item it goes on, and tier 0.5 to-dos come in quest-chain order.

![The Prepped tracker: readiness score and to-do list](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/tracker.png)

### Pre-raid best-in-slot, your way

- BiS per slot, picked by the combat sim for Feral cat and by SimGear's simmed scoring for every other spec, including set bonuses and Forever's server-only tier 0.5 sets.
- **Your picks**: right-click a slot to target something else (a cheaper BoE, say). The menu shows each item's tooltip and also lists the items your filters hide, marked with the filter. The score and to-dos follow your choice.
- **Filters** for reputation, profession-only, PvP rank and Darkmoon Faire items. Raid loot and items Forever doesn't have are never picked.
- A **slot panel** beside your character sheet: worn vs BiS for every slot, with where to get each item.
- **Equip best**: one click (or `/prep equip`) puts on the best gear in your bags for the spec Prepped is scoring, set bonuses included. Bind-on-equip items stay in your bags, so nothing gets bound by accident.
- **Upgrade arrows**: a green arrow on items that would raise your readiness, on the tooltip and on the item's icon in your bags (the game's bags and Baganator).

![The slot panel beside the character sheet](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/slot-panel.png)

### Setups: cat, bear, threat

- Tie an **equipment set** to a spec and stat weights, and Prepped scores that spec whenever the set is on: readiness, slot panel, Equip best and tooltips. One talent group can carry a cat set, a bear set and a bear threat set.
- Setups follow the equipment manager: the set you last equipped is the one scored, even with a piece swapped by hand.
- Each setup keeps its own slot picks, consumable picks and Custom weights, and has an **AoE switch** that counts area damage on a pack of enemies instead of one target.
- Item tooltips show a line for each of your other setups, compared against that setup's own equipment set.

### Tier 0.5, every class

- Each tier 0.5 piece names the quest that gives it and the dungeon set pieces you still need to hand in.
- Hand-in items get a tooltip line, so a Wildheart Kilt never gets vendored, and the loot alert speaks up when one drops.

![A Wildheart Vest tooltip with Prepped's score and hand-in lines](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/tooltip.png)

### Enchants

- The best enchant for each slot, scored like any other upgrade, including the **libram arcanums** for head and legs (Lorekeeper Lydros in Dire Maul, Mathredis Firestar in Burning Steppes).
- Ferals get weapon-damage enchants valued for Cat and Bear Form, from a Forever combat log measurement (cat; bear is assumed to match). Feral cat enchants are now ranked by the combat sim, with the DPS each option adds.
- **"Exclude Nexus Crystal enchants"**: enchant to-dos suggest the best enchant that needs no Nexus Crystal (Greater Agility on hands instead of Superior Agility, for example). A Nexus enchant you already wear still counts. Off by default, so BiS stays BiS.

### Consumables and raid buffs

- A consumable plan for a **prog night**, where wipes are expected: counted per boss pull for the length of your raid night. Buffs lost on death are counted per pull; flasks, Forever's foods and weapon stones and oils by duration.
- Buffs of the same stat don't stack on Forever, so you pick one per stat. Prepped assumes a mage and a priest in your raid and plans around Arcane Intellect and Power Word: Fortitude; pick a scroll or elixir instead if your raid has neither.
- Only what helps your spec: no melee-only buffs for hunters, no rage potions for paladins, no tank buffs for healers. Potions, Demonic and Dark Runes, weapon stones, Dragonbreath Chili and Troll's Blood included. Winterspring Jujus are optional.
- A **buff reminder bar**: click a button to use what's missing. Show it in instances only (raids and 5-player dungeons), always, or never. Hidden in combat.
- Don't bother with consumables? Switch them off and the score is gear and enchants only.

### And also

- **Tooltips**: % of BiS and the readiness an item would add, for your spec, with a line for each of your class's other specs (or only while Shift is held, if you prefer); for Feral cat, the item's DPS difference from BiS instead. Your BiS targets say where to get them (a crafted item names the skill it takes), or "In your bags" / "In your bank" when you already have one.
- **Loot alert** in chat when a BiS item or tier 0.5 hand-in drops or comes up for roll.
- **Onyxia attunement**: a blocker line with your progress through the chain.
- **Stat weights**: SimGear Forever's simmed weights, the **MythicSim** or **Sixtysim** presets for Feral cat and bear, or your own. For Feral cat, choosing one sets the sim rankings aside.
- **Minimap addon menu**: left-click shows or hides the tracker, right-click opens the options.

![The options window](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/options.png)

## Also in 0.11.0-beta

- Scoring follows **SimGear Forever 0.19.2-rc1** (was 0.16.0), and the snapshot data that ships with Prepped is rebuilt from it.
- **Off-hand fixes**: a weapon's "on hit" or "equip" effect counts in the main hand only, so off-hand picks change for dual-wield Fury, Rogue and Enhancement. Off-hand-only weapons are suggested only to classes that can dual wield, so Druids and Paladins no longer get one.
- **Weapon speed**: weapons are scored by speed as SimGear does (slow two-handers for Arms, for example), and Assassination's main hand must be a dagger once you know Mutilate.
- Items with exactly the same score no longer swap places between loads: ties go to the lower item ID everywhere Prepped ranks.
- The four Grand weapon enchants are on Forever's PTR only, so Prepped no longer suggests them.
- Blackhand's Breadth's crit is no longer counted twice, and ranged-only hit now counts for Hunters.

## Getting started

1. Install [SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever) and Prepped.
2. Log in on a level 60 character. The tracker appears; **/prep** shows or hides it.
3. Open the options with **/prep options**, the gear icon on the tracker, or a right-click on Prepped in the minimap addon menu.

Prepped ships with a snapshot of SimGear's data, so it keeps working if SimGear's class data is missing or changes shape.

## Commands

| Command | What it does |
| --- | --- |
| `/prep` | Show or hide the tracker |
| `/prep options` | Open the options |
| `/prep spec <name>` or `auto` | Choose the spec for this talent group, or detect it |
| `/prep pick <slot> <item link>` or `auto` | Set your own target for a slot, or go back to Prepped's BiS |
| `/prep equip` | Put on the best gear in your bags for your spec (or click Equip best on the character sheet) |
| `/prep weights` | Show or set stat weights |
| `/prep setup <equipment set> <spec> [weights]` | Score a spec and weights whenever that equipment set is worn (a cat set, a bear set, a threat set...) |
| `/prep buffs never`, `instances` or `always` | When the buff reminder bar shows |
| `/prep reset` | Put the tracker and buff bar back where they started |
| `/prep debug` | Show what Prepped sees, for bug reports |

If another addon already uses `/prep`, use `/prepped` instead.

## Status and feedback

**Beta**, English only. The content target is Pre-raid; raid loot targets will follow once their loot data exists.

Found a bug or a wrong BiS pick? Open an issue on [GitHub](https://github.com/JustinWhittecar/prepped/issues) and include the output of **/prep debug**.

## Credits

- Gear data and scoring: [SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever) by Flavius and contributors, simmed with MythicSim. Its scoring code ships in Prepped under the MIT licence; its item data, derived from cMaNGOS, is GPL-3.0-or-later.
- Stat weight presets: [MythicSim](https://mythicsim.com/wow-forever/) and [Sixtysim](https://sixtysim.com/) (WoWSims Forever), from their level-60 feral stat pages.
- Sim rankings: [wowsims/forever](https://github.com/wowsims/forever) (MIT), run by [prepped-sim](https://github.com/JustinWhittecar/prepped-sim).
- Quest, reputation and attunement data: [cMaNGOS classic-db](https://github.com/cmangos/classic-db).
- Consumable data: ProfPlanner community data and RankedBoost's WoW Forever consumables guide.

Prepped is free software under the GNU GPL v3 or later; source on [GitHub](https://github.com/JustinWhittecar/prepped). Prepped is not affiliated with Blizzard or with the SimGear Forever authors.
