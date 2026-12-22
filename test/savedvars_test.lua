-- Saved variables from older releases (test/fixtures/savedvars, in the game's SavedVariables format)
-- through SavedVars.load: each comes out at the current schema with its settings kept and the old
-- shapes moved over. Malformed values go back to their defaults instead of stopping the load.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Weights.lua", "Setups.lua", "SavedVars.lua")
local SV = ns.SavedVars

-- A SavedVariables file as the game runs it: its globals, in a table of their own.
local function fixture(name)
  local env = {}
  local chunk = assert(loadfile("test/fixtures/savedvars/" .. name .. ".lua"))
  setfenv(chunk, env)()
  return env.PreppedDB, env.PreppedCharDB
end
local function load(name) return SV.load(fixture(name)) end

-- Fresh install: nothing saved.
do
  local db, cdb, notes = SV.load(nil, nil)
  T.eq("fresh: schema", db.schema, SV.SCHEMA)
  T.eq("fresh: char schema", cdb.schema, SV.SCHEMA)
  T.eq("fresh: buff bar in instances", db.buffBar, "instances")
  T.eq("fresh: Jujus left out", cdb.filters.juju, true)
  T.eq("fresh: PvP rank items left out", cdb.filters.pvp, true)
  T.eq("fresh: setups table", type(cdb.setups), "table")
  T.eq("fresh: picks table", type(cdb.picks), "table")
  T.eq("fresh: nothing reset", #notes, 0)
end

-- 0.1: the buff bar was an "in raids" check, Jujus a forced "unconfirmed" filter, the weights preset
-- "raidready", and the Raid Ready import left a flag.
do
  local db, cdb, notes = load("v0.1")
  T.eq("0.1: schema", db.schema, SV.SCHEMA)
  T.eq("0.1: char schema", cdb.schema, SV.SCHEMA)
  T.eq("0.1: buff bar off stays off", db.buffBar, "never")
  T.eq("0.1: buffsRaid gone", db.buffsRaid, nil)
  T.eq("0.1: buffsDungeon gone", db.buffsDungeon, nil)
  T.eq("0.1: unconfirmed filter gone", cdb.filters.unconfirmed, nil)
  T.eq("0.1: Jujus left out by default", cdb.filters.juju, true)
  T.eq("0.1: PvP filter kept", cdb.filters.pvp, true)
  T.eq("0.1: the old preset gone: the default", cdb.weights.FERAL_CAT, nil)
  T.eq("0.1: Raid Ready import flag gone", cdb.importedRaidReady, nil)
  T.eq("0.1: raid hours kept", cdb.raidHours, 4)
  T.eq("0.1: tracker open kept", cdb.collapsed, false)
  T.eq("0.1: spec choice kept", cdb.groupSpec[2], "FERAL_BEAR")
  T.eq("0.1: consumable choice kept", cdb.consumables.FERAL_CAT.Agility, 13452)
  T.eq("0.1: tracker position kept", db.trackerPos[3], -240.5)
  T.eq("0.1: consumables tracked (new default)", cdb.trackConsumables, true)
  T.eq("0.1: picks table", type(cdb.picks), "table")
  T.eq("0.1: nothing reset", #notes, 0)
end

-- 0.1 with the "in raids" check on: the default bar.
do
  local db = SV.load({ buffsRaid = true, buffsDungeon = true }, {})
  T.eq("0.1 buffs on: instances", db.buffBar, "instances")
  T.eq("0.1 buffs on: buffsRaid gone", db.buffsRaid, nil)
end

-- 0.5: buff bar "always", MythicSim weights, Custom weights, picks; still the "unconfirmed" filter.
do
  local db, cdb = load("v0.5")
  T.eq("0.5: buff bar always kept", db.buffBar, "always")
  T.eq("0.5: scale kept", db.scale, 1.1)
  T.eq("0.5: locked kept", db.locked, true)
  T.eq("0.5: consumables off kept", cdb.trackConsumables, false)
  T.eq("0.5: unconfirmed gone", cdb.filters.unconfirmed, nil)
  T.eq("0.5: Jujus left out", cdb.filters.juju, true)
  T.eq("0.5: reputation filter kept", cdb.filters.reputation, true)
  T.eq("0.5: PvP filter never touched stays off", cdb.filters.pvp, false)
  T.eq("0.5: mythicsim gone: the default", cdb.weights.FERAL_CAT, nil)
  T.eq("0.5: custom kept", cdb.weights.FERAL_BEAR, "custom")
  T.eq("0.5: custom weights kept", cdb.customWeights.FERAL_BEAR.Stamina, 2)
  T.eq("0.5: pick kept", cdb.picks.FERAL_CAT[16], 943)
end

-- Setups from before they had ids or weights (d37fbe7): ids in list order, the spec's weights then.
do
  local _, cdb = load("v0.6-dev-setups")
  T.eq("setups: first id", cdb.setups[1].id, 1)
  T.eq("setups: second id", cdb.setups[2].id, 2)
  T.eq("setups: lastId", cdb.setups.lastId, 2)
  T.eq("setups: cat weights from its spec", cdb.setups[1].weights, "simgear")
  T.eq("setups: bear weights from its spec, the preset gone", cdb.setups[2].weights, "simgear")
end

-- 0.11: today's shape. Unticked Jujus stay unticked; setups, picks, harvest and vendors as they were.
do
  local db, cdb, notes = load("v0.11")
  T.eq("0.11: Jujus unticked kept", cdb.filters.juju, false)
  T.eq("0.11: PvP filter never touched stays off", cdb.filters.pvp, false)
  T.eq("0.11: nexus kept", cdb.filters.nexus, true)
  T.eq("0.11: setups kept", #cdb.setups, 2)
  T.eq("0.11: setup aoe kept", cdb.setups[2].aoe, true)
  T.eq("0.11: lastId kept", cdb.setups.lastId, 3)
  T.eq("0.11: setup pick kept", cdb.picks["setup:1"][13], 13965)
  T.eq("0.11: class buff choice kept", cdb.consumables["setup:2"].Stamina, "class:21564")
  T.eq("0.11: last setup kept", cdb.lastSetup, "MEOW")
  T.eq("0.11: vendor kept", db.vendors["Pix Xizzix"].items[272408], "75 Tarnished Undermine Real")
  T.eq("0.11: harvest record kept", db.harvest.records[226801].name, "Feralheart Faceguard")
  T.eq("0.11: harvest ranges once each", #db.harvest.ranges, 1)
  T.eq("0.11: slot panel offset kept", db.slotPanelOffset[2], -12)
  T.eq("0.11: nothing reset", #notes, 0)
end

-- Steps are safe to run again, and current data runs none: loading twice changes nothing.
do
  local db, cdb = load("v0.1")
  db.buffBar = "always" -- changed after the upgrade: a second load must not move it back
  local db2, cdb2, notes = SV.load(db, cdb)
  T.eq("reload: same table", db2, db)
  T.eq("reload: buff bar kept", db2.buffBar, "always")
  T.eq("reload: weights", cdb2.weights.FERAL_CAT, nil)
  T.eq("reload: nothing reset", #notes, 0)
end

-- The account's data already upgraded by another character; this one's still unversioned.
do
  local _, cdb = SV.load({ schema = SV.SCHEMA, buffBar = "always" }, { filters = { unconfirmed = true }, weights = { FERAL_CAT = "raidready" } })
  T.eq("char behind account: unconfirmed gone", cdb.filters.unconfirmed, nil)
  T.eq("char behind account: the preset gone", cdb.weights.FERAL_CAT, nil)
end

-- 3: the MythicSim and Sixtysim presets are gone (#271). Choices of them move to the default; Custom weights stay as typed.
do
  local _, cdb = SV.load({ schema = 2 }, { schema = 2, weights = { FERAL_CAT = "sixtysim", FERAL_BEAR = "custom" },
    customWeights = { FERAL_BEAR = { AttackPower = 1, Agility = 1.43 } },
    setups = { lastId = 3, { id = 1, name = "A", spec = "FERAL_BEAR", weights = "mythicsim", aoe = true },
      { id = 2, name = "B", spec = "FERAL_BEAR", weights = "custom" }, { id = 3, name = "C", spec = "FERAL_CAT", weights = "simgear" } } })
  T.eq("presets gone: spec on the default", cdb.weights.FERAL_CAT, nil)
  T.eq("presets gone: Custom choice kept", cdb.weights.FERAL_BEAR, "custom")
  T.eq("presets gone: Custom values kept", cdb.customWeights.FERAL_BEAR.Agility, 1.43)
  T.eq("presets gone: setup on the default", cdb.setups[1].weights, "simgear")
  T.eq("presets gone: the rest of the setup kept", cdb.setups[1].aoe, true)
  T.eq("presets gone: Custom setup kept", cdb.setups[2].weights, "custom")
  T.eq("presets gone: schema", cdb.schema, SV.SCHEMA)
end

-- "Exclude PvP rank items" (#72) starts ticked only for characters new to Prepped: one whose PreppedCharDB the
-- game hands over empty. A character saved before schema 2 that never touched the box keeps it off; one
-- who ticked or unticked it keeps that.
do
  local _, cdb = SV.load({ schema = 1 }, nil)
  T.eq("new char, old account: PvP left out", cdb.filters.pvp, true)
  _, cdb = SV.load(nil, {})
  T.eq("new char (empty table): PvP left out", cdb.filters.pvp, true)
  _, cdb = SV.load({ schema = SV.SCHEMA }, nil)
  T.eq("new char, current account: PvP left out", cdb.filters.pvp, true)
  _, cdb = SV.load({}, { schema = 1, collapsed = false, filters = { juju = true } })
  T.eq("schema 1 char, never touched: off", cdb.filters.pvp, false)
  _, cdb = SV.load({}, { schema = 1, filters = { pvp = true } })
  T.eq("schema 1 char, ticked: kept", cdb.filters.pvp, true)
  _, cdb = SV.load({}, { collapsed = true })
  T.eq("unversioned char, no filters table: off", cdb.filters.pvp, false)
  _, cdb = SV.load({ schema = SV.SCHEMA }, { collapsed = true, filters = { reputation = true } })
  T.eq("char behind an upgraded account: off", cdb.filters.pvp, false)
  -- Saved as it comes out, the next load keeps it: a new character's tick, then the player unticking it.
  local db2, cdb2 = SV.load(nil, nil)
  local _, again = SV.load(db2, cdb2)
  T.eq("new char reloaded: still ticked", again.filters.pvp, true)
  again.filters.pvp = false
  local _, third = SV.load(db2, again)
  T.eq("new char unticked later: stays off", third.filters.pvp, false)
  -- Restore defaults uses the new default, for every character.
  local f = SV.defaultFilters()
  T.eq("defaults: Jujus left out", f.juju, true)
  T.eq("defaults: PvP left out", f.pvp, true)
  T.eq("defaults: a new table each time", SV.defaultFilters() ~= f, true)
end

-- The welcome line (#96): once per account, the first time PreppedDB has no welcomed mark.
do
  local db = SV.load(nil, nil)
  T.eq("welcome: first load", SV.welcome(db),
    "click the tracker's title for your to-do list. Open your character sheet (C) for BiS per slot and Equip best, and /prep options for settings.")
  T.eq("welcome: marked", db.welcomed, true)
  T.eq("welcome: not again", SV.welcome(db), nil)
  local reloaded = SV.load(db, {})
  T.eq("welcome: mark survives a load", SV.welcome(reloaded), nil)
  local broken = SV.load({ welcomed = "yes" }, {})
  T.eq("welcome: unreadable mark dropped", broken.welcomed, nil)
end

-- A newer Prepped's data keeps its schema number.
do
  local db, cdb = SV.load({ schema = SV.SCHEMA + 5 }, { schema = SV.SCHEMA + 5 })
  T.eq("newer: account schema kept", db.schema, SV.SCHEMA + 5)
  T.eq("newer: char schema kept", cdb.schema, SV.SCHEMA + 5)
end

-- Malformed values (issue #82): each goes back to its default, noted, and the rest of the data stays.
do
  local db, cdb, notes = SV.load({ scale = "big", buffBar = "sometimes", trackerPos = { "RIGHT" }, harvest = 5 },
    { filters = true, picks = { FERAL_CAT = 5, FERAL_BEAR = { [1] = 8345, head = 1 } }, setups = { { name = "X" }, { name = "MEOW", spec = "FERAL_CAT", id = 4 } },
      groupSpec = { [1] = "FERAL_CAT", [2] = false }, raidHours = -2, weights = "mythicsim", customWeights = { FERAL_CAT = { Agility = "2" } } })
  T.eq("bad scale: default", db.scale, 1)
  T.eq("bad buff bar: default", db.buffBar, "instances")
  T.eq("bad position: dropped", db.trackerPos, nil)
  T.eq("bad harvest: dropped", db.harvest, nil)
  T.eq("filters = true: a table again", type(cdb.filters), "table")
  T.eq("filters = true: Jujus default", cdb.filters.juju, true)
  T.eq("picks = number: dropped", cdb.picks.FERAL_CAT, nil)
  T.eq("good pick kept", cdb.picks.FERAL_BEAR[1], 8345)
  T.eq("pick under a word dropped", cdb.picks.FERAL_BEAR.head, nil)
  T.eq("setup without spec dropped", #cdb.setups, 1)
  T.eq("good setup kept, first now", cdb.setups[1].name, "MEOW")
  T.eq("good setup keeps id", cdb.setups[1].id, 4)
  T.eq("good setup gets weights", cdb.setups[1].weights, "simgear")
  T.eq("good spec choice kept", cdb.groupSpec[1], "FERAL_CAT")
  T.eq("bad spec choice dropped", cdb.groupSpec[2], nil)
  T.eq("bad raid hours: default", cdb.raidHours, 3)
  T.eq("weights = string: a table", type(cdb.weights), "table")
  T.eq("bad custom weight dropped", cdb.customWeights.FERAL_CAT.Agility, nil)
  local list = table.concat(notes, " ")
  for _, path in ipairs({ "scale", "buffBar", "trackerPos", "harvest", "filters", "picks.FERAL_CAT", "picks.FERAL_BEAR.head",
    "setups.1", "groupSpec.2", "raidHours", "weights", "customWeights.FERAL_CAT.Agility" }) do
    T.eq("noted: " .. path, (" " .. list .. " "):find(" " .. path:gsub("%.", "%%.") .. " ") ~= nil, true)
  end
  T.eq("note count", #notes, 12)
  T.eq("chat line", SV.noteText(notes), "12 saved settings couldn't be read and went back to their defaults: buffBar, customWeights.FERAL_CAT.Agility, filters, groupSpec.2 and 8 more")
  T.eq("chat line, one", SV.noteText({ "filters" }), "1 saved setting couldn't be read and went back to its default: filters")
  T.eq("no chat line without notes", SV.noteText({}), nil)
end

-- Whole files that aren't tables.
do
  local db, cdb, notes = SV.load("oops", 42)
  T.eq("db not a table: fresh", db.buffBar, "instances")
  T.eq("cdb not a table: fresh", cdb.filters.juju, true)
  T.eq("cdb not a table: an existing character's, PvP filter off", cdb.filters.pvp, false)
  T.eq("both noted", #notes, 2)
end

-- Every field set to every wrong type: load never errors, and what comes out has the right types.
do
  local wrong = { true, false, 0, -1, "x", {}, { 1, "a", true }, { x = { y = 1 } } }
  local dbFields = { "schema", "welcomed", "showTracker", "tooltip", "tooltipShift", "lootAlert", "locked", "scale", "buffBar", "trackerPos",
    "buffPos", "slotPanelOffset", "harvest", "vendors" }
  local charFields = { "schema", "collapsed", "trackConsumables", "raidHours", "groupSpec", "filters", "consumables", "weights",
    "customWeights", "picks", "setups", "lastSetup", "lootGains", "sync" }
  local failures = 0
  for _, w in ipairs(wrong) do
    local function copy(v) if type(v) ~= "table" then return v end local t = {} for k, x in pairs(v) do t[k] = copy(x) end return t end
    for _, f in ipairs(dbFields) do
      local ok, db = pcall(SV.load, { [f] = copy(w) }, {})
      if not ok or type(db.scale) ~= "number" or type(db.buffBar) ~= "string" then failures = failures + 1; print("db." .. f, tostring(db)) end
    end
    for _, f in ipairs(charFields) do
      local ok, _, cdb = pcall(SV.load, {}, { [f] = copy(w) })
      local good = ok and type(cdb.filters) == "table" and type(cdb.picks) == "table" and type(cdb.setups) == "table"
        and type(cdb.raidHours) == "number" and type(cdb.groupSpec) == "table"
      if good then for _, s in ipairs(cdb.setups) do good = good and type(s.spec) == "string" and type(s.id) == "number" end end
      if not good then failures = failures + 1; print("cdb." .. f, tostring(cdb)) end
    end
  end
  T.eq("every wrong type loads", failures, 0)
end

-- Enchant picks (#215): older data has none; readable ones are kept, a broken one dropped.
do
  local _, old = ns.SavedVars.load({ schema = 2 }, { schema = 2, picks = { FERAL_BEAR = { [16] = 5 } } })
  T.eq("older data: no enchant picks", type(old.enchantPicks) == "table" and next(old.enchantPicks), nil)
  T.eq("older data: item picks kept", old.picks.FERAL_BEAR[16], 5)
  local _, c, notes = ns.SavedVars.load({}, { schema = 2, enchantPicks = { FERAL_BEAR = { [16] = 1900, [10] = "x" }, BAD = 5 } })
  T.eq("enchant pick kept", c.enchantPicks.FERAL_BEAR[16], 1900)
  T.eq("broken enchant pick dropped", c.enchantPicks.FERAL_BEAR[10], nil)
  T.eq("broken profile dropped", c.enchantPicks.BAD, nil)
  T.eq("noted", table.concat(notes, " "):find("enchantPicks", 1, true) ~= nil, true)
end

T.done()
