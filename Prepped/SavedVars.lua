-- Saved variables: PreppedDB (account) and PreppedCharDB (character) as the game hands them over, made
-- safe to read. Each carries `schema`, the shape it was last saved in; ordered steps bring older data
-- up to SavedVars.SCHEMA. Every known field is checked for its type first: one that isn't readable goes
-- back to its default (a broken entry inside a table is dropped), so no saved value can stop the addon
-- loading. Pure: Core.initDB hands in the globals and prints the notes.
local _, ns = ...
local SavedVars = {}
ns.SavedVars = SavedVars

-- The shape this version saves. Unversioned data (before 0.14) counts as 0.
SavedVars.SCHEMA = 3

SavedVars.DB_DEFAULTS = { showTracker = true, scale = 1, buffBar = "instances", tooltip = true }
SavedVars.CHAR_DEFAULTS = { collapsed = true, raidHours = 3, trackConsumables = true }
-- The gear filters a new character starts with, and Restore defaults puts back: Jujus and PvP rank items left out.
function SavedVars.defaultFilters() return { juju = true, pvp = true } end
-- Tables every character has, empty unless saved. filters' own default: defaultFilters.
local CHAR_TABLES = { "groupSpec", "filters", "consumables", "weights", "customWeights", "picks", "enchantPicks", "setups" }

-- Rules: function(value, path, notes) -> ok, value. A rule for a table cleans it in place, dropping
-- the entries it can't read (each one noted by path), and fails only when the value isn't a table.
local function is(kind) return function(v) return type(v) == kind, v end end
local function isAny(kinds) return function(v) return kinds[type(v)] == true, v end end
local function positive(v) return type(v) == "number" and v > 0, v end
local function count(v) return type(v) == "number" and v >= 0 and v % 1 == 0, v end
local function oneOf(set) return function(v) return set[v] == true, v end end
-- A frame anchor as UI.savePos keeps it: { point, relativePoint, x, y }.
local function anchor(v)
  return type(v) == "table" and type(v[1]) == "string" and type(v[2]) == "string" and type(v[3]) == "number"
    and type(v[4]) == "number", v
end
local function offset(v) return type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number", v end

local function note(notes, path) notes[#notes + 1] = path end
local function keyPath(path, k) return path .. "." .. tostring(k) end

-- { [key of keyType] = value passing rule }.
local function mapOf(keyType, rule)
  return function(v, path, notes)
    if type(v) ~= "table" then return false end
    for k, x in pairs(v) do
      local ok, clean = type(k) == keyType, nil
      if ok then ok, clean = rule(x, keyPath(path, k), notes) end
      if ok then v[k] = clean else v[k] = nil; note(notes, keyPath(path, k)) end
    end
    return true, v
  end
end

-- A table whose listed fields must pass their rules (missing ones are fine); other keys are kept.
local function record(fields)
  return function(v, path, notes)
    if type(v) ~= "table" then return false end
    for k, rule in pairs(fields) do
      if v[k] ~= nil then
        local ok, clean = rule(v[k], keyPath(path, k), notes)
        if ok then v[k] = clean else v[k] = nil; note(notes, keyPath(path, k)) end
      end
    end
    return true, v
  end
end

-- A setup (Setups.lua): name and spec are what it is, so without them it goes.
local setupFields = record({ id = is("number"), weights = is("string"), aoe = is("boolean"),
  filters = mapOf("string", is("boolean")) }) -- its own gear filters (nil: the shared ones)
local function setup(v, path, notes)
  if not (type(v) == "table" and type(v.name) == "string" and v.name ~= "" and type(v.spec) == "string") then return false end
  return setupFields(v, path, notes)
end

-- The setup list: setups in order (broken ones dropped, the rest closing up) and lastId.
local function setupList(v, path, notes)
  if type(v) ~= "table" then return false end
  local kept = {}
  for k, x in pairs(v) do
    if type(k) == "number" then
      local ok = setup(x, keyPath(path, k), notes)
      if ok then kept[#kept + 1] = { k, x } else note(notes, keyPath(path, k)) end
      v[k] = nil
    elseif k ~= "lastId" then
      v[k] = nil; note(notes, keyPath(path, k))
    end
  end
  table.sort(kept, function(a, b) return a[1] < b[1] end)
  for i, e in ipairs(kept) do v[i] = e[2] end
  if v.lastId ~= nil and type(v.lastId) ~= "number" then v.lastId = nil; note(notes, keyPath(path, "lastId")) end
  return true, v
end

-- Strings, each once, in order.
local function stringList(v, path, notes)
  if type(v) ~= "table" then return false end
  local seen, out = {}, {}
  for _, s in ipairs(v) do
    if type(s) == "string" and not seen[s] then seen[s] = true; out[#out + 1] = s end
  end
  for k in pairs(v) do v[k] = nil end
  for i, s in ipairs(out) do v[i] = s end
  return true, v
end

local DB_RULES = {
  schema = count, welcomed = is("boolean"),
  showTracker = is("boolean"), tooltip = is("boolean"), tooltipShift = is("boolean"), lootAlert = is("boolean"),
  locked = is("boolean"), scale = positive,
  buffBar = oneOf({ never = true, instances = true, always = true }),
  optionsTab = oneOf({ gear = true, consumables = true, display = true }), -- the options window's last tab
  optionsOpen = mapOf("string", is("boolean")),  -- [group] = true: open in the options window (picks)
  trackerPos = anchor, buffPos = anchor, slotPanelOffset = offset,
  harvest = record({ build = is("string"), ranges = stringList, records = mapOf("number", is("table")) }),
  vendors = mapOf("string", record({ name = is("string"), zone = is("string"), items = mapOf("number", is("string")) })),
}

local CHAR_RULES = {
  schema = count,
  collapsed = is("boolean"), trackConsumables = is("boolean"), raidHours = positive,
  groupSpec = mapOf("number", is("string")),     -- talent group -> SimGear spec, chosen or confirmed
  filters = mapOf("string", is("boolean")),      -- [filter] = true: left out (Jujus by default)
  consumables = mapOf("string", mapOf("string", isAny({ number = true, string = true }))), -- [profile][slot] = item ID, "class:<id>" or "none"
  weights = mapOf("string", is("string")),       -- [spec] = "custom" (nil: the default)
  customWeights = mapOf("string", mapOf("string", is("number"))), -- [profile] = { [stat] = AP units }
  picks = mapOf("string", mapOf("number", is("number"))),         -- [profile][inventory slot] = item ID
  enchantPicks = mapOf("string", mapOf("number", is("number"))),  -- [profile][inventory slot] = enchant ID
  setups = setupList,                            -- { id, name = equipment set, spec, weights, aoe, filters }
  lastSetup = is("string"), lootGains = is("table"), sync = is("table"),
  ding60 = is("boolean"),                        -- the level-60 chat line has been said (#73)
}

local function sanitise(t, rules, notes)
  for k, rule in pairs(rules) do
    if t[k] ~= nil then
      local ok, clean = rule(t[k], k, notes)
      if ok then t[k] = clean else t[k] = nil; note(notes, k) end
    end
  end
end

-- Migration steps: STEPS[n] brings schema n - 1 data to n. Each is safe to run again.
SavedVars.STEPS = {
  -- 1: the unversioned shapes of 0.1 to 0.13.
  function(db, cdb)
    -- The buff bar was an on/off "in raids" check (0.1, 0.2); now never / instances / always.
    if db.buffsRaid == false and db.buffBar == nil then db.buffBar = "never" end
    db.buffsRaid = nil
    db.buffsDungeon = nil -- the old dungeon check: 5-player dungeons now follow the buff bar setting
    -- Jujus were forced out as "unconfirmed" (0.1 to 0.6); now the "juju" filter, ticked by default.
    if cdb.filters then cdb.filters.unconfirmed = nil end
    -- Setups saved before ids, or before each carried its weights.
    if cdb.setups then
      ns.Setups.migrate(cdb.setups, function(spec) return cdb.weights and cdb.weights[spec] or "simgear" end)
    end
    cdb.importedRaidReady = nil -- left by the Raid Ready import (0.1)
  end,
  -- 2: "Exclude PvP rank items" now starts ticked (#72), but only for characters new to Prepped: one saved
  -- before that never touched the box keeps it off. A character's own schema says whether it was saved before
  -- (load gives a new character the current schema first); the account's can be ahead of it.
  function(_, cdb)
    if (cdb.schema or 0) >= 2 then return end
    cdb.filters = cdb.filters or {}
    if cdb.filters.pvp == nil then cdb.filters.pvp = false end
  end,
  -- 3: the MythicSim and Sixtysim weight presets are gone (#271): what used one is on the default. Custom stays.
  function(_, cdb)
    for spec, choice in pairs(cdb.weights or {}) do if choice ~= "custom" then cdb.weights[spec] = nil end end
    for _, st in ipairs(cdb.setups or {}) do if st.weights ~= "custom" then st.weights = "simgear" end end
  end,
}

local function fill(t, d)
  for k, v in pairs(d) do if t[k] == nil then t[k] = v end end
end

-- Takes the saved globals as loaded (nil, or anything a broken file left) and returns db, cdb ready to
-- use, at SavedVars.SCHEMA, plus the paths of the values that went back to their defaults ("filters",
-- "picks.FERAL_CAT"...). Data saved by a newer Prepped keeps its schema number and runs no steps.
function SavedVars.load(db, cdb)
  local notes = {}
  -- A character new to Prepped: the game hands over nothing (an empty table, at most). Saved data always has
  -- the defaults filled in, so it's never empty.
  local newChar = cdb == nil or (type(cdb) == "table" and next(cdb) == nil)
  if db ~= nil and type(db) ~= "table" then note(notes, "PreppedDB") end
  if cdb ~= nil and type(cdb) ~= "table" then note(notes, "PreppedCharDB") end
  db = type(db) == "table" and db or {}
  cdb = type(cdb) == "table" and cdb or {}
  sanitise(db, DB_RULES, notes)
  sanitise(cdb, CHAR_RULES, notes)
  table.sort(notes)
  if newChar then cdb.schema = SavedVars.SCHEMA end
  -- The account's data can be ahead of a character's not logged in since: steps run from the older of
  -- the two (they are safe to run again).
  for n = math.min(db.schema or 0, cdb.schema or 0) + 1, SavedVars.SCHEMA do SavedVars.STEPS[n](db, cdb) end
  db.schema = math.max(db.schema or 0, SavedVars.SCHEMA)
  cdb.schema = math.max(cdb.schema or 0, SavedVars.SCHEMA)
  fill(db, SavedVars.DB_DEFAULTS)
  fill(cdb, SavedVars.CHAR_DEFAULTS)
  for _, k in ipairs(CHAR_TABLES) do cdb[k] = cdb[k] or {} end
  for k, v in pairs(SavedVars.defaultFilters()) do
    if cdb.filters[k] == nil then cdb.filters[k] = v end
  end
  return db, cdb, notes
end

-- The welcome line (#96), the first time an account loads Prepped (after Core.print's "Prepped: "); nil after.
-- Marks the account welcomed.
function SavedVars.welcome(db)
  if db.welcomed then return nil end
  db.welcomed = true
  return "click the tracker's title for your to-do list. Open your character sheet (C) for BiS per slot and Equip best,"
    .. " and /prep options for settings."
end

-- The chat line for load's notes, or nil when there are none.
function SavedVars.noteText(notes)
  if not notes or #notes == 0 then return nil end
  local shown = {}
  for i = 1, math.min(#notes, 4) do shown[i] = notes[i] end
  local more = #notes > 4 and (" and " .. (#notes - 4) .. " more") or ""
  return ("%d saved %s couldn't be read and went back to %s: %s%s"):format(#notes,
    #notes == 1 and "setting" or "settings", #notes == 1 and "its default" or "their defaults",
    table.concat(shown, ", "), more)
end
