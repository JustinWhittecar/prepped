## Know you're ready before raid night

**Prepped** turns everything you bring to a raid (gear, enchants and consumables) into **one readiness score**, then tells you exactly what to do next to raise it, biggest gain first.

Built for **World of Warcraft: Forever**, on top of [SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever)'s item data and gear scores, with **combat simulations** of the gear for most specs.

**Source code, issues and releases:** [github.com/JustinWhittecar/prepped](https://github.com/JustinWhittecar/prepped)

## What's new

- **Options in three tabs**: Gear, Consumables and Display. The window opens on the tab you used last.
- **One scale on every tooltip**: every line reads **% of BiS**, higher is better, for every spec of your class.
- **Planning from level 50**: below 60 the tracker counts the pre-raid best-in-slot you already own and lists what you can collect now.
- **One-click weapon buffs**: a stone, oil or poison on the buff bar goes straight onto the right weapon.
- **Bug reports made easy**: `/prep debug` opens a window you can copy from, and GitHub has a form for bugs and one for wrong BiS picks.
- **Fixes** for Horde and Alliance gear, dual-wield off hands, Rogue poisons, healer consumables, Hunter scopes, Paladin librams and non-English game clients.

Full history: [CHANGELOG](https://github.com/JustinWhittecar/prepped/blob/main/CHANGELOG.md).

## Gear ranked by simulation

For most specs, Prepped doesn't guess from stat weights: it ranks each slot's gear by **simulating it**. A separate public project, [prepped-sim](https://github.com/JustinWhittecar/prepped-sim), runs bulk combat simulations of real gear options with [wowsims/forever](https://github.com/wowsims/forever). The results ship inside Prepped, so nothing runs in your game.

- **Every DPS spec** (except Smite Priests), ranked by damage against a level-63 raid boss with full raid buffs and no world buffs. Rogues are simmed with poisons, Enhancement Shamans with Windfury, and the rest with a stone or oil where it helps.
- **Feral bear tanks**, ranked by how much damage they take from a boss built from real kills, among gear that holds threat well enough.
- **Holy and Discipline Priests**, ranked by how much they heal against healing demand measured from real boss kills (Holy for the group, Discipline for the tank; a setup's **Tank** box switches it). This is a model of healing, not a full healing sim, and Prepped says so.
- **Holy Paladins, Restoration Druids and Shamans, Protection Warriors and Paladins, and Smite Priests** use SimGear Forever's stat weights until their sims exist.

Items that come within a hair of the best read **≈ BiS**, and when a near-best set keeps gear you already wear, BiS keeps your pieces. Items the sim hasn't ranked are estimated from stat weights and marked with **~**.

## Features

### One score, one to-do list

- **Prep %** in the tracker: your gear, enchants and consumables against Pre-raid best-in-slot for your spec.
- **Raid now %** inside a raid: the same score, counting the buffs you actually have up.
- A **to-do list sorted by gain**: each upgrade, enchant and missing consumable shows how much readiness it adds (*+3%*). Click the **[+]** on the tracker, or its title, to open the list.

![The Prepped tracker: readiness score and to-do list](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/tracker.png)

### Pre-raid best-in-slot, your way

- BiS per slot from the sim rankings, or from SimGear's scoring for the specs without a sim, including set bonuses and Forever's server-only tier 0.5 sets.
- A **slot panel** beside your character sheet: what you wear against BiS for every slot, as **% of BiS**, with where to get each item.
- **Your picks**: right-click a slot to target something else (a cheaper BoE, say). The menu shows each item's tooltip and also lists the items your filters hide. The score and to-dos follow your choice. **Enchant** in the same menu does this for the slot's enchant.
- **Leave out of BiS** what you can't or won't get: reputation items, profession-only items, PvP rank items, Darkmoon Faire items and Nexus Crystal enchants. New characters leave PvP rank items out from the start, and a PvP item's source names the rank it needs. Raid loot and items Forever doesn't have are never picked.
- **Equip best**: one click (or `/prep equip`) puts on the best gear in your bags for the spec Prepped is scoring, set bonuses included. Bind-on-equip items stay in your bags, so nothing gets bound by accident.
- **Upgrade arrows**: a green arrow on items that would raise your readiness, on the tooltip and on the item's icon in your bags (the game's bags, Baganator and EllesmereUI).

![The slot panel beside the character sheet](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/slot-panel.png)

### Every spec on every tooltip

- Item tooltips show a line for **each spec of your class** and each of your setups, all on one scale: **% of BiS**, how much of that slot's best item this one is worth. 100% is BiS; higher is always better.
- The spec you're playing also shows what the item would add over what you wear (*+1.6% DPS*, or *+3% readiness* for specs without a sim).
- Prefer a short tooltip? Tick the option to show the other lines only while Shift is held.
- Your BiS targets say where to get them (a crafted item names the skill it takes), or "In your bags" / "In your bank" when you already have one.

![An item tooltip with a line for each Druid spec](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/tooltip.png)

### Setups: cat, bear, threat

- Tie an **equipment set** to a spec and stat weights, and Prepped scores that spec whenever the set is on: readiness, slot panel, Equip best and tooltips. One talent group can carry a cat set, a bear set and a bear threat set.
- Setups follow the equipment manager: the set you last equipped is the one scored, even with a piece swapped by hand.
- Each setup keeps its own slot picks, consumable picks and Custom weights, and can have its own **Leave out of BiS** and raid loot choices. A setup's **AoE** box counts area damage on a pack of enemies (ranked by stat weights until there's an AoE sim, and Prepped says so); a priest's **Tank** box ranks gear for healing the tank.
- A setup's tooltip line compares the item against that setup's own equipment set, even while you wear another.

### Tier 0.5, every class

- Each tier 0.5 piece names the quest that gives it and the dungeon set pieces you still need to hand in, for both factions.
- Hand-in items get a tooltip line, so a Wildheart Kilt never gets vendored, and the loot alert speaks up when one drops.

### Enchants

- The best enchant for each slot, scored like any other upgrade, including the **libram arcanums** for head and legs (Lorekeeper Lydros in Dire Maul, Mathredis Firestar in Burning Steppes), a scope for Hunters, and the off-hand weapon for dual-wielders.
- Sim specs get enchants ranked by the sim, and each enchant row lists its options with what each one adds.
- Skip Nexus Crystals if you like: Prepped then suggests the best enchant that needs none. A Nexus enchant you already wear still counts.

### Consumables and raid buffs

- A consumable plan for a **progression night**, where wipes are expected: counted per pull for the length of your raid night (3 hours unless you change it). Flasks, Forever's foods and weapon stones, oils and poisons are counted by how long they last.
- Buffs of the same stat don't stack on Forever, so you pick one per stat. Prepped assumes a mage and a priest in your raid; pick a scroll or elixir instead if your raid has neither.
- Only what helps your spec: no melee-only buffs for hunters, no tank buffs for healers, mana oil and Mageblood for healers, poisons for Rogues. Winterspring Jujus are optional.
- A **buff reminder bar**: click a button to use what's missing. Stones, oils and poisons go straight onto the right weapon, with no extra click. Show the bar in dungeons and raids, everywhere, or never. Hidden in combat.
- Don't bother with consumables? Switch them off and the score is gear and enchants only.

### Before level 60

- From **level 50** the tracker reads like *Pre-raid BiS 4/16 · Lv 55*: the targets you already own (worn, in your bags or in the bank) out of your pre-raid BiS. Open it for the ones you can use now and where to get them.
- Tooltips mark a target with when you can use it (*pre-raid BiS · usable at 58*), and the loot alert tells you to keep one when it drops.
- The slot panel shows each slot's status instead of a %.
- Readiness scoring, the buff bar, bag arrows and Equip best start at 60, and one chat line tells you when they do.

### Options in three tabs

- **Gear**: your setups (equipment set, spec and stat weights) and what to leave out of BiS.
- **Consumables**: count them or not, raid night length, Winterspring Jujus, and your picks per stat.
- **Display**: the tracker (show, lock, size), the buff bar, item tooltips and the loot alert.

Open it with **/prep options**, the gear icon on the tracker, or a right-click on Prepped in the minimap addon menu.

![The options window, Gear tab](https://raw.githubusercontent.com/JustinWhittecar/prepped/main/docs/screenshots/options.png)

### And also

- **Loot alert** in chat when a BiS item or tier 0.5 hand-in drops or comes up for roll.
- **Onyxia attunement**: a blocker line with your progress through the chain.
- **Stat weights**: the sim rankings by default where a sim exists, otherwise SimGear Forever's weights; the **MythicSim** or **Sixtysim** presets for Feral; or your own. Choosing other weights sets the sim aside for that spec or setup.
- **Any game language**: Prepped's own text is English, but it reads the game's text on German, French and other clients too (food buffs, class-only items, set bonuses).
- **Minimap addon menu**: left-click shows or hides the tracker, right-click opens the options.

## Getting started

1. Install [SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever) and Prepped. Prepped ships with a snapshot of SimGear's data, so it works without it, but SimGear keeps the data current.
2. Log in. The tracker appears and a chat line shows where things are. Click the **[+]** (or the title) for your to-do list; **/prep** shows or hides the tracker.
3. Open your character sheet for the slot panel and Equip best.
4. Open the options with **/prep options**.

## Commands

| Command | What it does |
| --- | --- |
| `/prep` | Show or hide the tracker |
| `/prep options` | Open the options |
| `/prep spec <name>` or `auto` | Choose the spec for this talent group, or detect it |
| `/prep pick <slot> <item link>` or `auto` | Set your own target for a slot, or go back to Prepped's BiS |
| `/prep pick <slot> enchant <name>` or `auto` | Set your own enchant for a slot, or go back to Prepped's pick |
| `/prep equip` | Put on the best gear in your bags for your spec (or click Equip best on the character sheet) |
| `/prep weights` | Show or set stat weights |
| `/prep setup <equipment set> <spec> [weights]` | Score a spec and weights whenever that equipment set is worn (a cat set, a bear set, a threat set...) |
| `/prep buffs never`, `instances` or `always` | When the buff reminder bar shows |
| `/prep reset` | Put the tracker and buff bar back where they started |
| `/prep debug` | Open a window with what Prepped sees, ready to copy into a bug report |

If another addon already uses `/prep`, use `/prepped` instead.

## Status and feedback

**Beta.** The content target is Pre-raid; raid loot targets will follow once their loot data exists. Your Prep % is counted in stat-weight points, with BiS taken from the sim, so the tracker and the slot panel agree.

**Found a bug or a wrong BiS pick?** Type **/prep debug**, press Ctrl+C to copy the report, and open an issue on [GitHub](https://github.com/JustinWhittecar/prepped/issues/new/choose): pick **Bug report** or **Wrong BiS or score** and paste it in. A Lua error from BugSack helps too. SimGear Forever's own bugs go to its Discord, linked from its CurseForge page.

## Credits

- Gear data and scoring: [SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever) by Flavius and contributors, simmed with MythicSim. Its scoring code ships in Prepped under the MIT licence; its item data, derived from cMaNGOS, is GPL-3.0-or-later.
- Sim rankings: [wowsims/forever](https://github.com/wowsims/forever) (MIT), run by [prepped-sim](https://github.com/JustinWhittecar/prepped-sim).
- Stat weight presets: [MythicSim](https://mythicsim.com/wow-forever/) and [Sixtysim](https://sixtysim.com/) (WoWSims Forever), from their level-60 feral stat pages.
- Quest, reputation and attunement data: [cMaNGOS classic-db](https://github.com/cmangos/classic-db).
- Consumable data: ProfPlanner community data and RankedBoost's WoW Forever consumables guide.

Prepped is free software under the GNU GPL v3 or later; source on [GitHub](https://github.com/JustinWhittecar/prepped). Prepped is not affiliated with Blizzard or with the SimGear Forever authors.
