-- Forever items SimGear can't see: its pipeline asks the game only about IDs in the client's own
-- item table, and Forever sends some items (the tier 0.5 upgrade sets, 2267xx) from the server
-- only. Prepped asks the game about them itself (/prep harvest) and keeps what comes back raw:
-- name, slot, levels, the "Classes:" line and GetItemStats' stats. This module is pure.
local _, ns = ...
local ForeverItems = {}
ns.ForeverItems = ForeverItems

-- The Lua pattern for a client format string (ITEM_CLASSES_ALLOWED "Classes: %s", ITEM_SET_BONUS_GRAY
-- "(%d) Set: %s"), anchored at both ends: each %d (or %1$d) a number capture, each %s (or %2$s) a text
-- capture, in the order they appear. nil without an amount or a string.
local function escape(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
function ForeverItems.templatePattern(template)
  if type(template) ~= "string" then return nil end
  local out, pos, n = { "^" }, 1, 0
  while true do
    local s, e, kind = template:find("%%%d*%$?([ds])", pos)
    if not s then break end
    out[#out + 1] = escape(template:sub(pos, s - 1))
    out[#out + 1] = kind == "d" and "(%d+)" or "(.+)"
    n, pos = n + 1, e + 1
  end
  if n == 0 then return nil end
  out[#out + 1] = escape(template:sub(pos)) .. "$"
  return table.concat(out)
end

-- The patterns to try: the client's template's first, then English's (records and tests are English).
local function patterns(template, english)
  local own = ForeverItems.templatePattern(template)
  if own and own ~= english then return { own, english } end
  return { english }
end

local function stripColours(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- The classes on a tooltip's "Classes: A, B" line, as tokens ({DRUID = true}); nil without one.
-- tokens: localized class name -> class token. template: the client's ITEM_CLASSES_ALLOWED, so a
-- German "Klassen: Paladin" reads too; the English line is always tried.
local CLASSES_EN = "^Classes: (.+)$"
function ForeverItems.classesFrom(lines, tokens, template)
  local pats = patterns(template, CLASSES_EN)
  for _, line in ipairs(lines or {}) do
    local list
    if type(line) == "string" then
      for _, pat in ipairs(pats) do list = list or line:match(pat) end
    end
    if list then
      local out = {}
      for name in stripColours(list):gmatch("[^,]+") do
        local token = tokens[(name:gsub("^%s+", ""):gsub("%s+$", ""))]
        if token then out[token] = true end
      end
      return out
    end
  end
  return nil
end

-- A harvested record. info: name, quality, itemLevel, minLevel, equipLoc (GetItemInfo's fields);
-- raw: GetItemStats' table; classes: classesFrom's result or nil (any class).
-- set (optional): { id, name, bonuses } from GetItemInfo's set ID and setBonusesFrom.
function ForeverItems.record(info, raw, classes, set)
  return { name = info.name, quality = info.quality, ilvl = info.itemLevel, req = info.minLevel,
    slot = info.equipLoc, classes = classes, raw = raw or {}, set = set }
end

-- SimGear-shaped items ({name, slot, stats, req, ilvl, quality}) for one class: the records it can
-- use that equip somewhere and that SimGear doesn't already have. Only class-restricted records
-- count, since without SimGear's armor rules Prepped can't tell who wears an unrestricted one.
-- Each gets one source (kind "forever", text = the record's source note if any): it was found in game.
-- normalize: raw stats -> SimGear stats (Stats.normalize plus weapon DPS in the game).
function ForeverItems.forClass(records, token, have, normalize)
  local out = {}
  for id, r in pairs(records or {}) do
    if not have[id] and r.classes and r.classes[token] and r.slot and r.slot ~= "" then
      out[id] = { name = r.name, slot = r.slot, stats = normalize(r.raw, r.slot), req = r.req, ilvl = r.ilvl,
        quality = r.quality, sources = { { kind = "forever", text = r.source } }, forever = true, addedSource = true }
    end
  end
  return out
end

-- Whether Prepped's own source says more than an item's: it has none, or only the vendors that sell it (a captured
-- vendor's says the price too).
local function saysMore(item, src)
  for _, s in ipairs(type(item.sources) == "table" and item.sources or {}) do
    if src.kind ~= "vendor" or s.type ~= "vendor" then return false end
  end
  return true
end

-- Prepped's own sources ({[id] = {kind, text}}) for the items they say more about than the data does, as copies, since
-- the data's tables are shared. Other items keep their own; extra IDs not in items are ignored. Returns items itself
-- when nothing changes.
function ForeverItems.addSources(items, extra)
  local changed
  for id, src in pairs(extra or {}) do
    local item = items[id]
    if item and saysMore(item, src) then
      changed = changed or {}
      local copy = {}
      for k, v in pairs(item) do copy[k] = v end
      copy.sources = { src }
      copy.addedSource = true -- Prepped's own: the item tooltip shows it
      changed[id] = copy
    end
  end
  if not changed then return items end
  local out = {}
  for id, item in pairs(items) do out[id] = changed[id] or item end
  return out
end

-- Forever's names for items SimGear has under another name (SimGear's 272432 is "Totem of the Storm", the
-- classic 23199's name; Forever calls it Totem of the Maelstrom). records: harvested records (what the game
-- said, so they win); names: Prepped's hand-kept { [id] = name } for items no harvest covers. Renamed items
-- are copies, since SimGear's tables are shared; IDs not in items are ignored. Returns items itself when
-- nothing changes.
function ForeverItems.foreverNames(items, records, names)
  local changed
  local function rename(id, name)
    local item = items[id]
    if item and type(name) == "string" and name ~= "" and item.name ~= name then
      changed = changed or {}
      local copy = {}
      for k, v in pairs(item) do copy[k] = v end
      copy.name = name
      changed[id] = copy
    end
  end
  for id, name in pairs(names or {}) do
    if not (records and records[id] and records[id].name) then rename(id, name) end
  end
  for id, r in pairs(records or {}) do rename(id, r.name) end
  if not changed then return items end
  local out = {}
  for id, item in pairs(items) do out[id] = changed[id] or item end
  return out
end

-- A vendor price as text: "100 Tarnished Undermine Real", "2 Arcanite Bar + 25g", "15s".
-- copper: the gold price; costs: { {amount, name} } for currencies and items.
function ForeverItems.costText(copper, costs)
  local parts = {}
  for _, c in ipairs(costs or {}) do parts[#parts + 1] = c.amount .. " " .. c.name end
  copper = copper or 0
  if copper > 0 then
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local money = g > 0 and (g .. "g") or s > 0 and (s .. "s") or (c .. "c")
    parts[#parts + 1] = money
  end
  return table.concat(parts, " + ")
end

-- A set's bonuses from an item's tooltip lines ("(2) Set: +200 Armor."): { {count, text} } in
-- tooltip order, nil when there are none. Kept as text: scoring them is a separate step (bonusStats
-- reads English only, so a harvest on another client keeps its bonuses but scores none of them).
-- template: the client's ITEM_SET_BONUS_GRAY ("(%d) Set: %s"); the English line is always tried.
local SET_BONUS_EN = "^%((%d+)%) Set: (.+)$"
function ForeverItems.setBonusesFrom(lines, template)
  local pats = patterns(template, SET_BONUS_EN)
  local out
  for _, line in ipairs(lines or {}) do
    local n, text
    if type(line) == "string" then
      for _, pat in ipairs(pats) do
        if not n then n, text = line:match(pat) end
      end
    end
    if n then
      out = out or {}
      out[#out + 1] = { count = tonumber(n), text = text }
    end
  end
  return out
end

-- A set bonus line as SimGear stats, or nil when Prepped can't read it (procs, resistances): those
-- count as nothing, like an unsimmed trinket.
local BONUS = {
  { "^%+(%d+) Attack Power", "AttackPower" },
  { "^%+(%d+) Strength", "Strength" }, { "^%+(%d+) Agility", "Agility" }, { "^%+(%d+) Stamina", "Stamina" },
  { "^%+(%d+) Intellect", "Intellect" }, { "^%+(%d+) Spirit", "Spirit" }, { "^%+(%d+) Armor", "Armor" },
  { "^Restores (%d+) mana per 5 sec", "Mp5" },
  { "^Increases damage and healing done by magical spells and effects by up to (%d+)", "SpellPower" },
}
function ForeverItems.bonusStats(text)
  for _, b in ipairs(BONUS) do
    local n = text:match(b[1])
    if n then return { [b[2]] = tonumber(n) } end
  end
  return nil
end

-- Forever's sets (Core.foreverSets: { [setID] = { name, items = {[id] = true}, lines = { {count, text} } } })
-- in Bis's shape: each line worth value(bonusStats) when Prepped can read it; else, where sameAs
-- names the same bonus on a SimGear set ({ [setID] = { [count] = {set, n} } }), that bonus's simmed
-- value from sims (SimGear.setSims' result). Lines worth nothing, and sets with none, are left out.
function ForeverItems.setBonuses(fsets, value, sameAs, sims)
  local out = {}
  for setID, fs in pairs(fsets or {}) do
    local bonuses = {}
    for _, line in ipairs(fs.lines or {}) do
      local stats = ForeverItems.bonusStats(line.text)
      local pts = stats and value(stats) or 0
      local ref = not stats and sameAs and sameAs[setID] and sameAs[setID][line.count]
      local sim = ref and sims and sims[ref.set] and sims[ref.set][ref.n]
      if type(sim) == "table" and type(sim.v) == "number" then pts = sim.v end
      if pts > 0 then bonuses[#bonuses + 1] = { count = line.count, points = pts } end
    end
    if #bonuses > 0 then out[setID] = { name = fs.name, items = fs.items, bonuses = bonuses } end
  end
  return out
end
