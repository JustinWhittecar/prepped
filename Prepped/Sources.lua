-- Prepped's item data (PreppedData_<Class>, from wowsims/forever's db.json by tools/build_items.py) as Core reads it, and
-- what its sources say: who can get an item, and how. This module is pure. The data is Prepped's own, so load fills in
-- the records in place, once: the facts db.json lacks (data/ItemFacts.lua) and each source's words.
local _, ns = ...
local Sources = {}
ns.Sources = Sources

local LEVEL = 60
local function isTable(v) return type(v) == "table" end
local function list(item) return isTable(item.sources) and item.sources or {} end

-- Standings as the client counts them (build_items.py's `standing`, ItemFacts' warsong).
local STANDING = { [3] = "Neutral", [4] = "Friendly", [5] = "Honored", [6] = "Revered", [7] = "Exalted" }
local WARSONG = { Alliance = 890, Horde = 889 }
Sources.WORLD_BOE = "World drop or Auction House"

-- raidLoot: data/RaidLoot.lua's records, whose items get their source there (never "World drop").
local function complete(id, item, facts, raidLoot)
  item.pvpRank = facts.pvpRank[id]
  local srcs = item.sources
  -- db.json's "pvp" says nothing beside a vendor or a quest.
  if #srcs > 1 then
    for i = #srcs, 1, -1 do if srcs[i].type == "pvp" and #srcs > 1 then table.remove(srcs, i) end end
  end
  -- Warsong Gulch's standings: db.json names only the vendors. Reputation leads, as db.json's own does.
  local ws = facts.warsong[id]
  for _, side in ipairs({ "Horde", "Alliance" }) do
    if ws and ws[side] then
      table.insert(srcs, 1, { type = "reputation", repFaction = WARSONG[side], standing = ws[side], faction = side, origin = "cmangos" })
    end
  end
  -- Upstream names no source for most world drops. One that binds on equip can be bought; one that binds on pickup
  -- stays without a source, and Bis.pick leaves it out (it may be unreleased).
  if #srcs == 0 and item.bind == 2 and not (raidLoot and raidLoot[id]) then srcs[1] = { type = "world" } end
  local level
  for _, src in ipairs(srcs) do
    if src.type == "reputation" then
      src.text = (facts.factions[src.repFaction] or ("faction " .. tostring(src.repFaction))) .. ", " .. (STANDING[src.standing] or "?")
    elseif src.type == "world" then
      src.text = item.bind == 2 and Sources.WORLD_BOE or "World drop"
    elseif src.type == "pvp" then
      src.text = "PvP"
    elseif src.type == "crafted" and facts.raidCrafts[id] then
      src.reagents = { { facts.raidCrafts[id] } } -- needsReagent and RaidLoot read it
    elseif src.type == "quest" then
      src.level = facts.questLevel[src.id]
      if src.level then level = level and math.min(level, src.level) or src.level end
    end
  end
  -- A quest reward has no required level. Its quest's level where known, else its item level, which follows it (within
  -- 2 levels on 9 of 10 rewards SimGear gives a quest level).
  if (item.req or 0) == 0 then item.level = math.min(level or item.ilvl or 0, LEVEL) end
end

-- What stops the class's data from loading, or nil: the first part that isn't there.
local function problem(global, class)
  if not isTable(global) then return "PreppedItemData missing" end
  local c = global[class]
  if not isTable(c) then return "no " .. class .. " data" end
  if not (isTable(c.items) and isTable(c.items.items) and next(c.items.items)) then return "no " .. class .. " items" end
  if not (isTable(c.weights) and isTable(c.weights.sets) and next(c.weights.sets)) then return "no " .. class .. " weights" end
end

-- global: PreppedItemData; class: "DRUID"...; facts: ns.ItemFacts; raidLoot: ns.RaidLootData. Returns { items, specs, enchants, setBonusSims, sets,
-- itemEffects, upstream (the wowsims/forever tag), simgearVersion (the weights'), generated (the weights' date) }, or nil, reason.
function Sources.load(global, class, facts, raidLoot)
  local why = problem(global, class)
  if why then return nil, why end
  local c = global[class]
  if not c.completed then
    for id, item in pairs(c.items.items) do complete(id, item, facts, raidLoot) end
    c.completed = true
  end
  return {
    items = c.items.items,
    specs = c.weights.sets,
    enchants = c.enchants,
    setBonusSims = c.setBonusSims,
    sets = isTable(c.extras) and c.extras.sets or nil,
    itemEffects = c.itemEffects,
    upstream = c.upstream,
    simgearVersion = c.weights.simgearVersion,
    generated = isTable(c.weights.meta) and c.weights.meta.generated or nil,
  }
end

-- Whether every source of an item (it has one at least) passes test(src).
local function every(item, test)
  local srcs = list(item)
  for _, src in ipairs(srcs) do if not test(src) then return false end end
  return #srcs > 0
end

-- { [id] = true } for the items whose every source passes test.
local function where(items, test)
  local out = {}
  for id, item in pairs(items or {}) do if every(item, test) then out[id] = true end end
  return out
end

-- Items only the other side can get: the item itself is that side's, or every source names a side and none is `side`.
-- Nothing when side is unknown.
function Sources.otherSide(items, side)
  local out = {}
  if not side then return out end
  for id, item in pairs(items or {}) do
    local other, sided = true, false
    for _, src in ipairs(list(item)) do
      if src.faction then sided = true end
      if src.faction == side or not src.faction then other = false end
    end
    if (item.side and item.side ~= side) or (other and sided) then out[id] = true end
  end
  return out
end

-- items with only the sources your side has, where an item has any (a quest each side has its own of, both sides'
-- quartermasters): the other side's say nothing to you. Copies of the changed ones; items itself when nothing changes.
function Sources.forSide(items, side)
  if not side then return items end
  local changed
  for id, item in pairs(items) do
    local own = {}
    for _, src in ipairs(list(item)) do
      if not src.faction or src.faction == side then own[#own + 1] = src end
    end
    if #own > 0 and #own < #list(item) then
      local copy = {}
      for k, v in pairs(item) do copy[k] = v end
      copy.sources = own
      changed = changed or {}
      changed[id] = copy
    end
  end
  if not changed then return items end
  local out = {}
  for id, item in pairs(items) do out[id] = changed[id] or item end
  return out
end

-- Items a reputation gives, for its filter: { [id] = faction ID }.
function Sources.reputation(items)
  local out = {}
  for id, item in pairs(items or {}) do
    for _, src in ipairs(list(item)) do
      if src.type == "reputation" then out[id] = src.repFaction; break end
    end
  end
  return out
end

-- Crafted items that bind on pickup, for the profession filter. { [id] = true }.
function Sources.bopCrafts(items)
  local out = {}
  for id, item in pairs(items or {}) do
    if item.bind == 1 then
      for _, src in ipairs(list(item)) do if src.type == "crafted" then out[id] = true; break end end
    end
  end
  return out
end

-- Items whose every source is a drop from one of `npcs` ({ [npc ID] = name }), e.g. world bosses.
function Sources.dropsOnlyFrom(items, npcs)
  return where(items, function(src) return src.type == "drop" and npcs[src.id] ~= nil end)
end

-- Items whose every source is a craft taking one of `reagents` ({ [item] = why }: materials only raids give).
function Sources.needsReagent(items, reagents)
  return where(items, function(src)
    for _, r in ipairs(src.type == "crafted" and src.reagents or {}) do if reagents[r[1]] then return true end end
    return false
  end)
end

-- Items whose every source is in a raid: Prepped's target is Pre-raid, so raid loot is never one.
function Sources.raidOnly(items)
  return where(items, function(src) return src.instance == "raid" end)
end

-- Items whose every source is one of the given quests ({ [quest ID] = true }).
function Sources.questsOnly(items, quests)
  return where(items, function(src) return src.type == "quest" and quests[src.id] == true end)
end
