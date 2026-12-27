-- Ties go to the lower item ID: exact score ties never depend on table order. Points compare rounded to
-- 1e-6 (Bis.round), so two scores of the same worth that differ in the last bits of the float tie too.
-- The case: after PR #13 Core copies the item table when it drops an equip location (Core.itemsFor), the
-- copy iterates in another order, and Rogue waist's exact tie (Darkmantle Belt 226832 vs Darkmantle Waist
-- 226846) flipped winner.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local ns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Stats.lua", "vendor/SimGear/HitCap.lua", "vendor/SimGear/Score.lua", "Rank.lua", "Bis.lua")
local B = ns.Bis

local CAT = { weights = { Agility = 2, Strength = 2, Stamina = 0.5 }, source = { kind = "sim" } }
local function item(slot, stats, extra)
  local it = { slot = slot, stats = stats, req = 60, sources = { { type = "boss" } } }
  for k, v in pairs(extra or {}) do it[k] = v end
  return it
end

-- The same items inserted in the order given (a table's pairs() order follows how it was built).
local function inOrder(list)
  local t = {}
  for _, e in ipairs(list) do t[e[1]] = e[2] end
  return t
end
local function reversed(list)
  local r = {}
  for i = #list, 1, -1 do r[#r + 1] = list[i] end
  return r
end
-- Every insertion order of a short list.
local function permutations(list)
  if #list <= 1 then return { list } end
  local out = {}
  for i = 1, #list do
    local rest = {}
    for j, e in ipairs(list) do if j ~= i then rest[#rest + 1] = e end end
    for _, p in ipairs(permutations(rest)) do
      table.insert(p, 1, list[i])
      out[#out + 1] = p
    end
  end
  return out
end

-- The comparator.
T.eq("round to 1e-6", ns.Rank.round(1.23456749), 1.234567)
T.eq("lower ID ahead on equal points", ns.Rank.ahead(10, 226832, 10, 226846), true)
T.eq("higher ID behind on equal points", ns.Rank.ahead(10, 226846, 10, 226832), false)
T.eq("more points ahead whatever the ID", ns.Rank.ahead(10.5, 9, 10, 1), true)
T.eq("below the precision is a tie", ns.Rank.ahead(10 + 1e-9, 226846, 10, 226832), false)
T.eq("outfit keys by item ID first", ns.Rank.lowerID("9:12", 10), true)
T.eq("outfit keys: same item, suffix decides", ns.Rank.lowerID(10, "10:5"), true)
T.eq("an ID is never ahead of itself", ns.Rank.lowerID(10, 10), false)

-- Single slot: two equal items, in both insertion orders, give the lower ID.
local belt = { 226846, item("INVTYPE_WAIST", { Agility = 10 }, { name = "Waist" }) }
local waist = { 226832, item("INVTYPE_WAIST", { Agility = 10 }, { name = "Belt" }) }
for i, order in ipairs({ { belt, waist }, { waist, belt } }) do
  local bis = B.pick({ items = inOrder(order), weightSet = CAT })
  T.eq("equal waists, order " .. i .. ": lower ID", bis[6] and bis[6].id, 226832)
  local list = B.candidates({ items = inOrder(order), weightSet = CAT }, 6)
  T.eq("equal waists, order " .. i .. ": candidates lower ID first", list[1] and list[1].id, 226832)
end

-- A near-equal pair, apart by less than the precision, ties: the lower ID wins though the other scores
-- a hair more.
local hair = { 226846, item("INVTYPE_WAIST", { Agility = 10 + 2e-10 }) }
for i, order in ipairs({ { hair, waist }, { waist, hair } }) do
  local bis = B.pick({ items = inOrder(order), weightSet = CAT })
  T.eq("near-equal waists, order " .. i .. ": tie, lower ID", bis[6] and bis[6].id, 226832)
end
-- Apart by more than the precision: points decide.
local more = { 226846, item("INVTYPE_WAIST", { Agility = 10.001 }) }
T.eq("a real difference still wins", B.pick({ items = inOrder({ waist, more }), weightSet = CAT })[6].id, 226846)

-- A worn item (prefer: Equip best) still wins a tie before the ID does.
T.eq("prefer wins the tie", B.pick({ items = inOrder({ waist, belt }), weightSet = CAT, prefer = { [226846] = true } })[6].id, 226846)

-- Pairs: three equal rings fill the two slots lowest ID first, in every insertion order.
local rings = {
  { 503, item("INVTYPE_FINGER", { Agility = 10 }, { name = "C" }) },
  { 501, item("INVTYPE_FINGER", { Agility = 10 }, { name = "A" }) },
  { 502, item("INVTYPE_FINGER", { Agility = 10 }, { name = "B" }) },
}
for i, order in ipairs(permutations(rings)) do
  local bis = B.pick({ items = inOrder(order), weightSet = CAT })
  T.eq("equal rings, order " .. i .. ": ring 1", bis[11] and bis[11].id, 501)
  T.eq("equal rings, order " .. i .. ": ring 2", bis[12] and bis[12].id, 502)
end

-- Weapons: equal main hands, equal off hands, and a two-hander tied with the pair.
local weapons = {
  { 712, item("INVTYPE_WEAPON", { MainHandDps = 10 }, { name = "MH b" }) },
  { 711, item("INVTYPE_WEAPON", { MainHandDps = 10 }, { name = "MH a" }) },
  { 722, item("INVTYPE_HOLDABLE", { Agility = 5 }, { name = "OH b" }) },
  { 721, item("INVTYPE_HOLDABLE", { Agility = 5 }, { name = "OH a" }) },
}
local CASTER = { weights = { Agility = 2, MainHandDps = 1, TwoHandDps = 1 }, source = { kind = "sim" } }
for i, order in ipairs(permutations(weapons)) do
  local bis = B.pick({ items = inOrder(order), weightSet = CASTER })
  T.eq("equal weapons, order " .. i .. ": main hand", bis[16] and bis[16].id, 711)
  T.eq("equal weapons, order " .. i .. ": off hand", bis[17] and bis[17].id, 721)
  T.eq("equal weapons, order " .. i .. ": candidates 16", B.candidates({ items = inOrder(order), weightSet = CASTER }, 16)[1].id, 711)
  T.eq("equal weapons, order " .. i .. ": candidates 17", B.candidates({ items = inOrder(order), weightSet = CASTER }, 17)[1].id, 721)
end
-- Pinned main hand: the off hand among equals is still the lower ID.
for i, order in ipairs({ weapons, reversed(weapons) }) do
  local bis = B.pick({ items = inOrder(order), weightSet = CASTER, locked = { [16] = 712 } })
  T.eq("pinned main hand, order " .. i .. ": off hand", bis[17] and bis[17].id, 721)
  bis = B.pick({ items = inOrder(order), weightSet = CASTER, locked = { [17] = 722 } })
  T.eq("pinned off hand, order " .. i .. ": main hand", bis[16] and bis[16].id, 711)
end
-- A two-hander worth exactly the pair (10 + 10 = 20): the lower ID of two-hander and main hand.
local low2H = { 700, item("INVTYPE_2HWEAPON", { TwoHandDps = 20 }) }
local high2H = { 799, item("INVTYPE_2HWEAPON", { TwoHandDps = 20 }) }
for i, order in ipairs({ { low2H, weapons[1], weapons[2], weapons[3], weapons[4] }, { weapons[4], weapons[3], weapons[2], weapons[1], low2H } }) do
  T.eq("two-hander ties the pair, lower ID, order " .. i, B.pick({ items = inOrder(order), weightSet = CASTER })[16].id, 700)
end
for i, order in ipairs({ { high2H, weapons[1], weapons[2], weapons[3], weapons[4] }, { weapons[4], weapons[3], weapons[2], weapons[1], high2H } }) do
  local bis = B.pick({ items = inOrder(order), weightSet = CASTER })
  T.eq("two-hander ties the pair, higher ID loses, order " .. i, bis[16] and bis[16].id, 711)
end

-- Enchants: two equal enchants re-ranked in a form (Effects.formEnchants) lead with the lower spell ID,
-- whatever order they came in.
T.load(ns, "Effects.lua", "Consumables.lua")
local function enchantList(order)
  local list = {}
  for _, spell in ipairs(order) do list[#list + 1] = { row = { spell = spell, damage = 2 }, value = 1 } end
  return { list = list }
end
for i, order in ipairs({ { 20034, 13937 }, { 13937, 20034 } }) do
  local r = ns.Effects.formEnchants(enchantList(order), "FERAL_CAT", { FERAL_CAT = 14 }, { AttackPower = 1 }, function() return 0 end)
  T.eq("equal form enchants, order " .. i .. ": lower spell ID", r.best and r.best.row.spell, 13937)
end

-- Consumables: a family's equal entries, neither owned, give the lower item ID; owned still wins a tie.
local function elixir(id) return { id = id, name = "E" .. id, family = "flask", stats = { Agility = 25 }, duration = 3600 } end
local cscore = function(stats) return stats.Agility or 0 end
for i, order in ipairs({ { elixir(13452), elixir(9187) }, { elixir(9187), elixir(13452) } }) do
  local p = ns.Consumables.plan({ catalog = order, score = cscore, stock = {}, raidHours = 3 })
  local row
  for _, r in ipairs(p.rows) do if r.slot == "flask" then row = r end end
  T.eq("equal consumables, order " .. i .. ": lower item ID", row and row.item and row.item.id, 9187)
  p = ns.Consumables.plan({ catalog = order, score = cscore, stock = { [13452] = 1 }, raidHours = 3 })
  for _, r in ipairs(p.rows) do if r.slot == "flask" then row = r end end
  T.eq("equal consumables, order " .. i .. ": owned wins the tie", row and row.item and row.item.id, 13452)
end

-- Real data: Rogue waist, through Core (tools/smoke.lua's stubs). Weights only, and no other belts: which belt a sim run
-- ranks best is its own business, the tie between these two is ours.
local function load(class)
  local realPrint = print
  print = function() end
  arg = { [0] = "tools/smoke.lua", class, "-" }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print = realPrint
  assert(ok, err)
  return _G.PREPPED_NS
end
local BELT, WAIST = 226832, 226846
local rns = load("Rogue")
local Core = rns.Core
local d = Core.data()
T.eq("Darkmantle Belt in the Rogue data", d.items[BELT] and d.items[BELT].slot, "INVTYPE_WAIST")
T.eq("Darkmantle Waist in the Rogue data", d.items[WAIST] and d.items[WAIST].slot, "INVTYPE_WAIST")
for id, it in pairs(d.items) do
  if it.slot == "INVTYPE_WAIST" and id ~= BELT and id ~= WAIST then d.items[id] = nil end
end
for _, spec in ipairs({ "ASSASSINATION", "COMBAT", "SUBTLETY" }) do rns.SimRankings[spec] = nil end
Core.changed(true)
for _, spec in ipairs({ "ASSASSINATION", "COMBAT", "SUBTLETY" }) do
  local r = Core.bisReport(spec, { BELT, WAIST })
  local pb, pw = r.items[BELT] and r.items[BELT].points, r.items[WAIST] and r.items[WAIST].points
  T.eq(spec .. ": Belt and Waist tie", pb ~= nil and pw ~= nil and rns.Rank.round(pb) == rns.Rank.round(pw), true)
  T.eq(spec .. ": BiS waist is Darkmantle Belt", r.slots[6] and r.slots[6].id, BELT)
  -- The two real records picked from tables built in opposite orders (no filters, so just the pair).
  local list = { { BELT, d.items[BELT] }, { WAIST, d.items[WAIST] } }
  local ws = Core.weightSetFor(spec).ws
  for i, order in ipairs({ list, reversed(list) }) do
    local cands = rns.Bis.candidates({ items = inOrder(order), weightSet = ws }, 6)
    T.eq(spec .. " waist candidates, order " .. i .. ": Belt first", cands[1] and cands[1].id, BELT)
    local bis = rns.Bis.pick({ items = inOrder(order), weightSet = ws })
    T.eq(spec .. " waist BiS, order " .. i .. ": Belt", bis[6] and bis[6].id, BELT)
  end
end

arg = { [0] = testName }
T.done()
