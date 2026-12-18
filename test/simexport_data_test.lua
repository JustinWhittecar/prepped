-- tools/sim_export.lua on real class data (#78): every stat on every item has an upstream rule, and the export runs for
-- every spec. The data is what the other tests read: live SimGear, or Prepped's backup with PREPPED_TEST_DATA=backup, so
-- a SimGear release (or a backup rebuilt from it) with a stat simexport_lib doesn't know fails here, not in prepped-sim.
local T = dofile("test/lib.lua")
local X = dofile("tools/simexport_lib.lua")
local ns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Classes.lua", "vendor/SimGear/Spec.lua")
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }

-- 1. Every item's stats convert. Counted, so an empty or misread data set can't pass by checking nothing.
for _, class in ipairs(CLASSES) do
  local data = T.simgearGlobal(class)[class:upper()]
  local n, bad = 0, {}
  for id, item in pairs(data.items.items) do
    n = n + 1
    local ok, err = pcall(X.stats, item.stats or {})
    if not ok then
      local stat = tostring(err):match("no upstream rule for stat (%S+)") or tostring(err)
      bad[stat] = bad[stat] or id
    end
  end
  local list = {}
  for stat, id in pairs(bad) do list[#list + 1] = stat .. " (item " .. id .. ")" end
  table.sort(list)
  T.eq(class .. ": items read (" .. T.DATA .. ")", n > 1000, true)
  T.eq(class .. ": stats without an upstream rule", table.concat(list, ", "), "")
end

-- 2. The export itself, every spec, as prepped-sim runs it: exits 0 and writes candidates.
local tmp = os.tmpname()
for _, class in ipairs(CLASSES) do
  for _, spec in ipairs(ns.Spec.specsOf(class:upper())) do
    local status = os.execute(string.format("luajit tools/sim_export.lua %s %s >/dev/null 2>%s", class, spec, tmp))
    local f = io.open(tmp)
    local log = f and f:read("*a") or ""
    if f then f:close() end
    local cands = tonumber(log:match("(%d+) candidates from"))
    T.eq(class .. " " .. spec .. ": sim_export exits 0", status == 0 or status == true, true)
    if not (status == 0 or status == true) then print(log) end
    T.eq(class .. " " .. spec .. ": sim_export writes candidates", (cands or 0) > 100, true)
  end
end

-- 3. The raids mode (prepped-sim's raid case, owner 2026-12-10): every raid ticked, so their drops are candidates, each
-- tagged `raid`; the default mode keeps them out. prepped-sim's run.yml finds the mode by the literal "raids" in the file.
local function export(mode)
  local out = os.tmpname()
  local status = os.execute(string.format("luajit tools/sim_export.lua Druid FERAL_CAT %s >%s 2>%s", mode, out, tmp))
  local f = io.open(out)
  local json = f and f:read("*a") or ""
  if f then f:close() end
  os.remove(out)
  local _, n = json:gsub('"raid":"', "")
  return status == 0 or status == true, json, n
end
local okDefault, _, nDefault = export("")
T.eq("default export: exits 0", okDefault, true)
T.eq("default export: no raid loot", nDefault, 0)
local okRaids, json, nRaids = export("raids")
T.eq("raids export: exits 0", okRaids, true)
T.eq("raids export: raid loot in it", nRaids > 10, true)
T.eq("raids export: every raid", json:find('"raid":"hyjal"') ~= nil and json:find('"raid":"onyxia"') ~= nil
  and json:find('"raid":"barrow"') ~= nil, true)
T.eq("raids export: the hammer", json:find('"id":280206,') ~= nil, true)
T.eq("raids export: a Tier 1 token piece", json:find('"id":280977,') ~= nil, true) -- Grovekeeper Cover
T.eq("raids export: a Tier 1 craft", json:find('"id":273888,') ~= nil, true) -- Grovekeeper Kilt
T.eq("raids export: its set", json:find('"id":273888,[^\n]*"setID":2115') ~= nil, true)
T.eq("raids export: a JSON list", json:match("^%[\n") ~= nil and json:match("\n%]\n$") ~= nil, true)
local src = io.open("tools/sim_export.lua"):read("*a")
T.eq("run.yml's guard finds the mode", src:find('"raids"', 1, true) ~= nil, true)
os.remove(tmp)
T.done()
