# Prepped: Forever Raid Readiness (SimGear companion)

Prepped is a World of Warcraft: Forever addon (Interface 16001) that tells you how ready you are for
raid night as one number, and what to do next to raise it. It builds on
[SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever)'s gear scores and item data,
and ranks most specs' gear by combat simulation.

Status: beta. Prepped's own text is English; it reads the game's text on any client language. The
content target is **Pre-raid**. Raid loot targets will follow once loot data for them exists.

## What it does

- **One readiness score.** The tracker header shows `Prep NN%`: your gear, enchants and
  consumables against the same three at Pre-raid best-in-slot, scored for your spec. Consumables
  count from what's in your bags. Inside a raid it shows `Raid now NN% · Prep NN%`, the first with
  consumables counted from the buffs you have up right now.
- **A to-do list, biggest gain first.** The [+]/[-] on the tracker header (or a click on the title)
  opens the list: the Onyxia blocker, the missing consumables (`have/need` for the raid night) and
  up to eight gear and enchant upgrades, each with the readiness it would add (`+3%`).
- **Pre-raid BiS per slot.** Every DPS spec except Smite, Feral bear and Holy and Discipline Priests
  get gear ranked by combat simulation ([prepped-sim](https://github.com/JustinWhittecar/prepped-sim)
  on wowsims/forever; see "How the score works"). Holy Paladin, Restoration Druid and Shaman,
  Protection Warrior and Paladin, and Smite Priest use SimGear Forever's own scoring. Raid loot,
  quest rewards that need a raid drop and AQ-war quests Forever doesn't have are never picked.
  Forever's server-only tier 0.5 items, which SimGear can't see, are included, and so are their set
  bonuses.
- **Leave out of BiS** (options, Gear tab): reputation items, profession bind-on-pickup items, PvP
  rank items, Darkmoon Faire items and Nexus Crystal enchants. A new character starts with PvP rank items
  left out; characters that used Prepped before keep their setting. A PvP rank
  item's source names the rank (`· needs PvP Rank 14`).
- **The slot panel** beside the character sheet: worn against BiS for every slot as `% of BiS`, the
  readiness gain, where to get each item, your own picks (right-click a row) and **Equip best**.
- **Item tooltips for every spec**: a line for each spec of your class and each setup, all as
  `% of BiS`, plus what the item adds over what you wear for the spec you're playing. An option shows
  the other lines only while Shift is held. Green upgrade arrows show on tooltips and in your bags
  (the game's bags, Baganator and EllesmereUI).
- **Setups**: an equipment set tied to a spec and stat weights, with its own slot picks, consumable
  picks, Custom weights and, if you like, its own filters and raid loot. A setup's **AoE** box counts area damage on a pack (ranked by stat
  weights until there's an AoE sim); a Holy or Discipline Priest's **Tank** box ranks gear for
  healing the tank.
- **Tier 0.5 hand-ins**, every class and both factions: a tier 0.5 piece names the quest that gives
  it, and its to-do lists the dungeon set pieces you still need to hand in. The hand-in items get a
  tooltip line so they don't get vendored.
- **A consumable plan** sized to your raid night length (3 hours by default). Buffs of the same stat
  don't stack, so you choose one per stat. Flask, food and weapon buffs are one choice each; a
  dual-wielder gets the weapon buff on both hands, Rogues get Instant and Deadly Poison. Winterspring
  Jujus are left out until you tick **Include Winterspring Jujus**. You can switch consumables off:
  the score is then gear and enchants only, with no consumable to-dos and no buff bar.
- **Buff reminders**: a bar of missing consumable buffs, hidden in combat. A stone, oil or poison
  button applies it to the right weapon in one click. Show it never, in dungeons and raids (the
  default) or everywhere.
- **Attunement blockers**: a `Blocked:` line for Onyxia while you lack the Drakefire Amulet, with
  progress through the quest chain for your faction.
- **Stat weights per spec**: the sim rankings where a sim exists, else SimGear's simmed weights; the
  MythicSim or Sixtysim preset (Feral); or your own. Choosing other weights sets the sim aside for
  that spec or setup.
- **Spec detection** from talents for each talent group, with a manual override.
- **Below level 60** Prepped plans your pre-raid BiS instead of scoring readiness (see "Below level
  60").

## Install

1. Install **SimGear Forever** (CurseForge). Prepped reads its per-class data addons
   (`SimGearForever_<Class>`) and loads the one for your class when needed.
2. Install Prepped from CurseForge, or copy the `Prepped` folder from a release zip into
   `World of Warcraft/_forever_/Interface/AddOns/`.
3. Log in. The tracker appears, and the first login on an account prints one line saying where
   things are. `/prep` toggles the tracker. The minimap addon menu works too: left-click toggles the
   tracker and right-click opens the options.

The release zip also holds nine small data addons, `PreppedBackup_<Class>`: a snapshot of
SimGear's level-60 gear data for each class. Prepped loads yours only when SimGear's own data is
missing or not in the shape it expects, and the tracker badge then reads "Snapshot" instead
of "SimGear live" (the snapshot's date and the reason are in the badge's hover). Keep them
installed; they cost nothing while SimGear works.

## Options

`/prep options`, the gear icon on the tracker, or a right-click in the minimap addon menu. Three
tabs; the window opens on the one you used last.

- **Gear** (this character): **Spec and stat weights**, one row per setup (`Equipment set`, spec,
  stat weights, the AoE or Tank box) and a `Your gear` / `Other gear` row for the talent group's
  spec, chosen or detected; `+ Add equipment set` adds a setup. Setting a row's weights to Custom
  opens the `Custom weights · <setup>` panel beside the window. Then **Leave out of BiS**:
  Reputation items, Darkmoon Faire items, Profession BoP items, PvP rank items and Nexus Crystal
  enchants, and **Raid loot**. With setups, **Filters for** picks whose choices the boxes show: every setup follows
  `All sets` until you untick **Use the All sets filters** for it.
- **Consumables** (this character): **Count consumables**, then **Raid night** in hours, **Include
  Winterspring Jujus**, and **Picks for <setup>**, the one stat at a time choice of buff (closed by
  default; it shows how many are your own picks).
- **Display** (all characters): **Tracker** (Show tracker, Lock position, Size, Reset positions),
  **Buff bar** (Off, Dungeons and raids, Everywhere), **Item tooltips** (Prepped lines on item
  tooltips, and Other specs and setups only while Shift is held), **Alerts** (Chat alert when a BiS item
  drops), then About and **Restore defaults**.

## Commands

| Command | What it does |
| --- | --- |
| `/prep` | Show or hide the tracker |
| `/prep options` | Open the options window (`/prep o` works too) |
| `/prep spec <name>` or `/prep spec auto` | Pick the spec for your current talent group, or go back to detecting it |
| `/prep weights` | Show the stat weights in use |
| `/prep weights <stat> <value>` | Set one weight in your Custom set and switch to it (`/prep weights simgear` switches back) |
| `/prep setup` | List your setups: equipment sets that each score as a spec with its own weights and picks. A setup with AoE ticked reads `AoE (weights, no sim yet)` while its spec has no AoE sim. The options window's Gear tab does the same |
| `/prep setup <equipment set> <spec> [weights]` | Add or change a setup, e.g. `/prep setup RAWRTHREAT bear mythicsim`. While that set is worn, Prepped scores that spec and weights with that setup's own slot and consumable picks. The set you last equipped from the equipment manager (or `/equipset`) is the one scored, even with a piece swapped by hand; before you've equipped one, the set with the most pieces on counts; item tooltips show your other setups too, each against its own equipment set. A new setup starts from a copy of the spec's weights and picks. `/prep setup remove <equipment set>` removes one |
| `/prep pick` | List your picks: slots where you chose your own target instead of Prepped's BiS |
| `/prep pick <slot> <item link>` or `/prep pick <slot> auto` | Make an item your target for a slot (say a cheaper BoE), or go back to Prepped's BiS. Slots: head neck shoulder back chest wrist hands waist legs feet ring1 ring2 trinket1 trinket2 mainhand offhand ranged. Right-clicking a row in the slot panel does the same from a menu |
| `/prep pick <slot> enchant <name>` or `auto` | Make an enchant your target for the slot, or go back to Prepped's pick |
| `/prep equip` | Put on the best gear in your bags for the spec Prepped is scoring (the Equip best button under the slot panel does the same). Bind-on-equip items stay in your bags; out of combat and from level 60 only |
| `/prep buffs never`, `instances` or `always` | When the buff reminder bar shows (Off, Dungeons and raids, Everywhere in the options) |
| `/prep reset` | Put the tracker and buff bar back where they started |
| `/prep debug` | Open a window with what Prepped sees (versions, client, data, spec, the BiS per slot, the first error with its stack), selected so Ctrl+C copies it for a bug report |

If another addon already uses `/prep`, Prepped says so and you can use `/prepped` instead.

## Reporting a bug

Open an issue on [GitHub](https://github.com/JustinWhittecar/prepped/issues/new/choose) and pick
**Bug report** or **Wrong BiS or score**. The form asks for:

- your Prepped version (next to the title in `/prep options`) and SimGear Forever version (in the
  game's AddOns list),
- your class, spec and client language,
- what `/prep debug` shows (it opens a window you can copy from),
- any Lua error, from BugSack or the game's error window.

SimGear Forever's own bugs go to its Discord, linked from its CurseForge page.

## Versions

From 1.0, Prepped follows semantic versioning. A major version (2.0) may reset saved settings or
rename a slash command, and the CHANGELOG says what to redo. A minor version (1.1) adds features
or changes BiS picks; a patch (1.0.1) fixes bugs. Betas are tagged `-beta` and go to CurseForge's
beta channel.

## How the score works

**Which item is BiS.** For every DPS spec except Smite, Feral bear and Holy and Discipline Priests,
BiS comes from sim rankings: prepped-sim runs wowsims/forever on each slot's real gear options, one
slot at a time with the rest of the best set on, and ships the results in `Prepped/data/sim/`. DPS
specs are simmed against a level-63 boss with full raid buffs and no world buffs. Bears are ranked by
damage taken from a boss built from real kills, among sets that hold enough threat. Holy and
Discipline Priests are ranked by how much they heal against healing demand measured from real boss
kills (a model, not a full healing sim). An item within 0.5% of the best set reads `≈ BiS`, and if a
set that close keeps gear you wear, BiS keeps your pieces. Items the sim hasn't ranked are estimated
from weights and marked `~`; an estimate never ranks above the sim's own BiS. The other specs, an AoE
setup, and any spec where you chose other weights take the item SimGear's scoring puts highest.

**% of BiS.** Tooltips and the slot panel show every item as a share of its slot's BiS: how much of
that best item it's worth, so 100% is BiS and higher is always better, for every spec. For a spec
without a sim that's the item's points over the BiS's points. For a sim spec the sim's difference
(in DPS, healing or damage taken) is put on the same footing by valuing the slot's BiS at its weight
points times the sim's own figure per point, so an item the sim didn't rank reads exactly its weights
share. Only BiS itself reads 100% (a near miss shows a decimal, `99.6%`), and nothing reads below 0%.
The difference itself is in the slot's detail line (`Worn: X (80% of BiS, -12 DPS vs BiS)`), and the
legend's hover says what the figure means for your spec.

**Prep %.** Everything is scored in SimGear's points for your spec, including when BiS comes from
the sim, so the tracker and the slot panel agree. An item's points are its stats times SimGear's stat weights,
using SimGear's own scoring code, including its hit cap handling. Your gear score is the points of
what you wear. Enchants and consumables are scored the same way, from the stats they give. Prepped adds up those three
parts and divides them by the same three at Pre-raid BiS: each slot's BiS (above) among what your
filters allow, the best enchant for it, and a full consumable plan. 100% means
nothing on the list can raise your score further. Each to-do shows its own gain on the same scale.
When two items score exactly the same (to a millionth of a point), ties go to the lower item ID, so the
pick never changes from one load to the next; the same goes for enchants (lower spell ID) and
consumables. Equip best still keeps what you wear on a tie.
When you choose other stat weights, they're scaled to SimGear's worth of one attack power and used in
place of SimGear's. Item effects SimGear doesn't value, such as some bear trinkets, get hand-set
values from `Prepped/data/Overrides.lua`.

## Below level 60

Many players start collecting pre-raid gear well before 60, so Prepped plans for it from level 50:

- **1-49:** the tracker reads `Prepped · pre-raid planning from level 50`, with nothing to open.
- **50-59:** the header reads `Pre-raid BiS 4/16 · Lv 55`: the targets you own (worn, in your bags or
  in the bank) out of your Pre-raid BiS. The open list shows the Onyxia blocker, then up to eight
  missing targets you can use now (`Name · where`, biggest level-60 gain first), and one line for the
  rest (`+6 more at 56-60`).
- **Tooltips** (any level below 60) get a line only on a target, saying when you can use it:
  `Prepped (Cat): pre-raid BiS · usable now`, `usable at 58` or `from a level-60 quest`. Hand-in
  and source lines are as at 60.
- **Loot alert:** `[Item] dropped: pre-raid BiS for Cat (usable at 58), keep it`.
- **Slot panel:** the same rows, with a status column (`✓ worn`, `✓ bags`, `✓ bank`, `now`,
  `Lv58`, `quest Lv60`) in place of % and gain.
- No readiness %, gains, bag arrows, buff bar or Equip best until 60. At 60 one chat line, once per
  character, says scoring is on: `Prepped: level 60. Readiness scoring is on: Prep 47%.`

## Credits and licences

Prepped is free software under the **GNU GPL, version 3 or later** (see `LICENSE`).

- **[SimGear Forever](https://www.curseforge.com/wow/addons/simgearforever)** by Flavius and
  contributors provides the item data, sources and gear scores Prepped reads at runtime. Its scoring
  code is copied unmodified into `Prepped/vendor/SimGear/` under the **MIT licence**. See the
  `LICENSE` and `README` files there. SimGear's item data is derived from cMaNGOS and is GPL-3.0-or-later.
- **[MythicSim](https://mythicsim.com/wow-forever/)**: SimGear's stat weights and set bonus values
  come from MythicSim sims. The "MythicSim" weight preset is converted from its level-60 feral
  stat-priority pages, and the hand-set effect values in `data/Overrides.lua` are calibrated to them.
- **[Sixtysim](https://sixtysim.com/)** (WoWSims Forever): the "Sixtysim" weight preset is converted
  from its level-60 feral stat pages.
- **[cMaNGOS classic-db](https://github.com/cmangos/classic-db)** (GPL-3.0), commit `ec4f596146`:
  the reputation, profession and Darkmoon Faire lists (`data/Lists.lua`), the attunement quest chains
  and the excluded-item review.
- **ProfPlanner** community data: Forever consumable item IDs.
- **RankedBoost**'s WoW Forever consumables guide: consumable values and durations.

World of Warcraft is a trademark of Blizzard Entertainment. Prepped is not affiliated with Blizzard
or with the SimGear Forever authors.

## Translations

The interface is English only for now. Game text Prepped reads (the Well Fed buff, an item's
`Classes:` and `Set:` lines) is matched in the client's own language, so German, French and other
clients work. `Prepped/Locales/enUS.lua` defines `ns.L`, which returns the
key itself for any string without a translation. It loads first in the `.toc`. Strings will move
there module by module once the UI settles: `print("tracker shown")` becomes
`print(L["tracker shown"])`, which still prints the same English until a locale file sets the key.
A new language goes in `Prepped/Locales/<locale>.lua`, listed after `enUS.lua`. It starts with
`if GetLocale() ~= "<locale>" then return end` and sets only the keys it translates.

## Maintainers

### Layout

`Prepped/` is the addon. `test/` holds the tests (`./run_tests.sh`, luajit) and `tools/` holds the
build and data scripts. `.pkgmeta` packages `Prepped/` and the `PreppedBackup_<Class>/` data addons
into one zip and leaves out tests, tools and repo files.

The tests need SimGear's class data installed. They read
`~/WoW/_forever_/Interface/AddOns/SimGearForever_<Class>/`, or the directory in `PREPPED_SIMGEAR_DIR`.
With `PREPPED_TEST_DATA=backup` they read Prepped's own snapshot (`PreppedBackup_<Class>/Data.lua`)
instead; CI does that, so it needs no CurseForge download key. Run them against the installed
SimGear before a release.

### One-time setup

1. Create the GitHub repo and push.
2. CurseForge project: `preppedforever`, ID 1829038 (in `Prepped/Prepped.toc`). Logo: `art/logo-400.png`.
3. Wago (optional, not set up yet): create the project, add a `## X-Wago-ID:` line to the .toc and
   the `WAGO_API_TOKEN` secret.
4. Add the repository secrets:
   - `CF_API_KEY`: a CurseForge upload API token (https://authors.curseforge.com/#/settings/api-tokens).
     The workflow passes it to the packager as `CF_API_TOKEN`, which replaces the deprecated
     `CF_API_KEY` variable name.
   - `WAGO_API_TOKEN` (only with Wago): a Wago Addons API token (Wago developer dashboard).
   - `CF_CORE_API_KEY`: a CurseForge **Core** API key (https://console.curseforge.com), a different
     key from the upload token. Only the SimGear-watch workflow uses it. That workflow also needs
     Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests".

### Release steps

1. Move the `Unreleased` notes in `CHANGELOG.md` under a heading named exactly for the tag version,
   e.g. `## [0.1.0-beta] - 2026-12-01`. The release job fails without one.
2. Commit, then `git tag v0.1.0-beta && git push origin v0.1.0-beta`.
3. `.github/workflows/release.yml` checks that the secrets and toc IDs are present, runs the tests,
   then runs `BigWigsMods/packager@v2`. The packager builds the zip, uploads it to CurseForge and Wago
   and attaches it to a GitHub release. A tag containing `beta` or `alpha` uploads as that release
   type.
4. Check that `docs/curseforge-description.md` and the screenshots match this version, and update its
   "What's new" block. The packager uploads the zip and the changelog, not the description: paste the
   page into the CurseForge project's description by hand.

The `.toc` version is `@project-version@`, which the packager replaces with the tag. In a git
checkout loaded straight into the game, the options title shows the literal `@project-version@`.

To build locally without uploading, clone https://github.com/BigWigsMods/packager and run
`release.sh -d` from the repo root. The zip lands in `.release/`.

### Game versions for Forever (checked 2026-11-23)

The packager takes the game version from the `.toc`'s `## Interface:` line. It turns `16001` into
`1.60.1` and files it under the Forever game type, because any `16???` interface counts as Forever.
It then looks that version up on each site:

- **CurseForge**: game version type `88568` (Forever) in CurseForge's `/api/game/wow/versions`. If
  `1.60.1` isn't listed, it falls back to the nearest lower Forever version, then the highest.
- **Wago**: the `forever` patch list from `https://addons.wago.io/api/data/game`, with the same
  fallback, sent as `supported_forever_patches`.
- **WoWInterface** has no Forever game type, and the packager skips Forever there.

Forever support first shipped in packager v2.6.0 (commit `7391c8d`, "Add WoW Forever support
(#202)", 2026-09-17). The current release is v2.7.0 (2026-11-04), and the `v2` tag used here points
to it.

**What's confirmed:** CurseForge has a Forever game version `1.60.1`. The SimGear Forever page lists
its 0.16.0 file (21 Nov 2026) under game version "1.60.1", and other Forever addons on CurseForge
target Interface 16001. **Not confirmed:** whether Wago's `forever` list contains `1.60.1`. The
packager has code for it, but this was not checked against Wago's API. Check it on the first
release: the job log prints `WARNING: No Wago game version match` if it isn't listed.

Sources:
- Packager source, `release.sh` v2.7.0: `toc_to_type` (`16???` → forever), `upload_curseforge`
  (`forever) game_id=88568`), `upload_wago` (`supported_${wago_type}_patches`):
  https://github.com/BigWigsMods/packager/blob/v2.7.0/release.sh
- Packager README, multi-interface example including `16001` "Forever Beta":
  https://github.com/BigWigsMods/packager#readme
- SimGear Forever on CurseForge (project 1754471, file game version 1.60.1):
  https://www.curseforge.com/wow/addons/simgearforever
- Forever addons on CurseForge declaring Interface 16001, e.g.
  https://www.curseforge.com/wow/addons/keepward and
  https://www.curseforge.com/wow/addons/macro-manager-forever

### When SimGear releases

SimGear Forever publishes on CurseForge only (project 1754471). There's no public source repo or
GitHub releases page; bug reports go to its Discord. `.github/workflows/simgear-watch.yml` runs
hourly (and on demand). It reads the project's files through the CurseForge Core API
(`tools/simgear_cf.sh latest`: the newest release-type file by upload date). SimGear uploads its
release candidates (`0.19.2-rc1`) as release-type files, and Prepped follows them (owner 2026-12-06).
When that version isn't `tools/simgear-pin.txt`'s, the workflow:

1. downloads it (`tools/simgear_cf.sh fetch <version> <dir>`) into a folder laid out like the game's
   `Interface/AddOns`;
2. runs `tools/simgear_update.sh <version> <dir> <report.md>`, which copies the vendored files into
   `Prepped/vendor/SimGear/` (the list is in the script and in that folder's README; SimGear's
   `data/enchants.lua` becomes `EnchantData.lua`), sets `PIN` in `tools/build_backup.lua` and
   `Prepped/SimGearPin.lua` (the "tested with" version `/prep debug` prints), bumps the
   pin, rebuilds the backup data addons, and runs `./run_tests.sh` against the download and with
   `PREPPED_TEST_DATA=backup`, `test/backup_test.lua`, and the smoke run for every class;
3. all green: pushes `simgear/<version>` and opens a pull request into the branch it ran on (`main`
   on the schedule), with the vendored diff, the results and a checklist: review the scoring
   changes, check in game, CHANGELOG, release. Anything red: opens one issue for that version with
   the failing output, or updates it while it's open, and the run fails.

Then prepped-sim's `simgear-follow.yml` (every 15 minutes) sees the open `simgear/<version>` pull request and
reruns every spec's sim on that branch, two at a time; each spec's sim PR goes into the
`simgear/<version>` branch and is merged there, and once all are in it comments on the SimGear pull
request. So that one pull request ends up with the new SimGear data and the sim rankings made from it.

It never merges or releases. A version that already has a `simgear/<version>` branch or pull request
(open, merged or closed) is left alone, so re-runs do nothing; to redo one, update by hand (below).
The `version` input picks a version, and `dry_run` does everything but the push, pull request and
issue, even for the pinned version (the report is the run's summary; re-doing the pin should
change nothing but the backup's built date): `gh workflow run simgear-watch.yml -f dry_run=true`.

**Checks on the pull request.** GitHub starts no workflows for a push or pull request made with the
workflow's own token, so Tests wouldn't run on it. The workflow starts Tests itself on the new branch
(`gh workflow run test.yml --ref simgear/<version>`, the one event that token may trigger), and the
run shows on the branch's commit. If no check shows on the pull request, close and reopen it (that
`pull_request` event is yours, so Tests runs), or run `gh workflow run test.yml --ref simgear/<version>`.
Pull requests from the workflow need **Settings > Actions > General > Workflow permissions > Allow
GitHub Actions to create and approve pull requests** turned on, and the `CF_CORE_API_KEY` secret.

By hand, with SimGear installed in the game: `tools/simgear_update.sh <version>
~/WoW/_forever_/Interface/AddOns`. The backup data addons alone are rebuilt with
`luajit tools/build_backup.lua [AddOns dir]` (pinned by `PIN` in the script; `--any-version` to
override), then `luajit test/backup_test.lua` checks that every spec's BiS from the backup matches
the live data. Rebuilding one release gives the same files every time, except the built date.

### Harvesting Forever items

Forever sends some items (the tier 0.5 upgrade sets, 2267xx) from the server only, so SimGear's
pipeline never sees them. Prepped asks the game about them itself. These commands are for
maintainers and aren't in the in-game help:

1. In game: `/prep harvest` scans the default range (226700-226900). `/prep harvest <from> <to>`
   scans a custom range of up to 20000 IDs. With a vendor's window open, `/prep harvest vendor`
   records its stock and prices.
2. `/reload` so the results are written to the account's `SavedVariables/Prepped.lua`.
3. From the repo root:
   `luajit tools/forever_items.lua "<WoW>/_forever_/WTF/Account/<ACCOUNT>/SavedVariables/Prepped.lua"`.
   This regenerates `Prepped/data/ForeverItems.lua` and `Prepped/data/VendorSources.lua`. Don't
   edit either file by hand.
4. Run `./run_tests.sh` and commit.

Other tools: `tools/build_lists.py` regenerates `data/Lists.lua` from cMaNGOS,
`tools/build_unique.py` regenerates `data/UniqueEquipped.lua` (unique-equipped groups) from wowsims/forever's item
database,
`tools/smoke.lua` loads the whole addon against stubbed WoW API calls, `tools/matrix.sh` plays every
class and spec through those stubs (Alliance and Horde, dual-wielders, talent group 2, the backup data
modes; CI runs it, and `tools/matrix-expected.tsv` lists the known bugs it still finds), and
`tools/simgear_crafted.lua` lists SimGear's crafted items.
