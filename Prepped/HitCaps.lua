-- HitCaps (prepped-sim#48): a spec's hit cap as its sim run carries it (run.hit, from upstream wowsims/forever's
-- ui/specs/*/spec.ts statCaps and softCapBreakpoints), priced with the player's own hit weight on SimGear's vendored
-- HitCap pools (vendor/SimGear/HitCap.lua: HitCap.correction), so Score.value's linear hit is corrected the way
-- SimGear corrects it.
--   hit = { pool = "melee" | "ranged" | "spell", base = the reference profile's hit without gear (percent),
--           caps = { breakpoints, total hit percent, ascending }, past = { share of a pre-cap percent each span between
--           breakpoints is worth } (one fewer than caps; past the last breakpoint hit is worth nothing),
--           twoHand = { caps, past } while the main hand is a two-hander (upstream's warrior/dps) }
-- The gear's hit counts from base: the cap the gear needs is caps[1] - base. Pure: no WoW API.
local _, ns = ...
local HitCaps = {}
ns.HitCaps = HitCaps

local POOLS = { melee = "MeleeHit", ranged = "MeleeHit", spell = "SpellHit" }

-- The most a percent past a breakpoint is worth, as a share of one below the first. Upstream's Rogue numbers put its
-- post-cap EP (3.06 per rating) above its default preset's hit EP (Combat Sinister, 2.42), a share of 1.26: read
-- literally, hit past 8% would be worth more than hit under it. Prepped counts it at 1 (linear to 27%), as before.
-- Stopgap until wowsims/forever#1552 (Rogue post-cap hit EP above pre-cap) is resolved.
HitCaps.MAX_PAST = 1

-- The breaks in force ({ caps, past }), or nil when they are malformed.
local function breaksOf(hit, twoHand)
  local b = (twoHand and type(hit.twoHand) == "table") and hit.twoHand or hit
  local caps, past = b.caps, b.past or {}
  if type(caps) ~= "table" or #caps == 0 or type(past) ~= "table" or #past ~= #caps - 1 then return nil end
  for i, c in ipairs(caps) do
    if type(c) ~= "number" or (i > 1 and c <= caps[i - 1]) then return nil end
  end
  for _, p in ipairs(past) do if type(p) ~= "number" or p < 0 then return nil end end
  return caps, past
end

-- The run's hit cap if it is one Prepped can read, else nil.
function HitCaps.of(run)
  local hit = type(run) == "table" and run.hit
  if type(hit) ~= "table" or not POOLS[hit.pool] or not breaksOf(hit) then return nil end
  return hit
end

-- The weight key a cap prices (MeleeHit for melee and ranged hit: hit rating on gear is both, and ranged-only hit
-- joins it through Score.hitOf; SpellHit for spell hit).
function HitCaps.key(hit) return hit and POOLS[hit.pool] end

-- HitCap.correction's pools for the cap, with weightSet's own hit weight, and the weight key; nil when the set doesn't
-- price that hit or there is no readable cap. twoHand: the main hand is a two-hander (hit.twoHand's breaks).
-- The capped part of the weight is the cap's pool's share of SimGear's hitParts (a melee set's spell part stays
-- linear); the breaks chain as pools whose spans add up: the first worth the weight up to caps[1] and past[1] of it up
-- to caps[2], each later one nothing up to caps[i] and past[i] of it up to caps[i + 1].
function HitCaps.pools(hit, weightSet, twoHand)
  if type(hit) ~= "table" or not POOLS[hit.pool] then return nil end
  local caps, past = breaksOf(hit, twoHand)
  if not caps then return nil end
  local key = POOLS[hit.pool]
  local w = weightSet and weightSet.weights and weightSet.weights[key]
  if not w or w <= 0 then return nil end
  local capped = w
  local parts = weightSet.hitParts
  local sum = parts and (parts.MeleeHit or 0) + (parts.SpellHit or 0) or 0
  if sum > 0 then
    local mine = key == "SpellHit" and (parts.SpellHit or 0) or (parts.MeleeHit or 0)
    capped = w * mine / sum
  end
  local have = type(hit.base) == "number" and hit.base or 0
  local pools = {}
  for i, cap in ipairs(caps) do
    -- A share above 1 would make hit past a cap worth more than before it; it counts as 1 (HitCaps.MAX_PAST).
    local share = past[i] and math.min(past[i], HitCaps.MAX_PAST)
    pools[i] = { weight = i == 1 and capped or 0, have = have, cap = cap, past = share and capped * share or nil,
      pastTo = caps[i + 1] }
  end
  if w - capped > 0 then pools[#pools + 1] = { weight = w - capped, have = have, cap = math.huge } end
  return pools, key
end

-- What `gear` percent of gear hit is worth beyond the linear weight x gear Score.value counted (0 or less): the
-- vendored HitCap.correction with nothing removed, the pools' have being the base.
function HitCaps.correction(pools, key, weightSet, gear)
  if not pools then return 0 end
  return ns.HitCap.correction(pools, key, weightSet, 0, gear)
end

-- An item's hit for the key (Score.hitOf: ranged-only hit joins melee where the set counts it).
function HitCaps.hitOf(item, key, weightSet)
  return ns.Score.hitOf(item, key, weightSet)
end

-- The cap the gear needs: the first breakpoint less the base (in force for twoHand), or nil.
function HitCaps.need(hit, twoHand)
  local caps = hit and breaksOf(hit, twoHand)
  return caps and caps[1] - (hit.base or 0) or nil
end

-- One item against an outfit's hit (owner 2026-12-12: capped hit wherever Prepped scores gear by weights). An item's hit
-- counts on top of the rest of the outfit's hit, the slots it empties taken off, as Bis.pick's cap pass prices a swap.
-- The outfit: { [inv] = item record } (SimGear's, or a worn item's read stats). nil without a cap the set prices.
function HitCaps.outfit(hit, weightSet, slots)
  local key = HitCaps.key(hit)
  if not (key and HitCaps.pools(hit, weightSet)) then return nil end
  local o = { key = key, ws = weightSet, at = {}, total = 0,
    pools = { [true] = HitCaps.pools(hit, weightSet, true), [false] = HitCaps.pools(hit, weightSet, false) } }
  for inv = 1, 18 do
    local h = slots[inv] and HitCaps.hitOf(slots[inv], key, weightSet) or 0
    o.at[inv], o.total = h, o.total + h
  end
  o.twoHand = slots[16] ~= nil and slots[16].slot == "INVTYPE_2HWEAPON"
  return o
end

local function corr(o, twoHand, gear) return HitCaps.correction(o.pools[twoHand], o.key, o.ws, gear) end

-- What the outfit's gear hit loses to the cap (0 or less).
function HitCaps.loss(o) return o and corr(o, o.twoHand, o.total) or 0 end

-- Putting item in slot inv: the rest of the outfit's hit (the slots it empties off: both hands for a two-hander, the
-- two-hander for an off hand), whether a two-hander is in the main hand after, and the item's own hit.
local function swap(o, inv, item)
  local rest, twoHand = o.total - o.at[inv], o.twoHand
  if inv == 16 then
    twoHand = item ~= nil and item.slot == "INVTYPE_2HWEAPON"
    if twoHand then rest = rest - o.at[17] end
  elseif inv == 17 then
    if o.twoHand then rest = rest - o.at[16] end
    twoHand = false
  end
  return rest, twoHand, item and HitCaps.hitOf(item, o.key, o.ws) or 0
end

-- What item's hit is worth in slot inv beyond the linear weight x hit, on top of the rest of the outfit's (0 or less).
-- For the outfit's own item there, its part of the outfit's loss. 0 without an outfit.
function HitCaps.inSlot(o, inv, item)
  if not o then return 0 end
  local rest, twoHand, h = swap(o, inv, item)
  return corr(o, twoHand, rest + h) - corr(o, twoHand, rest)
end

-- Swapping item into slot inv: how much less the outfit then loses to the cap (negative when it adds hit past it).
-- 0 without an outfit.
function HitCaps.swapGain(o, inv, item)
  if not o then return 0 end
  local rest, twoHand, h = swap(o, inv, item)
  return corr(o, twoHand, rest + h) - HitCaps.loss(o)
end

-- What hit from a buff (`amount` percent: a Flask of Natural Accuracy's) is worth beyond the linear weight x amount, on
-- top of the outfit's gear hit (0 or less). 0 without an outfit.
function HitCaps.onTop(o, amount)
  if not o or not amount or amount == 0 then return 0 end
  return corr(o, o.twoHand, o.total + amount) - HitCaps.loss(o)
end
