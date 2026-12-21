-- BiS target: the highest-scoring item per inventory slot, scored with SimGear's own Score.
local _, ns = ...
local Bis = {}
ns.Bis = Bis

-- Equip location -> the inventory slots it fills (two for rings and trinkets).
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_CLOAK = { 15 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
local MAIN_HAND = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFF_HAND = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true }

-- Whether an equip location can go in the off hand: a shield or held item for anyone; a weapon, off-hand-only
-- (Left-Handed Claw) or one-hander, only for a dual wielder. Where it may go, not what it's worth there:
-- Score.inOffHand's copy (item.offHand) values it as an off hand.
-- Bis.fitsOffHand is the one copy of this rule: the tooltip asks it too.
local function fitsOffHand(loc, dualWield)
  if loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_WEAPON" then return dualWield and true or false end
  return OFF_HAND[loc] or false
end
Bis.fitsOffHand = fitsOffHand

local LEVEL = 60

-- Whether the player's filters exclude this item. PvP comes from SimGear's own fields;
-- SimGear doesn't mark reputation or profession bind-on-pickup items, so those come from
-- Prepped's lists (tagged.reputation, tagged.profession: {[id] = true}). tagged.unavailable
-- is always excluded.
-- Why an item is left out: "unavailable" (not obtainable before raids on Forever, whatever the filters:
-- data/Excluded.lua), else the filter that hides it ("pvp", "reputation", "profession", "darkmoon"), or nil.
-- Raid loot (item.raid: data/RaidLoot.lua) the other way round: counted only while its raid's filter ("onyxia",
-- "hyjal", "barrow") is ticked, else hidden by that name.
local function excluded(id, item, filters, tagged)
  if tagged and tagged.unavailable and tagged.unavailable[id] then return "unavailable" end
  if item.raid and not (filters and filters[item.raid]) then return item.raid end
  if not filters then return nil end
  if filters.pvp and (item.pvp or item.pvpRank) then return "pvp" end
  for _, kind in ipairs({ "reputation", "profession", "darkmoon" }) do
    if filters[kind] and tagged and tagged[kind] and tagged[kind][id] then return kind end
  end
  return nil
end

-- Why the filters hide an item: the filter's name, "unavailable", or nil.
Bis.hiddenBy = excluded

-- An item as SimGear's Score reads it (its Advisor's candidateOf): equip location, stats, and the weapon
-- speed and dagger flag. SimGear's item records have neither: its class data's extras do (speeds, daggers:
-- { [itemID] = ... }, passed as weapons.speeds and weapons.daggers). SimGear's own data setup copies them
-- into records that have none, so a record's own wins, as there; either way the score is the same, whether
-- SimGear has set up or not. id may be an outfit key ("id:suffix"): its item ID finds the speed.
function Bis.scored(id, item, weapons)
  local n = type(id) == "number" and id or tonumber(tostring(id):match("^(%d+)"))
  local speeds, daggers = weapons and weapons.speeds, weapons and weapons.daggers
  return { itemID = id, equipLoc = item.slot, stats = item.stats, offHand = item.offHand,
    classID = item.classID, subclassID = item.subclassID,
    speed = item.speed or (speeds and n and speeds[n]) or nil,
    dagger = item.dagger or (daggers and n and daggers[n]) or nil }
end

-- An item's points as SimGear scores it (Score.itemValue): stats, weapon speed (the set's speedSlope or
-- speedCurves, Score.speedValue) and simmed effect. item.offHand (Score.inOffHand's copy): it counts as
-- an off hand, where a main-hand-only weapon effect counts 0. weapons: { speeds, daggers } (Bis.scored).
function Bis.points(id, item, weightSet, weapons)
  return ns.Score.itemValue(Bis.scored(id, item, weapons), weightSet)
end

-- Whether opts.mainDagger (the spec's main attack needs a dagger: SimGear's Spec.mainDagger) keeps
-- this item out of the main hand, as Score.barredFromMainHand rules.
local function barred(c, opts)
  return opts.mainDagger ~= nil and ns.Score.barredFromMainHand(Bis.scored(c.id, c.item, opts), opts)
end

-- Whether it keeps this item out of the off hand too, as Score.barredFromOffHand rules (Mutilate: a dagger in each
-- hand, wowsims/forever's registerMutilate, #211).
local function barredOff(c, opts)
  return opts.mainDagger ~= nil and ns.Score.barredFromOffHand(Bis.scored(c.id, c.item, opts), opts)
end

-- The best candidate in `list` other than `notID`.
local function best(list, notID)
  for _, c in ipairs(list) do if c.id ~= notID then return c end end
end

-- Ranking: Rank.lua's rule (points rounded to 1e-6, ties to the lower item ID).
local Rank = ns.Rank

-- Best first, for candidates { id, points, tie }: an item marked tie (one you wear, for Equip best) wins
-- a tie first, then the lower item ID.
local function byPoints(a, b)
  local ra, rb = Rank.round(a.points), Rank.round(b.points)
  if ra ~= rb then return ra > rb end
  if (a.tie or 0) ~= (b.tie or 0) then return (a.tie or 0) > (b.tie or 0) end
  return Rank.lowerID(a.id, b.id)
end
Bis.byPoints = byPoints

-- Slots 16 and 17: the best two-hander against the best main hand + off hand pair.
-- A weapon goes in the off hand only for a dual wielder, valued as SimGear values an off hand.
-- opts.score: points from elsewhere (sim rankings) in place of the weights.
local function offHandOf(c, opts)
  local p = opts.score and opts.score(c.id, c.item, true) or Bis.points(c.id, ns.Score.inOffHand(c.item), opts.weightSet, opts)
  return { id = c.id, item = c.item, points = p, locked = c.locked, tie = c.tie, filtered = c.filtered }
end

-- A main-hand candidate: a main-hand or one-hand weapon the spec's dagger rule allows there.
local function mainHandOK(c, opts)
  return MAIN_HAND[c.item.slot] and not barred(c, opts)
end

-- An off-hand candidate: what the class can hold there and the spec's dagger rule allows.
local function offHandOK(c, opts)
  return fitsOffHand(c.item.slot, opts.dualWield) and not barredOff(c, opts)
end

local function pickWeapons(bis, cands, opts, pin16, pin17)
  -- Your picks: a pinned two-hander fills both hands; a pinned hand keeps the best item for the other.
  if pin16 and pin16.item.slot == "INVTYPE_2HWEAPON" then bis[16] = pin16; return end
  if pin16 or pin17 then
    local mainBest, offBest
    for _, c in ipairs(cands) do
      if not pin16 and mainHandOK(c, opts) and c.id ~= (pin17 and pin17.id) and (not mainBest or byPoints(c, mainBest)) then mainBest = c end
      if not pin17 and offHandOK(c, opts) and c.id ~= (pin16 and pin16.id) then
        local o = offHandOf(c, opts)
        if not offBest or byPoints(o, offBest) then offBest = o end
      end
    end
    bis[16] = pin16 or mainBest
    bis[17] = pin17 and offHandOf(pin17, opts) or offBest
    return
  end
  local twoHand, mains, offs = nil, {}, {}
  for _, c in ipairs(cands) do
    local loc = c.item.slot
    if loc == "INVTYPE_2HWEAPON" then
      if not twoHand or byPoints(c, twoHand) then twoHand = c end
    end
    if mainHandOK(c, opts) then mains[#mains + 1] = c end
    if offHandOK(c, opts) then
      offs[#offs + 1] = offHandOf(c, opts)
    end
  end
  table.sort(mains, byPoints)
  table.sort(offs, byPoints)
  -- The best pair has either the best main hand or the best off hand in it. Equal pairs: the lower
  -- main-hand ID (one main hand always gets the same off hand).
  local main, off, pair = nil, nil, nil
  for _, m in ipairs({ mains[1], offs[1] and best(mains, offs[1].id) }) do
    local o = best(offs, m.id)
    local total = m.points + (o and o.points or 0)
    if not pair or Rank.ahead(total, m.id, pair, main.id) then main, off, pair = m, o, total end
  end
  -- The two-hander against the pair: more points; on a tie, what you wear (tie), then the lower item ID
  -- (the two-hander's against the main hand's).
  local mainTie = main and math.max(main.tie or 0, off and off.tie or 0) or 0
  local function twoHandWins()
    if not main then return true end
    local r2, rp = Rank.round(twoHand.points), Rank.round(pair)
    if r2 ~= rp then return r2 > rp end
    if (twoHand.tie or 0) ~= mainTie then return (twoHand.tie or 0) > mainTie end
    return Rank.lowerID(twoHand.id, main.id)
  end
  if twoHand and twoHandWins() then
    bis[16] = twoHand
  else
    bis[16], bis[17] = main, off
  end
end

-- A set's bonus points with n pieces worn.
function Bis.setBonusAt(set, n)
  local v = 0
  for _, b in ipairs(set.bonuses or {}) do if b.count <= n then v = v + b.points end end
  return v
end

-- A set's pieces among the picks, each item once.
local function piecesIn(bis, set)
  local seen, n = {}, 0
  for slot = 1, 18 do
    local b = bis[slot]
    if b and set.items[b.id] and not seen[b.id] then seen[b.id], n = true, n + 1 end
  end
  return n
end

-- The picks' worth: item points plus every set's bonus at the pieces it has.
local function outfitValue(bis, sets, ids)
  local v = 0
  for slot = 1, 18 do if bis[slot] then v = v + (bis[slot].points or 0) end end
  for _, id in ipairs(ids) do v = v + Bis.setBonusAt(sets[id], piecesIn(bis, sets[id])) end
  return v
end

-- A sets table's IDs, in a fixed order.
local function setIDs(sets)
  local ids = {}
  for id in pairs(sets or {}) do ids[#ids + 1] = id end
  table.sort(ids, function(x, y) return tostring(x) < tostring(y) end)
  return ids
end

-- bis.sets[setID] = { count, points } for each set with a piece in the picks.
local function recordSets(bis, sets, ids)
  bis.sets = {}
  for _, setID in ipairs(ids) do
    local n = piecesIn(bis, sets[setID])
    if n > 0 then bis.sets[setID] = { count = n, points = Bis.setBonusAt(sets[setID], n) } end
  end
end

-- Set bonuses: single slots swap to a set's best piece, cheapest first, as far as the whole
-- outfit (items plus every set's bonuses, so breaking another set counts) gains. The best set's
-- swaps go in first, then the rest are weighed again, until nothing gains. Pairs (rings, trinkets)
-- and weapons count when already set pieces but aren't swapped. Records bis.sets[setID] = { count,
-- points } for each set with a piece in the picks.
local function applySets(bis, ranked, sets)
  bis.sets = {}
  local ids = setIDs(sets)
  local current = outfitValue(bis, sets, ids)
  for _ = 1, #ids do
    local best
    for _, setID in ipairs(ids) do
      local set, options = sets[setID], {}
      for _, list in pairs(ranked) do
        local slot = #list.slots == 1 and list.slots[1]
        local cur = slot and bis[slot]
        if slot and not (cur and (cur.locked or set.items[cur.id])) then
          for _, c in ipairs(list) do
            if set.items[c.id] then options[#options + 1] = { slot = slot, c = c, loss = (cur and cur.points or 0) - c.points }; break end
          end
        end
      end
      table.sort(options, function(x, y) if x.loss ~= y.loss then return x.loss < y.loss end return x.slot < y.slot end)
      local saved = {}
      for j, o in ipairs(options) do
        saved[j] = bis[o.slot]
        bis[o.slot] = o.c
        local v = outfitValue(bis, sets, ids)
        if v > (best and best.value or current) + 1e-9 then best = { value = v, options = options, n = j } end
      end
      for j = #options, 1, -1 do bis[options[j].slot] = saved[j] end
    end
    if not best then break end
    for j = 1, best.n do bis[best.options[j].slot] = best.options[j].c end
    current = best.value
  end
  recordSets(bis, sets, ids)
end

-- Tier 0.5 packs: each hand-in quest rewards one pack of your choice (Wowhead Forever, quest 84170:
-- "You will be able to choose one of these rewards"), and SimGear's source note names the pack a
-- piece is in ("in the Unstoppable Gloves and Belt Set"). Returns the quest's name and the pack, or nil.
function Bis.packOf(item)
  for _, src in ipairs(type(item.sources) == "table" and item.sources or {}) do
    local pack = src.type == "quest" and src.note and src.note:match("^in the (.+ Set)$")
    if pack then return src.name, pack end
  end
end

-- One pack per quest: where the picks hold pieces of two packs of one quest, every pack of it is
-- tried, its slots refilled with that pack's piece or the best item from elsewhere, and the outfit
-- worth most (items plus set bonuses) is kept. Your picks (locked, not opts.simLocked) decide the
-- pack; two picks of yours from different packs stay as they are. Items you own all wear together.
local function applyPacks(bis, ranked, opts)
  if opts.owned then return end
  local sets, ids = opts.sets, setIDs(opts.sets)
  local function hard(slot) local b = bis[slot]; return b and b.locked and not (opts.simLocked and opts.simLocked[slot]) end
  local quests = {}
  for slot = 1, 18 do
    local b = bis[slot]
    local quest, pack
    if b then quest, pack = Bis.packOf(b.item) end
    if quest then
      local q = quests[quest] or { packs = {}, n = 0, hard = {}, nHard = 0 }
      quests[quest] = q
      if not q.packs[pack] then q.packs[pack], q.n = true, q.n + 1 end
      if hard(slot) and not q.hard[pack] then q.hard[pack], q.nHard = true, q.nHard + 1 end
    end
  end
  local names = {}
  -- Two packs of one quest, and not both your picks.
  for quest, q in pairs(quests) do if q.n > 1 and q.nHard < 2 then names[#names + 1] = quest end end
  table.sort(names)
  for _, quest in ipairs(names) do
    local q, tries = quests[quest], {}
    for pack in pairs(q.hard) do tries[#tries + 1] = pack end
    if #tries == 0 then
      -- Every pack of the quest the candidates offer, not only the two in the picks.
      local seen = {}
      for _, list in pairs(ranked) do
        for _, c in ipairs(list) do
          local cq, cp = Bis.packOf(c.item)
          if cq == quest and not seen[cp] then seen[cp], tries[#tries + 1] = true, cp end
        end
      end
    end
    table.sort(tries)
    -- The slots to refill: each holds one of this quest's pieces and isn't your pick.
    local open = {}
    for _, list in pairs(ranked) do
      local slot = #list.slots == 1 and list.slots[1]
      local cur = slot and bis[slot]
      if cur and Bis.packOf(cur.item) == quest and not hard(slot) then open[#open + 1] = { slot = slot, list = list } end
    end
    table.sort(open, function(x, y) return x.slot < y.slot end)
    local bestPicks, bestValue
    for _, pack in ipairs(tries) do
      -- Per slot: this pack's best piece and the best item from elsewhere; every mix of the two is
      -- weighed, since a set bonus can make the pack's weaker piece the better one.
      local choices = {}
      for i, o in ipairs(open) do
        local mine, other
        for _, c in ipairs(o.list) do
          local cq, cp = Bis.packOf(c.item)
          if cq == quest then
            if cp == pack and not mine then mine = c end
          elseif not other then other = c end
          if mine and other then break end
        end
        choices[i] = { mine or false, other or false }
      end
      for mask = 0, 2 ^ #open - 1 do
        local trial, m = {}, mask
        for slot = 1, 18 do trial[slot] = bis[slot] end
        for i, o in ipairs(open) do
          trial[o.slot] = choices[i][m % 2 + 1] or nil
          m = math.floor(m / 2)
        end
        local v = outfitValue(trial, sets, ids)
        if not bestValue or v > bestValue + 1e-9 then bestPicks, bestValue = trial, v end
      end
    end
    if bestPicks then for slot = 1, 18 do bis[slot] = bestPicks[slot] end end
  end
  recordSets(bis, sets, ids)
end

-- Hit caps (prepped-sim#48, HitCaps.lua): opts.hitCap, the spec's cap from its sim run. Item points count hit
-- linearly, so per-slot picks stack it past the cap; this pass swaps single items (and the weapons) while the whole
-- outfit gains: item points, every set's bonus and the cap's correction for the outfit's gear hit. Only swaps that
-- change the outfit's hit are tried, and only while it is past the first breakpoint. Each round makes
-- the one swap that gains most, so trading one big hit item beats two small trades. Your picks and the sim's slots
-- (locked) stay, their hit counted. A tier 0.5 piece never joins a second pack of its quest. Records
-- bis.hit = { gear, base, need, cap } (need: the cap the gear needs, caps[1] - base, in force for the weapons).
local function applyHitCap(bis, ranked, weapons, opts)
  local hit = opts.hitCap
  local ws = opts.weightSet
  local key = ns.HitCaps.key(hit)
  if not (key and ns.HitCaps.pools(hit, ws)) then return end
  local sets, ids = opts.sets, setIDs(opts.sets)
  local function h(c) return c and ns.HitCaps.hitOf(c.item, key, ws) or 0 end
  local function twoHanded(b) return b[16] ~= nil and b[16].item.slot == "INVTYPE_2HWEAPON" end
  local function gearHit(b)
    local t = 0
    for slot = 1, 18 do t = t + h(b[slot]) end
    return t
  end
  -- The quest whose other pack a piece would join, if any (applyPacks' rule).
  local function packClash(b, slot, c)
    local quest, pack = Bis.packOf(c.item)
    if not quest then return false end
    for s = 1, 18 do
      local o = s ~= slot and b[s]
      if o then
        local q, p = Bis.packOf(o.item)
        if q == quest and p ~= pack then return true end
      end
    end
    return false
  end
  local function free(slot) local b = bis[slot]; return not (b and b.locked) end
  -- The most a piece can add through set bonuses: every bonus of every set it is in.
  local slack = {}
  for _, setID in ipairs(ids) do
    local all = Bis.setBonusAt(sets[setID], math.huge)
    for id in pairs(sets[setID].items) do slack[id] = (slack[id] or 0) + all end
  end
  -- The off-hand and main-hand candidates, as pickWeapons values them.
  local mains, offs = {}, {}
  for _, c in ipairs(weapons) do
    if mainHandOK(c, opts) or c.item.slot == "INVTYPE_2HWEAPON" then mains[#mains + 1] = c end
    if offHandOK(c, opts) then offs[#offs + 1] = offHandOf(c, opts) end
  end
  table.sort(mains, byPoints)
  table.sort(offs, byPoints)
  -- Each swap is priced by its change alone: points, the bonuses of the sets its items are in, and the cap's correction.
  local setsOf = {}
  for _, setID in ipairs(ids) do
    for id in pairs(sets[setID].items) do
      setsOf[id] = setsOf[id] or {}
      table.insert(setsOf[id], setID)
    end
  end
  local poolsFor = { [true] = ns.HitCaps.pools(hit, ws, true), [false] = ns.HitCaps.pools(hit, ws, false) }
  local count, gear, corr
  local function refresh()
    count = {}
    for _, setID in ipairs(ids) do count[setID] = piecesIn(bis, sets[setID]) end
    gear = gearHit(bis)
    corr = ns.HitCaps.correction(poolsFor[twoHanded(bis)], key, ws, gear)
  end
  refresh()
  local wHit = ws.weights[key]
  for _ = 1, 40 do
    -- Under the first breakpoint nothing is lost to the cap: the picks stand.
    if gear <= ns.HitCaps.need(hit, twoHanded(bis)) + 1e-9 then break end
    local bestGain, bestMove = 1e-9, nil
    -- move: { [slot] = candidate, or false to empty it }.
    local function try(move)
      local dPts, dHit, dSets = 0, 0, {}
      for slot, c in pairs(move) do
        local cur, new = bis[slot], c or nil
        dPts = dPts + (new and new.points or 0) - (cur and cur.points or 0)
        dHit = dHit + h(new) - h(cur)
        for _, setID in ipairs(cur and setsOf[cur.id] or {}) do dSets[setID] = (dSets[setID] or 0) - 1 end
        for _, setID in ipairs(new and setsOf[new.id] or {}) do dSets[setID] = (dSets[setID] or 0) + 1 end
      end
      -- Only swaps that change the outfit's hit: the rest is the picker's own (linear) choice.
      if math.abs(dHit) < 1e-9 then return end
      for setID, d in pairs(dSets) do
        if d ~= 0 then dPts = dPts + Bis.setBonusAt(sets[setID], count[setID] + d) - Bis.setBonusAt(sets[setID], count[setID]) end
      end
      local main = move[16]
      if main == nil then main = bis[16] end
      local tw = main and main.item.slot == "INVTYPE_2HWEAPON" or false
      local gain = dPts + ns.HitCaps.correction(poolsFor[tw], key, ws, gear + dHit) - corr
      if gain > bestGain then bestGain, bestMove = gain, move end
    end
    for _, list in pairs(ranked) do
      for _, slot in ipairs(list.slots) do
        local cur = bis[slot]
        if free(slot) then
          local partner
          for _, s in ipairs(list.slots) do if s ~= slot then partner = bis[s] end end
          for _, c in ipairs(list) do
            local group = opts.unique and opts.unique[c.id]
            local clash = partner and (c.id == partner.id or (c.item.name and c.item.name == partner.item.name)
              or (group and opts.unique[partner.id] == group))
            -- Only an item that could gain: its own points, the hit it frees and its set bonuses at most.
            if not (cur and c.id == cur.id) and not clash and not packClash(bis, slot, c)
              and (not cur or c.points + wHit * h(cur) + (slack[c.id] or 0) + 1e-9 >= cur.points) then
              try({ [slot] = c })
            end
          end
        end
      end
    end
    -- Weapons: another main hand beside the off hand, another off hand, another two-hander, or from a two-hander to a
    -- main hand + off hand pair (the off hand among the 5 that score most). Only moves that could gain are tried.
    local m0, o0 = bis[16], bis[17]
    local held = (m0 and m0.points or 0) + (o0 and o0.points or 0)
    local freed = wHit * (h(m0) + h(o0))
    if free(16) then
      for _, m in ipairs(mains) do
        if m ~= m0 then
          local up = m.points + (slack[m.id] or 0)
          if m.item.slot == "INVTYPE_2HWEAPON" then
            if free(17) and up + freed + 1e-9 >= held then try({ [16] = m, [17] = false }) end
          elseif o0 and not twoHanded(bis) then
            if o0.id ~= m.id and up + wHit * h(m0) + 1e-9 >= (m0 and m0.points or 0) then try({ [16] = m }) end
          elseif free(17) then
            for i, o in ipairs(offs) do
              if i > 5 then break end
              if o.id ~= m.id and up + o.points + (slack[o.id] or 0) + freed + 1e-9 >= held then try({ [16] = m, [17] = o }) end
            end
          end
        end
      end
    end
    if free(17) and m0 and not twoHanded(bis) then
      for _, o in ipairs(offs) do
        if o.id ~= m0.id and not (o0 and o.id == o0.id)
          and o.points + (slack[o.id] or 0) + wHit * h(o0) + 1e-9 >= (o0 and o0.points or 0) then try({ [17] = o }) end
      end
    end
    if not bestMove then break end
    for slot, c in pairs(bestMove) do bis[slot] = c or nil end
    refresh()
  end
  local tw = twoHanded(bis)
  bis.hit = { gear = gearHit(bis), base = hit.base or 0, need = ns.HitCaps.need(hit, tw),
    cap = (tw and hit.twoHand or hit).caps[1] }
end

-- Candidates ranked per group of slots (chest and robe share slot 5, so grouped by the slot list),
-- and the weapons, from the items the filters allow. opts.owned: the items are ones you have, so
-- no source is needed and no filter applies.
local function rank(opts)
  local ranked, weapons = {}, {}
  for id, item in pairs(opts.items) do
    -- No known source: a test item, unreleased raid loot or a Forever item not yet found in game.
    local known = opts.owned or (type(item.sources) == "table" and #item.sources > 0)
    -- opts.showFiltered (the pick menu): what a filter hides is kept, marked with the filter's name.
    local why = not opts.owned and excluded(id, item, opts.filters, opts.tagged) or nil
    local shown = not why or (opts.showFiltered and why ~= "unavailable")
    if known and (item.req or 0) <= LEVEL and shown then
      local c = { id = id, item = item, points = opts.score and opts.score(id, item) or Bis.points(id, item, opts.weightSet, opts),
        tie = opts.prefer and opts.prefer[id] and 1 or nil,
        filtered = why }
      local slots = SLOTS[item.slot]
      if slots then
        local list = ranked[slots[1]] or { slots = slots }
        ranked[slots[1]] = list
        list[#list + 1] = c
      elseif item.slot == "INVTYPE_2HWEAPON" or MAIN_HAND[item.slot] or OFF_HAND[item.slot] then
        weapons[#weapons + 1] = c
      end
    end
  end
  for _, list in pairs(ranked) do table.sort(list, byPoints) end
  return ranked, weapons
end

-- Whether an item can go in an inventory slot (a weapon in the off hand only for a dual wielder).
function Bis.fits(item, inv, dualWield)
  local loc = item.slot
  if inv == 16 then return loc == "INVTYPE_2HWEAPON" or MAIN_HAND[loc] or false end
  if inv == 17 then return fitsOffHand(loc, dualWield) end
  for _, s in ipairs(SLOTS[loc] or {}) do if s == inv then return true end end
  return false
end

local fits = Bis.fits

-- opts.locked ({[inv] = id}): your picks, as candidates marked locked. Any item in opts.items that
-- fits the slot counts, filtered or not (you chose it); anything else is ignored.
local function pins(opts)
  local out = {}
  for inv, id in pairs(opts.locked or {}) do
    local item = opts.items[id]
    if item and fits(item, inv, opts.dualWield) then
      local p = opts.score and opts.score(id, item, inv == 17) or Bis.points(id, item, opts.weightSet, opts)
      out[inv] = { id = id, item = item, points = p, locked = true }
    end
  end
  return out
end

-- The choices for one inventory slot, best first: what the filters allow, for the pick menu, and with
-- opts.showFiltered what they hide too (each marked `filtered`; items not in the game stay out).
-- The main hand lists two-handers too; the off hand is valued as an off hand.
function Bis.candidates(opts, inv)
  local ranked, weapons = rank(opts)
  local out = {}
  if inv == 16 or inv == 17 then
    for _, c in ipairs(weapons) do
      -- Both lists obey the dagger rule (SimGear's main-hand list holds only daggers then).
      if fits(c.item, inv, opts.dualWield) and not (inv == 16 and barred or barredOff)(c, opts) then
        out[#out + 1] = inv == 17 and offHandOf(c, opts) or c
      end
    end
    table.sort(out, byPoints)
    return out
  end
  for _, list in pairs(ranked) do
    for _, s in ipairs(list.slots) do
      if s == inv then for i, c in ipairs(list) do out[i] = c end end
    end
  end
  return out
end

-- opts: items ({[id] = SimGear item}), weightSet, filters ({pvp, reputation, profession, darkmoon}; the raids, onyxia,
-- hyjal and barrow, count their loot when ticked), tagged,
-- dualWield (the class can use a weapon in the off hand), unique ({[id] = group}: one per group),
-- locked ({[inv] = id}: your picks, which take the slot), owned (the items are what you have: no source
-- or filter checks), prefer ({[id] = true}: wins a tie, e.g. what you wear), sets ({[setID] = {items = {[id] = true},
-- bonuses = {{count, points}}}}: bonuses in the spec's points), speeds and daggers ({[id] = ...}: SimGear's
-- extras, for weapon speed, Bis.scored), mainDagger (the reason a non-dagger can't be the main hand, nor the off hand where the rule says so, or nil:
-- SimGear's Spec.mainDagger), score (function(id, item, offHand): an item's points from elsewhere, sim
-- rankings, in place of the weights), simLocked ({[inv] = true}: locked slots that are the sim's choice, not
-- yours, which the tier 0.5 pack rule may change), hitCap (the spec's hit cap from its sim run, HitCaps.lua: hit past
-- it stops counting, applyHitCap; weights only, not with score).
-- Returns {[inventory slot] = { id, item, points }}, plus sets = {[setID] = {count, points}}, and with hitCap
-- hit = { gear, base, need, cap }.
function Bis.pick(opts)
  local ranked, weapons = rank(opts)
  local pinned = pins(opts)
  local bis = {}
  for _, list in pairs(ranked) do
    -- A pair of slots takes items of different names (one quest chain gives the same-named
    -- ring at each step, and only one of them can be held) and one item per unique-equipped group.
    -- Pinned slots are filled first and count as taken.
    local taken, open = {}, {}
    local function take(slot, c)
      bis[slot], taken[c.item.name or c.id], taken[c.id] = c, true, true
      local group = opts.unique and opts.unique[c.id]
      if group then taken["unique:" .. group] = true end
    end
    for _, slot in ipairs(list.slots) do
      if pinned[slot] then take(slot, pinned[slot]) else open[#open + 1] = slot end
    end
    local i = 1
    for _, c in ipairs(list) do
      local slot = open[i]
      if not slot then break end
      local group = opts.unique and opts.unique[c.id]
      if not taken[c.id] and not taken[c.item.name or c.id] and not (group and taken["unique:" .. group]) then
        take(slot, c)
        i = i + 1
      end
    end
  end
  -- A pinned slot with no other candidates in its group (a filtered-out item, say).
  for inv, c in pairs(pinned) do if inv ~= 16 and inv ~= 17 then bis[inv] = c end end
  pickWeapons(bis, weapons, opts, pinned[16], pinned[17])
  applySets(bis, ranked, opts.sets)
  applyPacks(bis, ranked, opts)
  -- Hit caps price weight points, so not with opts.score (sim rankings: their rows already race the cap).
  if opts.hitCap and not opts.score then
    applyHitCap(bis, ranked, weapons, opts)
    recordSets(bis, opts.sets, setIDs(opts.sets))
  end
  return bis
end
