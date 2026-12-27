-- Capped hit wherever Prepped scores gear by weights (owner 2026-12-12, prepped-sim#48): Prep %'s gear points and gear
-- to-dos, the slot panel's rows, the tooltip's line (weights and the sim's weight estimates) and the weights pick menu.
-- Through tools/smoke.lua's stubs, real SimGear Warrior data and a frozen FURY run (test/fixtures/FURY.lua) with
-- Fury's exported cap added (as in hitcaps_core_test.lua), a dual-wielding Fury. Custom weights (SimGear's, weights only) unless the sim's are named.
local T = dofile("test/lib.lua")
local realPrint, getenv = print, os.getenv
print = function() end
os.getenv = function(k) if k == "PREPPED_KNOWN" then return "674" end return getenv(k) end
arg = { [0] = "tools/smoke.lua", "Warrior", "-", "-", "FURY" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print, os.getenv = realPrint, getenv
assert(ok, err)
local ns = _G.PREPPED_NS
assert(loadfile("test/fixtures/FURY.lua"))("Prepped", ns) -- a frozen run: a rerun's picks don't move these tests
T.simgearWeights(ns)
local Core, IT, SPEC = ns.Core, ns.ItemTooltip, "FURY"
local FURY_HIT = { pool = "melee", base = 0, caps = { 8, 27 }, past = { 0.3373 }, twoHand = { caps = { 8 }, past = {} } }
local run = ns.SimRankings[SPEC].preraid.single
local TRUESTRIKE = 12927 -- Truestrike Shoulders: 1.5% hit, the linear weights-only pick

for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = false end
ns.cdb.filters.pvp, ns.cdb.filters.profession, ns.cdb.filters.darkmoon = true, true, true

local worn = {}
_G.GetInventoryItemID = function(_, inv) return worn[inv] end
_G.GetInventoryItemLink = function(_, inv) return worn[inv] and ("item:" .. worn[inv] .. "::::::::60") end

-- Recompute as the game would after a change (Core.changed defers it to a timer the stubs never fire).
local function view(choice, hit)
  ns.cdb.weights[SPEC] = choice
  run.hit = hit
  Core.changed(true)
  local v = Core.compute()
  Core.view = v
  IT.reset()
  return v
end
local function wear(bis) worn = {}; for inv = 1, 18 do worn[inv] = bis[inv] and bis[inv].id end end
local function line(id) return (IT.lineFor(SPEC, id, "item:" .. id .. "::::::::60", nil, {})) end
local function pctOf(text) return tonumber(text:match("(%d+)%% of BiS")) end

-- The hit-heavy set: the linear weights-only BiS (14.5% melee hit with Fury's 8% cap). The capped BiS takes Theramore
-- Pauldrons over Truestrike Shoulders.
view("custom", nil)
local linear = ns.Bis.pick(Core.bisOptions(SPEC))
T.eq("the linear pick wears Truestrike Shoulders", linear[3].id, TRUESTRIKE)
local capped = view("custom", FURY_HIT).slotData.bis
T.eq("the capped pick doesn't", capped[3].id ~= TRUESTRIKE, true)

-- Prep %'s gear part: the hit-heavy set's hit past the cap comes off what you have, so it's no longer full marks.
wear(linear)
local before = view("custom", nil).readiness.gear
local after = view("custom", FURY_HIT).readiness.gear
T.eq("no cap: the linear pick is full marks against its own BiS", before > 0.999, true)
T.eq("capped: hit past the cap costs gear points", after < before - 0.01, true)
-- Wearing the capped BiS itself: full marks.
wear(capped)
T.near("capped: wearing BiS is 100%", view("custom", FURY_HIT).readiness.gear, 1, 1e-9)

-- The gear to-dos: in the hit-heavy set, swapping Truestrike for BiS's shoulders frees hit past the cap.
wear(linear)
local v = view("custom", FURY_HIT)
local shoulders
for _, s in ipairs(v.readiness.steps or {}) do if s.id == capped[3].id then shoulders = s end end
T.eq("capped: a to-do for BiS's shoulders", shoulders ~= nil and shoulders.gain > 0, true)
-- The slot panel: the worn Truestrike is under BiS's share in its row, with the to-do's gain.
local rows = ns.SlotPanel.build(v).rows
local row3
for _, r in ipairs(rows) do if r.inv == 3 then row3 = r end end
T.eq("slot panel: Truestrike under 100% of BiS", row3.pct < 1, true)
T.near("slot panel: the row's gain is the to-do's", row3.gain, shoulders and shoulders.gain or -1, 1e-9)
local v0 = view("custom", nil)
for _, r in ipairs(ns.SlotPanel.build(v0).rows) do if r.inv == 3 then row3 = r end end
T.eq("no cap: the linear row is full", row3.pct, 1)

-- The tooltip's weights line: Truestrike against BiS, its hit on top of BiS's, which is at the cap.
wear(capped)
view("custom", nil)
local noCapLine = line(TRUESTRIKE)
view("custom", FURY_HIT)
local capLine = line(TRUESTRIKE)
T.eq("tooltip: no cap, Truestrike is BiS", pctOf(noCapLine), 100)
T.eq("tooltip: capped, below BiS", pctOf(capLine) < 100, true)
T.eq("tooltip: capped, no upgrade arrow over BiS", capLine:find("readiness", 1, true), nil)
T.eq("tooltip: BiS's own shoulders read 100%", pctOf(line(capped[3].id)), 100)
-- Wearing the hit-heavy set: BiS's shoulders are an upgrade over Truestrike, by the to-do's gain.
wear(linear)
v = view("custom", FURY_HIT)
local r = IT.evaluate(SPEC, capped[3].id, "item:" .. capped[3].id .. "::::::::60", {})
T.near("tooltip: BiS's shoulders gain what the to-do says", r.gain, shoulders and shoulders.gain or -1, 1e-9)

-- The weights pick menu: BiS's shoulders above Truestrike, Truestrike's share under 100%.
wear(capped)
view("custom", FURY_HIT)
local list = Core.pickChoices(SPEC, 3, 100)
local at, lead = {}, nil
for i, c in ipairs(list) do
  at[c.id] = i
  if not lead and not c.filtered then lead = c.id end -- a filtered item (PvP here) is listed for picking, not BiS
end
T.eq("pick menu: BiS's shoulders lead what the filters allow", lead, capped[3].id)
T.eq("pick menu: Truestrike below them", at[TRUESTRIKE] ~= nil and at[TRUESTRIKE] > at[capped[3].id], true)
T.eq("pick menu: Truestrike's share under 100%", list[at[TRUESTRIKE]].share < 1, true)
T.near("pick menu: the tooltip's share", list[at[TRUESTRIKE]].share * 100, pctOf(capLine), 0.5)

-- With the sim's rankings (the default), an item the sim didn't rank is estimated from weights: its hit counts on top
-- of the best set's (Core.weigher), in the tooltip as in the pick menu.
local best = run.cases[1].best
local unranked
for id, item in pairs(Core.data().items) do
  local inv = ns.Sim.slotOf(item)
  if not unranked and inv and inv ~= 16 and inv ~= 17 and (item.stats.MeleeHit or 0) >= 1 and not ns.Sim.row(run, inv, id)
    and ns.Bis.fits(item, inv, true) and best[inv] then
    unranked = { id = id, inv = inv }
  end
end
assert(unranked, "an unranked hit item")
wear({})
view(nil, FURY_HIT)
local simCap = IT.evaluate(SPEC, unranked.id, "item:" .. unranked.id .. "::::::::60", {})
T.eq("sim tooltip: estimated", simCap.estimated, true)
local set = Core.weightSetFor(SPEC)
local weigh, sim = Core.weigher(SPEC, set), Core.simFor(SPEC, set)
local target = Core.specContext(SPEC).bisIDs[unranked.inv]
-- The slot's plain rows measure it (Sim.estimates); from the best item where there are too few.
local function estimate()
  local e, b = sim.estimates[unranked.inv == 12 and 11 or unranked.inv], ns.Sim.row(run, unranked.inv, target)
  if not (e and e.base) then return (weigh(unranked.id) - weigh(target)) * sim.perPoint end
  return e.base + weigh(unranked.id) * sim.perPoint - (b.tie and 0 or b.delta)
end
T.near("sim tooltip: the estimate reads the weigher's points", simCap.diff, estimate(), 1e-6)

-- The slot panel's estimate for a worn item the sim didn't rank reads the same points.
worn = { [unranked.inv] = unranked.id }
v = view(nil, FURY_HIT)
for _, rr in ipairs(ns.SlotPanel.build(v).rows) do if rr.inv == unranked.inv then row3 = rr end end
set = Core.weightSetFor(SPEC)
weigh, sim = Core.weigher(SPEC, set), Core.simFor(SPEC, set)
T.near("slot panel: the sim estimate reads the weigher's points", row3.simDiff, estimate(), 1e-6)

-- With the sim's rankings, wearing the sim's best set (10% melee hit, past 8%) is still full gear marks: BiS loses the
-- same hit.
worn = {}
for inv, id in pairs(best) do worn[inv] = id end
T.near("sim: wearing the best set is 100% gear", view(nil, FURY_HIT).readiness.gear, 1, 1e-9)

T.done()
