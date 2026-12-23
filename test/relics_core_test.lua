-- #251: in the relic pick menu a relic the sim didn't rank never reads or sorts above the sim's BiS, and the sim's BiS
-- comes before the relics that tie it. Druid, Paladin and Shaman, every spec with sim rankings, through tools/smoke.lua's
-- stubs and real SimGear data, with the default filters, every filter that hides gear, and the raids ticked on top.
--   luajit test/relics_core_test.lua            each class in its own process (smoke.lua loads one)
local T = dofile("test/lib.lua")
local class = arg and arg[1]
if not class then
  for _, c in ipairs({ "Druid", "Paladin", "Shaman" }) do
    local p = assert(io.popen("luajit test/relics_core_test.lua " .. c .. " 2>&1; echo exit $?"))
    local out = p:read("*a")
    p:close()
    local checks = tonumber(out:match("(%d+) passed, 0 failed"))
    T.eq(c .. ": all checks pass", checks ~= nil and out:match("exit 0%s*$") ~= nil, true)
    T.eq(c .. ": it checked something", (checks or 0) >= 12, true)
    if not checks then io.stderr:write(out) end
  end
  T.done()
  return
end

local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", class, "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, Sim = ns.Core, ns.Sim
local HIDE = { "reputation", "nexus", "darkmoon", "profession", "pvp" }
local CASES = { { "default filters", { "pvp" } }, { "every filter", HIDE }, { "every filter, raids", HIDE, raids = true } }

for _, spec in ipairs(ns.Spec.specsOf(class:upper())) do
  for _, case in ipairs(CASES) do
    local f = ns.cdb.filters
    for k in pairs(f) do f[k] = nil end
    for _, k in ipairs(case[2]) do f[k] = true end
    if case.raids then for _, r in ipairs(Sim.RAIDS) do f[r] = true end end
    Core.changed(true)
    local sim = Core.simFor(spec, Core.weightSetFor(spec))
    if sim then
      local at = spec .. ", " .. case[1]
      local list, bis = Core.pickChoices(spec, 18, 1000)
      local top, text = nil, {}
      for i, c in ipairs(list) do text[c.id] = c.simText; if c.id == bis then top = i end end
      T.eq(at .. ": the BiS is in the menu", top ~= nil, true)
      local bisRow = Sim.row(sim.run, 18, bis)
      for i, c in ipairs(list) do
        local row = Sim.row(sim.run, 18, c.id)
        -- Before the BiS: only a relic the sim raced ahead of it (or, for a BiS it didn't race, an estimate above it).
        if i < top and bisRow then T.eq(at .. ": " .. c.name .. " sorts above the BiS by its race", row ~= nil and not row.tie, true) end
        if bisRow and not row then
          T.eq(at .. ": unranked " .. c.name .. " doesn't read " .. c.simText, c.simText == "below BiS" or c.simText:sub(1, 1) == "~", true)
          T.eq(at .. ": unranked " .. c.name .. " reads no more than 100%", (tonumber(c.simText:match("^~([%d.]+)%%")) or 0) <= 100, true)
        end
      end
      -- The two cat idols data/Overrides.lua values (#364) never fall back to "~0%": each is the BiS, simmed, or an
      -- estimate near it (the Dream is worth about 3/4 of Primal Attraction, the sim's BiS with the raids ticked).
      if spec == "FERAL_CAT" and case.raids then
        for id, name in pairs({ [278969] = "Idol of Primal Attraction", [220606] = "Idol of the Dream" }) do
          local share = text[id] and tonumber(text[id]:match("^~([%d.]+)%%"))
          T.eq(at .. ": " .. name .. " keeps its value, not " .. tostring(text[id]),
            id == bis or Sim.row(sim.run, 18, id) ~= nil or (share or 0) >= 70, true)
        end
      end
    end
  end
end
arg = { [0] = "test/relics_core_test.lua " .. class }
T.done()
