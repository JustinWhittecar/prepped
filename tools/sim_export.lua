-- Writes a spec's candidate items for prepped-sim as JSON (tools/simexport_lib.lua; docs/prepped-sim-spec.md §3):
-- every item Prepped could pick for the spec, ranked per slot by SimGear's own weights, filtered items tagged.
--   luajit tools/sim_export.lua Druid FERAL_CAT > feral_cat.json
--   luajit tools/sim_export.lua Druid FERAL_CAT consumables > feral_cat_consumables.json   (spec §4: the consumable plan)
--   luajit tools/sim_export.lua Druid FERAL_CAT enchants > feral_cat_enchants.json   (spec §5 step 4: the enchant pass)
--   luajit tools/sim_export.lua Druid FERAL_CAT raids > feral_cat_raids.json   (the raid case: every raid ticked)
--   luajit tools/sim_export.lua Druid FERAL_CAT setrace > feral_cat_setrace.json   (prepped-sim #40: weights vs sim)
-- The raids mode (owner 2026-12-10) ticks Onyxia's Lair, Hyjal Summit and the Barrow Deeps, so their drops are
-- candidates too, each tagged `raid` with its raid's filter (X.candidates); otherwise the same list as the default mode,
-- which leaves raid loot out.
-- Loads Prepped through tools/smoke.lua's stubs and real SimGear data, as tools/bis_audit.lua does.
local class, spec, what = arg[1], arg[2], arg[3]
assert(class and spec, "usage: luajit tools/sim_export.lua <Class> <SPEC> [consumables|enchants|raids|setrace]")
local X = dofile("tools/simexport_lib.lua")
local raids = X.raids(what == "raids" and "all" or nil)
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", class, "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
if not ok then io.stderr:write(class .. ": " .. tostring(err) .. "\n") os.exit(1) end
local ns = _G.PREPPED_NS
ns.cdb.weights = {} -- SimGear's own weights: the seed ranking (spec §5 step 1), whatever a saved choice says
for r in pairs(raids) do ns.cdb.filters[r] = true end
ns.Core.changed(true)
local opts = ns.Core.bisOptions(spec)
if not opts then io.stderr:write("no weights for " .. spec .. "\n") os.exit(1) end
opts.dualWield = X.dualWield(ns.Spec, spec, class:upper())
opts.mainDagger = X.mainDagger(ns.Spec, spec, class:upper())
if what == "consumables" then
  -- Prepped's own plan with its default filters (Jujus left out): no stock, so the rows are what it would buy.
  local set = ns.Core.weightSetFor(spec)
  local catalog = ns.Core.consumablesFor(spec, set)
  local score = function(stats) return ns.Score.value(stats, set.ws) end
  local plan = ns.Consumables.plan({ catalog = catalog, stock = {}, raidHours = 3, filters = ns.cdb.filters,
    critStacks = ns.ConsumableRules.critStacks, classBuffs = ns.ClassBuffs, score = score })
  local rows = X.consumables(plan, catalog, score)
  io.write(X.json(rows))
  io.stderr:write(string.format("%s %s: %d consumables (Jujus filter %s)\n", class, spec, #rows, tostring(ns.cdb.filters.juju)))
  os.exit(0)
end
if what == "enchants" then
  -- Prepped's enchant rules for the spec (Core.enchantRanking, as the addon's enchant to-dos): every slot row it has.
  -- The off-hand weapon row only for a spec that holds a weapon in each hand in the sim (X.dualWield).
  local slots = {}
  for _, s in ipairs(ns.Core.enchantSlots(class:upper(), spec)) do
    if s.key ~= "offweapon" or opts.dualWield then slots[#slots + 1] = s end
  end
  local ranked = {}
  for _, s in ipairs(slots) do ranked[s.key] = ns.Core.enchantRanking(spec, s.key) end
  local bis = ns.Bis.pick(opts)
  local main = bis[16] and bis[16].item
  local rows = X.enchants({ slots = slots, rank = function(key) return ranked[key] end, rows = ns.EnchantData.rows,
    tagged = opts.tagged, nexus = ns.Nexus.needs, twoHandFirst = main and main.slot == "INVTYPE_2HWEAPON" })
  io.write(X.json(rows))
  io.stderr:write(string.format("%s %s: %d enchants (main hand BiS %s)\n", class, spec, #rows, main and main.name or "none"))
  os.exit(0)
end
if what == "setrace" then
  -- The whole-set race (prepped-sim #40, SPEC §7's 1% rule): per case of the spec's sim run (the reference and the raid
  -- case), Bis.pick's weights-only set with the case's filters ticked, and the case's best set, by prepped-sim's set
  -- positions, with every item's name and the run's estimated items. prepped-sim's setrace races the two whole.
  local token = class:upper()
  local run = ns.Sim.run(ns.SimRankings, spec, "preraid", ns.Sim.encounter(ns.SimRankings, spec, token, nil), token)
  if not run then io.stderr:write("no sim run for " .. spec .. "\n") os.exit(1) end
  local base = ns.cdb.filters
  local cases, names = {}, {}
  for _, c in ipairs(X.setraceCases(run)) do
    ns.cdb.filters = X.filtersFor(base, c.key)
    ns.Core.changed(true)
    local o = ns.Core.bisOptions(spec)
    o.dualWield = X.dualWield(ns.Spec, spec, token)
    o.mainDagger = X.mainDagger(ns.Spec, spec, token)
    local w, s = X.positions(ns.Bis.pick(o)), X.positions(c.best)
    for _, set in ipairs({ w, s }) do
      for _, id in pairs(set) do
        local it = o.items[id]
        names[tostring(id)] = it and it.name or "?"
      end
    end
    cases[#cases + 1] = { name = c.name, filters = c.key, weights = w, sim = s }
  end
  local estimated = {}
  for id in pairs(run.estimated or {}) do estimated[#estimated + 1] = id end
  table.sort(estimated)
  io.write(X.encode({ spec = class .. " " .. spec, upstream = run.upstream, run = run.run, dps = run.dps, cases = cases,
    names = names, estimated = estimated }), "\n")
  io.stderr:write(string.format("%s %s: %d cases (sim run %s, %s)\n", class, spec, #cases, tostring(run.run), tostring(run.upstream)))
  os.exit(0)
end
local cands = X.candidates(ns.Bis, opts, raids)
io.write(X.json(cands))
local n, nRaid = 0, 0
for _ in pairs(ns.Core.data().items) do n = n + 1 end
for _, c in ipairs(cands) do if c.raid then nRaid = nRaid + 1 end end
local ticked = {}
for r in pairs(raids) do ticked[#ticked + 1] = r end
table.sort(ticked)
-- One faction (prepped-sim SPEC §4's reference profile: Alliance, the owner's): smoke.lua's UnitFactionGroup, so the
-- other side's items (Core.data's wrongSide: PvP vendors, reputation factions) are left out like any unavailable item.
io.stderr:write(string.format("%s %s: %d candidates from %d items (SimGear class data + Forever harvest + raid loot), "
  .. "faction %s, raids %s (%d raid loot candidates)\n", class, spec, #cands, n, UnitFactionGroup("player"),
  #ticked > 0 and table.concat(ticked, "+") or "none", nRaid))
