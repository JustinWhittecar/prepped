-- HitCaps (prepped-sim#48): a spec's hit cap from its sim run, on the vendored HitCap's pools, and Bis.pick's cap pass.
local T = dofile("test/lib.lua")
local ns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Stats.lua", "vendor/SimGear/HitCap.lua", "vendor/SimGear/Score.lua",
  "Rank.lua", "Bis.lua", "HitCaps.lua")
local H, B = ns.HitCaps, ns.Bis

-- A melee set pricing 1% hit at 10 points, all of it melee.
local MELEE = { weights = { Strength = 1, MeleeHit = 10 }, hitParts = { MeleeHit = 10, SpellHit = 0 }, source = { kind = "sim" } }
local FURY = { pool = "melee", base = 0, caps = { 8, 27 }, past = { 0.3373 }, twoHand = { caps = { 8 }, past = {} } }

-- The value of `gear` percent of gear hit: HitCaps.value is the capped worth; Score.value already counted it linearly.
local function worth(hit, ws, gear, twoHand)
  local pools, key = H.pools(hit, ws, twoHand)
  return ws.weights[key] * gear + H.correction(pools, key, ws, gear)
end

-- Below the first cap hit counts in full; past it, at the past share up to the next breakpoint; past the last, nothing.
T.near("under the cap: linear", worth(FURY, MELEE, 5), 50)
T.near("at the cap", worth(FURY, MELEE, 8), 80)
T.near("past the cap at the past share", worth(FURY, MELEE, 10), 80 + 2 * 10 * 0.3373)
T.near("past the last breakpoint: nothing more", worth(FURY, MELEE, 30), 80 + 19 * 10 * 0.3373)
-- The base (talents, race, buffs) fills the cap first.
T.near("base counts toward the cap", worth({ pool = "melee", base = 3, caps = { 8 }, past = {} }, MELEE, 7), 50)
-- A two-hander: the two-hand breaks (Arms and Fury 2H: a hard cap at 8).
T.near("two-hand: hard cap", worth(FURY, MELEE, 10, true), 80)
-- Enhancement's three breakpoints: two past spans, then nothing.
local ENH = { pool = "melee", base = 2, caps = { 8, 20, 27 }, past = { 0.2909, 0.2247 } }
T.near("enhancement: 6% to the cap, 12% at the first share, 7% at the second, then nothing",
  worth(ENH, MELEE, 40), 60 + 12 * 10 * 0.2909 + 7 * 10 * 0.2247)

-- A past share above 1 (upstream's Rogue: 3.06 past the cap against its preset's 2.42 before it) counts as 1: hit past
-- the cap is never worth more than hit under it.
local ROGUE = { pool = "melee", base = 0, caps = { 8, 27 }, past = { 1.2645 } }
T.near("rogue: past share capped at 1", worth(ROGUE, MELEE, 12), 120)
T.near("rogue: nothing past 27", worth(ROGUE, MELEE, 30), 270)

-- A set whose hit weight is partly spell (SimGear's hitParts): a melee cap caps only the melee part; the spell part
-- stays linear.
local HYBRID = { weights = { MeleeHit = 10 }, hitParts = { MeleeHit = 6, SpellHit = 4 }, source = { kind = "sim" } }
T.near("hybrid: the spell part stays linear past a melee cap", worth({ pool = "melee", base = 0, caps = { 8 }, past = {} }, HYBRID, 10),
  6 * 8 + 4 * 10)
-- A caster: the spell pool caps the SpellHit weight.
local CASTER = { weights = { SpellPower = 1, SpellHit = 12 }, hitParts = { MeleeHit = 0, SpellHit = 12 }, source = { kind = "sim" } }
T.near("caster: spell cap", worth({ pool = "spell", base = 6, caps = { 17 }, past = {} }, CASTER, 14), 11 * 12)
-- No hit weight, or no cap: nothing to correct.
T.eq("no hit weight: no pools", (H.pools(FURY, { weights = { Strength = 1 }, source = {} })), nil)
T.eq("no cap: no pools", (H.pools(nil, MELEE)), nil)
T.eq("a malformed cap is no cap", (H.pools({ pool = "melee", caps = {} }, MELEE)), nil)
T.eq("a past count that doesn't fit is no cap", (H.pools({ pool = "melee", caps = { 8, 27 }, past = {} }, MELEE)), nil)
T.eq("an unknown pool is no cap", (H.pools({ pool = "holy", caps = { 8 }, past = {} }, MELEE)), nil)

-- Bis.pick with opts.hitCap: hit past the cap stops counting, so a hit-free item beats a hit item that scores more only
-- by its hit.
local function item(slot, stats, extra)
  local it = { slot = slot, stats = stats, req = 60, sources = { { type = "boss" } }, name = tostring(slot) .. next(stats) }
  for k, v in pairs(extra or {}) do it[k] = v end
  return it
end
local HARD8 = { pool = "melee", base = 0, caps = { 8 }, past = {} }
local items = {
  [101] = item("INVTYPE_HEAD", { MeleeHit = 4, Strength = 10 }, { name = "hit head" }),     -- 50
  [102] = item("INVTYPE_HEAD", { Strength = 45 }, { name = "plain head" }),                -- 45
  [201] = item("INVTYPE_SHOULDER", { MeleeHit = 3, Strength = 10 }, { name = "hit shoulders" }), -- 40
  [202] = item("INVTYPE_SHOULDER", { Strength = 36 }, { name = "plain shoulders" }),           -- 36
  [301] = item("INVTYPE_LEGS", { MeleeHit = 3, Strength = 20 }, { name = "hit legs" }),     -- 50
  [302] = item("INVTYPE_LEGS", { Strength = 30 }, { name = "plain legs" }),                 -- 30
}
local bis = B.pick({ items = items, weightSet = MELEE })
T.eq("linear: every hit item", bis[1].id .. "," .. bis[3].id .. "," .. bis[7].id, "101,201,301")
bis = B.pick({ items = items, weightSet = MELEE, hitCap = HARD8 })
-- 10% hit is 2% over: one hit item goes. Dropping the shoulders (3%, loses 4 points, frees 2% wasted = 20) leaves 7%:
-- 50 + 36 + 50 = 136 + 70 hit... the pass keeps the outfit worth most.
T.eq("capped: the hit shoulders go for the plain ones", bis[3].id, 202)
T.eq("capped: the hit head stays", bis[1].id, 101)
T.eq("capped: the hit legs stay", bis[7].id, 301)
T.near("capped: gear hit recorded", bis.hit and bis.hit.gear, 7)
T.near("capped: the cap the gear needs", bis.hit and bis.hit.need, 8)

-- The base fills part of the cap: with 4% from talents only 4% more counts, so two hit items go.
bis = B.pick({ items = items, weightSet = MELEE, hitCap = { pool = "melee", base = 4, caps = { 8 }, past = {} } })
T.eq("base 4: plain shoulders", bis[3].id, 202)
T.eq("base 4: plain head", bis[1].id, 102)
T.eq("base 4: the hit legs stay (worth most even without their hit)", bis[7].id, 301)

-- Your picks (locked) stay, and their hit counts toward the cap.
bis = B.pick({ items = items, weightSet = MELEE, hitCap = HARD8, locked = { [3] = 201 } })
T.eq("a pick stays", bis[3].id, 201)
T.eq("its hit counts: the head goes plain", bis[1].id, 102)

-- Rings: a pair slot swaps one ring, never to the other ring's item.
local rings = {
  [401] = item("INVTYPE_FINGER", { MeleeHit = 2, Strength = 10 }, { name = "hit ring a" }), -- 30
  [402] = item("INVTYPE_FINGER", { MeleeHit = 2, Strength = 9 }, { name = "hit ring b" }),  -- 29
  [403] = item("INVTYPE_FINGER", { Strength = 22 }, { name = "plain ring" }),               -- 22
  [501] = item("INVTYPE_LEGS", { MeleeHit = 7, Strength = 10 }, { name = "hit legs 7" }),   -- 80
}
bis = B.pick({ items = rings, weightSet = MELEE, hitCap = HARD8 })
local r = { bis[11].id, bis[12].id }
table.sort(r)
T.eq("rings: one hit ring goes, two different rings", r[1] .. "," .. r[2], "401,403")

-- Weapons: a two-hander's hard cap. A dual wielder past 8% keeps hit at the past share; with a two-hander hit past 8%
-- counts nothing (Fury's twoHand breaks).
local weapons = {
  [601] = item("INVTYPE_2HWEAPON", { MeleeHit = 2, Strength = 100 }, { name = "hit 2h" }),   -- 120
  [602] = item("INVTYPE_2HWEAPON", { Strength = 112 }, { name = "plain 2h" }),               -- 112
  [701] = item("INVTYPE_LEGS", { MeleeHit = 8, Strength = 0 }, { name = "legs 8" }),         -- 80
}
bis = B.pick({ items = weapons, weightSet = MELEE, hitCap = FURY })
T.eq("two-hander past a hard cap: the plain one", bis[16].id, 602)

-- No hitCap: Bis.pick is unchanged (no hit record).
bis = B.pick({ items = items, weightSet = MELEE })
T.eq("no cap: no hit record", bis.hit, nil)

-- One item against an outfit's hit (HitCaps.outfit, prepped-sim#48: capped hit wherever weights score gear). An item's
-- hit counts on top of the rest of the outfit's (the slots it empties taken off): HitCaps.inSlot is what its hit is
-- worth beyond weight x hit there, HitCaps.swapGain what swapping it in changes the outfit's loss to the cap by.
local outfit = H.outfit(HARD8, MELEE, { [1] = items[101], [3] = items[201], [7] = items[301] }) -- 4 + 3 + 3 = 10%
T.near("outfit: its gear hit", outfit.total, 10)
T.near("outfit: its loss, 2% past a hard 8", H.loss(outfit), -20)
-- The hit shoulders in their own slot: the rest wears 7%, so 1 of its 3% counts and 2% is lost.
T.near("inSlot: the outfit's own item, its hit past the cap", H.inSlot(outfit, 3, items[201]), -20)
-- A plain item has no hit to lose.
T.near("inSlot: no hit, no loss", H.inSlot(outfit, 3, items[202]), 0)
-- Swapping the plain shoulders in: the outfit drops to 7%, under the cap, so the 20 points lost to it come back.
T.near("swapGain: freeing hit past the cap", H.swapGain(outfit, 3, items[202]), 20)
-- Another 4% hit head in place of the hit head: nothing moves.
T.near("swapGain: same hit, no change", H.swapGain(outfit, 1, items[101]), 0)
-- An empty slot: the item adds its hit on top of all 10%.
T.near("swapGain: into an empty slot, all of it past the cap", H.swapGain(outfit, 15, item("INVTYPE_CLOAK", { MeleeHit = 1 })), -10)
-- Under the cap nothing changes: an outfit at 7% takes a 1% item in full.
local under = H.outfit(HARD8, MELEE, { [1] = items[101], [7] = items[301] })
T.near("under the cap: no loss", H.loss(under), 0)
T.near("under the cap: an item up to the cap counts in full", H.inSlot(under, 15, item("INVTYPE_CLOAK", { MeleeHit = 1 })), 0)
-- Weapons: a two-hander empties both hands and puts the two-hand breaks in force; an off hand empties a two-hander.
local dual = H.outfit(FURY, MELEE, { [7] = item("INVTYPE_LEGS", { MeleeHit = 8 }),
  [16] = item("INVTYPE_WEAPON", { MeleeHit = 1 }), [17] = item("INVTYPE_WEAPON", { MeleeHit = 1 }) })
T.near("dual wield: 10% at the past share past 8", H.loss(dual), -2 * 10 * (1 - 0.3373))
T.near("a two-hander with 1% hit: both hands' hit off, hard cap", H.swapGain(dual, 16, item("INVTYPE_2HWEAPON", { MeleeHit = 1 })),
  -10 - H.loss(dual))
local twoHanded = H.outfit(FURY, MELEE, { [7] = item("INVTYPE_LEGS", { MeleeHit = 8 }), [16] = item("INVTYPE_2HWEAPON", { MeleeHit = 2 }) })
T.near("two-hander: hard cap", H.loss(twoHanded), -20)
T.near("an off hand displaces the two-hander: its 2% off, the past share back", H.swapGain(twoHanded, 17, item("INVTYPE_WEAPON", { MeleeHit = 1 })),
  -1 * 10 * (1 - 0.3373) + 20)
-- No cap, or a set without a hit weight: no outfit, and every figure is 0.
T.eq("no cap: no outfit", H.outfit(nil, MELEE, {}), nil)
T.eq("no hit weight: no outfit", H.outfit(HARD8, { weights = { Strength = 1 }, source = {} }, {}), nil)
T.eq("no outfit: no loss", H.loss(nil), 0)
T.eq("no outfit: inSlot 0", H.inSlot(nil, 3, items[201]), 0)
T.eq("no outfit: swapGain 0", H.swapGain(nil, 3, items[201]), 0)

T.done()
