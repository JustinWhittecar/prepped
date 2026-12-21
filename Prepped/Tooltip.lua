-- Tooltip: the one line Prepped adds to an item's tooltip, worked out the way gearPart counts gear.
-- "% of BiS" is the item's points over its slot's BiS points; "+N% readiness" is what replacing the
-- worn item would add to readiness, with each slot group capped at BiS as the score caps it.
local _, ns = ...
local Tooltip = {}
ns.Tooltip = Tooltip

local SINGLE = {
  INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
  INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10,
  INVTYPE_CLOAK = 15, INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18, INVTYPE_RELIC = 18,
}
local PAIR = { INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 } }
local PARTNER = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
local MAIN_HAND = { INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPON = true }

-- The inventory slots an equip location can go in, or nil for anything that isn't scored gear
-- (shirts, tabards, bags) or that this character can't use. Whether it goes in the off hand is
-- Bis.fitsOffHand's call: a weapon there (a one-hander, or an off-hand-only one like Left-Handed Claw)
-- only for a dual wielder. barredMain: the spec's main attack needs a dagger and this weapon isn't one
-- (SimGear's mainDagger, Score.barredFromMainHand), so the main hand is no place for it; barredOff: nor the off hand.
function Tooltip.placesFor(loc, dualWield, barredMain, barredOff)
  if SINGLE[loc] then return { { inv = SINGLE[loc] } } end
  if PAIR[loc] then return { { inv = PAIR[loc][1] }, { inv = PAIR[loc][2] } } end
  if loc == "INVTYPE_2HWEAPON" then return { { inv = 16, twoHand = true } } end
  local out = {}
  if MAIN_HAND[loc] and not barredMain then out[#out + 1] = { inv = 16 } end
  if ns.Bis.fitsOffHand(loc, dualWield) and not barredOff then out[#out + 1] = { inv = 17, offHand = true } end
  return #out > 0 and out or nil
end

local function n(v) return v or 0 end

-- What one place is worth against BiS: { pct, delta } in the spec's points, or nil with no BiS there.
-- opts.bis and opts.worn are points per inventory slot; wornTwoHand says slot 16 holds a two-hander.
-- Hit caps (prepped-sim#48): "% of BiS" prices the item's hit and BiS's on top of the rest of BiS's (pl.bisHit and
-- opts.bisHit, per slot: what that hit is worth beyond its linear points), and the gain adds the hit past the cap the
-- swap frees in what you wear (pl.wornHit), as the gear to-dos count it. All 0 without a cap.
local function place(opts, pl)
  local bis, worn, inv = opts.bis, opts.worn, pl.inv
  local bh = opts.bisHit or {}
  local p, share, freed = pl.points, pl.points + n(pl.bisHit), n(pl.wornHit)
  local function capped(i) return bis[i] and bis[i] + n(bh[i]) end -- BiS's points there, its hit capped
  if inv == 16 or inv == 17 then
    local bw = n(bis[16]) + n(bis[17])
    if bw <= 0 then return nil end
    local ref
    if pl.twoHand then ref = n(capped(16)) + n(capped(17))
    elseif inv == 17 and n(bis[17]) > 0 then ref = capped(17)
    else ref = n(capped(16)) end -- a one-hander against a two-hand BiS: against the two-hander
    local new
    if pl.twoHand then new = p
    elseif opts.wornTwoHand then new = p -- either hand displaces the worn two-hander
    else new = p + n(worn[inv == 16 and 17 or 16]) end
    local old = n(worn[16]) + n(worn[17])
    return ref > 0 and share / ref or nil, math.min(new, bw) - math.min(old, bw) + freed
  end
  local other = PARTNER[inv]
  if other then
    local a, b = bis[inv], bis[other]
    if not (a or b) then return nil end
    local bp = n(a) + n(b)
    local ca, cb = capped(inv), capped(other)
    -- The weaker BiS piece is the bar an item has to reach to belong in the pair.
    local ref = (a and b) and math.min(ca, cb) or (ca or cb)
    -- A BiS piece itself is measured against its own points.
    local ids = opts.bisIDs or {}
    if opts.id and ids[inv] == opts.id then ref = n(ca) elseif opts.id and ids[other] == opts.id then ref = n(cb) end
    local old = n(worn[inv]) + n(worn[other])
    return ref > 0 and share / ref or nil, math.min(p + n(worn[other]), bp) - math.min(old, bp) + freed
  end
  local b = bis[inv]
  if not b then return nil end
  local ref = capped(inv)
  return ref > 0 and share / ref or nil, math.min(p, b) - math.min(n(worn[inv]), b) + freed
end

-- With sim rankings: one place against its BiS ({ diff, tie, estimated } from Sim.versus) and the DPS gained over
-- the item worn there (a tie counts as the best set's own: 0). nil with no BiS there or nothing to compare.
-- The weight points estimates read: opts.simBis, opts.simWorn and pl.simPoints (Core.weigher's: hit capped against the
-- sim's best set) when given, else the weights' own.
local function simPlace(opts, pl)
  local bis, ids, inv = opts.simBis or opts.bis, opts.bisIDs or {}, pl.inv
  local wornIDs, worn = opts.wornIDs or {}, opts.simWorn or opts.worn
  local tid, tpts = ids[inv], bis[inv]
  if inv == 17 and not tid then tid, tpts = ids[16], bis[16] end -- an off hand against a two-hand BiS
  if pl.twoHand and ids[17] then tpts = n(bis[16]) + n(bis[17]) end
  if not tid then return nil end
  local target = { id = tid, points = n(tpts) }
  local ref = ns.Sim.slotRef(opts.sim, target.points)
  local v = ns.Sim.versus(opts.sim, inv, { id = opts.id, points = pl.simPoints or pl.points }, target)
  if not v then return nil end
  local wornPts = pl.twoHand and (n(worn[16]) + n(worn[17])) or n(worn[inv])
  local wv = ns.Sim.versus(opts.sim, inv, { id = wornIDs[inv], points = wornPts }, target)
  local function eff(x) return x.tie and 0 or x.diff end
  -- A tank's item under the threat floor (Sim.versus): never an upgrade; anything ranked over a worn one under it
  -- is, by clearing the floor.
  if v.belowFloor then return v, -math.huge, nil, ref end
  if wv and wv.belowFloor and not pl.worn then return v, math.huge, true, ref end
  return v, (pl.worn or not wv) and 0 or eff(v) - eff(wv), nil, ref
end

local function evaluateSim(opts)
  local best
  for _, pl in ipairs(opts.places or {}) do
    local v, gain, clears, ref = simPlace(opts, pl)
    if v and (not best or gain > best.gainDPS) then
      best = { sim = true, diff = v.diff, tie = v.tie, estimated = v.estimated, gainDPS = gain, inv = pl.inv, worn = pl.worn, ref = ref,
        dps = ns.Sim.best(opts.sim.run), run = opts.sim.run, belowFloor = v.belowFloor, clearsFloor = clears }
    end
  end
  if not best then return nil end
  if best.clearsFloor then best.gain = 1
  elseif best.gainDPS > 0 then best.gain = best.gainDPS / best.dps end
  return best
end

-- opts: places ({ inv, points, twoHand?, offHand?, worn?, setGain? }: where the item can go, its
-- points there, whether it is the item worn there, and the set bonus points equipping it there adds
-- or loses), bis and worn ({[inv] = points}), wornTwoHand, total (readiness points at full BiS),
-- id and bisIDs ({[inv] = item ID}) so a BiS ring or trinket is measured against itself.
-- Returns { pct, gain (fraction of readiness, nil unless an upgrade), inv, worn } for the best place,
-- or nil when the spec has no BiS for the slot.
-- With opts.sim ({ run, perPoint }) and wornIDs ({[inv] = item ID}): sim rankings instead, { sim, diff (DPS
-- against the slot's BiS), ref (the slot BiS's worth, Sim.slotRef), tie, estimated, gain (fraction of the best set's DPS over the worn item, nil unless
-- an upgrade), gainDPS, dps, inv, worn }.
function Tooltip.evaluate(opts)
  if opts.sim then return evaluateSim(opts) end
  local best
  for _, pl in ipairs(opts.places or {}) do
    local pct, delta = place(opts, pl)
    if pct or delta then
      if pl.worn then delta = 0 end
      delta = delta + (pl.worn and 0 or n(pl.setGain))
      if not best or delta > best.delta then best = { pct = pct, delta = delta, inv = pl.inv, worn = pl.worn } end
    end
  end
  if not best then return nil end
  local total = n(opts.total)
  if best.delta > 0 and total > 0 then best.gain = best.delta / total end
  best.delta = nil
  return best
end

local function pctText(x)
  if x >= 0.01 then return string.format("%d%%", math.floor(x * 100 + 0.5)) end
  return string.format("%.1f%%", x * 100)
end

-- Whether an item is an upgrade on what you wear: a readiness gain big enough for the line to show it.
-- The tooltip's arrow and the bag icons' arrow both use this.
local SHOWN_GAIN = 0.0005
function Tooltip.isUpgrade(r)
  return type(r) == "table" and not r.worn and r.gain ~= nil and r.gain >= SHOWN_GAIN
end

-- For an item you have: where it is, said in place of its source. nil when worn (the Prepped line says
-- "worn") or not owned. place: Core.itemPlace's "worn", "bags", "bank" or nil.
local OWNED = { bags = "In your bags", bank = "In your bank" }
function Tooltip.ownedLine(place) return OWNED[place] end

-- The tooltip text. label: a spec's short name, for the other spec's line; nil for the active one.
-- r: Tooltip.evaluate's result, or nil for an item Prepped can't score. arrow: put before an upgrade's line.
-- r.run: the run whose metric the figures are in (DPS when absent). Every line reads "% of BiS", the item's share of
-- its slot's BiS (#81, owner 2026-12-09): a sim line on its slot BiS's worth (r.ref, Sim.shareText; "below BiS" or
-- "above BiS" without one), its gain in the metric.
-- wornText: said of the item worn ("worn" when nil; "in set" on a setup's line, scored against its equipment set).
local function simLine(who, r, arrow, wornText)
  local s = "Prepped" .. who .. ": "
  local S, run = ns.Sim, r.run
  if r.belowFloor then
    return s .. "too little threat to rank (needs " .. math.floor((run.floor or 0) + 0.5) .. " threat per second)"
  end
  if r.tie then s = s .. "≈ BiS"
  elseif r.diff == 0 and not r.estimated then s = s .. "BiS"
  else
    local m, notes = S.metric(run), {}
    -- A tank's share in words (#79): below its target "more damage taken".
    local words = (r.diff < 0 and m.worse) or (r.diff > 0 and m.better) or nil
    if words then notes[#notes + 1] = words end
    if r.estimated then notes[#notes + 1] = "estimated from weights" end
    local share = S.shareText(r.diff, r.ref, r.estimated)
    s = s .. (share and (share .. " of BiS") or (r.diff < 0 and "below BiS" or "above BiS"))
    if #notes > 0 then s = s .. " (" .. table.concat(notes, ", ") .. ")" end
  end
  if r.worn then
    s = s .. " · " .. (wornText or "worn")
  elseif Tooltip.isUpgrade(r) then
    s = s .. " · " .. (r.clearsFloor and "holds threat, unlike your worn item" or S.gainText(r.gainDPS, r.dps, run))
    if arrow then s = arrow .. s end
  end
  return s
end

function Tooltip.line(label, r, arrow, wornText)
  local who = label and (" (" .. label .. ")") or ""
  if r and r.sim then return simLine(who, r, arrow, wornText) end
  if not r or not r.pct then return "Not scored by Prepped" .. who end
  local s = "Prepped" .. who .. ": " .. string.format("%d%%", math.floor(math.max(r.pct, 0) * 100 + 0.5)) .. " of BiS"
  if r.worn then
    s = s .. " · " .. (wornText or "worn")
  elseif Tooltip.isUpgrade(r) then
    s = s .. " · +" .. pctText(r.gain) .. " readiness"
    if arrow then s = arrow .. s end
  end
  return s
end
