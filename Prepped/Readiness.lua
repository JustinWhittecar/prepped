-- Readiness score: gear, enchants and consumables in one unit (score points for the spec),
-- against the same total at full BiS.
local _, ns = ...
local Readiness = {}
ns.Readiness = Readiness

local PARTS = { "gear", "enchants", "consumables" }

-- A slot's enchant goes on the slot's BiS item, so it waits until after that item's step: each
-- enchant step that would come first moves to just after it. Other steps keep their order.
-- Tier 0.5 steps (chain = their quest's step in the chain) take the places the gain sort gave them,
-- in chain order: the next quest's piece first, however big a later quest's gain.
local function chainOrder(steps)
  local at, chained = {}, {}
  for i, s in ipairs(steps) do
    if s.chain then at[#at + 1] = i; chained[#chained + 1] = { s = s, i = i } end
  end
  table.sort(chained, function(a, b)
    if a.s.chain ~= b.s.chain then return a.s.chain < b.s.chain end
    return a.i < b.i
  end)
  for k, i in ipairs(at) do steps[i] = chained[k].s end
  return steps
end

local function enchantsAfterGear(steps)
  local out = {}
  local held = {} -- [inv] = enchant steps waiting for that slot's gear
  local gearAt = {}
  for _, s in ipairs(steps) do if s.kind == "gear" and s.inv then gearAt[s.inv] = true end end
  for _, s in ipairs(steps) do
    if s.kind == "enchant" and s.inv and gearAt[s.inv] then
      held[s.inv] = held[s.inv] or {}
      table.insert(held[s.inv], s)
    else
      out[#out + 1] = s
      if s.kind == "gear" and s.inv and held[s.inv] then
        for _, e in ipairs(held[s.inv]) do out[#out + 1] = e end
        held[s.inv] = nil
      end
      if s.kind == "gear" and s.inv then gearAt[s.inv] = nil end
    end
  end
  return out
end

-- Biggest gain first, by Rank.lua's rule: gains (score points) compare rounded (Rank.round); on a tie an item
-- comes before an enchant, then the lower ID (an item's ID, an enchant's spell ID: Rank.lowerID), then the
-- lower slot, then the order given. A strict order, so table.sort (not stable) can't flip two equal steps.
local function ahead(a, b)
  local ra, rb = ns.Rank.round(a.points), ns.Rank.round(b.points)
  if ra ~= rb then return ra > rb end
  local ga, gb = a.kind == "gear", b.kind == "gear"
  if ga ~= gb then return ga end
  local ia, ib = a.id or a.spell, b.id or b.spell
  if ia ~= ib then
    if ia == nil or ib == nil then return ib == nil end
    return ns.Rank.lowerID(ia, ib)
  end
  local sa, sb = a.inv or math.huge, b.inv or math.huge
  if sa ~= sb then return sa < sb end
  return a.order < b.order
end

-- steps: optional list of { label, gain, id?, spell?, inv?, kind?, chain?, pick? } with gain in score points (id: the
-- item, if any; spell: an enchant's spell ID; inv + kind "gear"/"enchant": which slot it is for, so an enchant
-- follows its slot's item; chain: a tier 0.5 piece's quest step, so the pieces come in chain order).
Readiness.MIN_GAIN = 0.0005

function Readiness.compute(parts, steps)
  local result, have, bis = {}, 0, 0
  for _, name in ipairs(PARTS) do
    local p = parts[name]
    have = have + p.have
    bis = bis + p.bis
    if p.bis > 0 then result[name] = p.have / p.bis end
  end

  result.steps = {}
  if bis <= 0 then return result end -- nothing scored: no number at all
  result.pct = have / bis

  -- A step that would read "+0.0%" (under 0.05% of readiness: capped hit can leave a swap almost nothing) is
  -- hidden, unless it is a Tier 0.5 chain step (owner 2026-12-12) or an enchant you picked (pick).
  for i, s in ipairs(steps or {}) do
    if s.chain or s.pick or s.gain / bis >= Readiness.MIN_GAIN then
      result.steps[#result.steps + 1] = { label = s.label, gain = s.gain / bis, id = s.id, spell = s.spell, inv = s.inv,
        kind = s.kind, chain = s.chain, points = s.gain, order = i }
    end
  end
  table.sort(result.steps, ahead)
  for _, s in ipairs(result.steps) do s.points, s.order = nil, nil end
  result.steps = enchantsAfterGear(chainOrder(result.steps))
  result.next = result.steps[1]
  return result
end
