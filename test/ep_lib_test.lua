-- tools/ep_lib.lua and tools/ep_report.lua's refusals: the EP report must not run on EP it didn't read.
local T = dofile("test/lib.lua")
local L = dofile("tools/ep_lib.lua")
local function file(text)
  local p = os.tmpname()
  local h = assert(io.open(p, "w")); h:write(text); h:close()
  return p
end
local function rankings() return { X = { preraid = { single = { slots = {}, ep = { A = 9 }, epMetric = "dps" }, aoe = {} } } } end

local none, broken = file("local _, ns = ...\nns.SimRankings = { X = { preraid = { single = { dps = 1 } } } }"), file("not lua (")
T.eq("a file without EP is refused", pcall(L.read, none), false)
T.eq("an unreadable file is refused", pcall(L.read, broken), false)
T.eq("a missing file is refused", pcall(L.read, "/nonexistent.lua"), false)
local good = L.read("test/fixtures/ep_FERAL_CAT.lua")
T.eq("the fixture is read", good.FERAL_CAT.single.epMetric, "dps")

local r = rankings()
L.apply(r, nil)
T.eq("EP taken away", r.X.preraid.single.ep == nil and r.X.preraid.single.epMetric == nil, true)
T.eq("the rest of the run stays", r.X.preraid.single.slots ~= nil, true)
r = rankings()
L.apply(r, { X = { single = { ep = { A = 1 } } } })
T.eq("EP put, none of the old left", r.X.preraid.single.ep.A == 1 and r.X.preraid.single.epMetric == nil, true)
T.eq("EP for an unknown run is refused", pcall(L.apply, rankings(), good), false)

-- Neck rows 1 > 2 > 3, trinkets not counted; 4 left out by only().
local run = { slots = { [2] = { { 1, 0 }, { 2, -5 }, { 3, -9 }, { 4, -10 } }, [13] = { { 1, 0 }, { 2, -5 } } } }
local only = function(id) return id ~= 4 end
local function agree(p) return L.agree(run, function(id) return p[id] end, only) end
local share, n = agree({ 30, 20, 10, 99 })
T.eq("same order: all pairs", share == 1 and n == 3, true)
T.near("one pair of three the wrong way", (agree({ 20, 30, 10, 99 })), 2 / 3, 1e-9)
T.eq("reversed: none", (agree({ 1, 2, 3, 0 })), 0)
T.eq("no pairs: nothing to say", (L.agree({ slots = {} }, function() return 1 end, only)), nil)

local function runs(args) return (os.execute("luajit tools/ep_report.lua " .. args .. " >/dev/null 2>&1")) end
local function ok(v) return v == true or v == 0 end
T.eq("report: no such EP path fails", ok(runs("--class Druid --ep /nonexistent")), false)
T.eq("report: EP-less file fails", ok(runs("--class Druid --partial --ep " .. none)), false)
T.eq("report: a spec without EP fails", ok(runs("--class Druid --ep test/fixtures/ep_FERAL_CAT.lua")), false)
T.eq("report: --partial goes on", ok(runs("--class Druid --partial --ep test/fixtures/ep_FERAL_CAT.lua")), true)
os.remove(none); os.remove(broken)
T.done()
