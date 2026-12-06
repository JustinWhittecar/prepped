-- Sim rankings (prepped-sim, data/SimRankings.lua): each slot's items raced in place against the best set
-- (spec docs/prepped-sim-spec.md §10). Pure: Core hands in the data, the spec and the player's filters.
local _, ns = ...
local Sim = {}
ns.Sim = Sim

-- Rings are ranked under 11 and trinkets under 13.
local LIST = { [12] = 11, [14] = 13 }

-- A spec's run ({ upstream, run, seed, tier, encounter, dps, cases, slots, consumables, estimated }), or nil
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

-- The ticked filters ({ pvp = true, ... }) as a case's filter combination: names sorted, joined by "+".
function Sim.filterKey(filters)
  local on = {}
  for name, v in pairs(filters or {}) do if v then on[#on + 1] = name end end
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

-- item against target in slot inv (each { id, points }): { diff (DPS), tie, estimated }. Both ranked: the
-- difference of their rows, ≈ when the item's row is and the target is a best-set item (its row at 0 or ≈).
-- Otherwise estimated: the weight points' difference at sim.perPoint DPS each. nil when it can't be told.
function Sim.versus(sim, inv, item, target)
  if item.id == target.id then return { diff = 0 } end
  local a, b = Sim.row(sim.run, inv, item.id), Sim.row(sim.run, inv, target.id)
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

local PARTNER = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

-- BiS from the sim: best (a case's best set, { [inv] = id }) with picks ({ [inv] = id }) over it, as Bis.pick's
-- locked items. items: { [id] = { slot } }. Returns locked and fromSim ({ [inv] = true }: the sim's slots).
function Sim.locked(best, picks, items)
  local locked, fromSim = {}, {}
  for inv, id in pairs(best or {}) do locked[inv], fromSim[inv] = id, true end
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
