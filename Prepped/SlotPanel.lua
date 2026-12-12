-- Slot panel view: one row per equipment slot (worn item against the spec's BiS) and the detail
-- lines for the selected slot. Pure: SlotPanelUI.lua draws whatever this returns.
local _, ns = ...
local SlotPanel = {}
ns.SlotPanel = SlotPanel

-- Paper-doll order: the left column, the right column, then the weapons.
SlotPanel.ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
SlotPanel.LABEL = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
  [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2", [15] = "Back",
  [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }

local LEVEL = 60
local STAR = "★"
local PICK = "⚑" -- your pick (SlotPanelUI draws it as a lock)
local NOT_SCORED = "Not scored by Prepped"
-- Kept short so it fits the panel's width (owner 2026-12-08); the hover has the words in full.
local LEGEND = "★ BiS · ⚑ your pick · % of BiS · gain"
-- With sim rankings, the legend item is the run's metric's (Sim.METRICS: "% of BiS" for every metric now).
-- Below 60 (#73): a status cell in place of % of BiS and gain.
local PRERAID_LEGEND = "★ BiS · ⚑ your pick · status"
local function simLegend(m) return "★ BiS · ⚑ your pick · " .. (m.short or m.legend) .. " · gain" end

local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end

-- A gain in readiness: "+3%", "+<1%" when it rounds to nothing, "" when there's none.
local function gainText(g)
  if not g or g <= 0 then return "" end
  local whole = math.floor(g * 100 + 0.5)
  return whole < 1 and "+<1%" or ("+" .. whole .. "%")
end

-- Sources --------------------------------------------------------------------------------------------
local KIND = { quest = "Quest", boss = "Boss", vendor = "Vendor", drop = "Drop", chest = "Chest" }

-- One source as text: Prepped's own ({ text }) as is, SimGear's records the way SimGear words them.
-- tradable: the item can be traded (not bound on pickup), so a craft can also be bought.
function SlotPanel.sourceText(src, tradable)
  if src.text then return src.text end
  if not src.type then return "Source unknown" end  -- e.g. a Forever item with no source note
  if src.type == "crafted" then
    return "Crafted: " .. tostring(src.name) .. (src.skill and (" " .. src.skill) or "") .. (tradable and " · or Auction House" or "")
  end
  if src.type == "world" then return src.note or "World drop" end
  local text = (KIND[src.type] or tostring(src.type)) .. ": " .. (src.name or "dungeon mobs")
  local where = {}
  if src.zone then where[#where + 1] = src.zone end
  if src.type == "quest" and src.level then where[#where + 1] = "Lv" .. src.level end
  if src.origin == "lead" or src.unconfirmed then where[#where + 1] = "unconfirmed" end
  if #where > 0 then text = text .. " (" .. table.concat(where, ", ") .. ")" end
  if src.chance and src.chance > 0 then
    text = text .. (src.chance < 0.001 and " <0.1%" or string.format(" %.1f%%", src.chance * 100))
  end
  return text
end

-- A PvP rank item's rank (SimGear's pvpRank, #72), after its sources.
local function rankText(item)
  return type(item.pvpRank) == "number" and (" · needs PvP Rank " .. item.pvpRank) or ""
end

-- An item's first two sources, then "+n more"; a PvP rank item's rank last.
function SlotPanel.sourcesText(item, tradable)
  local srcs = {}
  for _, src in ipairs(type(item.sources) == "table" and item.sources or {}) do
    if src.text or src.type then srcs[#srcs + 1] = src end  -- skip records that say nothing
  end
  if #srcs == 0 then return "Source unknown" .. rankText(item) end
  local parts = {}
  for i = 1, math.min(2, #srcs) do parts[i] = SlotPanel.sourceText(srcs[i], tradable) end
  if #srcs > 2 then parts[#parts + 1] = "+" .. (#srcs - 2) .. " more" end
  return table.concat(parts, "; ") .. rankText(item)
end

-- Rows ------------------------------------------------------------------------------------------------
-- A ring or trinket pair: a worn BiS item keeps its target in whichever slot it sits, and the
-- other target goes to the other slot. Returns { [inv] = bis entry }.
local function pairTargets(a, c, bis, worn)
  local out, left = {}, {}
  for _, b in ipairs({ bis[a], bis[c] }) do left[#left + 1] = b end
  for _, inv in ipairs({ a, c }) do
    local w = worn[inv]
    for i, b in ipairs(left) do
      if w and b.id == w.id then out[inv] = b; table.remove(left, i); break end
    end
  end
  for _, inv in ipairs({ a, c }) do
    if not out[inv] then out[inv] = table.remove(left, 1) end
  end
  return out
end

local PAIR = { [11] = { 11, 12 }, [12] = { 11, 12 }, [13] = { 13, 14 }, [14] = { 13, 14 } }

-- A slot's entry of a BiS list as the panel shows it: a ring or trinket paired with what you wear (pairTargets), so
-- the pick menu's "Prepped's BiS" names the item the panel's row does. Any other slot: list[inv].
function SlotPanel.pairedFor(list, worn, inv)
  local p = PAIR[inv]
  if not p then return list[inv] end
  return pairTargets(p[1], p[2], list, worn or {})[inv]
end

-- With sim rankings (sim = { run, perPoint }): the worn item's share of the target, as the tooltip words it (owner
-- 2026-12-09): Sim.cellText on the slot BiS's worth (Sim.slotRef), for every metric. The detail adds the difference in
-- the run's unit ("-12 DPS vs BiS"), a tank's in words ("more damage taken": TMI is for the legend hover, #79). Sets
-- r.simDiff, r.simTie, r.simEstimated, r.simShare (the share as a fraction, nil without a worth), r.pctText and r.simHow
-- (the detail's words).
local function simCompare(r, sim, inv, target, w, wornPts)
  local v = ns.Sim.versus(sim, inv, { id = w and w.id, points = wornPts }, { id = target.id, points = target.points })
  -- Wearing the BiS: "BiS", or ≈ BiS when it is a near tie's item (Sim.versus says how far behind the best set).
  if r.isBis and not (v and v.tie) then r.simDiff, r.pctText = 0, "BiS"; return end
  if not v then return end
  local S, run = ns.Sim, sim.run
  -- A tank's item under the threat floor: flagged, not ranked.
  if v.belowFloor then
    r.simBelowFloor, r.pctText = true, S.cellText(nil, false, false, run, true)
    r.simHow = "too little threat to rank: needs " .. math.floor((run.floor or 0) + 0.5) .. " threat per second"
    return
  end
  local ref = S.slotRef(sim, target.points)
  r.simDiff, r.simTie, r.simEstimated = v.diff, v.tie, v.estimated
  if ref then r.simShare = math.max((ref + v.diff) / ref, 0) end
  r.pctText = S.cellText(v.diff, v.tie, v.estimated, run, false, ref)
  local m, diff = S.metric(run), S.diffText(v.diff, run)
  if v.tie then
    -- ≈ BiS, with the difference when it is one (a tank's stays in the legend hover).
    r.simHow = (m.share or diff == S.diffText(0, run)) and r.pctText or (r.pctText .. ", " .. diff)
    return
  end
  local target = r.pinned and "your pick" or "BiS"
  local how = { r.pctText .. (r.pctText:find("BiS", 1, true) and "" or (" of " .. target)) }
  if v.estimated then
    local words = m.share and ((v.diff < 0 and m.worse) or (v.diff > 0 and m.better)) or nil
    if words then how[#how + 1] = words end
    how[#how + 1] = "estimated from weights"
  elseif m.share then
    local words = (v.diff < 0 and m.worse) or (v.diff > 0 and m.better) or nil
    if words then how[#how + 1] = words end
  else
    how[#how + 1] = diff .. " vs " .. target
  end
  r.simHow = table.concat(how, ", ")
end

-- bop: { [id] = true } for crafts bound on pickup, or nil when unknown.
-- hit (slotData.hitRow, with a hit cap): { target, worn } (each item's hit on top of the rest of BiS's, beyond its
-- linear points) for the share, and gain (the hit past the cap equipping the target frees in what you wear), so the
-- row's gain is the gear to-do's. simPts: { target, worn } weight points for the sim's estimates (Core.weigher).
local function row(inv, target, wornPts, w, total, auto, bop, sim, hit, simPts)
  local r = { inv = inv, label = SlotPanel.LABEL[inv], gainText = "", pctText = "" }
  if w then r.wornID, r.wornName, r.unread = w.id, w.name, w.unread end
  if not target then
    r.pctText, r.bisText = "No target", "No target for this slot"
    return r
  end
  r.bisID, r.bisName = target.id, target.item.name or ("item " .. target.id)
  r.isBis = w ~= nil and w.id == target.id
  r.pinned = target.locked or nil
  if r.pinned and auto and auto.id ~= target.id then r.autoName = auto.item.name or ("item " .. auto.id) end
  r.bisText = (r.isBis and (STAR .. " ") or "") .. (r.pinned and (PICK .. " ") or "") .. r.bisName
  r.source = SlotPanel.sourcesText(target.item, bop ~= nil and not bop[target.id])
  if w and w.unread then
    r.pctText = NOT_SCORED
    return r
  end
  local simTarget = simPts and { id = target.id, points = simPts.target } or target
  local simWorn = simPts and simPts.worn or wornPts
  -- A target that scores nothing for the spec gives no share to show.
  if target.points <= 0 then
    if sim then simCompare(r, sim, inv, simTarget, w, simWorn) end
    return r
  end
  local tp, wp = target.points + (hit and hit.target or 0), wornPts + (hit and hit.worn or 0)
  r.pct = tp > 0 and math.max(math.min(wp, tp), 0) / tp or 1
  r.pctText = pct(r.pct)
  if total and total > 0 then
    r.gain = math.max(target.points - math.min(wornPts, target.points) + (hit and hit.gain or 0), 0) / total
    r.gainText = gainText(r.gain)
  end
  if sim then simCompare(r, sim, inv, simTarget, w, simWorn) end
  return r
end

-- view: Core.view. Its slotData = { bis = Bis.pick's result, worn = { [inv] = { id, name, points,
-- unread } }, total = readiness points at full BiS }. Returns { badge, dataNote, spec, rows = { row per slot,
-- paper-doll order } }; no rows when there's no data to score with.
function SlotPanel.build(view)
  local state = view.state or {}
  local out = { badge = state.badge, dataNote = state.dataNote, spec = view.spec, rows = {} }
  local sd = view.slotData
  if not sd then out.note = SlotPanel.badgeHelp(state.badge, state.dataNote); return out end
  local bis, worn, total, auto = sd.bis or {}, sd.worn or {}, sd.total, sd.auto or {}
  -- Below 60 (#73): the level-60 targets, each with where you have it or when you can use it, and no % or gain.
  local level = state.level or sd.level
  local preraid = level and level < LEVEL
  -- The header's short line; the legend's hover has the full one (Sim.provenance, as About shows it).
  out.provenance = ns.Sim.provenanceShort(sd.sim and sd.sim.run, sd.simSetAside, sd.simMissing)
  out.provenanceFull = ns.Sim.provenance(sd.sim and sd.sim.run, sd.simSetAside, state.faction, sd.simMissing)
  if preraid then
    out.preraid = true
    out.provenance = out.provenance .. " · Pre-raid targets (Lv " .. level .. ")"
    out.legend = PRERAID_LEGEND
  elseif sd.sim then
    local m = ns.Sim.metric(sd.sim.run)
    -- simBest: the best set's figure in the run's metric (simDps, its older name, for the row colours).
    out.legend, out.legendHelp = simLegend(m), m.legendHelp
    out.simBest = ns.Sim.best(sd.sim.run)
    out.simDps = out.simBest
  else
    out.legend = LEGEND
  end
  -- Below 60 no sim and no total: no ranking and no gain, a status cell instead.
  local sim, rowTotal = not preraid and sd.sim or nil, not preraid and total or nil
  local places, faction = sd.places or {}, sd.faction or state.faction
  local function pts(inv) return worn[inv] and worn[inv].points or 0 end
  -- With a hit cap: each row's hit (Core's hitRow), and with sim rankings the estimates' weight points (sd.weigh).
  local function hitOf(inv, target, twoHandRow) return sd.hitRow and target and sd.hitRow(inv, target, twoHandRow) or nil end
  local function simPtsOf(inv, target, twoHandRow)
    if not (sd.weigh and target and sim) then return nil end
    local function wp(i)
      local w = worn[i]
      return w and not w.unread and sd.weigh(w.id, w.item, i == 17) or 0
    end
    return { target = sd.weigh(target.id, target.item, inv == 17) or 0, worn = wp(inv) + (twoHandRow and wp(17) or 0) }
  end
  local targets = {}
  for _, inv in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }) do targets[inv] = bis[inv] end
  for inv, b in pairs(pairTargets(11, 12, bis, worn)) do targets[inv] = b end
  for inv, b in pairs(pairTargets(13, 14, bis, worn)) do targets[inv] = b end
  local twoHand = bis[16] and not bis[17] and bis[16].item.slot == "INVTYPE_2HWEAPON"
  targets[16], targets[17] = bis[16], bis[17]
  for _, inv in ipairs(SlotPanel.ORDER) do
    local r
    if inv == 16 and twoHand then
      -- Against a two-hander, both worn hands count (as the gear score counts them).
      r = row(inv, targets[16], pts(16) + pts(17), worn[16], rowTotal, auto[16], sd.bop, sim, hitOf(16, targets[16], true),
        simPtsOf(16, targets[16], true))
      if worn[17] and worn[17].unread then r.unread, r.pct, r.pctText, r.gain, r.gainText = true, nil, NOT_SCORED, nil, "" end
    elseif inv == 17 and twoHand then
      r = row(inv, nil, 0, worn[17], rowTotal)
      r.pctText, r.bisText = "", "Two-hander: see main hand"
    else
      r = row(inv, targets[inv], pts(inv), worn[inv], rowTotal, SlotPanel.pairedFor(auto, worn, inv), sd.bop, sim,
        hitOf(inv, targets[inv]), simPtsOf(inv, targets[inv]))
    end
    out.rows[#out.rows + 1] = r
  end
  if preraid then
    local items = {}
    for inv, b in pairs(bis) do if type(inv) == "number" and b then items[b.id] = b.item end end
    for _, r in ipairs(out.rows) do
      local item = r.bisID and items[r.bisID]
      if item then
        r.pct, r.gain, r.gainText, r.unread = nil, nil, "", nil
        r.pctText = ns.Leveling.status(places[r.bisID], item, level, faction)
      end
    end
  end
  return out
end

-- A row's colour band on the one "% of BiS" scale: "gold" (BiS), "purple" (85% of BiS or more, or ≈ BiS), "blue" (50%
-- or more), "grey" (less, under the threat floor, or nothing to tell). A sim row reads its share (r.simShare); one
-- without a worth to measure against, its difference as a share of the best set's figure (simBest) as before.
function SlotPanel.tier(r, simBest)
  if r.isBis then return "gold" end
  if r.simBelowFloor then return "grey" end
  if r.simTie then return "purple" end
  local share = r.simShare
  if share == nil and r.simDiff and simBest and simBest ~= 0 then
    local d = r.simDiff / simBest
    return d >= -0.01 and "purple" or d >= -0.03 and "blue" or "grey"
  end
  if share == nil then share = r.pct end
  if not share then return "grey" end
  if share >= 0.85 then return "purple" end
  if share >= 0.5 then return "blue" end
  return "grey"
end

-- The slot to show before any hover: the biggest gain, else the first row.
function SlotPanel.defaultSlot(rows)
  local best
  for _, r in ipairs(rows) do
    if r.gain and r.gain > 0 and (not best or r.gain > best.gain) then best = r end
  end
  best = best or rows[1]
  return best and best.inv
end

-- The selected slot's lines: { { kind = "title"|"worn"|"bis"|"gain"|"source", text } }.
function SlotPanel.detail(r)
  local lines = { { kind = "title", text = r.label } }
  local wornName = r.wornName or (r.wornID and ("item " .. r.wornID)) or "nothing"
  local target = r.pinned and "your pick" or "BiS"
  if r.isBis then
    -- A near tie's item says how far behind the best set it is (r.simHow) in place of "BiS".
    lines[#lines + 1] = { kind = "worn", text = "Worn: " .. STAR .. " " .. wornName .. " (" .. (r.simTie and r.simHow or target) .. ")" }
    if r.autoName then lines[#lines + 1] = { kind = "bis", text = "Prepped's BiS: " .. r.autoName } end
  else
    local how = r.unread and NOT_SCORED or r.simHow or (r.pct and (r.pctText .. " of " .. target))
    lines[#lines + 1] = { kind = "worn", text = "Worn: " .. wornName .. (how and (" (" .. how .. ")") or "") }
    if r.pinned then
      lines[#lines + 1] = { kind = "bis", text = "Your pick: " .. r.bisName }
      if r.autoName then lines[#lines + 1] = { kind = "bis", text = "Prepped's BiS: " .. r.autoName } end
    else
      lines[#lines + 1] = { kind = "bis", text = r.bisName and ("BiS: " .. r.bisName) or r.bisText }
    end
    if r.gainText ~= "" then lines[#lines + 1] = { kind = "gain", text = "Upgrade: " .. r.gainText .. " readiness" } end
  end
  if r.source then lines[#lines + 1] = { kind = "source", text = "Source: " .. r.source } end
  return lines
end

-- What a data status badge means, for its hover: the tracker header's and the slot panel badge's, the same words.
-- note: Core's state.dataNote ({ notInstalled, simgear = snapshot's SimGear version, date, backupTitle }). The raw
-- LoadAddOn reason is for /prep debug only. "Snapshot · Est. weights" gets both explanations, one per line.
local ESTIMATED = "SimGear's weights for this spec are placeholders, not sims: treat the score as rough."
local function snapshotHelp(note)
  local stamp = {}
  if note.simgear then stamp[#stamp + 1] = "SimGear " .. note.simgear end
  if note.date then stamp[#stamp + 1] = note.date end
  local what = #stamp > 0 and (" (" .. table.concat(stamp, ", ") .. ")") or ""
  if note.notInstalled then
    return "SimGear Forever isn't installed, so Prepped is using the copy of its data it ships with" .. what
      .. ". Install SimGear Forever from CurseForge to keep scores up to date."
  end
  return "Prepped couldn't read SimGear Forever's data, so it's using the copy it ships with" .. what
    .. ". Updating Prepped or SimGear Forever may fix this."
end

function SlotPanel.badgeHelp(badge, note)
  note = note or {}
  if badge == "SimGear live" then return "Scores use SimGear Forever's data, read live." end
  if badge == "Est. weights" then return ESTIMATED end
  if badge == "Snapshot" then return snapshotHelp(note) end
  if badge == "Snapshot · Est. weights" then return snapshotHelp(note) .. "\n" .. ESTIMATED end
  if badge == "No gear data" then
    return "No gear data. Install SimGear Forever from CurseForge, or turn on \"" .. (note.backupTitle or "Prepped Backup")
      .. "\" in the AddOns list."
  end
  if badge == "No weights for this spec" then
    return "SimGear Forever has no stat weights for this spec, so Prepped can't score it. Choose Custom stat weights for it"
      .. " in /prep options."
  end
  return "Something went wrong. Type /prep debug and include what it shows in a bug report."
end

