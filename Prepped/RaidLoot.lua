-- Raid loot (owner 2026-12-10): the gear Forever's raids drop (data/RaidLoot.lua), added to a class's items. Each raid
-- is its own filter, ticked to count its drops toward BiS (Bis.hiddenBy); unticked, they're hidden like any filtered
-- item. This module is pure.
local _, ns = ...
local RaidLoot = {}
ns.RaidLoot = RaidLoot

-- Whether the class (its token) can equip a record: its class list, if it has one, and SimGear's armor and weapon
-- rules (Classes.barredType: the filter SimGear's own class data is cut by).
function RaidLoot.usable(r, token)
  if r.classes and not r.classes[token] then return false end
  return ns.Classes.barredType(token, { classID = r.classID, subclassID = r.subclassID, equipLoc = r.slot }) == nil
end

-- Whether a craft takes a raid reagent ({ [itemID] = why }: data/Excluded.lua's RaidReagents).
local function raidCraft(src, reagents)
  for _, r in ipairs(src.type == "crafted" and type(src.reagents) == "table" and src.reagents or {}) do
    if type(r) == "table" and reagents and reagents[r[1]] then return true end
  end
  return false
end

-- Whether every one of an item's sources is in a raid, or a craft from a raid reagent (Tier 1's crafted pieces, #201);
-- none at all counts too: SimGear knows no other way to get it.
local function raidOnly(item, reagents)
  for _, src in ipairs(type(item.sources) == "table" and item.sources or {}) do
    if src.instance ~= "raid" and not raidCraft(src, reagents) then return false end
  end
  return true
end

-- items with the raid loot the class can use (records: data/RaidLoot.lua's), each carrying its raid (the filter that
-- counts it). An item SimGear already has keeps its record and gains the raid and Prepped's boss sources after its
-- own (Prepped's replaces SimGear's unconfirmed one for the same boss); one SimGear also has from outside a raid (a vendor, a quest) isn't raid loot to the filters, so it stays
-- counted whatever they say. A craft from a raid reagent (reagents: data/Excluded.lua's RaidReagents) is raid loot.
-- A record marked ownStats takes its own stats over SimGear's (Tier 1's crafted pieces: SimGear lists armor alone);
-- a record's setID (Tier 1: SimGear has no such set) is kept. A record marked turnIn (the Head of Onyxia's rewards, Quel'Serrar)
-- is raid loot though SimGear's source is a quest, and its source, the item turned in and its boss, replaces that quest.
-- A new table, since SimGear's are shared; items itself when nothing changes.
function RaidLoot.withLoot(items, records, token, reagents)
  local changed
  for id, r in pairs(records or {}) do
    local have = items[id]
    if have or RaidLoot.usable(r, token) then
      local copy = {}
      for k, v in pairs(have or r) do copy[k] = v end
      if have then
        local sources = {}
        for _, src in ipairs(type(have.sources) == "table" and have.sources or {}) do sources[#sources + 1] = src end
        local seen = {}
        for i, src in ipairs(sources) do seen[tostring(src.name) .. "|" .. tostring(src.zone)] = i end
        for _, src in ipairs(r.sources or {}) do
          local at = seen[tostring(src.name) .. "|" .. tostring(src.zone)]
          if not at then
            sources[#sources + 1] = src
          elseif sources[at].origin == "lead" or sources[at].unconfirmed then
            sources[at] = src  -- SimGear 0.24's unconfirmed Onyxia for Tier 1 helms: Prepped's confirmed token source
          end
        end
        copy.sources = sources
        copy.raid = raidOnly(have, reagents) and r.raid or nil
        copy.setID = copy.setID or r.setID
        if r.ownStats then copy.stats = r.stats end
        if r.turnIn then copy.raid, copy.sources = r.raid, r.sources end
      end
      changed = changed or {}
      changed[id] = copy
    end
  end
  if not changed then return items end
  local out = {}
  for id, item in pairs(items) do out[id] = item end
  for id, item in pairs(changed) do out[id] = item end
  return out
end
