-- The options window's rules, apart from its frames (UI.lua builds those): the tabs, the Size labels, the
-- consumable picks' heading and closed summary, and which setup row the Custom weights panel follows. Pure.
local _, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Options = {}
ns.Options = Options

-- Tabs, in order. Each says whose settings it holds (the corner tag). The last tab used is saved
-- account-wide (PreppedDB.optionsTab); the first ever open is Gear.
Options.TABS = {
  { id = "gear", label = L["Gear"], scope = L["this character"] },
  { id = "consumables", label = L["Consumables"], scope = L["this character"] },
  { id = "display", label = L["Display"], scope = L["all characters"] },
}

function Options.isTab(id)
  for _, t in ipairs(Options.TABS) do if t.id == id then return true end end
  return false
end

function Options.tabOf(saved) return Options.isTab(saved) and saved or "gear" end

-- The tracker's scale (PreppedDB.scale), offered as sizes.
Options.SIZES = { 0.8, 0.9, 1, 1.1, 1.25, 1.5 }
function Options.sizeLabel(s) return math.floor(s * 100 + 0.5) .. "%" end

-- The buff bar setting (PreppedDB.buffBar) as the Display tab names its values.
Options.BUFF_BAR = { { "never", L["Off"] }, { "instances", L["Dungeons and raids"] }, { "always", L["Everywhere"] } }

-- "Picks for <setup>": profile as Core.profileFor gives it; specName: the spec's display name.
function Options.picksTitle(profile, specName)
  local who = profile and profile.setup and profile.setup.name or specName
  return who and (L["Picks for"] .. " " .. who) or L["Picks"]
end

local NOT_STAT = { flask = true, food = true, extra = true, weapon = true }

-- The closed picks group's summary: rows are the choices offered ({ key }), picks the profile's saved ones.
function Options.picksSummary(rows, picks)
  if #rows == 0 then return "" end
  local stats, mine = 0, 0
  for _, r in ipairs(rows) do
    if not NOT_STAT[r.key] then stats = stats + 1 end
    if picks and picks[r.key] ~= nil then mine = mine + 1 end
  end
  local s = stats .. " " .. (stats == 1 and L["stat"] or L["stats"]) .. " · "
  if mine == 0 then return s .. L["all Best for you"] end
  return s .. mine .. " " .. (mine == 1 and L["your pick"] or L["your picks"])
end

-- The first entry of a pick menu: what fills the row now, or the pick under another row that covers it.
function Options.bestLabel(filling, covered)
  if not filling then return L["Best for you"] end
  return (covered and (L["Covered by"] .. " ") or (L["Best:"] .. " ")) .. filling.name
end

-- The row the Custom weights panel edits. rows: { key, choice } per setup row (and the other gear row);
-- last: the key last set to Custom in the window; scored: the key scored now. nil: no row is on Custom.
function Options.customTarget(rows, last, scored)
  local byKey, first = {}, nil
  for _, r in ipairs(rows) do
    if r.choice == "custom" then
      byKey[r.key] = r
      first = first or r
    end
  end
  return (last and byKey[last]) or (scored and byKey[scored]) or first
end
