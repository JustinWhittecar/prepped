-- Raid loot in the addon (owner 2026-12-10): each raid its own filter, off by default. Its drops are in the class's
-- items, hidden like a filtered item until ticked; with a raid ticked the sim ranks only the exact mix it ran (the
-- reference case's filters plus every raid), any other mix by stat weights alone. Through tools/smoke.lua's stubs, real
-- SimGear Druid data and the shipped Feral cat sim rankings.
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
local HAMMER = 280206 -- Abysswalker Greathammer (Hyjal Summit): a two-hand mace, which Druids wear
assert(Sim.run(ns.SimRankings, SPEC), "Feral cat ships a single-target run")
-- The shipped runs have prepped-sim's raid case (2026-12-11 rerun). The steps below build their own, so take the real
-- ones out first, from every spec (the panel shows the character's active spec): they start from runs without one.
do
  local shipped = false
  for spec, tiers in pairs(ns.SimRankings) do
    for _, encounters in pairs(type(tiers) == "table" and tiers or {}) do
      for _, run in pairs(type(encounters) == "table" and encounters or {}) do
        local cases = type(run) == "table" and run.cases or {}
        for i = #cases, 1, -1 do
          if cases[i].filters[1]:find("hyjal", 1, true) then
            if spec == SPEC then shipped = true end
            table.remove(cases, i)
          end
        end
      end
    end
  end
  T.eq("the shipped cat run has a raid case", shipped, true)
end

local f = ns.cdb.filters
T.eq("raids off by default", f.onyxia or f.hyjal or f.barrow or nil, nil)

-- In the class's items, with its raid and boss; something a Druid can't use isn't.
local items = Core.data().items
local hammer = items[HAMMER]
T.eq("hammer in the Druid's items", hammer and hammer.raid, "hyjal")
T.eq("hammer's source", hammer and ns.SlotPanel.sourcesText(hammer), "Boss: Gharalis the Abyssal (Hyjal Summit)")
T.eq("plate isn't", items[272403], nil)
T.eq("not unavailable: the filter decides", Core.unavailableItems()[HAMMER], nil)
-- Tier 1 (#201): a token piece names its token and boss; a crafted piece (Malleable Essence of Nature, a raid reagent)
-- is raid loot too, not unavailable, with db.json's stats over the data's.
local COVER, KILT = 280977, 273888 -- Grovekeeper Cover (helm token, Onyxia), Grovekeeper Kilt (Leatherworking)
T.eq("cover in the Druid's items", items[COVER] and items[COVER].raid, "onyxia")
T.eq("cover's source", items[COVER] and ns.SlotPanel.sourcesText(items[COVER]), "Corrupted Helm of the Warden, Onyxia")
T.eq("kilt: raid loot", items[KILT] and items[KILT].raid, "hyjal")
T.eq("kilt: not unavailable", Core.unavailableItems()[KILT], nil)
T.eq("kilt: db.json's stats", items[KILT] and items[KILT].stats.Strength, 18)
T.eq("kilt's source", items[KILT] and ns.SlotPanel.sourcesText(items[KILT]), "Crafted: Leatherworking 300")
T.eq("kilt: binds on equip, so not behind the profession filter", Core.bisOptions(SPEC).tagged.profession[KILT], nil)
-- The Head of Onyxia's rewards: Onyxia's loot, named like a token's piece, though the data lists a quest.
local PENDANT = 18404 -- Onyxia Tooth Pendant
T.eq("pendant: raid loot", items[PENDANT] and items[PENDANT].raid, "onyxia")
T.eq("pendant: not unavailable", Core.unavailableItems()[PENDANT], nil)
T.eq("pendant's source", items[PENDANT] and ns.SlotPanel.sourcesText(items[PENDANT]), "Head of Onyxia, Onyxia")
T.eq("pendant: the data's stats kept", items[PENDANT] and items[PENDANT].stats.Agility, 7)
T.eq("a raid-reagent craft that isn't Tier 1 stays unavailable", Core.unavailableItems()[279250], true) -- Idol of Swiftness

local function choice(inv, id)
  for _, c in ipairs(Core.pickChoices(SPEC, inv, 1000) or {}) do if c.id == id then return c end end
end

-- Unticked: hidden by its raid, but in the pick menu; the sim ranks.
local c = choice(16, HAMMER)
T.eq("unticked: in the pick menu", c ~= nil, true)
T.eq("unticked: named by its raid", c and c.filtered, "hyjal")
T.eq("unticked: the sim ranks", Core.weightSetFor(SPEC).sim ~= nil, true)
T.eq("unticked: nothing missing", Core.weightSetFor(SPEC).simMissing, nil)

-- Ticked, and the run has no raid case: stat weights alone, and the set says why.
f.hyjal = true
Core.settingsChanged()
local set = Core.weightSetFor(SPEC)
T.eq("hyjal: no sim", set.sim, nil)
T.eq("hyjal: no case for the mix", set.simMissing, "raid")
T.eq("hyjal: no sim rankings for the panel", Core.simFor(SPEC, set), nil)
c = choice(16, HAMMER)
T.eq("hyjal: counted", c and c.filtered, nil)
T.eq("hyjal: no sim text", c and c.simText, nil)
Core.view = Core.compute()
T.eq("hyjal: the view computes", Core.view.state ~= nil, true)
T.eq("hyjal: panel header", ns.SlotPanel.build(Core.view).provenance, "Rankings: weights (no raid sim yet)")
local report = Core.bisReport(SPEC)
T.eq("hyjal: BiS still has every slot", report.slots[1] ~= nil and report.slots[16] ~= nil, true)

-- The raid case the sim publishes: the reference case's filters plus every raid. Any raid ticked reads it.
local run = Sim.run(ns.SimRankings, SPEC)
local ref = run.cases[1]
local key = "barrow+hyjal+onyxia+profession+pvp"
local COLLAR = 18205 -- Eskhandar's Collar (Onyxia's Lair): a neck
T.eq("collar in the Druid's items", items[COLLAR] and items[COLLAR].raid, "onyxia")
-- The reference hides PvP and profession items and keeps Darkmoon's (prepped-sim SPEC §4); a case can list more than
-- one key when their best sets match, so this asks for the reference's own key, not the first one listed.
local refKey = false
for _, k in ipairs(ref.filters) do refKey = refKey or k == "profession+pvp" end
T.eq("the reference case's filters", refKey, true)
local best = {}
for inv, id in pairs(ref.best) do best[inv] = id end
best[16], best[2] = HAMMER, COLLAR
local raidCase = { filters = { key }, best = best,
  near = { { diff = -0.01, swap = { [2] = COLLAR } } } } -- a near tie on the Onyxia neck, for what you might wear
table.insert(run.cases, raidCase)
f.onyxia, f.barrow, f.darkmoon, f.profession, f.pvp = true, true, false, true, true
Core.settingsChanged()
set = Core.weightSetFor(SPEC)
T.eq("every raid and the reference's filters: the sim", set.sim ~= nil, true)
T.eq("raid case: nothing missing", set.simMissing, nil)
report = Core.bisReport(SPEC)
T.eq("raid case: its best set is BiS", report.slots[16] and report.slots[16].id, HAMMER)
T.eq("raid case: the Onyxia neck too", report.slots[2] and report.slots[2].id, COLLAR)

-- Only Hyjal ticked (owner 2026-12-10): still the raid case. Its Onyxia neck is hidden by the onyxia filter, so weights
-- fill that slot; the other slots keep the sim's pieces, the Hyjal hammer included.
f.onyxia, f.barrow = false, false
Core.settingsChanged()
set = Core.weightSetFor(SPEC)
T.eq("hyjal only: the sim", set.sim ~= nil, true)
T.eq("hyjal only: nothing missing", set.simMissing, nil)
report = Core.bisReport(SPEC)
T.eq("hyjal only: the Hyjal hammer", report.slots[16] and report.slots[16].id, HAMMER)
local neck = report.slots[2]
T.eq("hyjal only: not the Onyxia neck", neck and neck.id ~= COLLAR, true)
local kept = true
for inv, id in pairs(best) do
  if inv ~= 2 and inv ~= 17 and not (report.slots[inv] and report.slots[inv].id == id) then kept = false end
end
T.eq("hyjal only: every other slot the sim's", kept, true)
-- With no weights' neck the slot would be empty: the weights' pick is what Bis.pick gives the slot on its own.
local opts = Core.bisOptions(SPEC)
opts.locked = {}
T.eq("hyjal only: the weights' neck", neck and neck.id, ns.Bis.pick(opts)[2].id)
-- A near tie on the Onyxia neck: it never applies while Onyxia is unticked, worn or not.
local worn2 = GetInventoryItemID
GetInventoryItemID = function(unit, inv) if inv == 2 then return COLLAR end return worn2(unit, inv) end
Core.settingsChanged()
local sim = Core.simFor(SPEC, Core.weightSetFor(SPEC))
T.eq("hyjal only: the Onyxia near tie doesn't apply", sim and sim.near, nil)
f.onyxia = true
Core.settingsChanged()
sim = Core.simFor(SPEC, Core.weightSetFor(SPEC))
T.eq("onyxia ticked, the neck worn: the near tie applies", sim and sim.near and sim.near.swap[2], COLLAR)
GetInventoryItemID = worn2
table.remove(run.cases)

-- A run with no raid case at all (data from before prepped-sim's raid case): a raid ticked ranks by weights.
f.darkmoon, f.profession, f.onyxia = nil, nil, nil
Core.settingsChanged()
T.eq("no raid case in the run: weights", Core.weightSetFor(SPEC).sim, nil)
T.eq("no raid case in the run: the set says why", Core.weightSetFor(SPEC).simMissing, "raid")

-- BiS is cached by the ticked filters, the raids included: ticking one without a full refresh still changes it.
f.onyxia, f.barrow, f.hyjal, f.darkmoon, f.profession = nil, nil, nil, nil, nil
ns.cdb.weights[SPEC] = "mythicsim" -- weights only, so the sim's best set doesn't hold the slots
Core.settingsChanged()
local before = Core.bisReport(SPEC).slots[16]
T.eq("weights, no raid: no raid weapon", before and items[before.id].raid, nil)
f.hyjal, f.onyxia, f.barrow = true, true, true
local after = Core.bisReport(SPEC)
local raidPick = false
for _, s in pairs(after.slots) do if items[s.id] and items[s.id].raid then raidPick = true end end
T.eq("raids ticked: raid loot in BiS without a refresh", raidPick, true)
ns.cdb.weights[SPEC] = nil
f.hyjal, f.onyxia, f.barrow = nil, nil, nil

-- Approved wording (owner 2026-12-10): a trash drop reads "Trash, <raid>".
T.eq("trash source text", ns.SlotPanel.sourceText(ns.RaidLootData[278992].sources[1]), "Trash, Barrow Deeps")

arg = { [0] = testName }
T.done()
