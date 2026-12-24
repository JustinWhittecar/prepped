-- What stats can't state, from the spec's own sim run (Sim.worth, prepped#271 Phase 4): set bonuses, item effects and
-- enchants, as Prepped's points. Each has one source, the first that has it:
--   1. measured in the run (0 counts: it does nothing);
--   2. Prepped's own value (data/Overrides.lua). ns.SetBonusOverrides goes first of all: those are sims not trusted;
--   3. SimGear's sim, while Prepped still ships them;
--   4. its stats alone.
-- Not in the run means not measured, never 0. A run without worths gives nothing here and scores as before. Pure.
local _, ns = ...
local Worth = {}
ns.Worth = Worth

-- Tanks keep Overrides.lua's and SimGear's effects, sets and enchants. On v1.0.128 the runs' own put raced items in the sims'
-- order less often for Protection Paladin (75% of pairs with an effect against 81%) and hardly more for bear (70/66) and
-- Protection Warrior (79/76); TMI is noisy (Idol of Brutality: a tenth of what the race gives it). Damage specs: 81-99%
-- against 59-83%. Look again (tools/ep_report.lua --worths --kept) when a tank's worths are measured better.
Worth.KEEP = { FERAL_BEAR = true, PROTECTION = true }

-- A run's worths in points: { effects = { [item ID] = points }, sets = { [set ID] = { [pieces] = points } }, enchants =
-- { [inventory slot] = { [enchant ID] = points, or false for a tie with no enchant } }, upstream }. base: SimGear's weights for
-- the spec, hit: its hit cap, both as EP.points takes them. nil without worths, or without EP to put them in points.
-- A tank's enchants were raced for damage taken alone, without their threat: not measured.
function Worth.of(run, base, hit)
  local w = ns.Sim.worth(run)
  if not w then return nil end
  local _, info = ns.EP.points(ns.Sim.ep(run), base, hit)
  if not info or not ns.EP.worth({ v = 0, se = 0, threat = { v = 0, se = 0 } }, w, info.scale) then return nil end
  local out = { effects = {}, sets = {}, enchants = {}, upstream = w.upstream }
  local function points(from)
    local t = {}
    for k, x in pairs(from) do t[k] = ns.EP.worth(x, w, info.scale) end
    return t
  end
  out.effects = points(w.effects)
  for id, bonuses in pairs(w.sets) do out.sets[id] = points(bonuses) end
  if w.metric == "dps" then
    for inv in pairs(type(run.enchants) == "table" and run.enchants or {}) do
      local t = {}
      for _, e in ipairs(ns.Sim.enchants(run, inv) or {}) do
        t[e.id] = not e.tie and ns.EP.worth({ v = e.gain, se = 0 }, w, info.scale)
      end
      out.enchants[inv] = t
    end
  end
  return out
end

-- The item effects a weight set scores with, and their kinds (Score.effectOf): { [item ID] = points }, { [item ID] = kind }.
-- m: Worth.of's. o: overrides (data/Overrides.lua's, area damage in), simgear and kinds (SimGear.effectsFor's, or nil), spec,
-- ws (weights), items, score (stats -> points), keep ({ [item ID] = true }: not taken from the run).
function Worth.effects(m, o)
  local out, kinds = {}, {}
  for id, v in pairs(m.effects) do
    if not (o.keep and o.keep[id]) then
      out[id] = v
      -- The run measures a weapon either hand can hold in the main hand, so it counts there alone.
      local slot = o.items[id] and o.items[id].slot
      if slot == "INVTYPE_WEAPON" or slot == "INVTYPE_WEAPONMAINHAND" then kinds[id] = "on hit" end
    end
  end
  for id, entry in pairs(o.overrides or {}) do
    if out[id] == nil then
      local stats = o.items[id] and o.items[id].stats
      -- It stands for a stat the item now lists and the weights price: that counts it already.
      local counted = entry.forStat and stats and (stats[entry.forStat] or 0) * (o.ws[entry.forStat] or 0) > 0
      local v = counted and 0 or ns.Effects.value(entry, o.spec, o.ws, stats, o.score)
      if v ~= 0 then out[id] = v end
    end
  end
  for id, v in pairs(o.simgear or {}) do
    if out[id] == nil then out[id], kinds[id] = v, o.kinds and o.kinds[id] end
  end
  -- Measured at 0: worth its stats, like an item with no effect.
  for id, v in pairs(out) do if v == 0 then out[id], kinds[id] = nil, nil end end
  return out, kinds
end

-- The item sets in Bis's shape (SimGear.setBonuses'). m: Worth.of's. o: upstream (Sim.itemSets' sets), simgear (its sets), forever
-- (Core.foreverSets), sims (SimGear.setSims'), sameAs, overrides, spec, ws, items, score, lineStats (ForeverItems.bonusStats).
-- A bonus's worth is all of it, so its stats count only when nothing else does. Upstream's word that a bonus is plain stats
-- goes before SimGear's sim of it.
function Worth.sets(m, o)
  local out, ids = {}, {}
  for id in pairs(o.simgear or {}) do ids[id] = true end
  for id in pairs(o.forever or {}) do ids[id] = true end
  for id, set in pairs(o.upstream or {}) do
    if not ids[id] then
      for _, item in ipairs(set.items) do if o.items[item] then ids[id] = true; break end end
    end
  end
  for id in pairs(ids) do
    local up, sg, fv = o.upstream and o.upstream[id], o.simgear and o.simgear[id], o.forever and o.forever[id]
    local items, counts, upAt, stats = {}, {}, {}, {}
    for _, b in ipairs(sg and sg.bonuses or {}) do counts[b.n], stats[b.n] = true, b.stats end
    for _, b in ipairs(fv and fv.lines or {}) do counts[b.count], stats[b.count] = true, stats[b.count] or o.lineStats(b.text) end
    for _, b in ipairs(up and up.bonuses or {}) do
      counts[b.n], upAt[b.n] = true, b
      if next(b.stats) then stats[b.n] = ns.EP.stats(b.stats) end
    end
    for _, item in ipairs(sg and sg.items or {}) do items[item] = true end
    for _, item in ipairs(up and up.items or {}) do items[item] = true end
    for item in pairs(fv and fv.items or {}) do items[item] = true end
    local function worth(n)
      local over = o.overrides and o.overrides[id] and o.overrides[id][n]
      local ap = over and over.ap and over.ap[o.spec]
      if ap then return ap * (o.ws.AttackPower or 0) end
      local measured = m.sets[id] and m.sets[id][n]
      if measured then return measured end
      local plain = upAt[n] and not upAt[n].effect and next(upAt[n].stats)
      local ref = o.sameAs and o.sameAs[id] and o.sameAs[id][n] or { set = id, n = n }
      local sim = o.sims and o.sims[ref.set] and o.sims[ref.set][ref.n]
      if not plain and type(sim) == "table" and type(sim.v) == "number" then return sim.v end
      return stats[n] and o.score(stats[n]) or 0
    end
    local bonuses = {}
    for n in pairs(counts) do
      local points = worth(n)
      if points > 0 then bonuses[#bonuses + 1] = { count = n, points = points } end
    end
    table.sort(bonuses, function(a, b) return a.count < b.count end)
    if #bonuses > 0 then out[id] = { name = (fv or sg or up).name, items = items, bonuses = bonuses } end
  end
  return out
end

-- Enchant sims for one slot row as Enchants.forSlot takes them ({ [enchant ID] = { v, se, on } }): the run's where it raced the
-- slot (inv), SimGear's for the rest; and { [enchant ID] = true } for the run's. o: inv, on (the row's key), simgear, rowOf(id)
-- (the recipe's data row), shift(row): what to add so that forSlot, which adds v less the stats' points under SimGear's
-- weights, comes to the measured points. A stat enchant tied with none keeps its stats' worth: too small to measure.
function Worth.enchantSims(m, o)
  local list = m.enchants[o.inv]
  if not list then return o.simgear, {} end
  local sims, measured = {}, {}
  for id, s in pairs(o.simgear or {}) do sims[id] = s end
  for id, v in pairs(list) do
    local row = o.rowOf(id)
    if row then
      local proc = row.proc or not (next(row.stats or {}) or row.damage)
      if proc then sims[id], measured[id] = { v = v or 0, se = 0, on = o.on }, true
      elseif v then sims[id], measured[id] = { v = v + o.shift(row), se = 0, on = o.on }, true
      else sims[id] = nil end
    end
  end
  return sims, measured
end
