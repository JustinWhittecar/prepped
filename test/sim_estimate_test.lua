-- Items a DPS run didn't rank (#363's follow-up): estimated from their slot's own plain-stat rows, not from the best item
-- alone, and never better than a ranked item they beat in no stat.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua")
local S = ns.Sim

-- Heads: 1 the best (a set piece: taking it off loses the set's bonus, 20 DPS), 2 to 4 plain, 5 a proc item its points
-- can't price. 1 point = 1 DPS.
local run = { role = "dps", slots = {
  [1] = { { 1, 0 }, { 2, -30 }, { 3, -40 }, { 4, -50 }, { 5, -5 } },
  [2] = { { 11, 0 }, { 12, -3 } }, -- too few plain rows to measure a slot by
  [13] = { { 21, 0 }, { 22, -1 }, { 23, -2 }, { 24, -3 } }, [16] = { { 31, 0 }, { 32, -4 }, { 33, -5 }, { 34, -6 } },
} }
local points = { 100, 90, 80, 70, 60, [6] = 85, [7] = 90, [8] = 99, [11] = 10, [12] = 9, [13] = 8, [21] = 5, [22] = 4,
  [23] = 3, [24] = 2, [25] = 1, [31] = 9, [32] = 8, [33] = 7, [34] = 6, [35] = 5 }
local stats = { { Agility = 100 }, { Agility = 90 }, { Agility = 80 }, { Agility = 70 }, { Agility = 60 }, { Agility = 85 },
  { Agility = 50, Strength = 40 }, { Strength = 99 }, [11] = { Agility = 10 }, [12] = { Agility = 9 }, [13] = { Agility = 8 },
  [25] = { Agility = 1 }, [35] = { Agility = 5 } }
for i = 21, 24 do stats[i] = { Agility = points[i] } end
for i = 31, 34 do stats[i] = { Agility = points[i] } end
local function estimates(r) return S.estimates(r, 1, function(id) return points[id] end, function(id) return stats[id] end,
  function(id) return id ~= 1 and id ~= 5 end) end
local sim = { run = run, perPoint = 1, estimates = estimates(run) }
local function versus(inv, id, target, p) return S.versus(sim, inv, { id = id, points = p or points[id] }, { id = target, points = points[target] }) end

-- The plain rows say an item is worth its points less 120: the best's own bonus, which the points don't show.
T.eq("from the slot's plain rows", versus(1, 6, 1).diff, -35)
T.eq("still an estimate", versus(1, 6, 1).estimated, true)
T.eq("a ranked item keeps the sim's own figure", versus(1, 5, 1).diff, -5)
T.eq("against another ranked item", versus(1, 6, 2).diff, -5)
T.eq("never better than the best", versus(1, 6, 1, 500).diff, 0)

-- 6 (85 agility) against 2 (90): under it by its points already. With the row above it lower than its points say, under
-- that row's figure.
local low = { role = "dps", slots = { [1] = { { 1, 0 }, { 2, -60 }, { 3, -40 }, { 4, -50 } } } }
sim = { run = low, perPoint = 1, estimates = estimates(low) }
T.eq("no stat better than a ranked item: not above it", versus(1, 6, 1).diff, -60)
T.eq("sorted under it", versus(1, 6, 1).capped, true)
T.near("a stat the ranked item lacks: not held to it", versus(1, 7, 1).diff, -40, 1e-9)
T.near("another roll's points, not the stats on file: not held", versus(1, 6, 1, 85.5).diff, -44.5, 1e-9)
sim.run.slots[1][1][3] = true
T.eq("a tie for best counts as 0", versus(1, 6, 1).diff, -60)

-- Slots it can't measure: by weight points from the best, as before.
sim = { run = run, perPoint = 1, estimates = estimates(run) }
T.eq("too few plain rows: from the best", versus(2, 13, 11).diff, -3)
T.eq("trinkets: from the best", versus(13, 25, 21).diff, -4)
T.eq("weapons: from the best", versus(16, 35, 31).diff, -4)
T.eq("rings and trinkets 12, 14 read 11's and 13's list", sim.estimates[12], nil)

T.eq("a tank's run: none, its anchors do this", estimates({ role = "tank", slots = run.slots }), nil)
T.eq("a healer's run: none", estimates({ role = "healer", slots = run.slots }), nil)
T.done()
