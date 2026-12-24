-- Why a BiS item might be a wrong pick, from its sources alone (tools/bis_audit.lua). Pure.
-- Sources are PreppedData's (wowsims/forever's, {type, origin, name, zone, instance, chance}) or Prepped's own ({kind, text}).
local A = {}

local RARE = 0.02 -- every known chance under 2%

local function pct(c)
  local p = c * 100
  return (p < 1 and string.format("%.1f", p) or string.format("%.0f", p)):gsub("%.0$", "") .. "%"
end

-- One source in a line: "boss Baron Rivendare (Stratholme) 11.1% [cmangos]".
function A.sourceText(s)
  if s.kind then return s.kind .. ": " .. tostring(s.text) end
  local out = (s.type or "?") .. (s.name and (" " .. s.name) or "")
  if s.zone then out = out .. " (" .. s.zone .. ")" end
  if s.chance then out = out .. " " .. string.format("%.1f%%", s.chance * 100) end
  if s.origin then out = out .. " [" .. s.origin .. "]" end
  return out
end

-- Reasons to look twice: { "rare: best chance 0.2%", ... }, empty when the sources look ordinary.
function A.flags(item)
  local srcs = type(item.sources) == "table" and item.sources or {}
  local out = {}
  if #srcs == 0 then return { "no source" } end
  local all = function(test) for _, s in ipairs(srcs) do if not test(s) then return false end end return true end
  -- Prepped's own sources (the tier 0.5 harvest, Pix Xizzix's stock, reputation) were found in game.
  if all(function(s) return s.kind end) then return out end
  -- Rare: only drops, chests or world drops, every one with a chance under RARE.
  local looted = all(function(s) return (s.type == "drop" or s.type == "boss" or s.type == "chest" or s.type == "world") and s.chance end)
  if looted then
    local best = 0
    for _, s in ipairs(srcs) do best = math.max(best, s.chance) end
    if best < RARE then out[#out + 1] = "rare: best chance " .. pct(best) end
  end
  if all(function(s) return s.type == "world" end) then out[#out + 1] = "world drop only" end
  -- wowsims/forever names a drop's zone but not whether it's an instance: nothing to tell from.
  if all(function(s) return s.type == "drop" and not s.instance and s.origin ~= "wowsims" end) then out[#out + 1] = "open-world mob only" end
  if all(function(s) return s.type == "quest" and s.origin == "cmangos" end) then
    out[#out + 1] = "quest only in cMaNGOS (not in Forever's client)"
  end
  if all(function(s) return s.origin == "seen" or s.origin == "lead" end) then out[#out + 1] = "community reports only" end
  return out
end

-- The runs an audit makes: { class, faction, known (smoke.lua's PREPPED_KNOWN) }, both sides or one. Warriors, Rogues and
-- Hunters train Dual Wield (674), and an Assassination rogue knows Mutilate (1329: daggers only). A Shaman has Dual Wield
-- from talents alone, so Enhancement is run again with it: only (the spec that run is for) and label (its name there).
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }
local KNOWN = { Hunter = "674", Rogue = "674,1329", Warrior = "674" }
function A.passes(faction)
  local out = {}
  for _, side in ipairs(faction and { faction } or { "Alliance", "Horde" }) do
    for _, class in ipairs(CLASSES) do out[#out + 1] = { class = class, faction = side, known = KNOWN[class] or "" } end
    out[#out + 1] = { class = "Shaman", faction = side, known = "674", only = "ENHANCEMENT", label = "ENHANCEMENT dual wield" }
  end
  return out
end

-- An item's pickers: who["WARRIOR PROTECTION"] = { Alliance = true }. By class, since PROTECTION, HOLY and RESTORATION
-- are two classes' specs each.
function A.addPick(who, token, spec, faction)
  local key = token .. " " .. spec
  who[key] = who[key] or {}
  who[key][faction] = true
end

-- The pickers in words, sorted; the side named where only one of the sides run picks the item.
function A.pickText(who, sides)
  local out = {}
  for key, on in pairs(who) do
    local n, side = 0, nil
    for s in pairs(on) do n, side = n + 1, s end
    out[#out + 1] = key .. (n < sides and (" (" .. side .. ")") or "")
  end
  table.sort(out)
  return table.concat(out, ", ")
end

return A
