-- Sim rankings (prepped-sim, data/sim/<SPEC>.lua): each slot's items raced in place against the best set
-- (spec docs/prepped-sim-spec.md §10). Pure: Core hands in the data, the spec and the player's filters.
local _, ns = ...
local Sim = {}
ns.Sim = Sim

-- Rings are ranked under 11 and trinkets under 13.
local LIST = { [12] = 11, [14] = 13 }
-- A ring's or trinket's other slot.
local PARTNER = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

-- A spec's run ({ upstream, run, seed, tier, encounter, dps, cases, slots, enchants, consumables, estimated;
-- pipeline, the prepped-sim commit that made it, read by no code here }), or nil
-- when the sim has none. tier and encounter default to Pre-raid, single target. A healer run (role "healer") is keyed
-- by its healing-demand profile ("tank", "group") in place of the encounter, and has hps in place of dps. class (the
-- player's class token): a run that names a class is that class's only, since HOLY and RESTORATION are two classes'
-- spec keys (a Holy Paladin never reads a Holy Priest's run).
-- A spec two classes share (PROTECTION) is filed under <CLASS>_<SPEC> (WARRIOR_PROTECTION; prepped-sim #39): the
-- class's own key first, then the spec's.
local function specData(all, spec, class)
  if type(all) ~= "table" then return nil end
  return class and all[class .. "_" .. spec] or all[spec]
end

function Sim.run(all, spec, tier, encounter, class)
  local d = specData(all, spec, class)
  local t = d and d[tier or "preraid"]
  local run = t and t[encounter or "single"] or nil
  if run and class and run.class and run.class ~= class then return nil end
  return run
end

-- Whether the spec has any Pre-raid run the class may read: its default weights choice is then the sim.
function Sim.has(all, spec, class)
  local d = specData(all, spec, class)
  local t = d and d.preraid
  for encounter in pairs(type(t) == "table" and t or {}) do
    if Sim.run(all, spec, "preraid", encounter, class) then return true end
  end
  return false
end

-- The healing-demand profiles a spec's Pre-raid data ranks against, tank first ({ "tank", "group" }); nil for a
-- spec with no healer run the class may read.
local PROFILES = { "tank", "group" }
function Sim.healerProfiles(all, spec, class)
  local out = {}
  for _, p in ipairs(PROFILES) do
    local run = Sim.run(all, spec, "preraid", p, class)
    if run and run.role == "healer" then out[#out + 1] = p end
  end
  return #out > 0 and out or nil
end

-- The profile a healer setup ranks against: its own choice (a setup's healProfile, set as its AoE switch is), else
-- the spec's default: Holy heals the group, Discipline the tank (owner, 2026-12-07); any other spec the group.
Sim.DEFAULT_PROFILE = { HOLY = "group", DISCIPLINE = "tank" }
function Sim.healerProfile(spec, chosen)
  if chosen == "tank" or chosen == "group" then return chosen end
  return Sim.DEFAULT_PROFILE[spec] or "group"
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

-- The encounter a setup (or nil: a spec's own profile, no setup) reads: a spec with healer runs its healing-demand
-- profile (its only one, else Sim.healerProfile: the setup's healProfile, else the spec's default); any other the
-- setup's AoE switch's ("aoe") or single target.
function Sim.encounter(all, spec, class, setup)
  local profiles = Sim.healerProfiles(all, spec, class)
  if profiles and #profiles == 1 then return profiles[1] end
  if profiles then return Sim.healerProfile(spec, setup and setup.healProfile) end
  return (setup and setup.aoe == true) and "aoe" or "single"
end

-- The switch a setup row offers for the spec: "tank" (rank against the tank healer's demand, not the group's) for a
-- spec with healer runs, "none" when those have one profile (Restoration Shaman: group), else "aoe" (AoE pulls). Both
-- are stored on the setup (healProfile, aoe).
function Sim.switch(all, spec, class)
  local profiles = Sim.healerProfiles(all, spec, class)
  if not profiles then return "aoe" end
  return #profiles == 1 and "none" or "tank"
end

-- A setup's switch in words, for /prep setup: ", tank healer" or ", group healer" (default by spec), ", AoE", or "".
-- aoeRun: the spec has an AoE run; without one an AoE setup ranks by weights, and says so (#88).
function Sim.switchText(spec, setup, switch, aoeRun)
  if switch == "tank" then return ", " .. Sim.healerProfile(spec, setup and setup.healProfile) .. " healer" end
  if switch == "none" or not (setup and setup.aoe) then return "" end
  return aoeRun and ", AoE" or ", AoE (weights, no sim yet)"
end

-- A signed figure in a unit: one decimal, none when it's whole: "-12 DPS", "-0.6 DPS", "+6 HPS".
local function signed(x, unit)
  local s = string.format("%.1f", x):gsub("%.0$", "")
  if s == "-0" then s = "0" end
  if x > 0 and s ~= "0" then s = "+" .. s end
  return s .. " " .. unit
end

local function whole(x) return math.floor(math.abs(x) + 0.5) * (x < 0 and -1 or 1) end

-- What a run's figures measure, by its metric (DPS when it names none). Each metric says how its differences read:
--   unit      the figure's unit
--   field     where the run keeps its best set's figure
--   relative  differences read as a share of the best set's figure ("-1.5%"); else as they are ("-4.2 HPS")
--   legend, legendHelp   the slot panel's legend item and its hover
--   short     the legend item in the slot panel's header, where legend is too long to fit; nil: legend
--   provenance(run)   About's and the legend hover's words after the tier; nil: DPS's
--   gainWords an upgrade's gain in words after its share ("2% less damage taken"); nil: the share and the unit
--   share     the enchant rows read as a share of the best set's figure ("+1.6%"), the TMI kept to the legend hover
--             (#79); nil: in the unit
--   worse, better   the tooltip's and the detail's words for an item below or above its target ("more damage taken")
-- A tank's run (milestone 4, "tmi"): lower TMI is better, so prepped-sim's differences are the best set's TMI minus
-- the item's (negative takes more damage).
Sim.METRICS = {
  dps = {
    unit = "DPS", field = "dps", relative = true, legend = "% of BiS",
    legendHelp = "% of BiS: how much of the slot's BiS the worn item is worth, in DPS from the sim with the rest of the "
      .. "best set equipped, where the BiS counts as its weight points at the sim's DPS per point; the slot's details "
      .. "give the DPS difference. ≈ BiS: within the sim's noise of the best item. ~N%: an item the sim didn't rank, "
      .. "estimated from stat weights. Readiness gain (green) is in weight points, as Prep % is.",
  },
  hps = {
    unit = "HPS", field = "hps", relative = false, legend = "% of BiS",
    legendHelp = "% of BiS: how much of the slot's BiS the worn item is worth, in effective healing per second "
      .. "(overhealing excluded) from the sim with the rest of the best set equipped, where the BiS counts as its weight "
      .. "points at the sim's HPS per point; the slot's details give the HPS difference. The sim heals the demand "
      .. "measured from real boss kills: a model of healing against measured demand, not a full healing sim. Sets that "
      .. "last the fight on mana and heal the whole demand rank by how much more they could heal. ≈ BiS: within the "
      .. "sim's noise of the best item. ~N%: an item the sim didn't rank, estimated from stat weights. Readiness "
      .. "gain (green) is in weight points, as Prep % is.",
    provenance = function(run)
      return tostring(run.encounter) .. " vs " .. tostring(run.demand) .. ". Model: healing against measured demand, "
        .. "not a full healing sim"
    end,
  },
  tmi = {
    unit = "TMI", field = "tmi", relative = true, gainWords = "less damage taken", share = true,
    worse = "more damage taken", better = "less damage taken",
    legend = "% of BiS",
    legendHelp = "% of BiS: how much of the slot's BiS the worn item is worth, in TMI from the sim with the rest of the "
      .. "best set on, tanking a boss built from real boss kills, where the BiS counts as its weight points at the sim's "
      .. "TMI per point (TMI: a measure of the damage spikes a tank takes, net of healing; lower is better). 70% means "
      .. "30% short: more damage taken. Low threat: a set that can't hold threat over the top DPS in those kills isn't "
      .. "ranked. ≈ BiS: within the sim's noise of the best item. ~N%: an item the sim didn't rank, estimated from "
      .. "stat weights. Readiness gain (green) is in weight points, as Prep % is.",
    provenance = function(run)
      local s = tostring(run.encounter) .. " vs the " .. tostring(run.boss) .. " boss model (real boss kills), ranked by "
        .. "TMI (lower is better) above a " .. whole(run.floor or 0) .. " TPS threat floor"
      if run.tps and run.floor and run.tps < run.floor then
        s = s .. "; best set below the threat floor (" .. whole(run.tps) .. " TPS)"
      end
      if run.tauntHit then s = s .. ". Each 1% hit counts as 1% less damage taken, for taunts" end
      return s
    end,
  },
}

-- A run's metric (Sim.METRICS); DPS for a run that names none, or none at all.
function Sim.metric(run)
  return Sim.METRICS[type(run) == "table" and run.metric or "dps"] or Sim.METRICS.dps
end

-- A run's stat weights (prepped-sim's ep, prepped#271 Phase 1): upstream's StatWeights on the reference profile in
-- upstream's preset gear for the spec, under upstream's names (EP.lua turns them into Prepped's). { weights = {
-- [upstream stat name, e.g. StatAgility, PseudoStatMainHandDps] = EP over reference }, stdev = each EP's standard error, reference = the stat at 1,
-- metric = "dps" or "tmi" (a tank's, over StatStamina), gear = the upstream gear file, upstream = the tag,
-- drift = { [stat] = { ours, upstream, pct } } for each stat more than 15% from upstream's preset EP (empty: none),
-- threat = { weights, stdev, reference }, a tank's threat EP, nil when the run has none }, as copies.
-- nil for a run without them (healers, runs before Phase 1) or with any field not in that shape.
local EP_METRICS = { dps = true, tmi = true }
local function finite(x) return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge end
-- Copies of an EP table and its standard errors; nil unless reference reads 1 and every stat is well formed.
local function epTables(ep, epStdev, reference)
  if type(ep) ~= "table" or type(epStdev) ~= "table" or type(reference) ~= "string" or ep[reference] ~= 1 then return nil end
  local weights, stdev = {}, {}
  for k, v in pairs(ep) do
    local sd = epStdev[k]
    if type(k) ~= "string" or not (k:match("^Stat%u%w*$") or k:match("^PseudoStat%u%w*$")) or not finite(v)
      or not finite(sd) or sd < 0 then
      return nil
    end
    weights[k], stdev[k] = v, sd
  end
  return weights, stdev
end
function Sim.ep(run)
  if type(run) ~= "table" or not EP_METRICS[run.epMetric] or type(run.epGear) ~= "string"
    or type(run.epUpstream) ~= "string" then
    return nil
  end
  local weights, stdev = epTables(run.ep, run.epStdev, run.epReference)
  if not weights then return nil end
  -- epDrift (owner 2026-12-14: a warning, not a block): the stats more than 15% from upstream's own preset EP.
  local drift = {}
  if run.epDrift ~= nil then
    if type(run.epDrift) ~= "table" then return nil end
    for k, d in pairs(run.epDrift) do
      if weights[k] == nil or type(d) ~= "table" or not finite(d.ours) or not finite(d.upstream) or not finite(d.pct) then
        return nil
      end
      drift[k] = { ours = d.ours, upstream = d.upstream, pct = d.pct }
    end
  end
  local threat
  if run.epThreat ~= nil then
    local w, sd = epTables(run.epThreat, run.epThreatStdev, run.epThreatReference)
    if not w then return nil end
    threat = { weights = w, stdev = sd, reference = run.epThreatReference }
  end
  return { weights = weights, stdev = stdev, reference = run.epReference, metric = run.epMetric, gear = run.epGear,
    upstream = run.epUpstream, drift = drift, threat = threat }
end

-- A run's set bonus and item effect worths (prepped-sim's setValues and effects, prepped#271 Phase 4): what stats can't
-- state, in place of SimGear's setBonusSims and effects (Worth.lua turns them into points).
-- { sets = { [set ID] = { [pieces] = value } } (a bonus on its own, on top of the set's smaller ones), effects =
-- { [item ID] = value } (beyond the item's plain stats), metric = "dps" or "tmi", gear, upstream, perEP = what one
-- Sim.ep point is worth in metric (nil: unknown; v / perEP is in points), perThreatEP = the same for a tank's threat },
-- as copies. value = { v = in metric, more is better (a tank's: TMI taken off), se = its standard error, threat =
-- { v, se } in TPS, a tank's only }. An ID that isn't there wasn't measured; v = 0 was, and does nothing.
-- nil for a run without them (healers, runs before Phase 4) or with any field not in that shape.
local function valueSE(x)
  if type(x) ~= "table" or not finite(x.v) or not finite(x.se) or x.se < 0 then return nil end
  return { v = x.v, se = x.se }
end
local function worthValue(x, tank)
  local out = valueSE(x)
  if not out or (x.threat ~= nil) ~= tank then return nil end
  if tank then
    out.threat = valueSE(x.threat)
    if not out.threat then return nil end
  end
  return out
end
local function id(k) return type(k) == "number" and k >= 1 and k % 1 == 0 end
function Sim.worth(run)
  if type(run) ~= "table" or not EP_METRICS[run.worthMetric] or type(run.worthGear) ~= "string"
    or type(run.worthUpstream) ~= "string" or type(run.setValues) ~= "table" or type(run.effects) ~= "table" then
    return nil
  end
  local tank = run.worthMetric == "tmi"
  for _, per in ipairs({ "worthPerEP", "worthPerThreatEP" }) do
    if run[per] ~= nil and not (finite(run[per]) and run[per] > 0) then return nil end
  end
  local function values(from)
    if type(from) ~= "table" then return nil end
    local out = {}
    for k, x in pairs(from) do
      out[k] = id(k) and worthValue(x, tank) or nil
      if not out[k] then return nil end
    end
    return out
  end
  local sets = {}
  for setID, bonuses in pairs(run.setValues) do
    sets[setID] = id(setID) and values(bonuses) or nil
    if not sets[setID] then return nil end
  end
  local effects = values(run.effects)
  if not effects then return nil end
  return { sets = sets, effects = effects, metric = run.worthMetric, gear = run.worthGear, upstream = run.worthUpstream,
    perEP = run.worthPerEP, perThreatEP = run.worthPerThreatEP }
end

-- Upstream's item sets (data/wowsims/ItemSets.lua, written by prepped-sim's cmd/sets; prepped#271 Phase 4), to replace
-- SimGear's where a spec's run measured set bonuses (Worth.sets). data: ns.ItemSets.
-- { upstream = the tag, sets = { [set ID] = { name, items = { item IDs }, bonuses = { { n = pieces, stats = { [upstream
-- stat name] = amount }, effect = true when only a sim can value it (Sim.worth) }, ... } } } }, as copies; a bonus with
-- no stats and no effect is one upstream models nothing for. nil for no data, or any of it not in that shape.
function Sim.itemSets(data)
  if type(data) ~= "table" or type(data.upstream) ~= "string" or type(data.sets) ~= "table" or not next(data.sets) then
    return nil
  end
  local sets = {}
  for setID, s in pairs(data.sets) do
    if not id(setID) or type(s) ~= "table" or type(s.name) ~= "string" or type(s.items) ~= "table" or #s.items == 0
      or type(s.bonuses) ~= "table" then
      return nil
    end
    local set = { name = s.name, items = {}, bonuses = {} }
    for i, item in ipairs(s.items) do
      if not id(item) then return nil end
      set.items[i] = item
    end
    for i, b in ipairs(s.bonuses) do
      if type(b) ~= "table" or not id(b.n) or (b.effect ~= nil and b.effect ~= true)
        or (b.stats ~= nil and type(b.stats) ~= "table") then
        return nil
      end
      local stats = {}
      for k, v in pairs(b.stats or {}) do
        if type(k) ~= "string" or not (k:match("^Stat%u%w*$") or k:match("^PseudoStat%u%w*$")) or not finite(v) then return nil end
        stats[k] = v
      end
      set.bonuses[i] = { n = b.n, stats = stats, effect = b.effect }
    end
    sets[setID] = set
  end
  return { upstream = data.upstream, sets = sets }
end

-- The best set's figure in its metric: dps, or a healer's hps.
function Sim.best(run)
  return run and run[Sim.metric(run).field]
end

-- "% of BiS" on one basis for every tooltip line (#81, owner 2026-12-09): an item's share of its slot's BiS, as a weights
-- line's points over the BiS's points. A sim figure (diff: the item against the slot's BiS in the run's metric, with
-- the rest of the best set on) is put on that basis through the slot BiS's worth, ref (Sim.slotRef): the BiS's weight
-- points at the run's figure per point (Sim.perPoint, fitted to the sim's own rows), i.e. what the sim's slope says the
-- BiS adds over an empty slot. The share is (ref + diff) / ref. An item the sim didn't rank (diff from weight points at
-- that slope) so reads exactly its weights share; a ranked one its raced difference on the same scale. The run holds
-- no empty-slot row and only each slot's top 15, so neither can serve as the zero.
function Sim.slotRef(sim, points)
  local per = sim and sim.perPoint
  if not (per and points and points > 0) then return nil end
  return points * per
end

-- The share as text: "70%", "~95%" estimated from weights. Whole percent; one decimal where whole would read 100% for
-- an item that isn't its BiS ("99.8%"), and never 100% itself ("99.9%", "100.1%"). Never below 0%. nil without a ref.
function Sim.shareText(diff, ref, estimated)
  if not (ref and ref > 0) then return nil end
  local x = math.max((ref + diff) / ref * 100, 0)
  local s = tostring(math.floor(x + 0.5))
  if s == "100" and diff ~= 0 then
    s = string.format("%.1f", diff < 0 and math.min(x, 99.9) or math.max(x, 100.1))
  end
  return (estimated and "~" or "") .. s .. "%"
end

-- Which side of the slot's BiS an item is on, where its BiS has no worth to take a share of (a relic no stat weight
-- values). An estimate of 0 is an item the sim didn't rank and the weights see nothing in: below, never above (#251).
function Sim.sideText(diff, estimated)
  return (diff < 0 or (estimated and diff == 0)) and "below BiS" or "above BiS"
end

-- An item's slot panel cell (and the pick menu's note), on the tooltip's scale for every metric: its share of the
-- slot's BiS (Sim.shareText on ref, the slot BiS's worth from Sim.slotRef; "below BiS" or "above BiS" without one),
-- "≈ BiS" for a tie. belowFloor: a tank's item under the threat floor (Sim.versus), never ranked: "Low threat".
function Sim.cellText(diff, tie, estimated, run, belowFloor, ref)
  if belowFloor then return "Low threat" end
  if tie then return "≈ BiS" end
  return Sim.shareText(diff, ref, estimated) or Sim.sideText(diff, estimated)
end

-- The pick menu's note: Sim.cellText, with how far a tie measured from BiS (owner 2026-12-22: a menu full of plain
-- "≈ BiS" ranks nothing): "≈ BiS, -0.3%", as Sim.text words it. A gap that rounds to 0 stays plain.
function Sim.menuText(diff, tie, estimated, run, belowFloor, ref)
  local s = Sim.cellText(diff, tie, estimated, run, belowFloor, ref)
  local best = Sim.best(run)
  if belowFloor or not tie or not (best and best > 0) then return s end
  local gap = Sim.text(diff, best, nil, nil, run)
  return gap:match("^0[ %%]") and s or (s .. ", " .. gap)
end

-- A difference against BiS, the figure an upgrade's gain is worded in. In a relative metric (DPS, a tank's TMI) a
-- share of the best set's figure (best): "-1.5%", "~-3%" (whole percent) estimated from weights. Otherwise in its
-- unit: "-4.2 HPS", "~-6 HPS" (whole) estimated. "≈ BiS" for a tie either way. run: whose metric (none: DPS).
-- belowFloor: "Low threat" (Sim.cellText).
function Sim.text(diff, best, tie, estimated, run, belowFloor)
  if belowFloor then return "Low threat" end
  if tie then return "≈ BiS" end
  local m = Sim.metric(run)
  if not m.relative then return estimated and ("~" .. signed(whole(diff), m.unit)) or signed(diff, m.unit) end
  local x = diff / best * 100
  if estimated then return "~" .. pct(whole(x)) end
  return pct(x)
end

-- The raid filters (owner 2026-12-10): each raid's loot counts toward BiS only while its filter is ticked (Bis.hiddenBy).
Sim.RAIDS = { "barrow", "hyjal", "onyxia" }

-- The gear filters prepped-sim's cases are keyed by; the saved filters also hold consumable ones (juju).
local GEAR_FILTERS = { "barrow", "darkmoon", "hyjal", "onyxia", "profession", "pvp", "reputation" }

-- The ticked gear filters ({ pvp = true, ... }) as a case's filter combination: names sorted, joined by "+".
function Sim.filterKey(filters)
  local on = {}
  for _, name in ipairs(GEAR_FILTERS) do if filters and filters[name] then on[#on + 1] = name end end
  table.sort(on)
  return table.concat(on, "+")
end

-- Whether any raid filter is ticked.
function Sim.anyRaid(filters)
  for _, name in ipairs(Sim.RAIDS) do if filters and filters[name] then return true end end
  return false
end

-- A filter combination ("profession+pvp") with every raid added, sorted as filterKey sorts.
local function withRaids(key)
  local on = {}
  for name in tostring(key):gmatch("[^+]+") do on[name] = true end
  for _, name in ipairs(Sim.RAIDS) do on[name] = true end
  return Sim.filterKey(on)
end

-- The case listing a filter combination, or nil.
local function caseFor(run, key)
  for _, c in ipairs(run.cases or {}) do
    for _, f in ipairs(c.filters or {}) do if f == key then return c end end
  end
end

-- Takes out of a run the filter cases whose best set names an item the class's data doesn't have (has(id)): a run from
-- before upstream moved the item to a later phase, so its figures are against a set nobody can wear. The reference
-- (cases[1]) stands in for them, as for any combination no case lists; it and the raid case stay, weights filling the
-- hole. The next run ranks without the item. Safe to call again.
function Sim.dropUnknown(run, has)
  for i = #(run and run.cases or {}), 2, -1 do
    local case, raid, gone = run.cases[i], false, false
    for _, key in ipairs(case.filters or {}) do if key:find("hyjal", 1, true) then raid = true end end
    for _, id in pairs(case.best or {}) do if id ~= 0 and not has(id) then gone = true end end
    if gone and not raid then table.remove(run.cases, i) end
  end
end

-- The filter case for the ticked filters: the one listing their combination, else the reference (cases[1]). With a
-- raid ticked, a raid case (owner 2026-12-10: prepped-sim sims the gear with every raid ticked): the one for the
-- other ticked filters plus every raid, else the reference's filters plus every raid. The unticked raids' pieces of
-- its best set are hidden by their filters (Sim.locked's hidden), so weights fill those slots. nil for a run with no
-- raid case (data from before them): the gear ranks by stat weights alone, as for a spec with no sim run.
function Sim.case(run, filters)
  if not Sim.anyRaid(filters) then
    return caseFor(run, Sim.filterKey(filters)) or (run.cases and run.cases[1])
  end
  local c = caseFor(run, withRaids(Sim.filterKey(filters)))
  if c then return c end
  local ref = run.cases and run.cases[1] and run.cases[1].filters
  return ref and ref[1] and caseFor(run, withRaids(ref[1])) or nil
end

-- The run as the ticked filters read it: in a case with its own rows (the raid case's slots, prepped-sim#51: raced
-- against that case's best set), a view of the run whose slots are the case's, so Sim.row, Sim.versus, Sim.score and
-- Sim.perPoint measure against the set the case wears; everything else (cases, dps, estimated, enchants) is the run's.
-- The run itself otherwise: the reference, a case without rows, or a file from before #51 (raid items then fall back
-- to weights against the raid case's best, as before). One view per case, so its row index is built once.
local views = setmetatable({}, { __mode = "k" })
function Sim.caseRun(run, filters)
  if type(run) ~= "table" then return nil end
  local case = Sim.case(run, filters)
  if not (case and type(case.slots) == "table" and next(case.slots)) then return run end
  local v = views[case]
  if not (v and v.slots == case.slots and getmetatable(v).__index == run) then
    v = setmetatable({ slots = case.slots }, { __index = run })
    views[case] = v
  end
  return v
end

-- How far a near tie can be behind the best set: this share of the best set's figure, for every role (owner,
-- 2026-12-07: 0.5% shared; about 4.8 DPS on cat, 7 TMI on bear). prepped-sim's step 5b keeps near lists within the
-- same share (its search.NearShare); data carrying a wider one is cut here.
Sim.NEAR_SHARE = 0.005

-- A run's near-tie window in its unit: NEAR_SHARE of its best set's figure; 0 without a run.
function Sim.nearWindow(run)
  local best = run and Sim.best(run)
  return type(best) == "number" and Sim.NEAR_SHARE * math.abs(best) or 0
end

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

-- The near tie in force for a case (its near list: { diff, swap }, within its run's near window of its best set,
-- Sim.nearWindow), given what you wear ({ [inv] = id }): like a tie, a near tie goes to the
-- gear you wear. The alternative whose swap you wear in full, the highest diff among several; nil when none applies.
-- hidden(id) (optional): an item the filters hide, such as an unticked raid's loot in the raid case; a swap holding
-- one never applies.
local function anyHidden(swap, hidden)
  if not hidden then return false end
  for _, id in pairs(swap) do if id ~= 0 and hidden(id) then return true end end
  return false
end

function Sim.near(case, worn, run, hidden)
  local pick
  local window = Sim.nearWindow(run)
  for _, alt in ipairs(case and case.near or {}) do
    local d = alt.diff
    if type(d) == "number" and d <= 0 and d >= -window and type(alt.swap) == "table" and wearsAll(alt.swap, worn or {})
      and not anyHidden(alt.swap, hidden) and (not pick or d > pick.diff) then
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
-- less its slot's best item's (the row at 0). pointsOf(inv, id): an item's weight points, or nil. A main hand row is
-- a whole weapon setup (its off hand in the 4th field, none for a two-hander), raced against the best set's setup, so
-- its points are the setup's: setupOf(main, off) when given (off nil: no off hand), else the main hand's points plus
-- the off hand's. nil when nothing can be measured.
function Sim.perPoint(run, pointsOf, setupOf)
  setupOf = setupOf or function(main, off)
    local m = pointsOf(16, main)
    if off == nil then return m end
    local o = pointsOf(17, off)
    return m and o and m + o or nil
  end
  local function pts(inv, row)
    if inv == 16 then return setupOf(row[1], row[4]) end
    return pointsOf(inv, row[1])
  end
  local sxy, sxx = 0, 0
  for inv, list in pairs(run.slots or {}) do
    local base
    for _, row in ipairs(list) do if row[2] == 0 then base = pts(inv, row); if base then break end end end
    if base then
      for _, row in ipairs(list) do
        local p = pts(inv, row)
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

-- What an estimate is measured from in a tank's or healer's run, whose rows rank whole items: per slot, its raced items
-- as { points, delta (0 for a tie) }. weigh(id): weight points, nil for an unknown item. Not the hands (a two-hander's
-- points and a one-hander's don't compare), and nil for a DPS run (Sim.estimates).
function Sim.anchors(run, weigh)
  if not (run and (run.role == "tank" or run.role == "healer")) then return nil end
  local out = {}
  for inv, rows in pairs(run.slots or {}) do
    if inv ~= 16 and inv ~= 17 then
      out[inv] = {}
      for _, r in ipairs(rows) do
        local p = weigh(r[1])
        if p then table.insert(out[inv], { points = p, delta = r[3] and 0 or r[2] }) end
      end
    end
  end
  return out
end

-- What an estimate is measured from in a DPS run: per armor or jewelry slot, { base, rows }. The best set's item can be
-- worth more than its points (it completes a set, or carries a proc), so the slot's plain rows say what points are worth
-- there: an item's difference from the best set is base + its points x perPoint, base the average over those rows (nil
-- under MIN_PLAIN of them: measured from the best item, as before). rows: every raced item, for held below.
-- weigh(id): weight points; stats(id): its stats, nil for an unknown item; plain(id): its worth is its stats alone (no
-- simmed or hand-set effect, no set). nil for a tank's or healer's run (Sim.anchors).
local MIN_PLAIN = 3
function Sim.estimates(run, perPoint, weigh, stats, plain)
  if not (run and perPoint) or run.role == "tank" or run.role == "healer" then return nil end
  local out = { weigh = weigh, stats = stats }
  for inv, rows in pairs(run.slots or {}) do
    if inv < 16 and inv ~= 13 then
      local e, sum, n = { rows = {} }, 0, 0
      for _, r in ipairs(rows) do
        local p, st = weigh(r[1]), stats(r[1])
        if p and st then
          e.rows[#e.rows + 1] = { id = r[1], points = p, stats = st }
          if plain(r[1]) then sum, n = sum + (r[3] and 0 or r[2]) - p * perPoint, n + 1 end
        end
      end
      if n >= MIN_PLAIN then e.base = sum / n end
      out[inv] = e
    end
  end
  return out
end

-- The lowest of the raced items an unraced one beats in no stat, each as Sim.versus puts it against the target's row b:
-- the item can't be worth more. nil without one, or when item.points aren't its stats' on file (another suffix roll).
local function held(sim, e, inv, item, b)
  local mine = sim.estimates.stats(item.id)
  local own = mine and next(mine) and sim.estimates.weigh(item.id)
  if not own or math.abs(own - item.points) > 1e-6 then return nil end
  local low
  for _, r in ipairs(e.rows) do
    if r.points >= item.points then
      local under = true
      for k, v in pairs(mine) do
        if type(v) == "number" and v > (r.stats[k] or 0) then under = false; break end
      end
      if under then
        local a = Sim.row(sim.run, inv, r.id)
        local d = a.tie and (b.delta == 0 or b.tie) and 0 or a.delta - b.delta
        if not low or d < low then low = d end
      end
    end
  end
  return low
end

-- An unraced item's estimated difference from the best set: the lowest its weight points give it from any raced item
-- that has at least as many. Measured from the best item alone, the weights can miss how far the sim put the others
-- behind it, and an item with fewer stats than a raced one read as an upgrade over it (Drakefire Amulet over Horn of
-- Ve'han). nil without anchors, or with no raced item above it.
local function anchored(sim, inv, points)
  local low
  for _, a in ipairs(sim.anchors and sim.anchors[LIST[inv] or inv] or {}) do
    if a.points >= points then
      local d = a.delta + (points - a.points) * sim.perPoint
      if not low or d < low then low = d end
    end
  end
  return low
end

-- item against target in slot inv (each { id, points }): { diff (DPS), tie, estimated }. Both ranked: the
-- difference of their rows, ≈ when the item's row is and the target is a best-set item (its row at 0 or ≈).
-- Otherwise estimated: the weight points' difference at sim.perPoint DPS each. nil when it can't be told.
-- With a near tie in force (sim.near: Sim.near's alternative, sim.best: the case's best set), its swapped-in
-- items and the best set's items they replaced are all ≈ BiS: against each other (or themselves) each reads its
-- own DPS against the best set (the alternative's diff, 0); other items measure against them as such ≈ rows.
function Sim.versus(sim, inv, item, target)
  -- A tank's item whose set falls under the threat floor: flagged, never ranked or estimated.
  if Sim.belowFloor(sim.run, item.id) then return { belowFloor = true } end
  local na, nb = nearRow(sim, inv, item.id), nearRow(sim, inv, target.id)
  -- The near tie's item and the one it replaced: each ≈ BiS at its own DPS against the best set.
  if na and nb then return { diff = na.delta, tie = true } end
  if item.id == target.id then return { diff = 0 } end
  local a, b = na or Sim.row(sim.run, inv, item.id), nb or Sim.row(sim.run, inv, target.id)
  if a and b then
    return { diff = a.delta - b.delta, tie = (a.tie and (b.delta == 0 or b.tie)) or nil }
  end
  if not (sim.perPoint and item.points and target.points) then return nil end
  local diff = (item.points - target.points) * sim.perPoint
  if b and not a then
    local low = anchored(sim, inv, item.points)
    if low then diff = math.min(diff, low - (b.tie and 0 or b.delta)) end
    local e = sim.estimates and sim.estimates[LIST[inv] or inv]
    if e then
      if e.base then diff = e.base + item.points * sim.perPoint - (b.tie and 0 or b.delta) end
      local top = held(sim, e, inv, item, b)
      if top and top <= 0 and diff >= top then return { diff = top, estimated = true, capped = true } end
    end
  end
  -- An item the sim didn't race never reads better than one it did (issue: SimGear's weights moved on from the ones
  -- the run chose its candidates by, and an unraced trinket's estimate sorted above the sim's BiS), nor as good as one
  -- the weights see nothing in (#251: a relic). capped: it was.
  if b and not a and (diff > 0 or (diff == 0 and target.points <= 0)) then return { diff = 0, estimated = true, capped = true } end
  return { diff = diff, estimated = true }
end

-- Whether a tank run left the item out for falling under its threat floor (its belowFloor list).
function Sim.belowFloor(run, id)
  return type(run) == "table" and type(run.belowFloor) == "table" and id ~= nil and run.belowFloor[id] == true
end

-- A difference in DPS: "-12 DPS", "-0.6 DPS", "+6 DPS".
function Sim.dpsText(diff) return signed(diff, "DPS") end

-- A difference in the run's unit: "-12 DPS", "-4.2 HPS".
function Sim.diffText(diff, run) return signed(diff, Sim.metric(run).unit) end

-- What an upgrade gains over the worn item, for the tooltip: "+3% DPS" (a share of best), "+2.5 HPS", a tank's
-- "2% less damage taken".
function Sim.gainText(gain, best, run)
  local m = Sim.metric(run)
  if m.gainWords then return (Sim.text(gain, best):gsub("^%+", "")) .. " " .. m.gainWords end
  if m.relative then return Sim.text(gain, best) .. " " .. m.unit end
  return signed(gain, m.unit)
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

-- An enchant's gain as the Enchants rows word it: "+6.2 DPS", "≈ 0 DPS" for a tie, "~+6 DPS" (whole) estimated; in
-- the run's unit. A share metric's (a tank's) as a share of the best set's figure, like its cells: "+1.6%", "≈ 0%",
-- "~+3%" (TMI taken off). run: whose metric (none: DPS).
function Sim.enchantText(gain, tie, estimated, run)
  local m = Sim.metric(run)
  if m.share then
    if tie then return "≈ 0%" end
    local x = gain / Sim.best(run) * 100
    return estimated and ("~" .. pct(whole(x))) or pct(x)
  end
  local unit = m.unit
  if tie then return "≈ 0 " .. unit end
  if estimated then
    local whole = math.floor(math.abs(gain) + 0.5) * (gain < 0 and -1 or 1)
    return "~" .. signed(whole, unit)
  end
  return signed(gain, unit)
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
    if o.gain then o.text = Sim.enchantText(o.gain, o.tie, o.estimated, run) end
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

-- The options that tie target (Sim.enchantTarget's): simmed ones whose gap to it would read "+0.0%" of the run's
-- figure (under minGain of it, Readiness.MIN_GAIN), target included, a Nexus Crystal enchant skipped when skipNexus
-- (owner 2026-12-20). A rerun's noise can reorder these, so the to-do names them all. Returns { [id] = true } and
-- their names, sorted; nil when target ties nothing.
function Sim.enchantTies(options, target, run, skipNexus, minGain)
  local best = Sim.best(run)
  if not (target and best and best > 0) then return nil end
  local ids, names = {}, {}
  for _, o in ipairs(options or {}) do
    if not o.estimated and o.gain and not (skipNexus and o.nexus) and (target.gain - o.gain) / best < minGain then
      ids[o.id] = true
      names[#names + 1] = o.name
    end
  end
  if #names < 2 then return nil end
  table.sort(names)
  return ids, names
end

-- "A or B", "A, B or C".
function Sim.orList(names)
  if #names < 2 then return names[1] end
  return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
end

-- BiS from the sim: best (a case's best set, { [inv] = id }) with picks ({ [inv] = id }) over it, as Bis.pick's
-- locked items. items: { [id] = { slot } }. hidden(id): true for an item the player's filters hide (the reference
-- case stands in for a filter combination no case lists), left for the weights to fill. Returns locked and fromSim
-- ({ [inv] = true }: the sim's slots). unique ({ [id] = group }: unique-equipped groups): the sim's items that would
-- make two of a group are left out too (a best set from before prepped-sim knew the groups can hold two Watchers
-- signets, issue #83), all of them when only the sim holds the group, so weights fill those slots with one.
function Sim.locked(best, picks, items, hidden, unique)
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
  if unique then
    local held, count = {}, {} -- per group: held by a pick; locked items in it
    for inv, id in pairs(locked) do
      local g = unique[id]
      if g then
        count[g] = (count[g] or 0) + 1
        if not fromSim[inv] then held[g] = true end
      end
    end
    for inv, id in pairs(locked) do
      local g = unique[id]
      if g and fromSim[inv] and (held[g] or count[g] > 1) then locked[inv], fromSim[inv] = nil, nil end
    end
  end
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

-- The slot whose rows rank an item (rings 11, trinkets 13, a two-hander the main hand), or nil.
function Sim.slotOf(item) return item and SLOT[item.slot] end

-- Bis.pick's opts.score from the sim: function(id, item, offHand) -> the best set's DPS (a healer's HPS) plus the item's difference
-- from best's item in its slot (Sim.versus; a tie counts as 0), twice the DPS for a two-hander (it fills both
-- hands, so it weighs against a main hand plus an off hand). An off hand beside a best two-hander, or any item
-- for a slot the case leaves empty, is estimated against an empty slot. 0 when it can't be told. weigh(id, item, offHand):
-- weight points (item may be nil), for items the sim didn't rank.
-- How far under a raced item a capped estimate scores (DPS): below the run's 0.1 rounding, so it changes no text.
local CAPPED_BELOW = 0.01

function Sim.score(sim, best, weigh)
  local dps = Sim.best(sim.run)
  return function(id, item, offHand)
    local inv = offHand and 17 or SLOT[item.slot]
    if not inv then return 0 end
    local tid, target = best[inv], nil
    -- A ring or trinket the sim ranked, where this slot's best is one it didn't (a raid drop off the reference set):
    -- against the pair's other best if that one is ranked, as the tooltip's arrow measures it, so ranked items keep
    -- the sim's order and aren't sorted by weights against the unranked one.
    local p = PARTNER[inv]
    if p and best[p] and not Sim.row(sim.run, inv, tid) and Sim.row(sim.run, inv, id) and Sim.row(sim.run, inv, best[p]) then
      tid = best[p]
    end
    if tid then target = { id = tid, points = weigh(tid, nil, inv == 17) }
    else target = { points = 0 } end -- an off hand beside a two-hander, or a slot the case leaves empty
    local v = Sim.versus(sim, inv, { id = id, points = weigh(id, item, offHand) }, target)
    if not v or v.belowFloor then return 0 end
    local base = (not offHand and item.slot == "INVTYPE_2HWEAPON") and 2 * dps or dps
    -- A capped estimate sits just under the raced items it ties, so the sim's own ranking comes first.
    return base + (v.tie and 0 or v.diff) - (v.capped and CAPPED_BELOW or 0)
  end
end

-- Where the rankings come from, for the slot panel's header and About. setAsideBy: the weights' name when the
-- player chose Custom over the sim. side: the player's faction; a run ranked for the other one (its
-- faction, the reference profile's) says its side's own items fall back to weights (Bis.hiddenBy's "unavailable").
-- missing: "aoe" when an AoE setup found no AoE run to read (#88), "raid" when a raid is ticked and the run has no
-- raid case (Sim.case: data from before them), so it says why it's on weights.
local MISSING = { aoe = " (no AoE sim yet)" }
function Sim.provenance(run, setAsideBy, side, missing)
  if setAsideBy then return "Rankings: estimated from " .. setAsideBy .. " weights (sim set aside)" end
  if not run and missing == "raid" then return "Rankings: weights (no raid sim yet)" end
  if not run then return "Rankings: estimated from weights" .. (MISSING[missing] or "") end
  local m = Sim.metric(run)
  local s = "Rankings: wowsims/forever " .. tostring(run.upstream) .. ", run " .. tostring(run.run) .. ", "
    .. tostring(run.tier) .. ", " .. (m.provenance and m.provenance(run) or tostring(run.encounter))
  if side and run.faction and run.faction ~= side then
    s = s .. ". Ranked for " .. run.faction .. ": " .. run.faction .. "-only items fall back to weights"
  end
  return s
end

-- The slot panel header's short provenance, one line that fits the panel (owner 2026-12-08): the engine, the run's
-- date and tier. The legend's hover and About have the full line (Sim.provenance).
function Sim.provenanceShort(run, setAsideBy, missing)
  if setAsideBy or not run then return Sim.provenance(run, setAsideBy, nil, missing) end
  return "wowsims " .. tostring(run.upstream) .. " · " .. tostring(run.run) .. " · " .. tostring(run.tier)
end
