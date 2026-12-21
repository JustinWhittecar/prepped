-- The addon loading saved data from 0.1 with broken and stale values in it (issue #82), through
-- tools/smoke.lua's stubs and real SimGear Druid data: ADDON_LOADED upgrades and repairs it (Core's
-- initDB), says so in chat, and the tracker scores the spec the talents point to in place of a spec
-- key SimGear no longer has.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]

_G.PreppedDB = { showTracker = true, scale = 1, buffsRaid = false, buffsDungeon = false, tooltip = true,
  trackerPos = { "RIGHT" } }
_G.PreppedCharDB = {
  collapsed = false, raidHours = 4,
  groupSpec = { [1] = "FERAL" }, -- a spec key SimGear doesn't have (renamed or merged since)
  filters = true,                -- broke initDB before #82
  picks = { FERAL_CAT = 5 },     -- broke Core.measure
  setups = { { name = "X" }, { name = "OLDCAT", spec = "FERAL" } }, -- broke the tooltip; a stale spec
  weights = { FERAL_CAT = "raidready" },
  importedRaidReady = true,
}

local said = {}
local realPrint = print
print = function(...) said[#said + 1] = table.concat({ ... }, " ") end
-- smoke.lua exits on a compute error: an error here instead, so the test reports it.
local realExit = os.exit
os.exit = function(code) error("smoke.lua exited " .. tostring(code) .. ": " .. tostring(said[#said])) end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print, os.exit = realPrint, realExit
T.eq("loads without an error", ok, true)
if not ok then realPrint(err) end
local ns = _G.PREPPED_NS

-- Upgraded: 0.1's shapes moved over, at the current schema.
T.eq("schema", ns.db.schema, ns.SavedVars.SCHEMA)
T.eq("char schema", ns.cdb.schema, ns.SavedVars.SCHEMA)
T.eq("buff bar off stays off", ns.db.buffBar, "never")
T.eq("buffsRaid gone", ns.db.buffsRaid, nil)
T.eq("the old preset gone: the default", ns.cdb.weights.FERAL_CAT, nil)
T.eq("import flag gone", ns.cdb.importedRaidReady, nil)
T.eq("raid hours kept", ns.cdb.raidHours, 4)

-- Repaired: the broken values back to their defaults, said once in chat.
T.eq("filters a table", type(ns.cdb.filters), "table")
T.eq("Jujus left out", ns.cdb.filters.juju, true)
T.eq("an existing character's PvP filter stays off", ns.cdb.filters.pvp, false)
T.eq("bad pick dropped", ns.cdb.picks.FERAL_CAT, nil)
T.eq("setup without spec dropped", #ns.cdb.setups, 1)
T.eq("bad position dropped", ns.db.trackerPos, nil)
local function saidLine(pattern)
  for _, l in ipairs(said) do if l:find(pattern) then return l end end
end
T.eq("chat says what was reset", saidLine("4 saved settings couldn't be read and went back to their defaults: filters, picks.FERAL_CAT, setups.1, trackerPos") ~= nil, true)

-- The stale spec: detection decides (the stubs have no talents, so its first guess), and chat says why, once.
T.eq("spec falls back to detection", ns.Core.spec(), (ns.Core.detectedSpec()))
T.eq("detection gives a known spec", ns.Core.knownSpec(ns.Core.spec()), true)
T.eq("scored, not 'No weights'", ns.Core.view.state.badge ~= "No weights for this spec", true)
T.eq("readiness measured", type(ns.Core.view.readiness and ns.Core.view.readiness.pct), "number")
T.eq("no compute error", ns.Core.lastError, nil)
T.eq("chat says the spec is unknown", saidLine("the saved spec FERAL isn't one Prepped knows now") ~= nil, true)
local n = 0
for _, l in ipairs(said) do if l:find("the saved spec FERAL isn't", 1, true) then n = n + 1 end end
T.eq("said once", n, 1)
-- The stale setup isn't scored; the choice stays saved, so a later Prepped that knows it again can use it.
T.eq("stale setup not active", ns.Core.activeSetup(), nil)
T.eq("stale choice kept", ns.cdb.groupSpec[1], "FERAL")
T.eq("known spec", ns.Core.knownSpec("FERAL_BEAR"), true)

-- The welcome line (#96): this account had no mark, so it's said once and the account marked.
n = 0
for _, l in ipairs(said) do if l:find("click the tracker's title for your to-do list.", 1, true) then n = n + 1 end end
T.eq("welcomed once", n, 1)
T.eq("account marked welcomed", ns.db.welcomed, true)
-- The badge's hover names this class's backup addon as the AddOns list does.
T.eq("data note: backup title", ns.Core.view.state.dataNote.backupTitle, "Prepped Backup - Druid")

arg = { [0] = testName }
T.done()
