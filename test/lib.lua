-- Tiny test helpers. Each test file: local T = dofile("test/lib.lua"); ... ; T.done()
local T = { failed = 0, passed = 0 }

-- Loads an addon file the way WoW does: with (addonName, ns) as its varargs.
function T.load(ns, ...)
  for _, file in ipairs({ ... }) do
    local chunk = assert(loadfile("Prepped/" .. file))
    chunk("Prepped", ns)
  end
  return ns
end

local function report(ok, name, msg)
  if ok then
    T.passed = T.passed + 1
  else
    T.failed = T.failed + 1
    print("FAIL " .. name .. ": " .. msg)
  end
end

function T.eq(name, got, want)
  report(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want))
end

function T.near(name, got, want, tol)
  tol = tol or 1e-3
  report(type(got) == "number" and math.abs(got - want) <= tol, name, "got " .. tostring(got) .. ", want " .. tostring(want))
end

-- Runs a class's data addon (PreppedData_<Class>, from this repo) the way WoW does, its .toc's files in order, and returns
-- the global it fills: always a fresh copy. A missing one is an error, never a skipped test.
local seen = {}
function T.itemGlobal(class) -- class as in the folder name, e.g. "Druid"
  local addon = "PreppedData_" .. class
  _G.PreppedItemData = nil
  for line in assert(io.open(addon .. "/" .. addon .. ".toc"), "no " .. addon .. "/ (run from the repo root)"):lines() do
    if not line:match("^#") and line:match("%.lua%s*$") then
      assert(loadfile(addon .. "/" .. line:gsub("%s+$", "")))(addon, {})
    end
  end
  local g = _G.PreppedItemData
  local d = assert(g and g[class:upper()], addon .. " has no " .. class:upper())
  if not seen[class] then
    seen[class] = true
    io.stderr:write("test data: " .. addon .. " (wowsims/forever " .. tostring(d.upstream) .. ")\n")
  end
  _G.PreppedItemData = nil
  return g
end

-- Scores a loaded addon with SimGear's weights: takes the sim runs' own (EP, EP.lua) away, for tests that pin picks and
-- values those weights give, so a sim run landing new EP doesn't move them.
function T.simgearWeights(ns)
  dofile("tools/ep_lib.lua").apply(ns.SimRankings, nil)
  ns.Core.changed(true)
end

function T.done()
  print(string.format("%s: %d passed, %d failed", arg and arg[0] or "?", T.passed, T.failed))
  if T.failed > 0 then os.exit(1) end
end

return T
