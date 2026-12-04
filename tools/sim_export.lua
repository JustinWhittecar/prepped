-- Writes a spec's candidate items for prepped-sim as JSON (tools/simexport_lib.lua; docs/prepped-sim-spec.md §3):
-- every item Prepped could pick for the spec, ranked per slot by SimGear's own weights, filtered items tagged.
--   luajit tools/sim_export.lua Druid FERAL_CAT > feral_cat.json
-- Loads Prepped through tools/smoke.lua's stubs and real SimGear data, as tools/bis_audit.lua does.
local class, spec = arg[1], arg[2]
assert(class and spec, "usage: luajit tools/sim_export.lua <Class> <SPEC>")
local X = dofile("tools/simexport_lib.lua")
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", class, "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
if not ok then io.stderr:write(class .. ": " .. tostring(err) .. "\n") os.exit(1) end
local ns = _G.PREPPED_NS
ns.cdb.weights = {} -- SimGear's own weights: the seed ranking (spec §5 step 1), whatever a saved choice says
ns.Core.changed(true)
local opts = ns.Core.bisOptions(spec)
if not opts then io.stderr:write("no weights for " .. spec .. "\n") os.exit(1) end
local cands = X.candidates(ns.Bis, opts)
io.write(X.json(cands))
local n = 0
for _ in pairs(ns.Core.data().items) do n = n + 1 end
io.stderr:write(string.format("%s %s: %d candidates from %d items (SimGear class data + Forever harvest)\n", class, spec, #cands, n))
