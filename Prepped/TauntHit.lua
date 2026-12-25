-- TauntHit (owner 2026-12-25): what hit is worth to a tank whose taunts must land. The tank runs rank gear by TMI on
-- Umbrinoth, where tanks hardly taunt (0.2 a kill in public logs, against 3 to 7 on Amethrax, Nythus, Time-Lost Battalion,
-- Sonya and Sylvestris), so a missed taunt that kills someone else counts nothing there. Here each 1% hit counts as 1% of
-- the best set's TMI taken off, up to the 17% where a taunt can't miss a raid boss (taunts roll on the spell table). The
-- 1% is a judgment, not a sim. Pure: Core hands in the run, the items and the filters.
local _, ns = ...
local TauntHit = {}
ns.TauntHit = TauntHit

TauntHit.SPECS = { FERAL_BEAR = true }
TauntHit.SHARE = 0.01 -- of the best set's TMI, per 1% hit
TauntHit.CAP = 17     -- percent: a spell's miss chance against a boss three levels up

-- Rings are ranked under 11 and trinkets under 13.
local LIST = { [12] = 11, [14] = 13 }
local PARTNER = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
local EPSILON = 1e-9

local function hitOf(item)
  local s = item and item.stats
  return s and (s.SpellHit or s.MeleeHit) or 0
end

local function total(best, items)
  local n = 0
  for _, id in pairs(best) do n = n + hitOf(items[id]) end
  return n
end

-- One slot's rows with hit counted, against its first row (the best set's item, at 0). A row the sim couldn't tell from the
-- best counts 0 before its hit, as everywhere else. Returns { [item ID] = { figure, simmed part, hit part } }.
local function figures(rows, rest, credit, items)
  local out, zero = {}, credit(rest + hitOf(items[rows[1][1]]))
  for _, r in ipairs(rows) do
    local simmed, hit = r[3] and 0 or r[2], credit(rest + hitOf(items[r[1]])) - zero
    out[r[1]] = { simmed + hit, simmed, hit }
  end
  return out
end

-- What an item gains on the best set's in its slot (their figures). Only hit puts one ahead: the sim chose the case's best
-- set as a whole, so a row better without it (raced against another case's set) doesn't undo that.
local function gainOf(new, old)
  return new[3] - old[3] + math.min(new[2] - old[2], 0)
end

-- Counts hit in a tank's run, in place: every slot's rows, and each filter case's best set and near ties. Safe to call again.
-- opts: items ({ [id] = item }), hidden (function(id, filterKey): whether those filters leave the item out), setOf
-- (function(id): its item set or nil), unique ({ [id] = unique-equipped group }).
function TauntHit.apply(run, opts)
  if type(run) ~= "table" or run.metric ~= "tmi" or not (run.tmi and run.tmi > 0) or run.tauntHit then return end
  run.tauntHit = true
  local items, unique = opts.items, opts.unique or {}
  local per, base = run.tmi * TauntHit.SHARE, run.hit and run.hit.base or 0
  local function credit(gear) return per * math.min(base + gear, TauntHit.CAP) end
  local reference = run.cases[1].best
  local figs = {} -- [slots table] = { [inv] = { [id] = figure } }
  local function figsOf(slots, best)
    if figs[slots] then return figs[slots] end
    local all, sum = {}, total(best, items)
    for inv, rows in pairs(slots) do
      -- A weapon row with an off hand is two items' worth: left as simmed.
      local plain = #rows > 0
      for _, r in ipairs(rows) do if r[4] then plain = false end end
      if plain then all[inv] = figures(rows, sum - hitOf(items[rows[1][1]]), credit, items) end
    end
    figs[slots] = all
    return all
  end

  local moved = {} -- [a case's new best set] = { [inv] = true }, the slots that changed
  -- Each case's best set: the slots where another item now comes out ahead, biggest gain first.
  for _, case in ipairs(run.cases) do
    local old = case.best
    local function hidden(id)
      for _, key in ipairs(case.filters) do if opts.hidden(id, key) then return true end end
      return false
    end
    local all = figsOf(case.slots or run.slots, case.slots and old or reference)
    local wins, worn = {}, {}
    for _, id in pairs(old) do worn[id] = true end
    for inv, id in pairs(old) do
      local f = all[LIST[inv] or inv]
      local mine = f and f[id]
      -- Only the slot's best row outside the set may come in: never a hit item over one the rows put above it.
      local top
      for other, v in pairs(mine and f or {}) do
        if items[other] and not worn[other] and not hidden(other) then top = math.max(top or v[1], v[1]) end
      end
      for other, v in pairs(top and f or {}) do
        local gain = gainOf(v, mine)
        if gain > EPSILON and v[1] >= top - EPSILON and items[other] and not worn[other] and not hidden(other) then
          wins[#wins + 1] = { inv = inv, id = other, gain = gain, simmed = math.min(v[2] - mine[2], 0) }
        end
      end
    end
    table.sort(wins, function(a, b)
      if a.gain ~= b.gain then return a.gain > b.gain end
      if a.inv ~= b.inv then return a.inv < b.inv end
      return a.id < b.id
    end)
    local best, taken, touched, raw = {}, {}, {}, 0
    for inv, id in pairs(old) do best[inv] = id end
    for _, w in ipairs(wins) do
      -- Rows are one swap from the best set, so a set's pieces change once at most: a second could cost a bonus no row
      -- has measured.
      local from, to = opts.setOf(old[w.inv]), opts.setOf(w.id)
      local ok = not taken[w.inv] and not (from and touched[from]) and not (to and touched[to])
      for inv, id in pairs(best) do
        if inv ~= w.inv then
          local a, b = items[id], items[w.id]
          if id == w.id or (unique[id] and unique[id] == unique[w.id])
            or (PARTNER[inv] == w.inv and a and a.name == b.name) then ok = false end
        end
      end
      -- One swap to a ring or trinket pair, for the same reason.
      if PARTNER[w.inv] and taken[PARTNER[w.inv]] then ok = false end
      if ok then
        best[w.inv], taken[w.inv] = w.id, true
        if from and from ~= to then touched[from] = true end
        if to and from ~= to then touched[to] = true end
        raw = raw + w.simmed
      end
    end
    -- Its near ties, against the new best set: every slot that differs from it.
    local mine = raw + credit(total(best, items))
    for _, alt in ipairs(case.near or {}) do
      local set, swap = {}, {}
      for inv, id in pairs(old) do set[inv] = id end
      for inv, id in pairs(alt.swap) do set[inv] = id ~= 0 and id or nil end
      for inv = 1, 18 do if set[inv] ~= best[inv] then swap[inv] = set[inv] or 0 end end
      alt.diff, alt.swap = math.min(alt.diff + credit(total(set, items)) - mine, 0), swap
    end
    case.best, moved[best] = best, taken
  end

  -- The rows, against the new best set's item where it changed.
  local done = {}
  local function rewrite(slots, best)
    if done[slots] then return end
    done[slots] = true
    for inv, f in pairs(figs[slots] or {}) do
      local top = 0
      for _, i in ipairs({ inv, PARTNER[inv] }) do
        if moved[best][i] then top = f[best[i]][1] end
      end
      local rows = slots[inv]
      for i, r in ipairs(rows) do
        local v = f[r[1]][1] - top
        local tie = r[3] and math.abs(v) < EPSILON or nil
        -- An unmoved tie keeps the gap the sim measured.
        rows[i] = { r[1], tie and top == 0 and r[2] or v, tie, order = i }
      end
      table.sort(rows, function(a, b)
        local x, y = a[3] and 0 or a[2], b[3] and 0 or b[2]
        if x ~= y then return x > y end
        return a.order < b.order
      end)
      for _, r in ipairs(rows) do r.order = nil end
    end
  end
  for _, case in ipairs(run.cases) do if case.slots then rewrite(case.slots, case.best) end end
  if run.slots then rewrite(run.slots, run.cases[1].best) end
  -- Hit counts to the taunt cap, not the melee one, where weights stand in for the sim too (HitCaps).
  run.hit = { pool = "melee", base = base, caps = { TauntHit.CAP }, past = {} }
end

-- A tank's weights ({ [stat] = points }, changed in place) with hit worth the same to an item the sim didn't race: never less
-- than SHARE of the best set's TMI. scale: the points one EP is (EP.points' info); worthPerEP: the TMI one EP is.
function TauntHit.weigh(weights, run, scale)
  local perEP = run and run.tauntHit and run.worthPerEP
  if not (perEP and perEP > 0 and scale and run.tmi) then return end
  local key = (weights.MeleeHit or 0) >= (weights.SpellHit or 0) and "MeleeHit" or "SpellHit"
  weights[key] = math.max(weights[key] or 0, run.tmi * TauntHit.SHARE / perEP * scale)
end
