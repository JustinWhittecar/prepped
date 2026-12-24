-- Item effects SimGear doesn't value (bear has no simmed trinkets at all): Prepped's override table
-- (data/Overrides.lua), turned into SimGear's points for one spec. Pure.
local _, ns = ...
local Effects = {}
ns.Effects = Effects

-- One override's points for a spec. entry: ap ({[spec] = attack power equivalent}), stats (counted
-- for every spec, e.g. an on-use averaged), specStats ({[spec] = stats}: one spec only), drop ({[stat] = true}: stats the item lists that don't
-- count). ws: the spec's SimGear weights; itemStats: the item's own stats; score: stats -> points.
function Effects.value(entry, spec, ws, itemStats, score)
  local v = 0
  local ap = entry.ap and entry.ap[spec]
  if ap then v = v + ap * (ws.AttackPower or 0) end
  if entry.stats then v = v + score(entry.stats) end
  local own = entry.specStats and entry.specStats[spec]
  if own then v = v + score(own) end
  if entry.drop then
    local dropped = {}
    for k in pairs(entry.drop) do dropped[k] = itemStats and itemStats[k] end
    v = v - score(dropped)
  end
  return v
end

-- Area damage as override entries: { [id] = { ap = { [spec] = AP } } } for one spec. area: { [id] =
-- { dps = average damage per second on each enemy it reaches } }; targets: enemies counted; rule:
-- { [spec] = AP per DPS }. A spec without a rule gets none.
function Effects.area(area, spec, targets, rule)
  local out = {}
  local per = rule and rule[spec]
  if not per then return out end
  for id, e in pairs(area or {}) do out[id] = { ap = { [spec] = e.dps * targets * per } } end
  return out
end

-- Overrides with area entries added: an item in both keeps its own fields and gains the area's AP.
-- A new table; neither input is written.
function Effects.withArea(overrides, area)
  local out = {}
  for id, e in pairs(overrides or {}) do out[id] = e end
  for id, a in pairs(area or {}) do
    local e = out[id]
    if e then
      local merged = {}
      for k, v in pairs(e) do merged[k] = v end
      local ap = {}
      for s, v in pairs(e.ap or {}) do ap[s] = v end
      for s, v in pairs(a.ap) do ap[s] = (ap[s] or 0) + v end
      merged.ap = ap
      out[id] = merged
    else
      out[id] = a
    end
  end
  return out
end

-- A spec's effects: SimGear's, plus an override's value for each item SimGear has none for.
-- A new table; items: {[id] = {stats}} for the dropped stats.
function Effects.merge(simgear, overrides, spec, ws, items, score)
  local out = {}
  for id, v in pairs(simgear or {}) do out[id] = v end
  for id, entry in pairs(overrides or {}) do
    if out[id] == nil then
      local item = items and items[id]
      local v = Effects.value(entry, spec, ws, item and item.stats, score)
      if v ~= 0 then out[id] = v end
    end
  end
  return out
end

-- A weight set's set bonus sims ({ [setID] = { [n] = {v} } }, SimGear.setSims' result) with
-- Prepped's overrides ({ [setID] = { [n] = { ap = {[spec] = AP equivalent} } } }) in place of
-- SimGear's values for the specs they name. A new table; SimGear's is never written.
function Effects.setSims(sims, overrides, spec, ws)
  local out = {}
  for setID, bonuses in pairs(sims or {}) do
    out[setID] = {}
    for n, e in pairs(bonuses) do out[setID][n] = e end
  end
  for setID, bonuses in pairs(overrides or {}) do
    for n, entry in pairs(bonuses) do
      local ap = entry.ap and entry.ap[spec]
      if ap then
        out[setID] = out[setID] or {}
        out[setID][n] = { v = ap * (ws.AttackPower or 0), override = true }
      end
    end
  end
  return out
end

-- Weapon-damage enchants (Impact, Striking) in a form: the form turns flat weapon damage into attack
-- power (rule: {[spec] = AP per point of weapon damage}), so the enchant is worth that much AP through
-- the spec's AP weight (ws: the weight set's .weights, as setSims takes), plus whatever other stats it
-- has (score). nil outside a rule's forms or with no damage.
function Effects.formDamageValue(row, spec, rule, ws, score)
  local ap = rule and rule[spec]
  if not (ap and row.damage and row.damage > 0) then return nil end
  return row.damage * ap * (ws.AttackPower or 0) + (row.stats and score(row.stats) or 0)
end

-- r: Enchants.forSlot's result. Re-values its weapon-damage enchants for the form (formDamageValue) and
-- re-ranks r.list, so SimGear's sims (which swing the weapon's own damage) don't decide them. measured: { [enchant ID] =
-- true } for those the spec's own run valued, which keep that. Returns r.
function Effects.formEnchants(r, spec, rule, ws, score, measured)
  if not (rule and rule[spec]) then return r end
  for _, e in ipairs(r.list) do
    local v = not (measured and measured[e.row.enchant]) and Effects.formDamageValue(e.row, spec, rule, ws, score)
    if v then e.value, e.worth, e.sim, e.se, e.seWorth = v, v, "form", nil, nil end
  end
  local kept = {}
  for _, e in ipairs(r.list) do if e.value > 0 then kept[#kept + 1] = e end end
  -- Best first; ties go to the lower spell ID (Rank.ahead), as Enchants.forSlot breaks its own.
  table.sort(kept, function(x, y) return ns.Rank.ahead(x.value, x.row.spell, y.value, y.row.spell) end)
  r.list, r.best = kept, kept[1]
  r.nothing = r.best == nil
  return r
end
