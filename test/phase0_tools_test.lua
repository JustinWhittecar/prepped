-- The Phase 0 report tools (#271): tools/build_items.py and tools/compare_bis.lua fail, saying why, on a missing or
-- empty input, and run on a small one. Each failure case checks the message as well as the exit code: Python and Lua
-- also exit non-zero on a raw traceback, which isn't the guard working.
local T = dofile("test/lib.lua")

-- Runs a shell command; returns its exit code and its output (stdout and stderr together).
local function run(cmd)
  local p = assert(io.popen(cmd .. " 2>&1; echo \"#rc=$?\""))
  local out = p:read("*a")
  p:close()
  local rc = tonumber(out:match("#rc=(%d+)%s*$"))
  return rc, (out:gsub("#rc=%d+%s*$", ""))
end

local function write(path, text)
  local f = assert(io.open(path, "w"))
  f:write(text)
  f:close()
end

local tmp = io.popen("mktemp -d"):read("*l")
assert(tmp and tmp ~= "", "mktemp -d failed")
local PY = "python3 -I tools/build_items.py"

-- build_items.py --------------------------------------------------------------------------------------
local rc, out = run(PY .. " --report " .. tmp .. "/nope.json --class Druid")
T.eq("build_items: missing db.json fails", rc ~= 0, true)
T.eq("build_items: missing db.json says so", out:find("db.json not found: " .. tmp .. "/nope.json", 1, true) ~= nil, true)

write(tmp .. "/empty.json", '{"items": []}')
rc, out = run(PY .. " --report " .. tmp .. "/empty.json --class Druid")
T.eq("build_items: db.json with no items fails", rc ~= 0, true)
T.eq("build_items: db.json with no items says so", out:find("db.json has no items rows", 1, true) ~= nil, true)

write(tmp .. "/blank.json", "")
rc, out = run(PY .. " --report " .. tmp .. "/blank.json --class Druid")
T.eq("build_items: empty file fails", rc ~= 0, true)
T.eq("build_items: empty file says so", out:find("db.json unreadable", 1, true) ~= nil, true)

-- One leather helmet a Druid can wear, a drop in a dungeon.
write(tmp .. "/db.json", [[{"items": [{"id": 900001, "name": "Test Hat", "type": 1, "armorType": 2, "reqLvl": 60,
  "phase": 1, "quality": 3, "scalingOptions": {"0": {"ilvl": 60, "stats": {"1": 10, "27": 100}}},
  "sources": [{"drop": {"npcId": 1, "zoneId": 1, "difficulty": 1}}]}],
  "zones": [{"id": 1, "name": "Test Zone"}], "npcs": [{"id": 1, "name": "Test Boss", "zoneId": 1}]}]])
rc, out = run(PY .. " --report " .. tmp .. "/db.json --first-seen " .. tmp .. "/nope2.json --class Druid")
T.eq("build_items: missing optional input fails", rc ~= 0, true)
T.eq("build_items: missing optional input says so", out:find("item_first_seen.json not found", 1, true) ~= nil, true)

-- A dir that does not exist, so a broken guard writes nothing into the repo (the dir check fails instead).
rc, out = run(PY .. " --report " .. tmp .. "/db.json --class Druid --lua-out tools/phase0-no-such-dir")
T.eq("build_items: --lua-out inside the repo refused", rc ~= 0, true)
T.eq("build_items: --lua-out inside the repo says so", out:find("must be outside the repo", 1, true) ~= nil, true)

run("mkdir -p " .. tmp .. "/lua")
rc, out = run(PY .. " --report " .. tmp .. "/db.json --class Druid --lua-out " .. tmp .. "/lua")
T.eq("build_items: small db.json runs", rc, 0)
T.eq("build_items: prints its input and count", out:find("db.json: `" .. tmp .. "/db.json` (1 items rows)", 1, true) ~= nil, true)
T.eq("build_items: prints the backup and its count", out:find("PreppedBackup_Druid/Data%.lua` %(%d+ items%)") ~= nil, true)
T.eq("build_items: counts the one candidate", out:find("phase <= 1): 1;", 1, true) ~= nil, true)
if rc ~= 0 then print(out) end

-- compare_bis.lua -------------------------------------------------------------------------------------
rc, out = run("luajit tools/compare_bis.lua " .. tmp .. "/nodir Druid")
T.eq("compare_bis: missing dir fails", rc ~= 0, true)
T.eq("compare_bis: missing dir says so", out:find("dir not found: " .. tmp .. "/nodir", 1, true) ~= nil, true)

rc, out = run("luajit tools/compare_bis.lua " .. tmp .. "/lua Hunter")
T.eq("compare_bis: missing class file fails", rc ~= 0, true)
T.eq("compare_bis: missing class file says so", out:find("db items not found or unreadable: " .. tmp .. "/lua/Hunter.lua", 1, true) ~= nil, true)

run("mkdir -p " .. tmp .. "/emptylua")
write(tmp .. "/emptylua/Druid.lua", "PreppedDbItems = {}\n")
rc, out = run("luajit tools/compare_bis.lua " .. tmp .. "/emptylua Druid")
T.eq("compare_bis: empty class file fails", rc ~= 0, true)
T.eq("compare_bis: empty class file says so", out:find("Druid.lua has no PreppedDbItems", 1, true) ~= nil, true)

rc, out = run("luajit tools/compare_bis.lua " .. tmp .. "/lua Druid")
T.eq("compare_bis: small db items run", rc, 0)
T.eq("compare_bis: prints its input and count", out:find("`" .. tmp .. "/lua/Druid.lua` (1 items)", 1, true) ~= nil, true)
if rc ~= 0 then print(out) end

run("rm -rf " .. tmp)
T.done()
