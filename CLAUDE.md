# Prepped

A World of Warcraft: Forever addon (Lua, Interface 16001) that scores raid readiness (gear, enchants, consumables) and
lists what to do next. It ships on CurseForge. Most BiS picks come from combat sims run by the sibling repo `prepped-sim`,
on the `wowsims/forever` engine. `README.md` covers features, scoring and maintainer steps.

## Commands

Run from the repo root. They need `luajit`; nothing else has to be installed.

```
./run_tests.sh                       # every test/*_test.lua, about 35 s
luajit test/bis_test.lua             # one test file
tools/matrix.sh                      # every class/spec/faction through stubbed WoW calls; uses all cores, ~10 s on 20
luajit tools/smoke.lua Druid         # load the whole addon for one class and print what the tracker shows
luajit tools/bis_audit.lua           # BiS picks whose sources look doubtful
luajit tools/sim_export.lua Druid FERAL_CAT   # the candidate list prepped-sim reads (JSON)
```

CI (`.github/workflows/test.yml`) runs `run_tests.sh` and `matrix.sh` on every push and PR. There is no linter. Judge
the suite by its exit code: a test file that crashes prints no "failed" line.

## Layout

- `Prepped/*.lua`: the addon. `Prepped.toc` lists every file in load order; a file it doesn't list never loads.
- `Prepped/data/`: tables, some hand-kept and some generated (below). `Prepped/data/sim/<KEY>.lua`: sim rankings.
- `PreppedData_<Class>/`: one load-on-demand addon per class. `Data.lua` is items; `Weights.lua` is frozen SimGear weights.
- `Prepped/vendor/SimGear/`: third-party scoring code (MIT). SimGear is being phased out (#271): add nothing that
  depends on it. New data should come from wowsims/forever or prepped-sim.
- `test/`: `*_core_test.lua` files run the real `Core.lua` on `tools/smoke.lua`'s stubs; most others load single modules.
- The live sim spec is `docs/SPEC.md` in prepped-sim. `docs/prepped-sim-spec.md` here is an older copy.

## Architecture rules

- **Logic is pure, glue is thin.** `Core.lua` reads the game and feeds the logic modules. `UI.lua`, `SlotPanelUI.lua`,
  `ItemTooltip.lua`, `BagArrows.lua`, `Equip.lua` and `Watch.lua` are glue too. The rest take their inputs as arguments
  and call no WoW API; most say "Pure" in their header. Put new rules in a pure module, with a test.
- Files share one namespace: `local _, ns = ...`, then `ns.Module = Module`.
- **One ranking rule:** `Rank.lua`. More points win, compared at 1e-6; exact ties go to the lower ID. Never let
  `pairs()` order decide a pick.
- **Saved variables:** changing the shape of `PreppedDB` or `PreppedCharDB` means raising `SavedVars.SCHEMA` and adding a
  step to `SavedVars.STEPS`. A bad saved value falls back to its default, never an error. Old saves to test on are in
  `test/fixtures/savedvars/`.
- **Sim keys:** a run is looked up as `<CLASS>_<SPEC>`, then `<SPEC>`. Specs whose name two classes share use the long form
  (`PALADIN_HOLY`, `WARRIOR_PROTECTION`). A new key needs a stub file and a `.toc` line before its first run.
- An item the sim didn't rank is an estimate, shown with `~`, and must never rank above the sim's own BiS.
- "Not measured" is not zero. `Worth.lua` documents which source wins for effects, sets and enchants. `EP.KEEP` and
  `Worth.KEEP` list the specs still held on the older values.
- Use the `C_Item.*` functions for item calls; Forever has dropped some of the old globals.
- Options live in Prepped's own window. A page in Blizzard's Settings has tainted action bars on Forever.

## Generated files: regenerate, never hand-edit

| File | Made by |
| --- | --- |
| `Prepped/data/sim/*.lua` | prepped-sim runs, by PR |
| `PreppedData_*/Data.lua`, `data/EnchantData.lua` | `tools/build_items.py` |
| `data/ItemFacts.lua` | `tools/build_item_facts.py` |
| `data/RaidLoot.lua` | `tools/build_raid_loot.py` |
| `data/Lists.lua`, `TradeIns.lua`, `UniqueEquipped.lua` | `tools/build_lists.py`, `build_tradeins.py`, `build_unique.py` |
| `data/ForeverItems.lua`, `VendorSources.lua` | `tools/forever_items.lua`, from an in-game `/prep harvest` |
| `data/wowsims/ItemSets.lua` | prepped-sim's `cmd/sets` |

Hand-kept: `Excluded.lua`, `Overrides.lua`, `Consumables.lua`, `Sources.lua`, `Attunements.lua`, `Nexus.lua`. Each file's or
script's header gives its inputs and sources. Item data and sim rankings must come from the same wowsims/forever tag, so
item data normally moves only in the weekly rerun PR.

## Sim PRs

prepped-sim opens `sim/<KEY>` PRs, and a `weekly/<date>` PR that collects a full rerun and merges itself into `main` once every
spec is in and all checks pass. While a rerun is open, hold changes to item data and the export (`tools/sim_export.lua`,
`tools/simexport_lib.lua`): its rankings would come from different data than what ships. Tests shouldn't pin a specific sim's picks or an
exact item count, or the next rerun fails on them; use made-up runs, fixtures or bands.

## Changelog and release

- Player-visible changes get a short, plain line in `CHANGELOG.md` under `## [Unreleased]`.
- To release: move those lines under `## [X.Y.Z-beta] - YYYY-MM-DD`, get that onto `main`, then push the tag
  `vX.Y.Z-beta`. `release.yml` fails without a matching section, reruns the tests, builds the zip and uploads it to CurseForge
  and a GitHub release. `beta` or `alpha` in the tag sets the release type.
- If GitHub fails to start the tag's run, dispatch the Release workflow by hand with that tag. Don't re-push the tag.
- **Pushing a tag publishes to players.** The `.toc` version is filled in from the tag; don't edit it.
- The CurseForge page isn't uploaded: `docs/curseforge-description.md` is pasted in by hand.

## Traps

- Classic knowledge is often wrong here. Forever has its own item IDs, stats, quests and buff rules. Check wowsims/forever's
  `db.json` or the game, and cite the source in the data file.
- Factions: never offer an item only the other side can get. After changing item data, check the picks for both sides.
- When adding a check, watch it fail on bad input first. Tools stop on missing or empty input and print what they read.
- This repo is public: no character names, account paths, saved variables or combat logs in code, commits or PRs.
