# SPEC: prepped-sim — modelled gear rankings for Prepped

Status: agreed with the owner 2026-12-04 (grill session); revised the same day after a PM, design and engineering review.
All review decisions are settled. This file moves to the `prepped-sim` repo once that repo exists.

## 1. Goal

Prepped owns its primary sim. Prepped recommends gear by **simulating real gear options**, not by applying stat
weights. Stat weights are used only to choose where the search starts and which candidates it tries, and as a
labelled fallback. They never decide a ranking.

Non-goals for now:
- a public sim website
- personal sims of a player's own gear (the design leaves room for a later export/import string)
- forking the engine

## 2. Architecture

| Piece | Decision |
|---|---|
| Engine | Upstream [wowsims/forever](https://github.com/wowsims/forever) (MIT, Go), used at a **pinned tag** as a dependency and not forked. `prepped-sim` is a **Go program that imports `sim/core` and `sim/core/bulk`**, because `wowsimcli` has no bulk or stat command (v1.0.25 only offers `sim`, `siml` and `decodelink`). CI checks out the tag and generates the protos first (`sim/core/proto/*.pb.go` is gitignored; see the `makefile` proto step). Fixes go upstream as PRs. Fork only if upstream refuses or stalls a fix that changes Prepped's numbers. |
| Pipeline repo | New **public** repo `prepped-sim`. Holds the pinned engine tag, the reference profile, the spec map (§4), the Forever facts ledger, the search code, the overrides and the GitHub Actions workflows. Public so the Actions minutes are free. |
| Compute | GitHub Actions standard runners: 4 vCPU each, at most 6 h per job. The limit of 20 jobs at once is **per account**, so Prepped's own CI shares it. Each bulk race runs inside one process. To split the work, fix 2–3 slots per job, return each job's top 40, then re-race the combined list in one final job. All jobs share seeds, so results from different jobs are comparable. |
| Trigger | Manual `workflow_dispatch`, given an upstream tag. A weekly scheduled run is added once manual runs are reliable. GitHub disables scheduled workflows in a public repo after 60 days with no activity. |
| Handoff | A passing run opens a **PR against Prepped** with the regenerated data files and a change report, using a fine-grained PAT or a GitHub App token scoped to Prepped's contents and pull requests (`GITHUB_TOKEN` can't open a PR in another repo). The token also lets Prepped's own CI run on that PR. **The maintainer** reviews, merges, and releases through Prepped's normal tag → `release.yml` flow. Each run's PR goes into **main** (owner, 2026-12-07) from the rolling branch `sim/<SPEC>` and changes only that spec's `data/sim/<SPEC>.lua` (§10); a run that isn't a full search opens a draft. |
| Delivery | Results ship inside Prepped's data files. No website. If a run fails, **the last good data stays in place** with its provenance stamp (§10). |
| Reproducibility | Every run uses a **fixed RNG seed** (`fixed_rng_seed`; the CLI picks a random seed unless one is set). The same seed, tag and inputs give identical results at any thread count (checked 2026-12-04: 502.12259431559335 DPS at GOMAXPROCS 1, 4 and 20). The change report records the seed, upstream tag, Go version and runner image. |

## 3. Item data

The two databases have separate jobs:
- **Prepped is authoritative on which items exist and how players get them.** That covers SimGear Forever data, the `/prep harvest`
  server-only items, `data/Excluded.lua`, `data/Overrides.lua`, sources, rep, attunement, and pattern/spec rules.
  Prepped exports these as the candidate list.
- **Upstream is authoritative on stats and proc effects** for simulation.
- **Items are identified by ID, not by siml name.** Requests use `RaidSimRequest` protojson with item IDs, enchant effect IDs and
  `random_suffix`.
- **CI checks the two against each other, but only for the spec's candidates.** It compares Prepped's `raw` stats with upstream
  `db.json` `scalingOptions.0.stats`.
  - A **stat mismatch** fails the run and becomes a ledger entry.
  - A **missing item** fails the run only if weights put it in its slot's top K. Any other missing item is marked
    "estimated", listed in the change report and recorded in the ledger. As of 2026-12-04, 72 of the 216 harvested Forever items are
    missing upstream (for example 226815–226822, the Feralheart pieces), so a hard gate on every missing item could never pass.
  - **Missing-item triage (milestone 1, cat's candidates first):** upstream has seen these IDs (they're in
    `assets/database/item_first_seen.json`) but removes them when it builds the database. The likely cause is `DropLowerSameNameSets`
    (`tools/database/overrides.go`), which drops the lower set of two same-named sets unless the item is in `ItemAllowList`. Sort each
    missing item into one of three cases: "upstream dropped a duplicate", "not in upstream's data at all", or "Prepped ID is stale". Check in game which ID
    actually drops. A live item goes upstream as an `ItemAllowList` (or overrides) PR, batched. A stale ID is fixed in Prepped's data.
    Items waiting on a PR stay "estimated".

## 4. Reference profile

Every ranking is made against one shared reference profile. CI never sees a player's character.

- **Encounter, single target:** one level-63 raid boss, 5 min ±20% (`duration 300`, `duration_variation 60`),
  for every role.
- **Encounter, AoE:** 4 targets (`Encounter.targets` is a list), `duration 60`. No longer than about 1 min.
- **Raid:** one faction-neutral raid with a standard 40-player raid's class buffs. Both factions have paladins and shamans, so the raid
  gets blessings **and** totems. **No world buffs**, because they don't apply in Forever raids.
- **Consumables:** read from Prepped's own consumables data for the spec, with the same role, floor and Jujus-filter
  rules, so gear and consumable recommendations can't disagree. Requests built by `prepped-sim` set them explicitly (siml runs
  leave out the potions and conjured items the upstream site adds).
- **Filters:** the reference best set uses **Prepped's default filters**, the exclusions most players leave ticked (see §5 step 6 for other filter states).
- **Race:** one reference race per spec (the best racials, since every class is on both factions). The **weapon slot only**
  is also run once per race that has a weapon-type racial. No Blood Elves; Skyborne races are on both factions.
- **Faction: Alliance** (the owner's; 2026-12-07). Races span both factions on Forever, so the race says nothing about
  it; the faction only decides which items a set may hold. Prepped's export runs as Alliance (`tools/smoke.lua`'s
  `UnitFactionGroup`), so the other side's items (Horde PvP vendors, Horde reputation rewards: SimGear's reps, and
  Prepped's list for Alterac Valley and Arathi Basin, `SimGear.FACTION_SIDES`) are left out like any unavailable item.
  Each run names its `faction`. A Horde player reads the same run: Alliance-only items in its best set are hidden for
  them (`Bis.hiddenBy`'s "unavailable"), weights fill those slots, and the rankings header says "Ranked for Alliance:
  Alliance-only items fall back to weights". Per-faction runs (a Horde case, or mirrored items such as Stormpike and
  Frostwolf Insignia) are a later choice for the owner. Before 2026-12-07 the export let Alterac Valley's Frostwolf
  items through (the bear's first run wore both insignias); Warsong Gulch's rewards rely on SimGear's reps, since
  Prepped's list tags both sides' Warsong Outriders.
- **Professions:** none. Profession-locked items stay in the candidate list, tagged, and Prepped hides them unless
  the player has the profession.
- **Spec map:** a pinned file mapping each Prepped spec to its upstream spec, talent string and APL. Upstream specs don't map one
  to one; mage, for example, is a single `dps` spec with arcane, deepFire, ffb and frost APLs.
- **Rotation and talents:** upstream's default APL and talents for each spec, pinned with the engine. `prepped-sim` can add
  an **override for a single spec**, but only with evidence (for example logs), recorded the same way ledger entries are.
- **Enchants:** a default enchant per slot during the gear search, then a separate enchant pass (§5).

## 5. Search

Built on upstream's `sim/core/bulk`:
- It builds every combination per slot, including ring and trinket pairs with unique and limit-category checks, 2H versus MH+OH, and enchants.
- It compares sets at **common seeds by paired differences**.
- It **races adaptively**: weak candidates drop out early, and the leaders run until their order settles at **3 paired standard
  errors** (`ranking.go`). That replaces the fixed 1k/10k passes and is about 4× cheaper.

For each spec, tier and encounter:

1. **Seed:** Prepped's top item per slot by SimGear's weights.
2. **Slot-by-slot improvement:** for each slot, race the top K candidates in place. Set bonuses, weapon setups (2H versus
   MH+OH) and ring and trinket pairs are tried as **groups**. Keep a swap only if it wins outside its tie group (3 paired SE).
   Repeat until a full pass changes nothing.
3. **Exhaustive check around the result:** race every combination of the **top 2 per slot**, single target only. That is
   2^14 ≈ 16k combinations, because rings, trinkets and weapons each count as one group, so it is not 2^17.
4. **Enchant pass:** for each slot, race the enchants Prepped's rules make available (no Nexus enchants, rep and pattern
   checks) on the best set, and keep the best one.
5. **Per-slot rankings:** race each slot's alternatives with the best set as the **baseline**. Each row gets its delta and
   `paired_error_to_baseline`, and it is flagged **"≈"** when |delta| < 3 × that error. This is also the fallback order when a player filters an item out.
6. **Filter cases:** group the filter combinations by **which best-set items they remove**. Expect 2–5 distinct cases per spec,
   not 16. For each case, open up the slots that lost an item and the slots tied to them (other set pieces, or slots that carried
   hit-cap gear), keep everything else fixed, and race them. That takes minutes per case. A row that fits no case is tagged "estimated".
7. **Consumable values:** for each consumable, one paired sim against the best set with full consumables, taking that one away.
   That is about 20–40 sims per spec. These values are used for tooltips and ordering (see §10 on readiness).

**AoE runs** use steps 1, 2, 4 and 5 only. A **quick mode** (steps 1, 2, 4 and 5) is also available for fixes between full releases.

Cost basis, measured 2026-12-04 with `wowsimcli` v1.0.25 on an i7-12700KF:
- a 5-min feral cat fight takes about 21 ms of CPU per iteration on 20 hyperthreaded threads, or **about 11.4 ms on one P-core**;
- the per-fight stdev is about 14.5 DPS on 502 DPS;
- with racing, the exhaustive check is about 3.8M iterations per spec instead of 16.4M at a flat 1k each (upstream's `ranking.go` cost model);
- exhaustive search over the top 3 per slot or more is out of scope (about 28,000 CPU-hours per spec).

**Desktop figures are only indicative.** A standard runner's 4 vCPUs are 2 cores with SMT. Throughput is measured on a GitHub
runner in milestone 1, before any release cadence is promised.

## 6. Ranking objective by role

| Role | Ranked by | First release |
|---|---|---|
| DPS | DPS | Yes |
| Tank | Lowest TMI among sets whose TPS is at or above a threat floor (owner 2026-12-07; not chance of death), against a boss model calibrated from UBRS boss kills and checked against the bear-tanked ones. TMI is computed in prepped-sim, with no upstream PR (prepped-sim SPEC §6 "Tanks"). | **Feral bear only** (owner 2026-12-07; prepped-sim #12), quick mode: `data/sim/FERAL_BEAR.lua` ships when its handoff PR is merged. Warrior and Paladin Protection stay on SimGear weights (prepped-sim #13: the model over-predicts warrior damage taken, and no paladin-tanked logs exist). Re-checked against the raid that opens 2026-12-09. |
| Healer | Effective HPS (no overhealing) among sets that last the fight on mana, against a healing-demand profile for each role: **tank healer** and **group healer**, measured from UBRS boss kills (owner, 2026-12-07). **Cap, then headroom** (user 2026-12-07): sets that last and cover the demand rank first, by how much more they could heal; the rest after, by capped effective HPS. A model on upstream's raw healing, not a full healing sim (prepped-sim SPEC §6 "Healers"). | **Priest Holy and Discipline** (milestone 5, quick mode): each spec's file holds both profiles, and ships when its handoff PR is merged. Paladin, Shaman and Druid healers have no healing sim upstream and stay on SimGear weights. Re-calibrated on raid logs after 2026-12-09 (prepped-sim #6). |

## 7. Tiers

Cumulative candidate lists: **Pre-raid** (dungeons, rep, crafted, T0.5, PvP), then "up to raid 1", "up to raid 2",
and so on. Each tier gets its own best set and per-slot rankings. A raid tier is added once Prepped has its loot data.
There is **no tier selector until a second tier exists**. After that it defaults to "Auto", with a manual override in Setups.
Inferring the tier from attunements and progress is an open item (§12).

## 8. Getting Forever right

- **Forever facts ledger** in `prepped-sim`. Each entry records the fact, its source (in-game measurement, Blizzard post, log,
  or user statement) and the date. A failing fact blocks regeneration and becomes an upstream PR or an override. There are two kinds of entry:
  - **Engine facts**, each with a test against the engine:
    - 10 rating per 1% hit, expertise and haste; 14 per 1% crit. Tested with `ComputeStats` final stats.
    - Hit cap 8% against a level-63 boss. Tested with a stat sweep that flattens at 8%.
    - Weapon DPS gives about 14 cat AP per point (logs, 2026-11-26). Tested with a same-seed paired sim of +1 weapon DPS against
      +14 AP, which must be equal within the paired error.
    - Dire Bear Form multiplies enchant armor ×4.6 (in game, 2026-12-02). Tested with `ComputeStats` in Dire Bear Form.
  - **Data facts**, tested against Prepped's candidate export and the reference profile:
    - Manual Crowd Pummeler doesn't work on Forever.
    - Major Troll's Blood isn't in the game.
    - No Blood Elves; upstream's `Race` enum still has `RaceBloodElf`, and it must never be the reference race.
    - Skyborne races are on both factions; paladins and shamans are on both factions.
    - World buffs don't apply in raids.
- **Combat-log checks:** a script compares the maintainer's logs (swing damage, crit rate, procs, armor) with sim
  predictions for the same gear. Each confirmed discrepancy becomes a ledger fact. This is the only real ground truth, so it is part of milestone 1.
- **MythicSim cross-check (advisory):** for each spec, the best set and top alternatives in each slot are also run through
  [mythicsim-forever-engine](https://github.com/sage3648/mythicsim-forever-engine) (MIT). Rank flips or gaps over 2%
  are listed in the change report as "investigate". They never block a run. The two engines share lineage, so agreement between them is weak
  evidence and disagreement is the useful signal. It needs its own input adapter, so it is **not part of milestone 1**. Run it once by hand after milestone 1, then add it to CI.

## 9. Change report (in every Prepped PR)

For each spec, tier and encounter:
- which picks moved, and by how much DPS/TMI/HPS
- the cause of each move: upstream tag, Prepped item data, reference profile, override, or ledger change
- missing-upstream items that were marked estimated, and (from milestone 2) MythicSim "investigate" flags
- the pinned upstream tag, seed, Go version, runner image, ledger version and run ID

The report also produces a **plain-language player changelog entry** for the release notes, for example
"Cat: Blackstone Ring replaces X (+0.8%)".

## 10. Prepped changes

**Data**
- The best set per spec, tier, encounter and filter case, plus per-slot rankings. Each row carries its **DPS/TMI/HPS difference
  within the slot**, measured against the best set with the rest of that set equipped, plus an **"≈" flag**.
- Keep the top 15 per slot, at 0.1 precision. That is about 5.5 KB per spec, tier and encounter, and about 300 KB per tier for all DPS specs and both encounters (`data/` is 336 KB today).
- Each consumable's simmed DPS value.
- **Near ties:** each filter case may carry a `near` list, the alternatives to its best set within **0.5% of its figure**
  (owner 2026-12-07, one share for every role: about 4.8 DPS on cat, 7 TMI on bear), best first.
  A typical one keeps a set bonus the player already wears.

**One file per spec** (owner, 2026-12-07): `data/sim/<SPEC>.lua`, generated by prepped-sim and never edited by hand,
sets `ns.SimRankings[SPEC]` and leaves the other specs alone, so one spec's run never rewrites another's.
`data/SimRankings.lua` is a hand-written index that makes the empty table; `Prepped.toc` loads it, then every DPS spec's
file, the simmed healers' (`HOLY`, `DISCIPLINE`) and the bear's (`FERAL_BEAR`), each a stub until that spec's first run (`test/sim_files_test.lua`
checks the list). prepped-sim's handoff opens a PR
into **main** that changes only its spec's file, and refuses a spec the toc doesn't list.

**`data/sim/<SPEC>.lua` format**:
```lua
ns.SimRankings = ns.SimRankings or {}
ns.SimRankings[SPEC] = { [tier] = { [encounter] = {
  upstream = "v1.0.25", run = "2026-12-06", seed = 20261204, tier = "Pre-raid", encounter = "single target", dps = 600,
  cases = {
    { filters = { "", "pvp" }, best = { [inv] = itemID, ... },
      near = { { diff = -1.8, swap = { [3] = 226790, [8] = 226794, [9] = 226788 } }, }, },  -- optional
  },
  slots = { [inv] = { { itemID, delta, tie?, offHand? }, ... } },  -- rings under 11, trinkets under 13
  enchants = { [inv] = { { enchantID, gain, tie? }, ... } }, consumables = { [itemID] = dps }, estimated = { [itemID] = true },
} } }
```
- `cases[i].filters`: the gear-filter combinations (sorted names joined by `+`) the case covers; `cases[1]` is the reference.
- `best`: inventory slot to item ID (rings 11/12, trinkets 13/14, weapons 16/17, relic 18).
- **A healer run** (milestone 5, issue #29) is keyed by its healing-demand profile, `tank` or `group`, in place of the
  encounter, and adds `role = "healer"`, `profile`, `metric = "hps"`, `demand` (the measured demand it was ranked
  against, as Prepped quotes it: "466 HPS over 53 s, median of 46 UBRS boss kills") and `class = "PRIEST"`; it has
  `hps` in place of `dps`, and every figure in it (`slots`, `near`) is effective HPS. Its `enchants` and `consumables`
  are empty (prepped-sim can't race them for healers), so enchants and consumables keep weights. A run that names a
  class is that class's only: `HOLY` and `RESTORATION` are two classes' spec keys (`Sim.run`'s class).
- **A tank run** (milestone 4, prepped-sim #12; Feral bear only) keeps the `single` encounter and adds `role = "tank"`,
  `metric = "tmi"`, `tmi` (the best set's, in place of `dps`), `tps` (the best set's threat per second), `floor` (the
  threat floor in TPS, 589 from the UBRS logs) and `boss` (the boss model, "UBRS pooled"). Every figure in it (`slots`,
  `near`, `enchants`, `consumables`) is a TMI difference: the best set's TMI minus the item's, so negative takes more
  damage. `belowFloor = { [itemID] = true }` lists items whose set falls under the floor; they are never ranked.
- `near[j].swap`: only the slots that differ from `best`, numbered as in `best`. An item ID of **0 leaves the slot
  empty** (the off hand beside a two-hander): the alternative then applies only when that slot is empty. Prepped also
  empties the off hand when a two-hander is swapped into the main hand, as a fallback. Up to 8 alternatives per case. `near[j].diff`: the alternative's DPS
  minus best's (≤ 0, rounded to 0.1).

**Tie rule.** Ties go to the lower item ID, but an item the player wears wins a tie. A **near tie** follows the same
rule: a `near` alternative takes BiS in place of the best set when the player wears every item in its `swap` (a ring or
trinket in either of its slots); when several apply, the highest `diff` wins. Prepped also enforces the bound,
`Sim.NEAR_SHARE` (0.005) of the run's best figure (`Sim.nearWindow`), so data with a wider one never applies: **0.5% shared
for every role** (owner 2026-12-07), the same share as prepped-sim's step 5b. It replaced 2 DPS (and the tank's provisional
20 TMI). On bear, 0.5% (about 7 TMI) sits near the TMI noise (paired SE about 6-7), so near ties will be rare; accepted. The player's own picks still override it slot by slot, and
an item the filters hide is still dropped.

**Display**
- Store the difference, but **show it as % of the best set's DPS**, which matches the existing "% of BiS" wording. The tooltip adds the raw figure.
- Rows flagged "≈" show as **"≈ BiS"**, sort as ties, and **never trigger a bag arrow**.
- With a near tie in force, its swapped-in items show as **"≈ BiS (−x DPS)"** (the alternative's `diff`, against
  the best set), and the best set's own items for those slots as plain **"≈ BiS"**. Neither is an upgrade on the
  other, and other items in those slots measure against the swapped-in item as a ≈ row at that `diff`.
- **Healers: HPS differences in place of DPS** (issue #29). A healer row reads its difference as it is, "-4.2 HPS",
  not as a share of the best set: under cap, then headroom the best set's figure is the demand (capped), while rows
  that cover it differ in headroom. The tooltip reads "Prepped: -4.2 HPS vs BiS · +2.5 HPS" (an upgrade's gain over the
  worn item), "≈ BiS (-1.1 HPS)" for a tie, "~-6 HPS" estimated; the legend says "HPS vs BiS".
- **Tanks: % less damage taken** (prepped-sim #12, tank half of #29). Lower TMI is better, so a bear row reads its TMI
  difference as a share of the best set's TMI under the legend "% less damage taken vs BiS": "-2%" takes 2% more than
  BiS. The slot panel's detail adds the raw figure ("-2% vs BiS, -40 TMI"); the tooltip reads "Prepped: -2% vs BiS (-40
  TMI) · worn", and an upgrade's gain "2% less damage taken". Enchant values read in TMI ("+31.2 TMI"). Rows colour by
  that share, as DPS rows do. An item whose set falls under the threat floor reads **"Below floor"** ("below the 589 TPS
  threat floor: not ranked"), grey, never an upgrade or a BiS pick; anything ranked over a worn one under the floor is
  an upgrade that "clears the threat floor".
- **Role-aware wording** lives in one table, `Sim.METRICS` (unit, where the best figure is, relative or absolute, near
  window, legend, provenance and scope): DPS, HPS and the tank's TMI.
- A **Two-hander versus MH+OH** row shows "Two-hander: see main hand" in Off hand, as it does today, and the main-hand row compares the full weapon setups.
- Upgrade arrows, Equip best and the pick menus compare these differences instead of weight scores.

**Labels and trust**
- **Estimated items:** each item the sim didn't rank shows a short marker (for example "~3%"), explained in the legend and tooltip. It falls
  back to the **SimGear weight score**, converted to the same unit.
- **Whole specs without sim data** (Holy Paladin, Restoration Shaman and Druid, Protection Warrior and Paladin) get one header label, "Estimated from weights", instead of a tag on every row.
- **Provenance:** the panel header and About show "Rankings: wowsims/forever vX, run <date>, Pre-raid, single target", or "Estimated (weights)".
  A healer's states its demand, where it was measured and that it is a model: "Rankings: wowsims/forever v1.0.30, run
  <date>, Pre-raid, group healer vs 466 HPS over 53 s, median of 46 UBRS boss kills. Model: healing against measured
  demand, not a full healing sim". A tank's names the boss model and the floor: "Rankings: wowsims/forever v1.0.30,
  run <date>, Pre-raid, single target vs the UBRS pooled boss model (UBRS boss kills), ranked by TMI (lower is better)
  above a 589 TPS threat floor", plus "; best set below the threat floor (N TPS)" if even the best set misses it.
- **Tooltip scope line:** "vs the best Pre-raid set, single target, 5-min boss, full raid buffs, no world buffs", or "4 targets, 1 min"
  on AoE setups. The tooltip says the difference assumes the rest of the best set is equipped, not the player's own picks.
  A healer's: "vs the best Pre-raid set, healing the group's 466 HPS over 53 s, median of 46 UBRS boss kills; full raid
  buffs, no world buffs; a model of healing against measured demand, not a full healing sim; assumes the rest of that
  set is worn, not your own picks". A tank's: "vs the best Pre-raid set, tanking the UBRS pooled boss model (UBRS boss
  kills) with its logged healing; sets under the 589 TPS threat floor not ranked; full raid buffs, no world buffs;
  assumes the rest of that set is worn, not your own picks".
- **Filtered BiS:** when a filter hides the top item, show why, for example "BiS: X (hidden: needs Leatherworking)".

**Settings**
- **Weights:** the sim is the default for simmed specs. The **MythicSim, Sixtysim and Custom** weight options all stay
  available as an explicit opt-out: choosing one sets the sim aside for that spec or setup, and every row shows as estimated.
  Unranked items and unsimmed specs use SimGear's weights, and the UI says so.
- Setups with AoE turned on read the AoE rankings. Tank setups can switch to threat-first.
- **Healer demand profile** (issue #29): a simmed healer setup reads one profile's rankings. Holy defaults to the
  **group healer**, Discipline to the **tank healer**; the setup table's AoE box becomes a "Tank" box for them (ticked:
  tank healer), stored on the setup as `healProfile` the way the AoE switch is stored as `aoe`, and `/prep setup` lists
  it. Gear worn outside any setup reads the spec's default. Healer specs prepped-sim can't sim keep SimGear scoring.
- The Enchants tab shows simmed enchant values.

**Readiness (Prep %):** stays in **weight points** for milestone 1. Each slot's BiS item comes from the sim, so the tracker
never disagrees with the slot panel. Sim differences appear only in slot views and tooltips. Prep % switches to DPS only once it
can be computed honestly, which means simming the player's actual set (the deferred personal-sim feature, §12).

**Rollout:** cat sim rankings are **on by default** in the first release, with a changelog entry. The MythicSim, Sixtysim and Custom weight options are the opt-out. No separate beta toggle. The player base is small, so the maintainer is effectively the first tester.

**Store page:** update `docs/curseforge-description.md`. BiS is no longer "picked with SimGear's simmed scoring". SimGear stays a
dependency, for healers and the estimated fallback. Credit wowsims/forever (MIT).

## 11. Milestones

1. **Feral cat, Pre-raid tier, single target, end to end:**
   - candidate export and spec map
   - missing-item triage and the first upstream item PR
   - ledger gate with the feral facts
   - full search on GitHub Actions, with runner throughput measured
   - enchant pass and filter cases
   - combat-log check
   - cross-repo token and PR into Prepped
   - Prepped displaying the differences

   Also: test whether the exhaustive check (§5 step 3) ever beats quick mode by more than the noise on cat. That decides whether
   quick mode is safe for milestone 2. The MythicSim cross-check is not in milestone 1 (§8).
2. All DPS specs. They ship in **quick mode first** if the milestone 1 test shows the exhaustive check never beats quick mode by more than the noise on cat. The exhaustive run is added after. The MythicSim cross-check goes into CI here.
3. AoE encounter.
4. Tanks. prepped-sim #11: boss model calibrated from UBRS logs, TMI ranking above a threat floor. prepped-sim #12:
   Feral bear only through the Run workflow (quick mode), potions valued fairly, a near-tie window in TMI; Prepped's
   tank half of #29 (this file's "% less damage taken", provenance, below-floor flags). Warrior and Paladin wait on
   prepped-sim #13. Tank setups' threat-first switch is not built yet.
5. Healers. Started 2026-12-07 on UBRS logs (prepped-sim #3: demand profiles, model, healer racer). prepped-sim #4
   and #5: Priest Holy and Discipline run through the Run workflow (quick mode, both profiles in one file), ring and
   trinket rows included. Prepped #29 (healer half): HPS rankings per profile in the slot panel, tooltips and BiS.
   Re-calibrate on raid logs after 2026-12-09.
6. Raid tiers as loot data arrives, per-raid fight lengths from logs, and weekly scheduled runs.

## 12. Open items carried forward

- Tanks: the threat floor (589 TPS from UBRS) and the near-tie window in TMI are provisional; re-check on raid logs.
  A threat-first switch per tank setup is not built.
- Inferring the tier from attunements and progress (for the "Auto" tier default).
- Personal sims (Prepped export → local `prepped-sim` → import): later, not designed yet. Also the prerequisite for Prep % in DPS.
- Healers: a profile switch for gear worn outside any setup (only setups carry one, as with AoE); healer enchant and
  consumable values (weights for now); the open model questions are prepped-sim's (its SPEC §12).

## 13. Milestone 1 success criteria

1. The sim's cat best set beats the weights-ranked set by more than its tie group, in the sim.
2. The combat-log check on the maintainer's cat logs lands within a tolerance set before the check is run.
3. Re-running the same inputs and seed gives identical picks.
4. A full cat run finishes on GitHub Actions in under a day.
5. The first release with sim data gets no new cat "wrong BiS" reports for two weeks.
