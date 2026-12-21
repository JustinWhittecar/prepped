-- Phase 0 of #271: each spec's weights BiS on Prepped's snapshot (PreppedBackup_<Class>) against the same with its
-- items swapped for wowsims/forever's (db.json, through tools/build_items.py --lua-out), both scored with today's
-- SimGear weights (the snapshot's level-60 sets), so what changes is the data alone, not the weights. Report only.
--   python3 -I tools/build_items.py --report <db.json> --lua-out <dir> > /dev/null
--   luajit tools/compare_bis.lua <dir> [Class]
-- <dir> holds build_items.py's <Class>.lua files (PreppedDbItems). db.json is upstream's item database at the tag
-- prepped-sim pins: git -C <wowsims/forever> show v1.0.111:assets/database/db.json > db.json
-- Run from the repo root. Prints markdown: per spec, the slots whose BiS changes, the item that leaves and the one that
-- takes its place, and why (missing upstream, unavailable from db.json's sources, scores differently, new upstream...).
--
-- How BiS is taken: tools/smoke.lua's stubs (an Alliance level 60, PREPPED_TEST_DATA=backup), every filter off as
-- tools/bis_audit.lua does (raid loot hidden, nothing else), weights only: the sim rankings' case runs are set aside
-- (Sim.caseRun), their hit caps kept (Prepped caps hit wherever it scores by weights). Everything but the items stays
-- the snapshot's: extras (reps, sets, tradable), enchants, set bonus and effect sims, Prepped's own data.
-- An item that comes in with the same score as before came in because another slot's change let it: the item that
-- beat it left, or a set bonus or unique-equip rule now favours it.
-- Fails (exit 1) on a missing dir, a missing or empty class file, or a class that won't load.
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }

local function die(msg)
  io.stderr:write("compare_bis.lua: " .. msg .. "\n")
  os.exit(1)
end

-- The class's db.json items: { [id] = record }, or exit 1.
local function loadDb(dir, class)
  local path = dir .. "/" .. class .. ".lua"
  local chunk, err = loadfile(path)
  if not chunk then die("db items not found or unreadable: " .. path .. " (" .. tostring(err) .. ")") end
  local env = {}
  setfenv(chunk, env)()
  local items, n = env.PreppedDbItems, 0
  for _ in pairs(type(items) == "table" and items or {}) do n = n + 1 end
  if n == 0 then die(path .. " has no PreppedDbItems") end
  return items, path, n, env.PreppedDbLeftOut or {}
end

if arg[1] == "--class" then
  -- Child: one class, in its own process (one class's data at a time, as bis_audit runs).
  local class, dir = arg[2], arg[3]
  local dbItems, dbPath, dbCount, leftOut = loadDb(dir, class)
  local realPrint = print
  print = function() end
  arg = { [0] = "tools/smoke.lua", class, "-" }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print = realPrint
  if not ok then die(class .. ": " .. tostring(err)) end
  local ns = _G.PREPPED_NS
  local Core = ns.Core
  local token = select(2, UnitClass("player"))
  for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = false end
  ns.cdb.weights = {}
  ns.Sim.caseRun = function() return nil end -- weights only; hit caps stay

  local backup = _G.SimGearForeverData
  local copy = {}
  for k, v in pairs(backup[token]) do copy[k] = v end
  copy.items = { items = dbItems }
  local dbGlobal = { [token] = copy }
  local backupCount = 0
  for _ in pairs(backup[token].items.items) do backupCount = backupCount + 1 end

  local function use(global)
    _G.SimGearForeverData = global
    Core.resetItems()
    Core.changed(true)
  end
  -- Why each unavailable item is (Core.unavailableItems' rules, each named): { [id] = reason }.
  local SG = ns.SimGear
  local function unavailableWhy()
    local d, out = Core.data(), {}
    local raidLoot = ns.RaidLootData or {}
    local function mark(t, label, keepRaidLoot)
      for id in pairs(t or {}) do
        if not (keepRaidLoot and raidLoot[id]) then out[id] = out[id] or label end
      end
    end
    mark(ns.Lists.raidOnly, "cMaNGOS raid-only list", true)
    mark(ns.Excluded, "data/Excluded.lua")
    mark(d.wrongSide, "other side's")
    mark(SG.dropsOnlyFrom(d.items, ns.WorldBosses or {}), "world boss drop")
    mark(SG.dropsOnlyFrom(d.items, ns.AbyssalCouncil or {}), "Abyssal Council drop")
    mark(SG.cmangosQuestOnly(d.items), "quest only in cMaNGOS")
    mark(SG.questsOnly(d.items, ns.TradeIns.classicQuests(ns.TradeInData)), "classic tier 0.5 quest")
    mark(SG.raidOnly(d.items), "raid drop only", true)
    mark(SG.needsReagent(d.items, ns.RaidReagents or {}), "craft needs a raid reagent")
    return out
  end
  -- { [spec] = { [inv] = { id, name, points } } }, Core.data().items, unavailable items with why.
  local function bisAll()
    local out = {}
    for _, spec in ipairs(ns.Spec.specsOf(token)) do
      local r = Core.bisReport(spec)
      out[spec] = r and r.slots or {}
    end
    local un, why = {}, unavailableWhy()
    for id in pairs(Core.unavailableItems()) do un[id] = why[id] or "unavailable" end
    return out, Core.data().items, un
  end
  local function pointsOf(global, spec, ids)
    use(global)
    local r = Core.bisReport(spec, ids)
    return r and r.items or {}
  end

  use(backup)
  local before, items0, un0 = bisAll()
  use(dbGlobal)
  local after, items1, un1 = bisAll()

  local function srcText(item)
    local t = {}
    for _, s in ipairs(type(item) == "table" and type(item.sources) == "table" and item.sources or {}) do
      t[#t + 1] = s.kind and (s.kind) or (tostring(s.type) .. (s.name and (" " .. s.name) or "") .. (s.instance == "raid" and " (raid)" or ""))
    end
    return #t > 0 and table.concat(t, "; ") or "no source"
  end
  local function fmt(p) return p and string.format("%.1f", p) or "-" end

  -- Why `id` left the BiS (out = true) or joined it.
  local function score(p0, p1)
    if p0 and p1 and math.abs(p0 - p1) < 0.05 then return "same score " .. fmt(p1) end
    return "scores " .. fmt(p0) .. " -> " .. fmt(p1) .. " (db.json's stats differ)"
  end
  local function why(spec, id, out, p0, p1)
    local i0, i1 = items0[id], items1[id]
    if out then
      if not i1 then
        return leftOut[id] and ("db.json has it in " .. leftOut[id] .. ", left out") or "not in db.json for this class"
      end
      if un1[id] and not un0[id] then return "unavailable from db.json's sources: " .. un1[id] .. " (" .. srcText(i1) .. ")" end
      return score(p0, p1)
    end
    if not i0 then return "new from db.json, not in the snapshot (" .. srcText(i1) .. ")" end
    if un0[id] and not un1[id] then
      return "unavailable in the snapshot: " .. un0[id] .. " (" .. srcText(i0) .. "); db.json: " .. srcText(i1)
    end
    return score(p0, p1) .. "; " .. srcText(i1)
  end

  local snap = backup[token].snapshot or {}
  realPrint(table.concat({ "#input", class, dbPath, dbCount, backupCount, tostring(snap.simgearVersion) }, "\t"))
  for _, spec in ipairs(ns.Spec.specsOf(token)) do
    local b, a = before[spec] or {}, after[spec] or {}
    local changed = 0
    -- Rings (11, 12) and trinkets (13, 14) count as pairs: two items trading places isn't a change.
    local groups = { { 1 }, { 2 }, { 3 }, { 4 }, { 5 }, { 6 }, { 7 }, { 8 }, { 9 }, { 10 }, { 11, 12 }, { 13, 14 },
      { 15 }, { 16 }, { 17 }, { 18 } }
    for _, g in ipairs(groups) do
      local outs, ins = {}, {}
      local function has(side, id) for _, inv in ipairs(g) do if side[inv] and side[inv].id == id then return true end end end
      for _, inv in ipairs(g) do
        if b[inv] and not has(a, b[inv].id) then outs[#outs + 1] = b[inv] end
        if a[inv] and not has(b, a[inv].id) then ins[#ins + 1] = a[inv] end
      end
      for k = 1, math.max(#outs, #ins) do
        local x, y = outs[k], ins[k]
        changed = changed + 1
        local ids = {}
        if x then ids[#ids + 1] = x.id end
        if y then ids[#ids + 1] = y.id end
        local q0, q1 = pointsOf(backup, spec, ids), pointsOf(dbGlobal, spec, ids)
        local function pts(q, id) return id and q[id] and q[id].points or nil end
        local xid, yid = x and x.id, y and y.id
        realPrint(table.concat({ "#slot", spec, Core.SLOT_NAME[g[1]] or g[1],
          xid and (xid .. " " .. tostring(x.name)) or "(empty)",
          xid and why(spec, xid, true, pts(q0, xid), pts(q1, xid)) or "",
          yid and (yid .. " " .. tostring(y.name)) or "(empty)",
          yid and why(spec, yid, false, pts(q0, yid), pts(q1, yid)) or "" }, "\t"))
      end
    end
    realPrint(table.concat({ "#spec", spec, changed }, "\t"))
  end
  os.exit(0)
end

-- Parent: each class in its own process, as markdown.
local dir, only = arg[1], arg[2]
if not dir then die("usage: luajit tools/compare_bis.lua <dir from build_items.py --lua-out> [Class]") end
local probe = io.open(dir .. "/.")
if not probe then die("dir not found: " .. dir) end
probe:close()
local classes = CLASSES
if only then classes = { only } end
for _, class in ipairs(classes) do loadDb(dir, class) end -- fail before any child runs

print("# Weights BiS: PreppedBackup against db.json items (Phase 0, #271)\n")
print("SimGear's weights (the snapshot's) both sides; every filter off; weights only, hit caps on; Alliance level 60.\n")
local summary = {}
local status = 0
for _, class in ipairs(classes) do
  local p = assert(io.popen("PREPPED_TEST_DATA=backup luajit tools/compare_bis.lua --class " .. class .. " '" .. dir .. "' 2>&1"))
  local specs, rows, inputs = {}, {}, nil
  local other = {}
  for line in p:lines() do
    local f = {}
    for x in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = x end
    if f[1] == "#input" then inputs = f
    elseif f[1] == "#slot" then rows[#rows + 1] = f
    elseif f[1] == "#spec" then specs[#specs + 1] = { spec = f[2], n = tonumber(f[3]) }
    elseif not line:match("^test data: ") then other[#other + 1] = line end
  end
  local ok = p:close()
  print("## " .. class .. "\n")
  if not inputs then
    status = 1
    print("FAILED to run: " .. table.concat(other, " / ") .. "\n")
  else
    print(string.format("- db items: `%s` (%s items); backup: `PreppedBackup_%s/Data.lua` (%s items, SimGear %s)\n", inputs[3], inputs[4], class, inputs[5], inputs[6]))
    for _, s in ipairs(specs) do
      print(string.format("**%s**: %d slot%s change%s", s.spec, s.n, s.n == 1 and "" or "s", s.n == 1 and "s" or ""))
      summary[#summary + 1] = { class = class, spec = s.spec, n = s.n }
      for _, r in ipairs(rows) do
        if r[2] == s.spec then
          print(string.format("- %s: out %s (%s); in %s (%s)", r[3], r[4], r[5], r[6], r[7]))
        end
      end
      print("")
    end
  end
end
print("## Summary\n")
print("| class | spec | slots changed |")
print("| --- | --- | ---: |")
for _, s in ipairs(summary) do print(string.format("| %s | %s | %d |", s.class, s.spec, s.n)) end
os.exit(status)
