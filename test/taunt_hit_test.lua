-- Hit's worth to a tank whose taunts must land (TauntHit.lua, owner 2026-12-25): 1% hit is 1% of the best set's TMI, up to
-- the 17% where a taunt can't miss, in the raced rows, each case's best set, its near ties, and the weights.
local T = dofile("test/lib.lua")
local ns = T.load({}, "TauntHit.lua")
local H = ns.TauntHit
local function item(name, hit, set) return { name = name, stats = { SpellHit = hit, MeleeHit = hit }, setID = set } end
local items = { [1] = item("neck a"), [2] = item("neck b", 1), [3] = item("neck c", 3), [4] = item("neck d"),
  [11] = item("legs a", nil, 7), [12] = item("legs b", 1), [21] = item("feet a", nil, 7), [22] = item("feet b", 2),
  [31] = item("ring a"), [32] = item("ring b"), [33] = item("ring c", 2), [34] = item("ring d", 1.9) }
local function run()
  return { metric = "tmi", tmi = 10000, worthPerEP = 50, hit = { pool = "melee", base = 0, caps = { 8 }, past = {} },
    cases = {
      { filters = { "pvp" }, best = { [2] = 1, [7] = 11, [8] = 21, [11] = 31, [12] = 32 },
        near = { { diff = -20, swap = { [2] = 2 } } } },
      { filters = { "pvp+reputation", "darkmoon+pvp+reputation" }, best = { [2] = 1, [7] = 11 } } },
    slots = {
      [2] = { { 1, 0, true }, { 2, 60, true }, { 4, -50 }, { 3, -250 } },
      [7] = { { 11, 0, true }, { 12, -40 } },
      [8] = { { 21, 0, true }, { 22, -50 } },
      [11] = { { 31, 0, true }, { 32, 0, true }, { 33, -20 }, { 34, -20 } },
    } }
end
local function apply(r, hides)
  H.apply(r, { items = items, unique = {}, setOf = function(id) return items[id].setID end,
    hidden = function(id, key) return hides and hides(id, key) or false end })
  return r
end
local function row(r, inv, id) for i, x in ipairs(r.slots[inv]) do if x[1] == id then return x, i end end end

local r = apply(run())
-- Neck: the tie with 1% hit is 100 ahead; 3% hit 250 behind is 50 ahead; the new best reads 0.
T.eq("neck best", r.cases[1].best[2], 2)
T.eq("neck best row", row(r, 2, 2)[2], 0)
T.eq("the old best is 100 behind", row(r, 2, 1)[2], -100)
T.eq("and no tie", row(r, 2, 1)[3], nil)
T.eq("3% hit", row(r, 2, 3)[2], -50)
T.eq("rows in the new order", select(2, row(r, 2, 3)), 2)
-- Feet and legs each gain, but both drop a piece of set 7: only the bigger one changes.
T.eq("feet change", r.cases[1].best[8], 22)
T.eq("legs keep the set's second piece", r.cases[1].best[7], 11)
-- Rings: one of the pair.
T.eq("one ring changes", (r.cases[1].best[11] == 33 and 1 or 0) + (r.cases[1].best[12] == 33 and 1 or 0), 1)
T.eq("only one", r.cases[1].best[11] ~= 34 and r.cases[1].best[12] ~= 34, true)
-- The near tie is against the new best set, never ahead of it.
T.eq("near: neck is best's now", r.cases[1].near[1].swap[2], nil)
T.eq("near: feet differ", r.cases[1].near[1].swap[8], 21)
T.eq("near: behind", r.cases[1].near[1].diff < 0, true)
-- Again: nothing moves.
local before = row(r, 2, 3)[2]; apply(r)
T.eq("applied once", row(r, 2, 3)[2], before)

-- A filter hiding the winner under any of the case's combinations keeps it out of that case only.
local h = apply(run(), function(id, key) return id == 2 and key == "darkmoon+pvp+reputation" end)
T.eq("not hidden: reference", h.cases[1].best[2], 2)
T.eq("hidden: the next best", h.cases[2].best[2], 3)

-- A case's best item with a worse row than others (raced against another case's set) stays unless hit puts one ahead.
local o = run(); o.cases[2].best = { [2] = 4, [7] = 11, [11] = 34 }; o.slots[2][2] = { 2, 60, true }; items[2].stats = {}
apply(o)
T.eq("no hit, no change", o.cases[2].best[2] ~= 2, true)
T.eq("hit still counts", o.cases[2].best[11], 33)
items[2].stats = { SpellHit = 1, MeleeHit = 1 }

-- Nor does a hit item come in over one its own rows put above it.
local u = run(); u.cases[2].best = { [2] = 4 }; u.slots[2] = { { 1, 0, true }, { 3, -350 }, { 4, -400 } }; apply(u)
T.eq("a better row outside the set: no change", u.cases[2].best[2], 4)

-- Past 17% hit is worth nothing.
local c = run(); c.hit.base = 16.5; apply(c)
T.eq("capped: half a percent counts", row(c, 2, 4)[2], -100)
local full = run(); full.hit.base = 17; apply(full)
T.eq("at the cap: best stays", full.cases[1].best[2], 1)
T.eq("at the cap: a tie keeps its gap", row(full, 2, 2)[2], 60)
T.eq("the cap is the taunt's", r.hit.caps[1], 17)

-- A damage run is left alone.
local dps = run(); dps.metric = "dps"; apply(dps)
T.eq("dps: untouched", dps.cases[1].best[2], 1)

-- Weights: 1% hit is 100 TMI, 2 EP at 50 TMI each, 18 points at 9 points an EP; a higher weight stays.
local w = { MeleeHit = 5, Stamina = 9 }; H.weigh(w, r, 9)
T.near("weight", w.MeleeHit, 18)
local hi = { MeleeHit = 30 }; H.weigh(hi, r, 9)
T.eq("a higher weight stays", hi.MeleeHit, 30)
local none = { MeleeHit = 5 }; H.weigh(none, dps, 9)
T.eq("not a tank run", none.MeleeHit, 5)
T.done()
