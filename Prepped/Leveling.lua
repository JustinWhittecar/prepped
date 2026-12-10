-- Below 60 (#73): Prepped's level-60 BiS as the target to collect while levelling. When a target comes into
-- reach, how it's worded on tooltips, the slot panel and the loot alert, and the tracker's target list.
-- Pure: Core hands in the BiS, where you have each item and your level.
local _, ns = ...
local Leveling = {}
ns.Leveling = Leveling

Leveling.MAX = 60  -- readiness scoring, the buff bar, bag arrows and Equip best start here
Leveling.BAND = 50 -- the tracker lists pre-raid targets from here
Leveling.EQUIP_BEST = "equip best: from level 60. For leveling gear, SimGear's Gear tab picks for your level."

-- "quiet" below 50 (tracker header only), "preraid" at 50-59, "raid" at 60.
function Leveling.band(level)
  level = level or 0
  if level >= Leveling.MAX then return "raid" end
  if level >= Leveling.BAND then return "preraid" end
  return "quiet"
end

local function sources(item) return type(item.sources) == "table" and item.sources or {} end
local function forFaction(src, faction) return not (faction and src.faction and src.faction ~= faction) end

-- The level of the quest that gives an item (the lowest of your faction's), or nil. A quest's level, not its
-- minimum level: the data has no minimum.
function Leveling.questLevel(item, faction)
  local best
  for _, src in ipairs(sources(item)) do
    if src.type == "quest" and type(src.level) == "number" and forFaction(src, faction) then
      best = best and math.min(best, src.level) or src.level
    end
  end
  return best
end

-- The level from which you can use an item: its req; a quest reward (req 0: the item has no level, its quest
-- does) the quest's level; 0 for an item with neither.
function Leveling.reach(item, faction)
  local req = item.req or 0
  if req > 0 then return req end
  return Leveling.questLevel(item, faction) or 0
end

-- "usable now", "usable at 58", or "from a level-60 quest" for a quest reward.
function Leveling.usable(item, level, faction)
  local reach = Leveling.reach(item, faction)
  if reach <= (level or 0) then return "usable now" end
  if (item.req or 0) > 0 then return "usable at " .. item.req end
  return "from a level-" .. reach .. " quest"
end

-- A target's tooltip line below 60: "Prepped (Cat): pre-raid BiS · usable at 58".
function Leveling.tooltipLine(label, item, level, faction)
  return "Prepped (" .. label .. "): pre-raid BiS · " .. Leveling.usable(item, level, faction)
end

-- The slot panel's status cell: where you have it (place: Core.itemPlace's), else when you can use it.
local OWNED = { worn = "✓ worn", bags = "✓ bags", bank = "✓ bank" }
function Leveling.status(place, item, level, faction)
  if OWNED[place] then return OWNED[place] end
  local reach = Leveling.reach(item, faction)
  if reach <= (level or 0) then return "now" end
  if (item.req or 0) > 0 then return "Lv" .. item.req end
  return "quest Lv" .. reach
end

-- Where to get it, short, for a tracker line: a drop's or vendor's zone, a craft's profession (or the Auction
-- House when it can be traded), a quest's name. nil when nothing says.
function Leveling.where(item, faction, tradable)
  for _, src in ipairs(sources(item)) do
    if forFaction(src, faction) then
      if src.text then return src.text end
      if src.type == "crafted" and src.name then return tostring(src.name) .. (tradable and " or Auction House" or "") end
      if src.type == "quest" and src.name then return "Quest: " .. src.name end
      if src.type == "world" then return "World drop" end
      if src.zone then return src.zone end
      if src.name then return src.name end
    end
  end
end

-- The tracker's pre-raid plan. opts: bis (Bis.pick's result, { [inv] = { id, item } }), level, faction,
-- place(id) (Core.itemPlace), gains ({ [id] = share of readiness at 60 }, for the order), tradable(id).
-- Returns { owned, total, now = { { id, name, where } } (missing targets usable now, biggest gain first),
-- later = { count, min, max } (missing targets not usable yet, by reach level) }.
function Leveling.plan(opts)
  local level, faction, gains = opts.level or 0, opts.faction, opts.gains or {}
  local out = { owned = 0, total = 0, now = {}, later = { count = 0 } }
  local invs = {}
  for inv, b in pairs(opts.bis or {}) do if type(inv) == "number" and b and b.item then invs[#invs + 1] = inv end end
  table.sort(invs)
  local listed = {}
  for _, inv in ipairs(invs) do
    local b = opts.bis[inv]
    out.total = out.total + 1
    if opts.place and opts.place(b.id) then
      out.owned = out.owned + 1
    else
      local reach = Leveling.reach(b.item, faction)
      if reach <= level then
        if not listed[b.id] then
          listed[b.id] = true
          local tradable = opts.tradable and opts.tradable(b.id)
          out.now[#out.now + 1] = { id = b.id, name = b.item.name or ("item " .. b.id), inv = inv,
            where = Leveling.where(b.item, faction, tradable), gain = gains[b.id] or 0 }
        end
      else
        local l = out.later
        l.count = l.count + 1
        l.min = l.min and math.min(l.min, reach) or reach
        l.max = l.max and math.max(l.max, reach) or reach
      end
    end
  end
  table.sort(out.now, function(a, b)
    if a.gain ~= b.gain then return a.gain > b.gain end
    return a.name < b.name
  end)
  return out
end

-- "+6 more at 56-60", or nil with none.
function Leveling.moreText(later)
  if not later or (later.count or 0) == 0 then return nil end
  local at = later.min == later.max and tostring(later.min) or (later.min .. "-" .. later.max)
  return "+" .. later.count .. " more at " .. at
end

-- The loot alert below 60: "keep" wording, no %. labels: the specs it's a target for, active first. nil without any.
function Leveling.lootMessage(link, labels, item, level, how, faction)
  if not labels or #labels == 0 then return nil end
  local usable = Leveling.usable(item, level, faction)
  local s = link .. (how == "roll" and " up for roll" or " dropped") .. ": pre-raid BiS for " .. table.concat(labels, ", ")
  if usable ~= "usable now" then s = s .. " (" .. usable .. ")" end
  if how ~= "roll" then s = s .. ", keep it" end
  return s
end

-- The one chat line on reaching 60 (after Core.print's "Prepped: ").
function Leveling.dingText(prep)
  if not prep then return "level 60. Readiness scoring is on." end
  return "level 60. Readiness scoring is on: Prep " .. math.floor(prep * 100 + 0.5) .. "%."
end

return Leveling
