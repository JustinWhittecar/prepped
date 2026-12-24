-- Sim rankings ship as one file per spec (owner, 2026-12-07): data/SimRankings.lua makes the table, then each DPS
-- spec's data/sim/<SPEC>.lua (prepped-sim's emit, or a stub until its first run) adds its own spec. A prepped-sim run
-- replaces only its spec's file, so the toc lists every one up front and loads them after the index.
local T = dofile("test/lib.lua")

-- Every DPS spec prepped-sim maps (its profile/specmap.json, milestone 2), by Prepped spec key. Priest SMITE has no
-- upstream build; tanks wait for milestone 4.
local DPS = { "BALANCE", "FERAL_CAT", "BEAST_MASTERY", "MARKSMANSHIP", "SURVIVAL", "SURVIVAL_MELEE", "ARCANE", "FIRE",
  "FROST", "RETRIBUTION", "SHADOW", "ASSASSINATION", "COMBAT", "SUBTLETY", "ELEMENTAL", "ENHANCEMENT", "AFFLICTION",
  "DEMONOLOGY", "DESTRUCTION", "ARMS", "FURY" }
-- The healer specs prepped-sim sims (its heal/specmap.json, milestone 5): Priest, Holy Paladin (owner 2026-12-14), filed
-- as PALADIN_HOLY since HOLY is the Priest's, and Restoration Shaman (prepped-sim #37), filed as SHAMAN_RESTORATION
-- since RESTORATION is the Druid's too. Their runs name their class.
local HEALERS = { "HOLY", "DISCIPLINE", "PALADIN_HOLY", "SHAMAN_RESTORATION" }
for _, spec in ipairs(HEALERS) do DPS[#DPS + 1] = spec end
-- The tank specs prepped-sim ranks (its tank/specs.json, milestone 4): every tank (owner, 2026-12-10). Warrior and
-- Paladin share the PROTECTION spec key, so their files are <CLASS>_PROTECTION (prepped-sim #39).
local TANKS = { "FERAL_BEAR", "WARRIOR_PROTECTION", "PALADIN_PROTECTION" }
for _, spec in ipairs(TANKS) do DPS[#DPS + 1] = spec end

local listed, order, index = {}, {}, nil
for l in io.lines("Prepped/Prepped.toc") do
  local file = l:gsub("\\", "/"):gsub("%s+$", "")
  if file == "data/SimRankings.lua" then index = #order + 1 end
  local spec = file:match("^data/sim/([%w_]+)%.lua$")
  if spec then
    listed[spec] = true
    order[#order + 1] = spec
    T.eq(spec .. " loads after the index", index ~= nil, true)
  elseif not l:match("^#") and l:match("%.lua") then
    order[#order + 1] = file
  end
end
T.eq("the toc loads the index", index ~= nil, true)
for _, spec in ipairs(DPS) do T.eq(spec .. " listed in the toc", listed[spec], true) end
local n = 0
for _ in pairs(listed) do n = n + 1 end
T.eq("the toc lists only the DPS, healer and tank specs' files", n, #DPS)
T.eq("no bare PROTECTION file (two classes share the key)", listed.PROTECTION, nil)

-- Every file on disk is listed (an unlisted one would never load in the game), and each adds only its own spec.
local p = io.popen("ls Prepped/data/sim")
for name in p:lines() do
  local spec = name:match("^([%w_]+)%.lua$")
  T.eq(name .. " is listed in the toc", spec and listed[spec], true)
end
p:close()

local ns = {}
assert(loadfile("Prepped/data/SimRankings.lua"))("Prepped", ns)
T.eq("the index makes an empty table", next(ns.SimRankings), nil)
for _, spec in ipairs(DPS) do
  local before = {}
  for k, v in pairs(ns.SimRankings) do before[k] = v end
  assert(loadfile("Prepped/data/sim/" .. spec .. ".lua"))("Prepped", ns)
  for k, v in pairs(ns.SimRankings) do
    if k ~= spec then T.eq(spec .. ".lua leaves " .. k .. " alone", v, before[k]) end
  end
end
-- Cat's run, whichever upstream tag the last weekly rerun used.
local cat = ns.SimRankings.FERAL_CAT
local tag = cat and cat.preraid and cat.preraid.single and cat.preraid.single.upstream
T.eq("cat's run is there", tag ~= nil and tag:find("^v%d+%.%d+%.%d+$") ~= nil, true)
T.eq("cat's best head", cat and cat.preraid.single.cases[1].best[1], 226792)

T.done()
