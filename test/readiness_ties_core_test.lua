-- The readiness to-dos in the addon (Core.measure through tools/smoke.lua's stubs and real SimGear data), nothing
-- worn: equal steps follow Rank.lua's rule (Readiness.compute). The real tie: the same Lesser Arcanum of Voracity
-- on head and legs, which came legs first for Feral cat and head first for Beast Mastery. Every enchant step
-- carries its spell ID, so enchant ties go to the lower spell ID as enchant rankings do.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]

local function load(class)
  local realPrint = print
  print = function() end
  arg = { [0] = "tools/smoke.lua", class, "-" }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print = realPrint
  assert(ok, err)
  return _G.PREPPED_NS
end

local function check(ns, spec)
  local steps = ns.Core.measure(spec).readiness.steps
  local at = {}
  for i, s in ipairs(steps) do
    if s.kind == "enchant" then
      T.eq(spec .. ": " .. s.label .. " has a spell ID", type(s.spell), "number")
      at[s.label] = i
    end
  end
  local head = at["Lesser Arcanum of Voracity (Agility) on head"]
  local legs = at["Lesser Arcanum of Voracity (Agility) on legs"]
  T.eq(spec .. ": both arcanum to-dos", head ~= nil and legs ~= nil, true)
  T.eq(spec .. ": the arcanum ties, head before legs", head and legs and head < legs, true)
  -- Agility on neck and on back tie too; back's spell (1219587) is below neck's (1249059). A sim target's spell is
  -- the slot's own recipe, not the first recipe for its enchant ID (neck's +5 Agility shares boots' enchant).
  T.eq(spec .. ": Agility on back before Agility on neck", at["Agility on back"] and at["Agility on neck"]
    and at["Agility on back"] < at["Agility on neck"], true)
  -- Adjacent steps with the same rounded gain are in the rule's order.
  for i = 2, #steps do
    local a, b = steps[i - 1], steps[i]
    if ns.Rank.round(a.gain) == ns.Rank.round(b.gain) and a.kind == b.kind and a.kind == "enchant" and a.spell ~= b.spell then
      T.eq(spec .. ": tie " .. a.label .. " / " .. b.label .. " by spell ID", a.spell < b.spell, true)
    end
  end
end

check(load("Druid"), "FERAL_CAT")
-- Beast Mastery is checked on Prepped's weights: once its sim run ships, the sim's enchant values decide its
-- to-dos and the two arcanums stop tying, so the weights tie this test covers would no longer be exercised.
local hunter = load("Hunter")
hunter.SimRankings = {}
hunter.Core.changed(true)
check(hunter, "BEAST_MASTERY")

arg = { [0] = testName }
T.done()
