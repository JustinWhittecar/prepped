-- Gear filters per setup: a setup uses the character's shared filters ("All sets") until it gets its own, then scores
-- by those; Jujus stay shared. The rules (Setups.lua), the saved shape, the scoring and the Gear tab's controls, through
-- tools/smoke.lua's stubs and real SimGear Druid data.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, UI, S = ns.Core, ns.UI, ns.Setups
local O = PreppedOptions
local _, queued = debug.getupvalue(_G.C_Timer.After, 1)
while #queued > 0 do table.remove(queued, 1)() end
_G.C_Timer.After = function(_, fn) fn() end

-- Rules.
do
  local shared = { pvp = true, juju = true, onyxia = false }
  local st = { id = 1, name = "BOOM", spec = "BALANCE" }
  T.eq("no setup: shared", S.filters(nil, shared), shared)
  T.eq("setup without its own: shared", S.filters(st, shared), shared)
  S.ownFilters(st, shared, true)
  T.eq("own: starts as a copy", st.filters.pvp, true)
  T.eq("own: Jujus aren't copied", st.filters.juju, nil)
  st.filters.pvp, st.filters.onyxia = false, true
  T.eq("own: shared untouched", shared.pvp, true)
  T.eq("own: its value", S.filters(st, shared).onyxia, true)
  T.eq("own: Jujus from the shared filters", S.filters(st, shared).juju, true)
  S.ownFilters(st, shared, true)
  T.eq("own again: kept", st.filters.onyxia, true)
  S.ownFilters(st, shared, false)
  T.eq("back to shared", S.filters(st, shared), shared)
end

-- Saved: a setup's filters stay; a value that isn't a filter goes, and a broken table goes back to shared.
do
  local _, cdb = ns.SavedVars.load({}, { setups = {
    { id = 1, name = "A", spec = "BALANCE", weights = "simgear", filters = { onyxia = true, pvp = "yes" } },
    { id = 2, name = "B", spec = "BALANCE", weights = "simgear", filters = "all" },
    { id = 3, name = "C", spec = "BALANCE", weights = "simgear" } } })
  T.eq("saved: own filter kept", cdb.setups[1].filters.onyxia, true)
  T.eq("saved: broken value dropped", cdb.setups[1].filters.pvp, nil)
  T.eq("saved: broken table dropped", cdb.setups[2].filters, nil)
  T.eq("saved: none stays none", cdb.setups[3].filters, nil)
end

-- Scoring: two setups of one spec, one counting Hyjal's loot. Each reads its own.
local SPEC, HAMMER = "FERAL_CAT", 280206 -- Abysswalker Greathammer (Hyjal Summit)
for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = false end
ns.cdb.filters.pvp, ns.cdb.filters.profession = true, true
local pre = Core.addSetup("PRE", SPEC)
local raid = Core.addSetup("RAID", SPEC)
S.ownFilters(raid, ns.cdb.filters, true)
raid.filters.hyjal = true
Core.settingsChanged()
local function hidden(st)
  local set = Core.weightSetFor(SPEC, "simgear", S.key(st))
  return ns.Bis.hiddenBy(HAMMER, Core.data().items[HAMMER], Core.filtersFor(set.pkey))
end
T.eq("shared setup: Hyjal hidden", hidden(pre), "hyjal")
T.eq("own setup: Hyjal counts", hidden(raid), nil)
T.eq("a spec's own profile: shared", Core.filtersFor(SPEC), ns.cdb.filters)
T.eq("a setup that's gone: shared", Core.filtersFor("setup:999"), ns.cdb.filters)
local function raidItems(st) -- raid items in the BiS a tooltip scores the setup against
  local c, n = Core.specContext(SPEC, "simgear", S.key(st), st.name), 0
  for _, id in pairs(c.bisIDs) do local item = Core.data().items[id]; if item and item.raid then n = n + 1 end end
  return n
end
T.eq("tooltip context, shared: no raid item in BiS", raidItems(pre), 0)
T.eq("tooltip context, own: raid items in BiS", raidItems(raid) > 0, true)
T.eq("scoring one doesn't change the other", raidItems(pre), 0)
-- The sim case too: with a raid counted, the raid case's own rows (Sim.caseRun), for that setup only.
do
  local run = ns.Sim.run(ns.SimRankings, SPEC)
  local function simOf(st) return Core.weightSetFor(SPEC, "simgear", S.key(st)).sim end
  T.eq("the cat run has a raid case with rows", ns.Sim.caseRun(run, raid.filters) ~= run, true)
  T.eq("sim rows, own: the raid case's", simOf(raid), ns.Sim.caseRun(run, raid.filters))
  T.eq("sim rows, shared: the reference's", simOf(pre), ns.Sim.caseRun(run, ns.cdb.filters))
end
-- Core reads the shared filters in Core.filtersFor and Restore defaults alone: anything else would miss a setup's own.
do
  local n = 0
  for line in io.lines("Prepped/Core.lua") do if line:find("ns.cdb.filters", 1, true) then n = n + 1 end end
  T.eq("Core.lua lines naming ns.cdb.filters", n, 2)
end

-- With RAID the scored set, the pick menu follows its filters; Core.profile is what the tracker scores.
local profile = Core.profile
local function scored(st) Core.profile = function() return Core.setupProfile(st) end; Core.settingsChanged() end
local function menuFilter()
  for _, c in ipairs(Core.pickChoices(SPEC, 16, 1000) or {}) do if c.id == HAMMER then return c.filtered or "counted" end end
end
scored(pre)
T.eq("pick menu, PRE", menuFilter(), "hyjal")
scored(raid)
T.eq("pick menu, RAID", menuFilter(), "counted")
-- Nexus Crystal enchants are per setup too.
local function nexusTagged()
  for inv = 1, 18 do
    local m = Core.enchantChoices(SPEC, inv)
    for _, c in ipairs(m and m.list or {}) do if c.filtered == "nexus" then return true end end
  end
  return false
end
T.eq("nexus, off for RAID", nexusTagged(), false)
raid.filters.nexus = true
scored(raid)
T.eq("nexus, on for RAID", nexusTagged(), true)
scored(pre)
T.eq("nexus, still off for PRE", nexusTagged(), false)
-- A setup added from one with its own filters starts from a copy of them, like its weights and picks.
scored(raid)
local copy = Core.addSetup("COPY", SPEC)
T.eq("copied setup: the filters", copy.filters and copy.filters.hyjal, true)
copy.filters.hyjal = false
T.eq("copied setup: its own table", raid.filters.hyjal, true)
Core.removeSetup("COPY")
Core.profile = profile
Core.settingsChanged()

-- The Gear tab.
UI.selectTab("gear")
O.refresh()
local C = O.pages.gear.controls
local who, use = C["Filters for"], C["Use the All sets filters"]
T.eq("who: shown with setups", who.frame.shown, true)
T.eq("who: starts on All sets", who.menu.current, false)
T.eq("who: All sets, then the setups", #who.menu.entries == 3 and who.menu.entries[1].label .. "," .. who.menu.entries[2].label
  .. "," .. who.menu.entries[3].label, "All sets,PRE,RAID")
T.eq("All sets: no Use box", use.shown, false)
C["Onyxia's Lair"].set(true)
T.eq("All sets: edits the shared filters", ns.cdb.filters.onyxia, true)
C["Onyxia's Lair"].set(false)
who.menu.onPick(raid.id)
T.eq("RAID: its own values", C["Hyjal Summit"].get(), true)
T.eq("RAID: Use box shown, unticked", use.shown == true and use.get(), false)
C["Barrow Deeps"].set(true)
T.eq("RAID: edits its own", raid.filters.barrow, true)
T.eq("RAID: shared untouched", ns.cdb.filters.barrow or false, false)
who.menu.onPick(pre.id)
T.eq("PRE: Use box ticked", use.get(), true)
T.eq("PRE: shows the shared values", C["PvP rank items"].get(), true)
C["PvP rank items"].set(false)
T.eq("PRE on the shared filters: its boxes don't edit them", ns.cdb.filters.pvp, true)
use.set(false)
T.eq("PRE: own copy", pre.filters and pre.filters.pvp, true)
C["PvP rank items"].set(false)
T.eq("PRE: own PvP off", pre.filters.pvp, false)
T.eq("PRE: shared PvP stays", ns.cdb.filters.pvp, true)
use.set(true)
T.eq("PRE: back to shared", pre.filters, nil)
-- The chosen setup removed: All sets again.
Core.removeSetup("PRE")
O.refresh()
T.eq("removed: back to All sets", who.menu.current, false)

-- Restore defaults: the filters are reset, so setups go back to them.
Core.restoreDefaults()
T.eq("restore: setups use the shared filters", raid.filters, nil)
-- No setups: no choice to make.
Core.removeSetup("RAID")
O.refresh()
T.eq("no setups: hidden", who.frame.shown, false)
T.eq("no Lua error", Core.lastError, nil)
arg = { [0] = testName }
T.done()
