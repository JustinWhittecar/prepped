-- SimGear Forever's weights (PreppedData_<Class>/Weights.lua, frozen from its 0.24.0) as Bis reads them: item sets and simmed
-- effects per weight set. Gone once prepped-sim's own replace them (#271, Phases 2 and 4). This module is pure.
local _, ns = ...
local SimGear = {}
ns.SimGear = SimGear

local function isTable(v) return type(v) == "table" end

-- SimGear's item sets (its extras' sets: { [setID] = { name, items = {ids}, bonuses = { {n, stats,
-- unscored} } } }) in Bis's shape for one weight set: { [setID] = { name, items = {[id] = true},
-- bonuses = { {count, points} } } }. A bonus is worth its simmed value where SimGear has one (sims:
-- { [setID] = { [n] = {v, se} } }, setSims' result), in place of its stats, as Score.setBonusValue
-- does; else value(stats). Bonuses worth nothing, and sets with none left, are left out.
function SimGear.setBonuses(bySet, sims, value)
  local out = {}
  for setID, set in pairs(bySet or {}) do
    local bonuses, simmed = {}, sims and sims[setID]
    for _, b in ipairs(set.bonuses or {}) do
      local s = simmed and simmed[b.n]
      local pts = type(s) == "table" and type(s.v) == "number" and s.v or value(b.stats or {})
      if pts > 0 then bonuses[#bonuses + 1] = { count = b.n, points = pts } end
    end
    if #bonuses > 0 then
      local items = {}
      for _, id in ipairs(set.items or {}) do items[id] = true end
      out[setID] = { name = set.name, items = items, bonuses = bonuses }
    end
  end
  return out
end

-- A weight set's item effects as SimGear's Data.attachItemEffects layers them, without writing into
-- SimGear's tables: { [itemID] = points } and { [itemID] = kind }. The set's own come first, then those
-- simmed at its level for its spec (itemEffects: { [level] = { [specKey] = { [itemID] = { v, kind } } } }).
-- The kind matters to Score.effectOf: an "on hit" or "equip" weapon effect counts in the main hand only.
function SimGear.effectsFor(raw, itemEffects, key)
  local effects, kinds = {}, {}
  for id, v in pairs(raw.effects or {}) do effects[id] = v end
  for id, k in pairs(raw.effectKinds or {}) do kinds[id] = k end
  local src = raw.source
  local byLevel = isTable(src) and src.kind == "sim" and isTable(itemEffects) and itemEffects[src.maxLevel]
  local sims = isTable(byLevel) and byLevel[raw.spec or key]
  for id, e in pairs(isTable(sims) and sims or {}) do
    if isTable(e) and type(e.v) == "number" and effects[id] == nil then
      effects[id], kinds[id] = e.v, e.kind
    end
  end
  return effects, kinds
end

-- The set sims for one weight set: those simmed at its level for its spec, as SimGear's
-- Data.attachSetBonuses picks them. raw: the class's setBonusSims; key: the spec's key in weights.sets.
function SimGear.setSims(raw, weightSet, key)
  local src = type(weightSet) == "table" and weightSet.source
  local byLevel = type(raw) == "table" and type(src) == "table" and src.kind == "sim" and raw[src.maxLevel]
  return type(byLevel) == "table" and byLevel[weightSet.spec or key] or nil
end
