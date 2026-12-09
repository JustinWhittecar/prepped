-- An AoE setup with no AoE sim run (#88): it ranks by weights, and the slot panel, About and /prep setup say why.
-- Through tools/smoke.lua's stubs, real SimGear Druid data and the shipped Feral cat sim rankings.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, Sim = ns.Core, ns.Sim
local SPEC = "FERAL_CAT"

assert(Sim.run(ns.SimRankings, SPEC), "Feral cat ships a single-target run")
T.eq("no AoE run shipped", Sim.run(ns.SimRankings, SPEC, "preraid", "aoe"), nil)

local st = Core.addSetup("Pack", SPEC)
local pkey = "setup:" .. st.id

-- Single target: the sim ranks, nothing missing.
local single = Core.weightSetFor(SPEC, nil, pkey)
T.eq("single: sim", single.sim ~= nil, true)
T.eq("single: nothing missing", single.simMissing, nil)

-- AoE ticked: weights, and the set says the AoE run is what's missing.
st.aoe = true
Core.settingsChanged()
local aoe = Core.weightSetFor(SPEC, nil, pkey)
T.eq("aoe: no sim", aoe.sim, nil)
T.eq("aoe: no AoE run", aoe.simMissing, "aoe")

-- A preset sets the sim aside anyway: nothing to say about the AoE run.
T.eq("aoe with a preset: not missing", Core.weightSetFor(SPEC, "mythicsim", pkey).simMissing, nil)

-- Worn, the view carries it to the slot panel's header and About.
Core.activeSetup = function() return st end
Core.view = Core.compute()
T.eq("view: no AoE run", Core.view.slotData and Core.view.slotData.simMissing, "aoe")
T.eq("panel header", ns.SlotPanel.build(Core.view).provenance, "Rankings: estimated from weights (no AoE sim yet)")

arg = { [0] = testName }
T.done()
