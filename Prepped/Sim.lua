-- Sim rankings (prepped-sim, data/SimRankings.lua): each slot's items raced in place against the best set
-- (spec docs/prepped-sim-spec.md §10). Pure: Core hands in the data, the spec and the player's filters.
local _, ns = ...
local Sim = {}
ns.Sim = Sim

-- Rings are ranked under 11 and trinkets under 13.
local LIST = { [12] = 11, [14] = 13 }
-- A ring's or trinket's other slot.
local PARTNER = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

-- A spec's run ({ upstream, run, seed, tier, encounter, dps, cases, slots, enchants, consumables, estimated }), or nil
-- when the sim has none. tier and encounter default to Pre-raid, single target.
function Sim.run(all, spec, tier, encounter)
  local t = type(all) == "table" and all[spec] and all[spec][tier or "preraid"]
  return t and t[encounter or "single"] or nil
end

-- Each run's rows by slot and item, built once.
local index = setmetatable({}, { __mode = "k" })
local function rowsOf(run)
  local by = index[run]
  if by then return by end
  by = {}
  for inv, list in pairs(run.slots or {}) do
    local m = {}
    for _, row in ipairs(list) do m[row[1]] = { delta = row[2], tie = row[3] or nil, offHand = row[4] } end
    by[inv] = m
  end
  index[run] = by
  return by
end

-- An item's row in a slot: { delta (DPS against the best set), tie (≈ BiS), offHand (a main hand row's
-- off hand) }, or nil when the sim didn't rank it there.
function Sim.row(run, inv, id)
  local m = run and id and rowsOf(run)[LIST[inv] or inv]
  return m and m[id] or nil
end

-- A percentage: one decimal, none when it's whole.
local function pct(x)
  local s = string.format("%.1f", x)
  s = s:gsub("%.0$", "")
  if s == "-0" then s = "0" end
  if x > 0 and s ~= "0" then s = "+" .. s end
  return s .. "%"
end

-- A difference in DPS as a share of the best set's: "-1.5%", "≈ BiS" for a tie, "~-3%" (whole percent) when
-- it is estimated from weights.
function Sim.text(diff, dps, tie, estimated)
  if tie then return "≈ BiS" end
  local x = diff / dps * 100
  if estimated then
    local whole = math.floor(math.abs(x) + 0.5) * (x < 0 and -1 or 1)
    return "~" .. pct(whole)
  end
  return pct(x)
end

-- The gear filters prepped-sim's cases are keyed by; the saved filters also hold consumable ones (juju).
local GEAR_FILTERS = { "darkmoon", "profession", "pvp", "reputation" }

-- The ticked gear filters ({ pvp = true, ... }) as a case's filter combination: names sorted, joined by "+".
function Sim.filterKey(filters)
  local on = {}
  for _, name in ipairs(GEAR_FILTERS) do if filters and filters[name] then on[#on + 1] = name end end
  table.sort(on)
  return table.concat(on, "+")
end

-- The filter case for the ticked filters: the one listing their combination, else the reference (cases[1]).
function Sim.case(run, filters)
  local key = Sim.filterKey(filters)
  for _, c in ipairs(run.cases or {}) do
    for _, f in ipairs(c.filters or {}) do if f == key then return c end end
  end
  return run.cases and run.cases[1]
end

-- How far a near tie can be behind the best set, in DPS. prepped-sim emits near lists within it; data carrying
-- a wider one is cut here.
Sim.NEAR_DPS = 2

-- Whether you wear every item in a swap ({ [inv] = id }): worn[inv], or the other slot for a ring or trinket.
-- An id of 0 leaves its slot empty (the off hand beside a two-hander): it matches only an empty slot.
local function wearsAll(swap, worn)
  if not next(swap) then return false end
  for inv, id in pairs(swap) do
    if id == 0 then
      if worn[inv] then return false end
    elseif worn[inv] ~= id and not (PARTNER[inv] and worn[PARTNER[inv]] == id) then return false end
  end
  return true
end

-- The near tie in force for a case (its near list: { diff, swap }, within Sim.NEAR_DPS of its best set), given
-- what you wear ({ [inv] = id }): like a tie, a near tie goes to the gear you wear. The alternative whose swap
-- you wear in full, the highest diff among several; nil when none applies.
function Sim.near(case, worn)
  local pick
  for _, alt in ipairs(case and case.near or {}) do
    local d = alt.diff
    if type(d) == "number" and d <= 0 and d >= -Sim.NEAR_DPS and type(alt.swap) == "table" and wearsAll(alt.swap, worn or {})
      and (not pick or d > pick.diff) then
      pick = alt
    end
  end
  return pick
end

-- best ({ [inv] = id }, a case's best set) with a near tie's swap over it, a new table; best itself without one.
-- items: { [id] = { slot } }. A swap id of 0 empties its slot; a two-hander swapped into the main hand empties the
-- off hand too, as a fallback for data that doesn't say so.
function Sim.withNear(best, alt, items)
  if not alt then return best end
  local out = {}
  for inv, id in pairs(best or {}) do out[inv] = id end
  for inv, id in pairs(alt.swap) do out[inv] = id ~= 0 and id or nil end
  local main = alt.swap[16] and items and items[alt.swap[16]]
  if main and main.slot == "INVTYPE_2HWEAPON" and not alt.swap[17] then out[17] = nil end
  return out
end

-- DPS per weight point: the slope through 0 of each ranked row's DPS difference against its weight points
-- less its slot's best item's (the row at 0). pointsOf(inv, id): an item's weight points, or nil. nil when
-- nothing can be measured.
function Sim.perPoint(run, pointsOf)
  local sxy, sxx = 0, 0
  for inv, list in pairs(run.slots or {}) do
    local base
    for _, row in ipairs(list) do if row[2] == 0 then base = pointsOf(inv, row[1]); if base then break end end end
    if base then
      for _, row in ipairs(list) do
        local p = pointsOf(inv, row[1])
        if p then
          local x = p - base
          sxy, sxx = sxy + x * row[2], sxx + x * x
        end
      end
    end
  end
  if sxx <= 0 or sxy <= 0 then return nil end
  return sxy / sxx
end

-- With a near tie in force (sim.near, sim.best): in a slot it swaps (a ring or trinket in either slot), its item
-- and the best set's item it replaced as ≈ rows at their DPS against the best set: the alternative's diff and 0.
local function nearRow(sim, inv, id)
  local near = sim.near
  if not (near and id) then return nil end
  for s, sid in pairs(near.swap) do
    if s == inv or PARTNER[s] == inv then
      if sid == id then return { delta = near.diff, tie = true } end
      if sim.best and sim.best[s] == id then return { delta = 0, tie = true } end
    end
  end
  return nil
end

-- item against target in slot inv (each { id, points }): { diff (DPS), tie, estimated }. Both ranked: the
-- difference of their rows, ≈ when the item's row is and the target is a best-set item (its row at 0 or ≈).
-- Otherwise estimated: the weight points' difference at sim.perPoint DPS each. nil when it can't be told.
-- With a near tie in force (sim.near: Sim.near's alternative, sim.best: the case's best set), its swapped-in
-- items and the best set's items they replaced are all ≈ BiS: against each other (or themselves) each reads its
-- own DPS against the best set (the alternative's diff, 0); other items measure against them as such ≈ rows.
function Sim.versus(sim, inv, item, target)
  local na, nb = nearRow(sim, inv, item.id), nearRow(sim, inv, target.id)
  -- The near tie's item and the one it replaced: each ≈ BiS at its own DPS against the best set.
  if na and nb then return { diff = na.delta, tie = true } end
  if item.id == target.id then return { diff = 0 } end
  local a, b = na or Sim.row(sim.run, inv, item.id), nb or Sim.row(sim.run, inv, target.id)
  if a and b then
    return { diff = a.delta - b.delta, tie = (a.tie and (b.delta == 0 or b.tie)) or nil }
  end
  if not (sim.perPoint and item.points and target.points) then return nil end
  return { diff = (item.points - target.points) * sim.perPoint, estimated = true }
end

-- A difference in DPS: "-12 DPS", "-0.6 DPS", "+6 DPS".
function Sim.dpsText(diff)
  local s = string.format("%.1f", diff):gsub("%.0$", "")
  if s == "-0" then s = "0" end
  if diff > 0 and s ~= "0" then s = "+" .. s end
  return s .. " DPS"
end

-- Enchant values (the run's enchants section): a slot's enchants as { id (enchant effect ID), gain (DPS against no
-- enchant in the slot, on the best set's item), tie ("≈": no gain the sim can tell from none) }, best gain first;
-- nil when the sim didn't value the slot. Rings read 11's.
function Sim.enchants(run, inv)
  local list = run and type(run.enchants) == "table" and run.enchants[LIST[inv] or inv]
  if not list or #list == 0 then return nil end
  local out = {}
  for i, e in ipairs(list) do out[i] = { id = e[1], gain = e[2], tie = e[3] or nil } end
  return out
end

-- An enchant's gain as the Enchants rows word it: "+6.2 DPS", "≈ 0 DPS" for a tie, "~+6 DPS" (whole) estimated.
function Sim.enchantText(gain, tie, estimated)
  if tie then return "≈ 0 DPS" end
  if estimated then
    local whole = math.floor(math.abs(gain) + 0.5) * (gain < 0 and -1 or 1)
    return "~" .. Sim.dpsText(whole)
  end
  return Sim.dpsText(gain)
end

-- A slot's enchant options. cands: Prepped's enchants for the slot row, in its order, each { id, name, value (weight
-- points, or nil when Prepped can't score it), nexus }. Each option: the cand's fields plus gain (DPS), tie,
-- estimated (no sim value: gain is value x perPoint, or nil without either) and text. Best gain first, unvalued
-- last, Prepped's order between equals. nil when the sim didn't value the slot (weights decide, as without data).
function Sim.enchantOptions(run, inv, cands, perPoint)
  local values = Sim.enchants(run, inv)
  if not values then return nil end
  local byID = {}
  for _, v in ipairs(values) do byID[v.id] = v end
  local out = {}
  for i, c in ipairs(cands) do
    local o = { id = c.id, name = c.name, value = c.value, nexus = c.nexus or nil, order = i }
    local v = byID[c.id]
    if v then
      o.gain, o.tie = v.gain, v.tie
    else
      o.estimated = true
      if perPoint and c.value then o.gain = c.value * perPoint end
    end
    if o.gain then o.text = Sim.enchantText(o.gain, o.tie, o.estimated) end
    out[#out + 1] = o
  end
  table.sort(out, function(a, b)
    if (a.gain ~= nil) ~= (b.gain ~= nil) then return a.gain ~= nil end
    if a.gain and a.gain ~= b.gain then return a.gain > b.gain end
    return a.order < b.order
  end)
  for _, o in ipairs(out) do o.order = nil end
  return out
end

-- The enchant to-do's target among options (Sim.enchantOptions): the simmed one with the highest gain, a Nexus
-- Crystal enchant skipped when skipNexus; nil when none is left.
function Sim.enchantTarget(options, skipNexus)
  local best
  for _, o in ipairs(options or {}) do
    if not o.estimated and o.gain and not (skipNexus and o.nexus) and (not best or o.gain > best.gain) then best = o end
  end
  return best
end

-- BiS from the sim: best (a case's best set, { [inv] = id }) with picks ({ [inv] = id }) over it, as Bis.pick's
-- locked items. items: { [id] = { slot } }. hidden(id): true for an item the player's filters hide (the reference
-- case stands in for a filter combination no case lists), left for the weights to fill. Returns locked and fromSim
-- ({ [inv] = true }: the sim's slots).
function Sim.locked(best, picks, items, hidden)
  local locked, fromSim = {}, {}
  for inv, id in pairs(best or {}) do
    if not (hidden and hidden(id)) then locked[inv], fromSim[inv] = id, true end
  end
  local function twoHand(id) return id and items[id] and items[id].slot == "INVTYPE_2HWEAPON" end
  for inv, id in pairs(picks or {}) do
    locked[inv], fromSim[inv] = id, nil
    local partner = PARTNER[inv]
    if partner and fromSim[partner] and locked[partner] == id then locked[partner], fromSim[partner] = nil, nil end
  end
  if picks and picks[17] and fromSim[16] and twoHand(locked[16]) then locked[16], fromSim[16] = nil, nil end
  if picks and picks[16] and twoHand(picks[16]) and fromSim[17] then locked[17], fromSim[17] = nil, nil end
  return locked, fromSim
end

-- Equip location -> the slot whose rows rank it.
local SLOT = {
  INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WAIST = 6,
  INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_CLOAK = 15, INVTYPE_FINGER = 11,
  INVTYPE_TRINKET = 13, INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18, INVTYPE_RELIC = 18,
  INVTYPE_2HWEAPON = 16, INVTYPE_WEAPON = 16, INVTYPE_WEAPONMAINHAND = 16,
  INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17, INVTYPE_WEAPONOFFHAND = 17,
}

-- Bis.pick's opts.score from the sim: function(id, item, offHand) -> the best set's DPS plus the item's difference
-- from best's item in its slot (Sim.versus; a tie counts as 0), twice the DPS for a two-hander (it fills both
-- hands, so it weighs against a main hand plus an off hand). An off hand beside a best two-hander, or any item
-- for a slot the case leaves empty, is estimated against an empty slot. 0 when it can't be told. weigh(id, item, offHand):
-- weight points (item may be nil), for items the sim didn't rank.
function Sim.score(sim, best, weigh)
  local dps = sim.run.dps
  return function(id, item, offHand)
    local inv = offHand and 17 or SLOT[item.slot]
    if not inv then return 0 end
    local tid, target = best[inv], nil
    if tid then target = { id = tid, points = weigh(tid, nil, inv == 17) }
    else target = { points = 0 } end -- an off hand beside a two-hander, or a slot the case leaves empty
    local v = Sim.versus(sim, inv, { id = id, points = weigh(id, item, offHand) }, target)
    if not v then return 0 end
    local base = (not offHand and item.slot == "INVTYPE_2HWEAPON") and 2 * dps or dps
    return base + (v.tie and 0 or v.diff)
  end
end

-- Where the rankings come from, for the slot panel's header and About. setAsideBy: the weights' name when the
-- player chose a preset or Custom over the sim.
function Sim.provenance(run, setAsideBy)
  if setAsideBy then return "Rankings: estimated from " .. setAsideBy .. " weights (sim set aside)" end
  if not run then return "Rankings: estimated from weights" end
  return "Rankings: wowsims/forever " .. tostring(run.upstream) .. ", run " .. tostring(run.run) .. ", "
    .. tostring(run.tier) .. ", " .. tostring(run.encounter)
end

-- What a sim difference is measured against, for the item tooltip.
function Sim.scope(run)
  local fight = (run.encounter or ""):find("single", 1, true) and "single target, 5-min boss" or "4 targets, 1 min"
  return "vs the best " .. tostring(run.tier) .. " set, " .. fight .. ", full raid buffs, no world buffs; "
    .. "assumes the rest of that set is worn, not your own picks"
end
