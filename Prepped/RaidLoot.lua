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

-- Whether every one of an item's sources is in a raid (none at all counts too: SimGear knows no other way to get it).
local function raidOnly(item)
  for _, src in ipairs(type(item.sources) == "table" and item.sources or {}) do
    if src.instance ~= "raid" then return false end
  end
  return true
end

-- items with the raid loot the class can use (records: data/RaidLoot.lua's), each carrying its raid (the filter that
-- counts it). An item SimGear already has keeps its record and gains the raid and Prepped's boss sources after its
-- own; one SimGear also has from outside a raid (a vendor, a quest) isn't raid loot to the filters, so it stays
-- counted whatever they say. A new table, since SimGear's are shared; items itself when nothing changes.
function RaidLoot.withLoot(items, records, token)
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
        for _, src in ipairs(sources) do seen[tostring(src.name) .. "|" .. tostring(src.zone)] = true end
        for _, src in ipairs(r.sources or {}) do
          if not seen[src.name .. "|" .. src.zone] then sources[#sources + 1] = src end
        end
        copy.sources = sources
        copy.raid = raidOnly(have) and r.raid or nil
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
