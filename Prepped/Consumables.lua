-- Consumable plan: which consumables one raid night calls for, how many it needs, how many the
-- player has, and the points that earns. Points come from the injected `score(stats)`.
local _, ns = ...
local Consumables = {}
ns.Consumables = Consumables

-- Families that hold one consumable at a time. extra: food with no Well Fed buff (Dragonbreath
-- Chili), so it sits beside the stat food instead of replacing it. weapon: the main hand's temporary
-- enchant (an oil, stone or poison); offweapon: a dual-wielder's off hand's, made by forSpec from the
-- weapon entries (opts.offHand), picked with the weapon pick.
local SINGLE = { "flask", "food", "extra", "weapon", "offweapon" }
Consumables.SINGLE = SINGLE

-- Counts are for a prog night, where wipes are expected: a boss pull every MINUTES_PER_PULL minutes
-- (the attempt, the wipe, the run back and rebuffing), so 18 pulls in 3 hours.
Consumables.MINUTES_PER_PULL = 10

-- Boss pulls in a night of `hours`.
function Consumables.pulls(hours)
  return math.ceil(hours * 60 / Consumables.MINUTES_PER_PULL - 1e-9)
end

-- How many of something a night needs at `share` per pull (a float like 18 x 0.3 rounds up, not past).
local function perPull(pulls, share)
  return math.ceil(pulls * share - 1e-9)
end

-- A buff that stays through death: flasks and Forever's foods (persists, from the client's
-- death-persistent attribute) and weapon oils and stones (an enchant on the item, not an aura).
local function persists(entry)
  return entry.persists == true or entry.family == "weapon" or entry.family == "offweapon"
end

-- The key a buff's state is read under in opts.auras: the item ID, but an off-hand weapon buff has its own (the
-- same stone can be on one hand and not the other).
function Consumables.auraKey(entry)
  if entry.family == "offweapon" then return "off:" .. entry.id end
  return entry.id
end

local function newRow(entry, slot, opts)
  local row = { slot = slot, item = entry, have = 0, points = 0, max = 0, need = 0 }
  if opts.auras then
    -- In a raid: the buff is up or it isn't; an unreadable one is left out of the score.
    local up = opts.auras[Consumables.auraKey(entry)]
    if up == "unknown" then
      row.unknown = true
    else
      row.need, row.have = 1, up and 1 or 0
      row.max = opts.score(entry.stats)
      row.points = row.max * row.have
    end
  else
    -- By duration; a buff lost on death also once per pull, since on prog each wipe takes one.
    row.need = math.ceil(opts.raidHours * 3600 / entry.duration)
    if not persists(entry) then row.need = math.max(row.need, opts.pulls) end
    -- Two rows of one item (the same stone on each hand) share its stock: the first row takes what it needs.
    local left = opts.left or {}
    row.have = left[entry.id] or opts.stock[entry.id] or 0
    left[entry.id] = row.have - math.min(row.have, row.need)
    row.max = opts.score(entry.stats)
    row.points = row.max * math.min(row.have, row.need) / row.need
  end
  return row
end

-- Whether this entry is left out of the defaults: not obtainable before raids (opts.unavailable), or
-- left out by the player's Obtainable filters.
local function excluded(e, opts)
  if opts.unavailable and opts.unavailable[e.id] then return true end
  return e.source ~= nil and opts.filters ~= nil and opts.filters[e.source] == true
end

-- The hand an entry's `hand` (Rogue poisons: Instant on the main hand, Deadly on the off hand) prefers on a tie.
local HAND = { weapon = "main", offweapon = "off" }

-- Whether an entry's points clear the floor. A tank's own consumables (`keep`, forSpec) need only be worth something.
local function worthPlanning(e, pts, opts)
  return pts >= (opts.floor or 0) or (e.keep == true and pts > 0)
end

-- The best entry of a single family, or the player's pick ("none" = nothing). The off hand follows the weapon
-- pick when the picked item fits it. An `always` entry (a poison no sim weighs yet) is planned under the floor.
local function single(family, opts)
  local picks = opts.picks or {}
  local pick = picks[family]
  if pick == nil and family == "offweapon" then pick = picks.weapon end
  if pick == "none" then return nil end
  local function prefers(e) return e.hand ~= nil and e.hand == HAND[family] end
  local target, best, bestOwned
  for _, e in ipairs(opts.catalog) do
    if e.family == family then
      if e.id == pick then return e end
      local pts = opts.score(e.stats)
      local owned = (opts.stock[e.id] or 0) > 0
      -- More points (rounded, Rank.round); on a tie the entry made for this hand, then what you own, then the
      -- lower item ID (Rank.ahead).
      local better = not best
      if not better then
        local rp, rb = ns.Rank.round(pts), ns.Rank.round(best)
        if rp ~= rb then better = rp > rb
        elseif prefers(e) ~= prefers(target) then better = prefers(e)
        elseif owned ~= bestOwned then better = owned
        else better = ns.Rank.lowerID(e.id, target.id) end
      end
      if not excluded(e, opts) and (worthPlanning(e, pts, opts) or e.always) and better then
        target, best, bestOwned = e, pts, owned
      end
    end
  end
  return target
end

-- Crit from two buffs may not both count on Forever (untested); opts.critStacks says it does.
local CRIT = { MeleeCrit = true, SpellCrit = true }

-- The stats a buff claims: its own `claims` list when the catalog gives one (a health buff scores
-- as Stamina but blocks only health), else every stat it raises; crit is left out when crit stacks.
local function claims(e, opts)
  local out = {}
  local keys = e.claims
  if not keys then
    keys = {}
    for k in pairs(e.stats) do keys[#keys + 1] = k end
  end
  for _, k in ipairs(keys) do if not (opts.critStacks and CRIT[k]) then out[#out + 1] = k end end
  return out
end
Consumables.claims = claims

local function overlaps(keys, used)
  for _, k in ipairs(keys) do if used[k] then return true end end
  return false
end

-- Class buffs (opts.classBuffs) are assumed cast by the raid: each is a free candidate, picked as
-- "class:<id>" (a string id, never an item). Without `blocks` it takes its stats like any buff (Arcane
-- Intellect and an Intellect elixir don't stack). With `blocks` it conflicts only with those items
-- (Fortitude and Scroll of Stamina), through a key of its own that the blocked items claim too.
local function classKey(cb) return "class:" .. cb.id end

-- The stats (and class-buff keys) a buff takes: claims, plus the key of any class buff that blocks it.
local function keysOf(e, opts)
  local keys = claims(e, opts)
  for _, cb in ipairs(opts.classBuffs or {}) do
    for _, id in ipairs(cb.blocks or {}) do
      if id == e.id then keys[#keys + 1] = classKey(cb) end
    end
  end
  return keys
end

-- The buffs that compete for stats: the catalog's, then the class buffs, each class buff under its pick key.
local function buffPool(opts)
  local out = {}
  for _, e in ipairs(opts.catalog) do if e.family == "buff" then out[#out + 1] = e end end
  for _, cb in ipairs(opts.classBuffs or {}) do
    local c = {}
    for k, v in pairs(cb) do c[k] = v end
    c.id, c.classBuff, c.source = classKey(cb), cb, nil
    if cb.blocks then c.claims = { classKey(cb) } end
    out[#out + 1] = c
  end
  return out
end

-- Buffs: one per stat, so two buffs that share any stat never both count. Returns the combination
-- worth the most points, searched exhaustively (a handful of candidates score for any one spec).
-- Picks by stat: a picked buff is planned first and its stats are taken; "none" blocks a stat.
local function picked(opts)
  local forced, used, isFamily = {}, {}, {}
  for _, f in ipairs(SINGLE) do isFamily[f] = true end
  for key, pick in pairs(opts.picks or {}) do
    if not isFamily[key] then
      if pick == "none" then
        used[key] = true
      else
        for _, e in ipairs(buffPool(opts)) do
          if e.id == pick and not forced[e.id] then
            forced[e], forced[e.id] = true, true
            forced[#forced + 1] = e
            for _, k in ipairs(keysOf(e, opts)) do used[k] = true end
          end
        end
      end
    end
  end
  return forced, used
end

local function bestBuffs(opts)
  local forced, used = picked(opts)
  local cands = {}
  for _, e in ipairs(buffPool(opts)) do
    if not forced[e.id] and not excluded(e, opts) then
      local pts, keys = opts.score(e.stats), keysOf(e, opts)
      if pts > 0 and worthPlanning(e, pts, opts) and not overlaps(keys, used) then cands[#cands + 1] = { e = e, pts = pts, keys = keys } end
    end
  end
  -- Best first; on an exact tie what the player owns comes first, then the longer-lasting one (fewer a
  -- night), then the one blocking fewer stats (a mage's Elixir of Cunning ties Greater Intellect but
  -- wastes its Agility), so the search finds it first.
  local function owned(c) return (c.e.classBuff or (opts.stock[c.e.id] or 0) > 0) and 1 or 0 end
  table.sort(cands, function(a, b)
    local ra, rb = ns.Rank.round(a.pts), ns.Rank.round(b.pts)
    if ra ~= rb then return ra > rb end
    if owned(a) ~= owned(b) then return owned(a) > owned(b) end
    if a.e.duration ~= b.e.duration then return (a.e.duration or 0) > (b.e.duration or 0) end
    if #a.keys ~= #b.keys then return #a.keys < #b.keys end
    return ns.Rank.lowerID(a.e.id, b.e.id)
  end)
  -- rest[i] = the points of candidates i.. together: no combination from i on can beat that.
  local rest = { [#cands + 1] = 0 }
  for i = #cands, 1, -1 do rest[i] = rest[i + 1] + cands[i].pts end
  local best, bestPts, chosen = {}, 0, {}
  local function search(i, total)
    if total > bestPts then
      bestPts, best = total, {}
      for j, e in ipairs(chosen) do best[j] = e end
    end
    if i > #cands or total + rest[i] <= bestPts then return end
    local c = cands[i]
    if not overlaps(c.keys, used) then
      for _, k in ipairs(c.keys) do used[k] = true end
      chosen[#chosen + 1] = c.e
      search(i + 1, total + c.pts)
      chosen[#chosen] = nil
      for _, k in ipairs(c.keys) do used[k] = nil end
    end
    search(i + 1, total)
  end
  search(1, 0)
  -- Always-planned buffs (`always`): what no sim weighs (health regen) still gets its stat's strongest
  -- buff, at whatever it scores (0 for every preset), once the scored ones have taken their stats.
  for _, e in ipairs(best) do for _, k in ipairs(keysOf(e, opts)) do used[k] = true end end
  local extras = {}
  for _, e in ipairs(opts.catalog) do
    if e.family == "buff" and e.always and not forced[e] and not excluded(e, opts) then extras[#extras + 1] = e end
  end
  -- Strongest first: the biggest single stat value, ties in catalog order.
  local function size(e) local m = 0 for _, v in pairs(e.stats) do if v > m then m = v end end return m end
  for i, e in ipairs(extras) do e = { e = e, i = i, n = size(e) } extras[i] = e end
  table.sort(extras, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.i < b.i end)
  for _, x in ipairs(extras) do
    local keys = keysOf(x.e, opts)
    local taken = overlaps(keys, used)
    for _, b in ipairs(best) do if b == x.e then taken = true end end
    if not taken then
      best[#best + 1] = x.e
      for _, k in ipairs(keys) do used[k] = true end
    end
  end
  for i, e in ipairs(forced) do table.insert(best, i, e) end
  return best
end

-- The weapon's assumed speed when the worn one isn't known (SimGear's Enchants.SPEED).
local SPEED = { oneHand = 2.6, twoHand = 3.5 }

local function copyOf(e)
  local c = {}
  for k, v in pairs(e) do c[k] = v end
  return c
end

-- The catalog entries open to a spec. opts: role, also (a role whose items it takes too), extra
-- ({[itemID] = perPull}: potions it gets beyond its roles), formAP (AP per point of weapon damage in the
-- spec's form, nil outside forms), weapon ({ edge = "sharp" | "blunt" | nil, twoHand, speed? }: the worn
-- weapon; a stone with another edge is left out, an unknown edge keeps both), unavailable ({[itemID] = true}),
-- class (class token: an entry with `classes` is only for those classes), statAs ({[stat] = stat}: a school
-- SimGear has no stat for, scored as another for this spec; the entry still blocks its own school), offHand
-- ({ edge, speed? }: a weapon in the off hand, nil for none; never in a form), noWeapon (the spec's own imbue fills
-- the slot: no weapon buff at all), spec (the spec token: with class, an entry's `specs` opens it beyond its
-- roles, as "CLASS_SPEC").
-- A weapon entry's flat `damage` becomes stats here: attack power in a form, else DPS on the weapon's hand.
-- A class imbue (`imbue`: Rogue poisons) open to the class takes the slot from every other weapon buff. Each weapon
-- entry open for the off hand gets an `offweapon` copy, its damage as off-hand DPS.
-- Returns new entries where anything changes; the catalog is never written.
function Consumables.forSpec(catalog, opts)
  local role, also, extra = opts.role, opts.also, opts.extra or {}
  local weapon = opts.weapon or {}
  local offHand = not opts.formAP and opts.offHand or nil
  local specKey = opts.class and opts.spec and (opts.class .. "_" .. opts.spec)
  local out, offs = {}, {}
  local imbued = false
  for _, e in ipairs(catalog) do
    if e.family == "weapon" and e.imbue and e.classes and opts.class and e.classes[opts.class]
      and not (opts.unavailable and opts.unavailable[e.id]) then imbued = true end
  end
  for _, e in ipairs(catalog) do
    local open = not e.roles or e.roles[role] or (also and e.roles[also]) or (specKey and e.specs and e.specs[specKey])
    local classOK = not (e.classes and opts.class and not e.classes[opts.class])
    if not classOK then open = false end
    if e.family == "weapon" and (opts.noWeapon or (imbued and not e.imbue)) then open = false end
    if e.imbue and not (opts.class and e.classes and e.classes[opts.class]) then open = false end -- the class's own only
    if opts.unavailable and opts.unavailable[e.id] then open = false end
    -- Open to the spec, before the hands: a stone with the other edge is left out of that hand only.
    local any = open
    -- Always planned by role ({ healer = true }): true for this spec's role, else not at all (before the off-hand copy).
    if any and type(e.always) == "table" then
      local c = copyOf(e)
      c.always = (e.always[role] or (also and e.always[also])) and true or nil
      e = c
    end
    if open and e.edge and weapon.edge and e.edge ~= weapon.edge then open = false end
    if any and opts.statAs then
      local renamed
      for k in pairs(e.stats or {}) do if opts.statAs[k] then renamed = true end end
      if renamed then
        local c = copyOf(e)
        c.claims = claims(e, {})
        c.stats = {}
        for k, v in pairs(e.stats) do
          local to = opts.statAs[k] or k
          c.stats[to] = (c.stats[to] or 0) + v
        end
        e = c
      end
    end
    if any and e.family == "weapon" and offHand and not (e.edge and offHand.edge and e.edge ~= offHand.edge) then
      local c = copyOf(e)
      c.family, c.stats = "offweapon", {}
      for k, v in pairs(e.stats or {}) do c.stats[k] = v end
      if e.damage then c.stats.OffHandDps = (c.stats.OffHandDps or 0) + e.damage / (offHand.speed or SPEED.oneHand) end
      offs[#offs + 1] = c
    end
    if open then
      if e.damage then
        local c = copyOf(e)
        c.stats = {}
        for k, v in pairs(e.stats or {}) do c.stats[k] = v end
        if opts.formAP then
          c.stats.AttackPower = (c.stats.AttackPower or 0) + e.damage * opts.formAP
        else
          local key = weapon.twoHand and "TwoHandDps" or "MainHandDps"
          local speed = weapon.speed or (weapon.twoHand and SPEED.twoHand or SPEED.oneHand)
          c.stats[key] = (c.stats[key] or 0) + e.damage / speed
        end
        out[#out + 1] = c
      else
        out[#out + 1] = e
      end
    elseif extra[e.id] and classOK and not (opts.unavailable and opts.unavailable[e.id]) then
      local c = copyOf(e)
      c.perPull = extra[e.id]
      out[#out + 1] = c
    end
    -- A potion's share per pull by spec or role ({ PALADIN_RETRIBUTION = 0.2, tank = 0.35, default = 0.3 }): the
    -- spec's ("CLASS_SPEC"), the role's, the role it also takes, else the default.
    local last = out[#out]
    if open and last and last.id == e.id and type(last.perPull) == "table" then
      local c = last == e and copyOf(e) or last
      local t = e.perPull
      c.perPull = (specKey and t[specKey]) or t[role] or (also and t[also]) or t.default
      out[#out] = c
    end
  end
  for _, c in ipairs(offs) do out[#out + 1] = c end
  -- A tank's Stamina buffs dwarf its threat buffs, so the floor would drop Firewater, chili and stones that conflict
  -- with nothing: what the catalog lists for tanks is kept (owner 2026-12-24).
  if role == "tank" or also == "tank" then
    for i, e in ipairs(out) do
      if e.roles and e.roles.tank and e.family ~= "potion" then
        local c = copyOf(e)
        c.keep = true
        out[i] = c
      end
    end
  end
  return out
end

-- opts: catalog (entries: id, name, family, stats, duration, claims?, persists?, perPull? and pool? for potions),
-- score (stats -> points), stock ({[itemID] = count}), raidHours, pulls (default Consumables.pulls(raidHours)), filters ({[source] = true}: left out of defaults), picks ({[family or stat] = itemID | "none"}),
-- auras ({[itemID] = true | false | "unknown"}: inside a raid), critStacks (two buffs' crit both count),
-- unavailable ({[itemID] = true}: never a default, though a pick still wins), classBuffs ({ id, name, stats }:
-- assumed from the raid, picked as "class:<id>").
-- Returns { rows = { slot, item, have, need, points, max, unknown?, pool?, label? }, have, bis, classBuffs (the class buffs planned) }. pool: the item IDs
-- a pooled row counts (Dark and Demonic Runes), first is row.item; label: the pool's name (poolLabel).
-- A buff, flask, food or weapon buff worth under FLOOR of the spec's best buff isn't planned: that is noise
-- in the weights (Fury's 0.001 Stamina put Flask of the Titans on it), not a reason to buy it. Picks still win, and
-- a tank's own consumables are exempt (forSpec's `keep`).
Consumables.FLOOR = 0.05

function Consumables.plan(opts)
  local plan = { rows = {}, have = 0, bis = 0 }
  local top = 0
  for _, e in ipairs(opts.catalog) do
    if e.family == "buff" and not excluded(e, opts) then
      local pts = opts.score(e.stats)
      if pts > top then top = pts end
    end
  end
  opts = setmetatable({ floor = top * Consumables.FLOOR, pulls = opts.pulls or Consumables.pulls(opts.raidHours or 0),
    left = {} }, { __index = opts })
  local function add(row)
    plan.rows[#plan.rows + 1] = row
    plan.have = plan.have + row.points
    plan.bis = plan.bis + row.max
  end
  local byItem = {}
  for _, family in ipairs(SINGLE) do
    local e = single(family, opts)
    if e then
      local row = newRow(e, family, opts)
      -- The same item on both hands: the main hand's row shows only the share it takes, the rest is the off hand's.
      local first = byItem[e.id]
      if first and not opts.auras then first.have = math.min(first.have, first.need) end
      byItem[e.id] = byItem[e.id] or row
      add(row)
    end
  end
  -- A class buff planned is reported, not a row: nothing to buy, and no points either way.
  plan.classBuffs = {}
  for _, e in ipairs(bestBuffs(opts)) do
    if e.classBuff then
      plan.classBuffs[#plan.classBuffs + 1] = e.classBuff
    else
      add(newRow(e, "buff", opts))
    end
  end
  -- Potions: stock only (a shared cooldown, not a buff), so a count per night and no points. A pool
  -- (Dark and Demonic Runes: one cooldown of their own) is one row counting every member's stock.
  local pools = {}
  for _, e in ipairs(opts.catalog) do
    if e.family == "potion" then
      local row = e.pool and pools[e.pool]
      if row then
        row.pool[#row.pool + 1] = e.id
        row.have = row.have + (opts.stock[e.id] or 0)
        row.need = math.max(row.need, perPull(opts.pulls, e.perPull or 0))
      else
        row = { slot = "potion", item = e, need = perPull(opts.pulls, e.perPull or 0), have = opts.stock[e.id] or 0, points = 0, max = 0 }
        if e.pool then row.pool, row.label = { e.id }, e.poolLabel; pools[e.pool] = row end
        add(row)
      end
    end
  end
  return plan
end
