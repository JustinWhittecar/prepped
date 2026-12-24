local T = dofile("test/lib.lua")
local ns = T.load({}, "Rank.lua", "Consumables.lua")
local C = ns.Consumables

-- Stat weights for these tests (SimGear keys): 1 point per Agility or Strength, 10 per % crit,
-- 0.1 per health point, 0.5 per attack power.
local W = { Agility = 1, Strength = 1, MeleeCrit = 10, Health = 0.1, AttackPower = 0.5 }
local function score(stats)
  local s = 0
  for k, v in pairs(stats) do s = s + (W[k] or 0) * v end
  return s
end
local function plan(opts)
  opts.score = opts.score or score
  opts.stock = opts.stock or {}
  opts.raidHours = opts.raidHours or 3
  return C.plan(opts)
end
-- The row a plan gives for an item, or for a family.
local function rowOf(p, id)
  for _, r in ipairs(p.rows) do if r.item and r.item.id == id then return r end end
end
local function familyRow(p, family)
  for _, r in ipairs(p.rows) do if r.slot == family then return r end end
end
local function names(p, family)
  local o = {}
  for _, r in ipairs(p.rows) do if r.slot == family and r.item then o[#o + 1] = r.item.name end end
  table.sort(o)
  return table.concat(o, ", ")
end

local TITANS = { id = 13510, name = "Flask of the Titans", family = "flask", stats = { Health = 400 }, duration = 7200, persists = true }

-- Needed = ceil(raid length / duration): a 2-hour flask on a 3-hour night needs 2.
local p = plan({ catalog = { TITANS } })
local flask = familyRow(p, "flask")
T.eq("flask row", flask and flask.item.id, 13510)
T.eq("needed", flask.need, 2)
T.eq("have", flask.have, 0)
T.eq("full points", flask.max, 40)
T.eq("earned points", flask.points, 0)

-- Partial stock counts partially: 1 of the 2 needed is half the points.
local function flaskWith(count) return familyRow(plan({ catalog = { TITANS }, stock = { [13510] = count } }), "flask") end
T.eq("1 of 2 -> half points", flaskWith(1).points, 20)
T.eq("2 of 2 -> full points", flaskWith(2).points, 40)
T.eq("5 of 2 -> capped at full", flaskWith(5).points, 40)

-- One flask: the highest-scoring one, price ignored; a pick overrides it, "none" drops it.
local WEAK = { id = 1, name = "Weak flask", family = "flask", stats = { Health = 100 }, duration = 7200 }
T.eq("best flask", familyRow(plan({ catalog = { WEAK, TITANS } }), "flask").item.id, 13510)
T.eq("picked flask", familyRow(plan({ catalog = { WEAK, TITANS }, picks = { flask = 1 } }), "flask").item.id, 1)
T.eq("flask none", familyRow(plan({ catalog = { WEAK, TITANS }, picks = { flask = "none" } }), "flask"), nil)

-- Totals across rows feed Readiness's consumables part.
local MONGOOSE = { id = 13452, name = "Elixir of the Mongoose", family = "buff", stats = { Agility = 25, MeleeCrit = 2 }, duration = 1800 }
local both = plan({ catalog = { TITANS, MONGOOSE }, stock = { [13510] = 1, [13452] = 6 } })
T.eq("mongoose: one per pull on prog", rowOf(both, 13452).need, 18) -- lost on each wipe
T.eq("total have", both.have, 35) -- flask 20 of 40 + Mongoose 6 of 18 x 45
T.eq("total bis", both.bis, 85)

-- Inside a raid instance a row counts by its active buff (by item), not by stock.
local function raid(auras)
  return plan({ catalog = { TITANS, MONGOOSE }, stock = { [13510] = 5, [13452] = 5 }, auras = auras })
end
local r = raid({ [13510] = true })
T.eq("flask up -> full", rowOf(r, 13510).points, 40)
T.eq("mongoose down -> nothing, stock ignored", rowOf(r, 13452).points, 0)
T.eq("raid have", r.have, 40)
T.eq("raid bis", r.bis, 85)
-- An unreadable buff: not scored either way, flagged so no reminder fires.
r = raid({ [13510] = true, [13452] = "unknown" })
T.eq("unknown flagged", rowOf(r, 13452).unknown, true)
T.eq("unknown left out of bis", r.bis, 40)
T.eq("unknown left out of have", r.have, 40)

-- One buff per stat, whatever kind: an elixir and a scroll of the same stat conflict (seen in game
-- 2026-11-23), so only the better one is planned. Different stats stack. A buff worth nothing is left out.
local GREATER_AGI = { id = 9187, name = "Elixir of Greater Agility", family = "buff", stats = { Agility = 25 }, duration = 3600 }
local SCROLL_AGI = { id = 10309, name = "Scroll of Agility IV", family = "buff", stats = { Agility = 17 }, duration = 1800 }
local GREATER_STR = { id = 9206, name = "Elixir of Greater Strength", family = "buff", stats = { Strength = 25 }, duration = 3600 }
local MANA = { id = 20007, name = "Mageblood Elixir", family = "buff", stats = { Mp5 = 12 }, duration = 3600 }
local stack = plan({ catalog = { SCROLL_AGI, GREATER_AGI, MONGOOSE, GREATER_STR, MANA } })
T.eq("best per stat", names(stack, "buff"), "Elixir of Greater Strength, Elixir of the Mongoose")

-- The best combination, not the best item first: a two-stat elixir worth 60 blocks both
-- Mongoose (45) and Greater Strength (25), which together are worth 70.
local TWO_STAT = { id = 90002, name = "Test two-stat elixir", family = "buff", stats = { Agility = 30, Strength = 30 }, duration = 1800 }
T.eq("best combination", names(plan({ catalog = { TWO_STAT, MONGOOSE, GREATER_STR } }), "buff"),
  "Elixir of Greater Strength, Elixir of the Mongoose")

-- Crit: whether Mongoose's and Grizzly's +2% crit both count is untested, so by default a shared
-- crit stat is a conflict; once tested, critStacks lets them both in.
local GRIZZLY = { id = 90003, name = "Elixir of the Grizzly", family = "buff", stats = { Strength = 25, MeleeCrit = 2 }, duration = 1800 }
local function buffCount(p) local n = 0 for _, row in ipairs(p.rows) do if row.slot == "buff" then n = n + 1 end end return n end
T.eq("shared crit conflicts by default", buffCount(plan({ catalog = { MONGOOSE, GRIZZLY } })), 1)
T.eq("critStacks lets both in", buffCount(plan({ catalog = { MONGOOSE, GRIZZLY }, critStacks = true })), 2)

-- A pick per stat (the options dropdowns): the picked buff is planned, and the rest is planned around it.
-- Scroll of Agility for Agility rules out Mongoose, which frees crit for Grizzly.
T.eq("picked scroll", names(plan({ catalog = { MONGOOSE, SCROLL_AGI, GREATER_STR, GRIZZLY }, picks = { Agility = 10309 } }), "buff"),
  "Elixir of the Grizzly, Scroll of Agility IV")
-- "none" for a stat: nothing that raises it.
T.eq("no agility", names(plan({ catalog = { MONGOOSE, GREATER_AGI, GREATER_STR }, picks = { Agility = "none" } }), "buff"),
  "Elixir of Greater Strength")

-- Filters: the defaults skip what the player has excluded (here a reputation reward); a pick still wins.
local REP_ELIXIR = { id = 90001, name = "Test reputation elixir", family = "buff", stats = { Agility = 60 }, duration = 3600, source = "reputation" }
local REP_FLASK = { id = 90004, name = "Test reputation flask", family = "flask", stats = { Health = 900 }, duration = 7200, source = "reputation" }
local function filtered(filters, picks)
  return plan({ catalog = { MONGOOSE, REP_ELIXIR, TITANS, REP_FLASK }, filters = filters, picks = picks })
end
T.eq("no filter -> rep elixir", names(filtered(nil), "buff"), "Test reputation elixir")
T.eq("reputation excluded -> Mongoose", names(filtered({ reputation = true }), "buff"), "Elixir of the Mongoose")
T.eq("reputation excluded -> Titans", familyRow(filtered({ reputation = true }), "flask").item.id, 13510)
T.eq("pick beats filter", names(filtered({ reputation = true }, { Agility = 90001 }), "buff"), "Test reputation elixir")

-- What a buff blocks can differ from how it scores: Greater Fortitude's health scores as Stamina
-- (SimGear has no health stat) but blocks only other health buffs, so Rumsey Rum's Stamina still fits.
W.Stamina = 1
local FORTITUDE = { id = 250335, name = "Elixir of Greater Fortitude", family = "buff", stats = { Stamina = 40 }, claims = { "Health" }, duration = 1800 }
local RUMSEY = { id = 21151, name = "Rumsey Rum Black Label", family = "buff", stats = { Stamina = 15 }, duration = 900 }
T.eq("claims decide conflicts", names(plan({ catalog = { FORTITUDE, RUMSEY } }), "buff"),
  "Elixir of Greater Fortitude, Rumsey Rum Black Label")

-- An exact tie goes to what the player owns, not to catalog order.
local DISTILLED = { id = 246948, name = "Distilled Firewater", family = "buff", stats = { AttackPower = 35 }, duration = 1200 }
local WINTERFALL = { id = 12820, name = "Winterfall Firewater", family = "buff", stats = { AttackPower = 35 }, duration = 1200 }
T.eq("tie -> owned buff", names(plan({ catalog = { DISTILLED, WINTERFALL }, stock = { [12820] = 25 } }), "buff"), "Winterfall Firewater")
local DUMPLINGS = { id = 20452, name = "Smoked Desert Dumplings", family = "food", stats = { Strength = 20 }, duration = 900 }
local STEAK = { id = 250072, name = "Swiftstrike Steak", family = "food", stats = { Agility = 20 }, duration = 900 }
T.eq("tie -> owned food", familyRow(plan({ catalog = { STEAK, DUMPLINGS }, stock = { [20452] = 41 } }), "food").item.id, 20452)

-- Potions are stock only, counted for a prog night: a boss pull every Consumables.MINUTES_PER_PULL
-- minutes (18 in 3 hours), each potion taking its share of the one potion cooldown per pull.
T.eq("pulls in 3 hours", C.pulls(3), 18)
T.eq("pulls in 2.5 hours", C.pulls(2.5), 15)
local HEALING = { id = 13446, name = "Major Healing Potion", family = "potion", stats = {}, perPull = 0.3 }
local FREE_ACTION = { id = 5634, name = "Free Action Potion", family = "potion", stats = {}, perPull = 0.15 }
local pots = plan({ catalog = { TITANS, HEALING, FREE_ACTION }, stock = { [13446] = 3, [5634] = 4 } })
T.eq("healing need", rowOf(pots, 13446) and rowOf(pots, 13446).need, 6) -- 18 x 0.3 = 5.4
T.eq("healing have", rowOf(pots, 13446) and rowOf(pots, 13446).have, 3)
T.eq("free action need", rowOf(pots, 5634) and rowOf(pots, 5634).need, 3) -- 18 x 0.15 = 2.7
T.eq("free action listed too", rowOf(pots, 5634) and rowOf(pots, 5634).slot, "potion")
T.eq("potions add no points", pots.bis, 40)
T.eq("longer night, more potions", rowOf(plan({ catalog = { HEALING }, raidHours = 4 }), 13446).need, 8) -- 24 x 0.3

-- Dark and Demonic Runes share their own cooldown (Forever item category 1153, not the potions' 4):
-- one row for the pool, the stock of both counted.
local DEMONIC = { id = 12662, name = "Demonic Rune", family = "potion", pool = "rune", poolLabel = "Demonic or Dark Rune", stats = {}, perPull = 0.5 }
local DARK = { id = 20520, name = "Dark Rune", family = "potion", pool = "rune", stats = {}, perPull = 0.5 }
local runes = plan({ catalog = { DEMONIC, DARK, HEALING }, stock = { [12662] = 3, [20520] = 1 } })
local runeRows = 0
for _, r in ipairs(runes.rows) do if r.item and r.item.pool == "rune" then runeRows = runeRows + 1 end end
T.eq("one rune row", runeRows, 1)
T.eq("rune row need", rowOf(runes, 12662).need, 9)
T.eq("rune row counts both", rowOf(runes, 12662).have, 4)
T.eq("rune pool shows its members", rowOf(runes, 12662).pool and #rowOf(runes, 12662).pool, 2)
T.eq("rune row label", rowOf(runes, 12662).label, "Demonic or Dark Rune")
T.eq("potion beside runes", rowOf(runes, 13446).need, 6)

-- Buffs lost on death: on prog each wipe takes one, so a night needs one per pull, or by duration if
-- that's more. Buffs that persist (flasks, Forever's foods; weapon stones are item enchants) count by duration.
local MONGOOSE = { id = 13452, name = "Elixir of the Mongoose", family = "buff", stats = { Agility = 25 }, duration = 1800 }
T.eq("elixir: one per pull", rowOf(plan({ catalog = { MONGOOSE } }), 13452).need, 18)
local FLASK = { id = 13510, name = "Flask", family = "flask", stats = { Health = 120 }, duration = 7200, persists = true }
T.eq("flask: by duration", rowOf(plan({ catalog = { FLASK } }), 13510).need, 2)
local STEAK_P = { id = 250072, name = "Swiftstrike Steak", family = "food", stats = { Agility = 20 }, duration = 900, persists = true }
T.eq("persisting food: by duration", rowOf(plan({ catalog = { STEAK_P } }), 250072).need, 12)
local STONE = { id = 12643, name = "Dense Weightstone", family = "weapon", stats = { AttackPower = 112 }, duration = 1800 }
T.eq("weapon buff: by duration (an item enchant)", rowOf(plan({ catalog = { STONE } }), 12643).need, 6)
local QUICK = { id = 1, name = "Ten-minute buff", family = "buff", stats = { Agility = 1 }, duration = 300 }
T.eq("short buff: duration wins", rowOf(plan({ catalog = { QUICK } }), 1).need, 36)

-- Extra food (Dragonbreath Chili): no Well Fed, so it's its own family and never displaces food.
local CHILI = { id = 12217, name = "Dragonbreath Chili", family = "extra", stats = { AttackPower = 39 }, duration = 600 }
local fed = plan({ catalog = { STEAK, CHILI } })
T.eq("food kept beside chili", familyRow(fed, "food") and familyRow(fed, "food").item.id, 250072)
T.eq("chili row", familyRow(fed, "extra") and familyRow(fed, "extra").item.id, 12217)
T.eq("chili needs 18 on a 3-hour night", familyRow(fed, "extra").need, 18)

-- Items not obtainable before raids (Excluded: Elemental Sharpening Stone's plans drop in Molten Core)
-- are never a default, whatever the filters; a pick still wins.
local ESS = { id = 18262, name = "Elemental Sharpening Stone", family = "weapon", stats = { MeleeCrit = 2 }, duration = 1800 }
local DENSE = { id = 12643, name = "Dense Weightstone", family = "weapon", stats = { AttackPower = 112 }, duration = 1800 }
T.eq("unavailable skipped", familyRow(plan({ catalog = { ESS, DENSE }, unavailable = { [18262] = true } }), "weapon").item.id, 12643)
T.eq("available -> best", familyRow(plan({ catalog = { ESS, DENSE } }), "weapon").item.id, 12643) -- 56 points beats 20
T.eq("pick beats unavailable", familyRow(plan({ catalog = { ESS, DENSE }, unavailable = { [18262] = true }, picks = { weapon = 18262 } }), "weapon").item.id, 18262)

-- forSpec: the catalog entries a spec gets.
do
  local ROLES = { melee = true, tank = true }
  local cat = {
    { id = 1, name = "Melee elixir", family = "buff", stats = { Agility = 1 }, duration = 1800, roles = { melee = true } },
    { id = 2, name = "Caster oil", family = "weapon", stats = { SpellPower = 36 }, duration = 1800, roles = { caster = true } },
    { id = 12404, name = "Dense Sharpening Stone", family = "weapon", damage = 8, edge = "sharp", stats = {}, duration = 1800, roles = ROLES },
    { id = 12643, name = "Dense Weightstone", family = "weapon", damage = 8, edge = "blunt", stats = {}, duration = 1800, roles = ROLES },
    { id = 18262, name = "Elemental Sharpening Stone", family = "weapon", stats = { MeleeCrit = 2 }, duration = 1800, roles = ROLES },
    { id = 13444, name = "Major Mana Potion", family = "potion", stats = {}, perPull = 0.8, roles = { caster = true } },
    { id = 13446, name = "Major Healing Potion", family = "potion", stats = {}, perPull = { default = 0.3, tank = 0.35 }, roles = { melee = true, tank = true } },
  }
  local function ids(list) local o = {} for _, e in ipairs(list) do o[#o + 1] = e.id end table.sort(o) return table.concat(o, ",") end
  local function byId(list, id) for _, e in ipairs(list) do if e.id == id then return e end end end
  -- Cat (feral, also melee) on a staff: weapon buffs are open now (a form takes the weapon's damage), only the
  -- blunt stone fits, and its +8 damage scores as 8 x 14 attack power.
  local feral = C.forSpec(cat, { role = "feral", also = "melee", extra = { [13444] = 0.5 }, formAP = 14, weapon = { edge = "blunt", twoHand = true } })
  T.eq("cat entries", ids(feral), "1,12643,13444,13446,18262")
  T.eq("cat stone as AP", byId(feral, 12643).stats.AttackPower, 112)
  T.eq("cat extra mana potions", byId(feral, 13444).perPull, 0.5)
  -- A role's share: the role's own, else the role it also takes, else the default.
  T.eq("cat healing share", byId(feral, 13446).perPull, 0.3)
  local bear = C.forSpec(cat, { role = "bear", also = "tank" })
  T.eq("bear healing share", byId(bear, 13446).perPull, 0.35)
  T.eq("catalog entry untouched", cat[4].stats.AttackPower, nil)
  -- A warrior with a two-hand sword: the sharp stone, its damage as two-hand DPS at the assumed 3.5 speed.
  local arms = C.forSpec(cat, { role = "melee", weapon = { edge = "sharp", twoHand = true } })
  T.eq("arms entries", ids(arms), "1,12404,13446,18262")
  T.near("arms stone as 2H DPS", byId(arms, 12404).stats.TwoHandDps, 8 / 3.5)
  local rogue = C.forSpec(cat, { role = "melee", weapon = { edge = "sharp", twoHand = false } })
  T.near("one-hand stone as main-hand DPS", byId(rogue, 12404).stats.MainHandDps, 8 / 2.6)
  -- Weapon type unknown (fist weapon, nothing worn): both stones offered.
  T.eq("unknown edge -> both", ids(C.forSpec(cat, { role = "melee" })), "1,12404,12643,13446,18262")
  -- Unavailable items are left out of the list entirely.
  T.eq("unavailable dropped", ids(C.forSpec(cat, { role = "melee", unavailable = { [18262] = true } })), "1,12404,12643,13446")
end

-- Always-planned buffs: no sim weighs health regen, so Troll's Blood scores 0 for every spec, yet it is
-- planned (and so reminded) at 0 points, the strongest one first, one per stat like any buff.
do
  local MAJOR = { id = 20004, name = "Major Troll's Blood Elixir", family = "buff", stats = { Hp5 = 20 }, duration = 3600, always = true }
  local TROLL = { id = 3826, name = "Troll's Blood Elixir", family = "buff", stats = { Hp5 = 12 }, duration = 3600, always = true }
  local MONGOOSE = { id = 13452, name = "Elixir of the Mongoose", family = "buff", stats = { Agility = 25, MeleeCrit = 2 }, duration = 1800 }
  local p = plan({ catalog = { MONGOOSE, MAJOR, TROLL } })
  T.eq("always: planned beside scored buffs", names(p, "buff"), "Elixir of the Mongoose, Major Troll's Blood Elixir")
  local r = rowOf(p, 20004)
  T.eq("always: worth 0", r.max, 0)
  T.eq("always: one per pull (lost on death)", r.need, 18)
  T.eq("always: bis unmoved", p.bis, 45)
  -- Excluded by a filter: the next one takes the stat.
  local q = plan({ catalog = { { id = 20004, name = "Major Troll's Blood Elixir", family = "buff", stats = { Hp5 = 20 }, duration = 3600, always = true, source = "juju" }, TROLL },
    filters = { juju = true } })
  T.eq("always: excluded falls through", names(q, "buff"), "Troll's Blood Elixir")
  -- A pick wins, and "none" leaves the stat empty.
  T.eq("always: pick", names(plan({ catalog = { MAJOR, TROLL }, picks = { Hp5 = 3826 } }), "buff"), "Troll's Blood Elixir")
  T.eq("always: none", names(plan({ catalog = { MAJOR, TROLL }, picks = { Hp5 = "none" } }), "buff"), "")
  -- In a raid it is reminded like any buff: the row reads the aura.
  local raid = plan({ catalog = { MAJOR }, auras = { [20004] = false } })
  T.eq("always: raid row missing", rowOf(raid, 20004).have, 0)
end

-- Jujus are optional: with their box ticked they're no default, but a pick still takes one; unticked
-- they compete like any buff.
do
  local JUJU = { id = 12451, name = "Juju Power", family = "buff", stats = { Strength = 30 }, duration = 1800, source = "juju" }
  local GIANT = { id = 9206, name = "Elixir of Greater Strength", family = "buff", stats = { Strength = 25 }, duration = 3600 }
  T.eq("juju ticked: elixir", names(plan({ catalog = { JUJU, GIANT }, filters = { juju = true } }), "buff"), "Elixir of Greater Strength")
  T.eq("juju ticked: pick wins", names(plan({ catalog = { JUJU, GIANT }, filters = { juju = true }, picks = { Strength = 12451 } }), "buff"), "Juju Power")
  T.eq("juju unticked: best wins", names(plan({ catalog = { JUJU, GIANT }, filters = {} }), "buff"), "Juju Power")
end

-- Worth too little to plan: a buff or flask under 5% of the spec's best buff is noise in the weights
-- (a 0.001 Stamina weight put Flask of the Titans and Elixir of the Phalanx on Fury), not a plan.
do
  local GRIZZLY = { id = 250351, name = "Elixir of the Grizzly", family = "buff", stats = { Strength = 25, MeleeCrit = 2 }, duration = 1800 }
  local TINY = { id = 9, name = "Tiny elixir", family = "buff", stats = { AttackPower = 1 }, duration = 1800 }      -- 0.5 of 45
  local SMALL = { id = 10, name = "Small elixir", family = "buff", stats = { AttackPower = 6 }, duration = 1800 }    -- 3 of 45
  local FLASK = { id = 11, name = "Tiny flask", family = "flask", stats = { AttackPower = 2 }, duration = 7200 }
  T.eq("floor: tiny buff dropped", names(plan({ catalog = { GRIZZLY, TINY } }), "buff"), "Elixir of the Grizzly")
  T.eq("floor: 5%+ kept", names(plan({ catalog = { GRIZZLY, SMALL } }), "buff"), "Elixir of the Grizzly, Small elixir")
  T.eq("floor: tiny flask dropped", familyRow(plan({ catalog = { GRIZZLY, FLASK } }), "flask"), nil)
  T.eq("floor: flask alone kept", familyRow(plan({ catalog = { FLASK } }), "flask").item.id, 11)
  T.eq("floor: pick wins", names(plan({ catalog = { GRIZZLY, TINY }, picks = { AttackPower = 9 } }), "buff"), "Elixir of the Grizzly, Tiny elixir")
  T.eq("floor: flask pick wins", familyRow(plan({ catalog = { GRIZZLY, FLASK }, picks = { flask = 11 } }), "flask").item.id, 11)
  -- A tank's Stamina buffs dwarf its threat buffs, which conflict with nothing: what the catalog lists for tanks is
  -- planned at any worth above 0 (owner 2026-12-24). A real conflict still goes to the better buff.
  local BIG = { id = 12, name = "Big elixir", family = "buff", stats = { Strength = 500 }, duration = 1800 }
  local TANKS = { melee = true, tank = true }
  local WATER = { id = 13, name = "Firewater", family = "buff", stats = { AttackPower = 2 }, duration = 1800, roles = TANKS }
  local CHILI = { id = 14, name = "Chili", family = "extra", stats = { AttackPower = 2 }, duration = 1800, roles = TANKS }
  local STONE = { id = 15, name = "Stone", family = "weapon", stats = { AttackPower = 2 }, duration = 1800, roles = TANKS }
  local NONE = { id = 16, name = "Worthless", family = "food", stats = { Hp5 = 1 }, duration = 1800, roles = TANKS }
  local CLASH = { id = 17, name = "Clash", family = "buff", stats = { Strength = 1 }, duration = 1800, roles = TANKS }
  local function planned(role, also)
    local out = {}
    local catalog = ns.Consumables.forSpec({ BIG, TINY, WATER, CHILI, STONE, NONE, CLASH }, { role = role, also = also })
    for _, r in ipairs(plan({ catalog = catalog }).rows) do out[#out + 1] = r.item.name end
    table.sort(out)
    return table.concat(out, ", ")
  end
  T.eq("floor: a tank keeps small threat buffs", planned("tank"), "Big elixir, Chili, Firewater, Stone")
  T.eq("floor: a bear, which also takes a tank's", planned("bear", "tank"), "Big elixir, Chili, Firewater, Stone")
  T.eq("floor: other roles as before", planned("melee"), "Big elixir")
  T.eq("floor: the catalog isn't written", WATER.keep, nil)
end

-- A tie goes to the buff that wastes nothing and lasts longer: a mage scores Elixir of Cunning's Agility
-- at 0, so it ties Elixir of Greater Intellect and the hour-long elixir should win.
do
  local function intOnly(stats) return (stats.Intellect or 0) * 0.25 end
  local CUNNING = { id = 250328, name = "Elixir of Cunning", family = "buff", stats = { Agility = 25, Intellect = 25 }, duration = 1800 }
  local GINT = { id = 9179, name = "Elixir of Greater Intellect", family = "buff", stats = { Intellect = 25 }, duration = 3600 }
  T.eq("tie: longer, fewer stats", names(plan({ catalog = { CUNNING, GINT }, score = intOnly }), "buff"), "Elixir of Greater Intellect")
  T.eq("tie: order doesn't matter", names(plan({ catalog = { GINT, CUNNING }, score = intOnly }), "buff"), "Elixir of Greater Intellect")
end

-- Class-only entries: Mighty Rage Potion is rage, so a Protection Paladin (tank role) never gets it.
do
  local RAGE = { id = 13442, name = "Mighty Rage Potion", family = "potion", stats = {}, perPull = 0.5, roles = { tank = true }, classes = { WARRIOR = true, DRUID = true } }
  T.eq("class: paladin tank", #C.forSpec({ RAGE }, { role = "tank", class = "PALADIN" }), 0)
  T.eq("class: warrior tank", #C.forSpec({ RAGE }, { role = "tank", class = "WARRIOR" }), 1)
  T.eq("class: bear", #C.forSpec({ RAGE }, { role = "bear", also = "tank", class = "DRUID" }), 1)
end

-- The real catalog: who gets what (data/Consumables.lua).
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local function has(spec, class, name)
    local role = d.ConsumableRoles[spec]
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role],
      extra = d.ConsumableExtraPotions[role], class = class })) do
      if e.name == name then return true end
    end
    return false
  end
  T.eq("data: hunter no Firewater (melee AP only)", has("MARKSMANSHIP", "HUNTER", "Winterfall Firewater"), false)
  T.eq("data: hunter no Distilled Firewater", has("MARKSMANSHIP", "HUNTER", "Distilled Firewater"), false)
  T.eq("data: hunter Juju Might (all AP)", has("MARKSMANSHIP", "HUNTER", "Juju Might"), true)
  T.eq("data: cat Firewater", has("FERAL_CAT", "DRUID", "Winterfall Firewater"), true)
  T.eq("data: hunter mana potion", has("MARKSMANSHIP", "HUNTER", "Major Mana Potion"), true)
  T.eq("data: prot paladin no rage", has("PROTECTION", "PALADIN", "Mighty Rage Potion"), false)
  T.eq("data: prot warrior rage", has("PROTECTION", "WARRIOR", "Mighty Rage Potion"), true)
  T.eq("data: bear rage", has("FERAL_BEAR", "DRUID", "Mighty Rage Potion"), true)
  T.eq("data: healer no Phalanx", has("RESTORATION", "DRUID", "Elixir of the Phalanx"), false)
  T.eq("data: healer no Brute Force", has("HOLY", "PRIEST", "Elixir of Brute Force"), false)
  T.eq("data: fury no Phalanx", has("FURY", "WARRIOR", "Elixir of the Phalanx"), false)
  T.eq("data: bear Phalanx", has("FERAL_BEAR", "DRUID", "Elixir of the Phalanx"), true)
  T.eq("data: prot paladin Phalanx", has("PROTECTION", "PALADIN", "Elixir of the Phalanx"), true)
  T.eq("data: caster no Cunning", has("ARCANE", "MAGE", "Elixir of Cunning"), false)
  T.eq("data: hunter Cunning", has("MARKSMANSHIP", "HUNTER", "Elixir of Cunning"), true)
  T.eq("data: caster no chili", has("FIRE", "MAGE", "Dragonbreath Chili"), false)
  T.eq("data: hunter no chili", has("MARKSMANSHIP", "HUNTER", "Dragonbreath Chili"), false)
end

-- The real catalog on a prog night: shares of each cooldown, runes, and what survives death.
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local SPECS = {
    FERAL_CAT = "DRUID", FERAL_BEAR = "DRUID", BALANCE = "DRUID", RESTORATION = "DRUID",
    MARKSMANSHIP = "HUNTER", SURVIVAL_MELEE = "HUNTER", FIRE = "MAGE", HOLY = "PALADIN", PROTECTION = "PALADIN",
    RETRIBUTION = "PALADIN", SHADOW = "PRIEST", DISCIPLINE = "PRIEST", COMBAT = "ROGUE", ELEMENTAL = "SHAMAN",
    ENHANCEMENT = "SHAMAN", AFFLICTION = "WARLOCK", FURY = "WARRIOR", ARMS = "WARRIOR",
  }
  local function entries(spec, class)
    local role = d.ConsumableRoles[spec]
    return C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role],
      extra = d.ConsumableExtraPotions[role], class = class, spec = spec, unavailable = d.Excluded })
  end
  for spec, class in pairs(SPECS) do
    local potion, rune = 0, 0
    for _, e in ipairs(entries(spec, class)) do
      if e.family == "potion" then
        T.eq("data: " .. spec .. " " .. e.name .. " has a share", type(e.perPull), "number")
        if e.pool == "rune" then rune = math.max(rune, e.perPull) else potion = potion + e.perPull end
      end
    end
    T.eq("data: " .. spec .. " potions fit one cooldown", potion <= 1 + 1e-9, true)
    T.eq("data: " .. spec .. " runes fit one cooldown", rune <= 1 + 1e-9, true)
  end
  local function hasRune(spec, class)
    for _, e in ipairs(entries(spec, class)) do if e.pool == "rune" then return true end end
    return false
  end
  T.eq("data: cat runes", hasRune("FERAL_CAT", "DRUID"), true)
  T.eq("data: mage runes", hasRune("FIRE", "MAGE"), true)
  T.eq("data: healer runes", hasRune("HOLY", "PALADIN"), true)
  T.eq("data: hunter runes", hasRune("MARKSMANSHIP", "HUNTER"), true)
  T.eq("data: bear no runes", hasRune("FERAL_BEAR", "DRUID"), false)
  T.eq("data: fury no runes", hasRune("FURY", "WARRIOR"), false)
  T.eq("data: rogue no runes", hasRune("COMBAT", "ROGUE"), false)
  local byName = {}
  for _, e in ipairs(d.ConsumableCatalog) do byName[e.name] = e end
  -- Forever client tables (SpellMisc death-persistent attribute, build 1.60.1.71139).
  T.eq("data: flask persists", byName["Flask of the Titans"].persists, true)
  T.eq("data: Forever food persists", byName["Swiftstrike Steak"].persists, true)
  T.eq("data: Classic food drops", byName["Dirge's Kickin' Chimaerok Chops"].persists, nil)
  T.eq("data: elixir drops", byName["Elixir of the Mongoose"].persists, nil)
  T.eq("data: chili drops", byName["Dragonbreath Chili"].persists, nil)
  T.eq("data: no perNight left", (function() for _, e in ipairs(d.ConsumableCatalog) do if e.perNight then return e.name end end end)(), nil)
end

-- A school SimGear has no stat for scores as spell power for a spec whose damage is that school
-- (Elemental: Lightning Bolt is nature), but still blocks only its own school.
do
  local NATURE = { id = 250343, name = "Elixir of Nature Power", family = "buff", stats = { NaturePower = 40 }, duration = 1800, roles = { caster = true } }
  local ele = C.forSpec({ NATURE }, { role = "caster", statAs = { NaturePower = "SpellPower" } })
  T.eq("statAs: scored as spell power", ele[1].stats.SpellPower, 40)
  T.eq("statAs: no nature key left", ele[1].stats.NaturePower, nil)
  T.eq("statAs: claims its own school", table.concat(C.claims(ele[1], {}), ","), "NaturePower")
  T.eq("statAs: catalog untouched", NATURE.stats.NaturePower, 40)
  T.eq("statAs: others unchanged", C.forSpec({ NATURE }, { role = "caster" })[1].stats.NaturePower, 40)
  local d = T.load({}, "data/Consumables.lua")
  T.eq("data: elemental nature as spell power", d.ConsumableStatAs.ELEMENTAL.NaturePower, "SpellPower")
end

-- Stamina and health buffs are for tanks: healers' SimGear Stamina (0.3) is a survival guess, not a sim.
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local function has(spec, class, name)
    local role = d.ConsumableRoles[spec]
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role], class = class })) do
      if e.name == name then return true end
    end
    return false
  end
  T.eq("data: healer no Greater Fortitude", has("HOLY", "PALADIN", "Elixir of Greater Fortitude"), false)
  T.eq("data: healer no Scroll of Stamina", has("RESTORATION", "SHAMAN", "Scroll of Stamina IV"), false)
  T.eq("data: tank Scroll of Stamina", has("PROTECTION", "WARRIOR", "Scroll of Stamina IV"), true)
  T.eq("data: bear Greater Fortitude", has("FERAL_BEAR", "DRUID", "Elixir of Greater Fortitude"), true)
end

-- The guild sheet's items (2026-12-02): Greater Stoneshield and Gift of Arthas for tanks, Major Frenzy for
-- melee, Clam Linguine (Savory Turtle Stew's Well Fed spell, 1248398) for everyone.
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local function get(spec, class, name)
    local role = d.ConsumableRoles[spec]
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role],
      extra = d.ConsumableExtraPotions[role], class = class })) do
      if e.name == name then return e end
    end
  end
  T.eq("data: bear Stoneshield", get("FERAL_BEAR", "DRUID", "Greater Stoneshield Potion").perPull, 0.25)
  T.eq("data: prot paladin Stoneshield", get("PROTECTION", "PALADIN", "Greater Stoneshield Potion") ~= nil, true)
  T.eq("data: cat no Stoneshield", get("FERAL_CAT", "DRUID", "Greater Stoneshield Potion"), nil)
  T.eq("data: bear rage share", get("FERAL_BEAR", "DRUID", "Mighty Rage Potion").perPull, 0.3)
  T.eq("data: bear healing share", get("FERAL_BEAR", "DRUID", "Major Healing Potion").perPull, 0.3)
  T.eq("data: cat Frenzy share", get("FERAL_CAT", "DRUID", "Major Frenzy Potion").perPull, 0.2)
  T.eq("data: cat mana share", get("FERAL_CAT", "DRUID", "Major Mana Potion").perPull, 0.35)
  T.eq("data: fury Frenzy share", get("FURY", "WARRIOR", "Major Frenzy Potion").perPull, 0.55)
  T.eq("data: bear no Frenzy", get("FERAL_BEAR", "DRUID", "Major Frenzy Potion"), nil)
  T.eq("data: mage no Frenzy", get("FIRE", "MAGE", "Major Frenzy Potion"), nil)
  local gift = get("FERAL_BEAR", "DRUID", "Gift of Arthas")
  T.eq("data: bear Gift of Arthas", gift and gift.always, true)
  T.eq("data: Gift of Arthas drops on death", gift and gift.persists, nil)
  T.eq("data: cat no Gift of Arthas", get("FERAL_CAT", "DRUID", "Gift of Arthas"), nil)
  local clam = get("FERAL_BEAR", "DRUID", "Clam Linguine")
  T.eq("data: Clam Linguine stamina food", clam and clam.family .. clam.stats.Stamina, "food20")
  T.eq("data: Clam Linguine persists", clam and clam.persists, true)
end

-- Healers (issue #90). Greater Arcane Elixir and Lobster Stew raise spell damage only (Forever tooltips 13454:
-- "Increases spell damage by up to 35", 13933: "gain 28 Spell Damage", read 2026-12-09), but SimGear's SpellPower
-- is damage and healing, so they're casters' only. Mana regen isn't weighed for healers (placeholder weights, no
-- Mp5), so Mageblood is planned for them at 0 points like Troll's Blood (`always` by role).
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local HEALERS = { { "HOLY", "PRIEST" }, { "DISCIPLINE", "PRIEST" }, { "HOLY", "PALADIN" }, { "RESTORATION", "DRUID" },
    { "RESTORATION", "SHAMAN" } }
  local function get(spec, class, name)
    local role = d.ConsumableRoles[spec]
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role],
      extra = d.ConsumableExtraPotions[role], class = class, spec = spec, unavailable = d.Excluded })) do
      if e.name == name then return e end
    end
  end
  for _, h in ipairs(HEALERS) do
    local tag = "healer " .. h[2] .. " " .. h[1]
    T.eq(tag .. ": no Greater Arcane Elixir", get(h[1], h[2], "Greater Arcane Elixir"), nil)
    T.eq(tag .. ": no Lobster Stew", get(h[1], h[2], "Lobster Stew"), nil)
    local gm = get(h[1], h[2], "Greater Mageblood Elixir")
    T.eq(tag .. ": Greater Mageblood always planned", gm and gm.always, true)
  end
  T.eq("caster: Greater Arcane Elixir", get("FIRE", "MAGE", "Greater Arcane Elixir") ~= nil, true)
  T.eq("caster: Lobster Stew", get("SHADOW", "PRIEST", "Lobster Stew") ~= nil, true)
  local gm = get("FIRE", "MAGE", "Greater Mageblood Elixir")
  T.eq("caster: Mageblood open", gm ~= nil, true)
  T.eq("caster: Mageblood not forced (no Mp5 weight means no pick)", gm and gm.always, nil)
  -- The catalog itself keeps the role table; forSpec resolves it per spec on a copy.
  local byName = {}
  for _, e in ipairs(d.ConsumableCatalog) do byName[e.name] = e end
  T.eq("catalog: Mageblood always by role", type(byName["Greater Mageblood Elixir"].always), "table")

  -- The healer plan with SimGear's healer placeholder weights: Mageblood in at 0 points, no Greater Arcane Elixir.
  local S = T.load({}, "vendor/SimGear/Score.lua").Score
  local HEAL = { source = { kind = "curated" }, weights = { HealingPower = 1, Intellect = 0.5, SpellPower = 1, Spirit = 0.4, Stamina = 0.3 } }
  local role = d.ConsumableRoles.HOLY
  local cat = C.forSpec(d.ConsumableCatalog, { role = role, class = "PRIEST", spec = "HOLY", unavailable = d.Excluded })
  local p = plan({ catalog = cat, score = function(st) return S.value(st, HEAL) end, classBuffs = d.ClassBuffs })
  local buffs = names(p, "buff")
  T.eq("healer plan: Greater Mageblood", buffs:find("Greater Mageblood Elixir", 1, true) ~= nil, true)
  T.eq("healer plan: no Greater Arcane Elixir", buffs:find("Greater Arcane Elixir", 1, true), nil)
  local mb = rowOf(p, 250341)
  T.eq("healer plan: Mageblood scores 0", mb and mb.max, 0)
  -- "Damage and healing" counts once for a healer: SimGear's Score.weightOf drops SpellPower when the stats carry
  -- HealingPower and the set weighs it, so Brilliant Wizard Oil is 36 and Arcanum of Focus 8, not 72 and 16.
  T.eq("healer: Wizard Oil counted once", S.value(byName["Brilliant Wizard Oil"].stats, HEAL), 36)
  local A = T.load({ Enchants = { SLOTS = {} }, EnchantData = { rows = {} } }, "data/Arcanums.lua")
  local focus
  for _, a in ipairs(A.Arcanums) do if a.name == "Arcanum of Focus" then focus = a end end
  T.eq("healer: Arcanum of Focus counted once", S.value(focus.stats, HEAL), 8)
end

-- Hybrids (issue #91): what a spec's own SimGear weights rank highest that its role would hide. Prot Paladin
-- (SpellPower 4.86, HolyPower 4.63 per AP) takes the threat consumables Classic prot paladins use (Greater Arcane
-- Elixir, Elixir of Holy Power, Brilliant Wizard Oil) and mana potions: every threat spell costs mana. Ret
-- (SpellPower 2.52, HolyPower 2.31) and Enhancement (SpellPower 1.03 / 1.14) take the spell power elixirs, which
-- take no other buff's place. Prot Warrior shares the spec name and gets none of it.
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local function get(spec, class, name)
    local role = d.ConsumableRoles[spec]
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role],
      extra = d.ConsumableExtraPotions[role], class = class, spec = spec, unavailable = d.Excluded })) do
      if e.name == name then return e end
    end
  end
  for _, name in ipairs({ "Greater Arcane Elixir", "Elixir of Holy Power", "Wizard Oil", "Major Mana Potion" }) do
    T.eq("prot paladin: " .. name, get("PROTECTION", "PALADIN", name) ~= nil, true)
    T.eq("prot warrior: no " .. name, get("PROTECTION", "WARRIOR", name), nil)
  end
  T.eq("prot paladin: mana share", get("PROTECTION", "PALADIN", "Major Mana Potion").perPull, 0.3)
  T.eq("prot paladin: rune share", (get("PROTECTION", "PALADIN", "Demonic Rune") or {}).perPull, 0.5)
  T.eq("prot paladin: no Flask of Supreme Power", get("PROTECTION", "PALADIN", "Flask of Supreme Power"), nil)
  -- Owner, PR #114: Ret plans Supreme Power, Lobster Stew and Wizard Oil; Ret and Enhancement drink mana and
  -- runes in place of some Frenzy (cat's shares); Marksmanship takes Flask of Distilled Wisdom.
  for _, name in ipairs({ "Flask of Supreme Power", "Lobster Stew", "Wizard Oil" }) do
    T.eq("ret: " .. name, get("RETRIBUTION", "PALADIN", name) ~= nil, true)
  end
  for _, sc in ipairs({ { "RETRIBUTION", "PALADIN" }, { "ENHANCEMENT", "SHAMAN" }, { "ENHANCEMENT_DW", "SHAMAN" } }) do
    local tag = sc[1] .. ": "
    T.eq(tag .. "mana share", (get(sc[1], sc[2], "Major Mana Potion") or {}).perPull, 0.35)
    T.eq(tag .. "Demonic Rune share", (get(sc[1], sc[2], "Demonic Rune") or {}).perPull, 0.5)
    T.eq(tag .. "Dark Rune share", (get(sc[1], sc[2], "Dark Rune") or {}).perPull, 0.5)
    T.eq(tag .. "Frenzy share", (get(sc[1], sc[2], "Major Frenzy Potion") or {}).perPull, 0.2)
  end
  T.eq("fury: Frenzy share kept", get("FURY", "WARRIOR", "Major Frenzy Potion").perPull, 0.55)
  T.eq("fury: no mana potion", get("FURY", "WARRIOR", "Major Mana Potion"), nil)
  T.eq("enhancement: no Wizard Oil", get("ENHANCEMENT", "SHAMAN", "Wizard Oil"), nil)
  T.eq("marksmanship: Flask of Distilled Wisdom", get("MARKSMANSHIP", "HUNTER", "Flask of Distilled Wisdom") ~= nil, true)
  T.eq("beast mastery: no Flask of Distilled Wisdom", get("BEAST_MASTERY", "HUNTER", "Flask of Distilled Wisdom"), nil)
  -- Healers (owner, PR #114): Lesser Mana Oil (the Brilliant oils are Zandalar, not in game: owner 2026-12-13), always planned; no Wizard Oil to outscore it.
  local mana = get("HOLY", "PRIEST", "Lesser Mana Oil")
  T.eq("healer: Mana Oil always", mana and mana.always, true)
  T.eq("healer: no Wizard Oil", get("HOLY", "PRIEST", "Wizard Oil"), nil)
  T.eq("caster: Wizard Oil", get("FIRE", "MAGE", "Wizard Oil") ~= nil, true)
  -- Zandalar Tribe consumables are not in game yet (data/Excluded.lua; owner 2026-12-13, upstream #1533).
  for _, spec in ipairs({ { "FIRE", "MAGE" }, { "HOLY", "PRIEST" }, { "RETRIBUTION", "PALADIN" } }) do
    for _, name in ipairs({ "Brilliant Wizard Oil", "Brilliant Mana Oil", "Mageblood Elixir" }) do
      T.eq(spec[1] .. ": no " .. name, get(spec[1], spec[2], name), nil)
    end
  end
  T.eq("ret: Greater Arcane Elixir", get("RETRIBUTION", "PALADIN", "Greater Arcane Elixir") ~= nil, true)
  T.eq("ret: Elixir of Holy Power", get("RETRIBUTION", "PALADIN", "Elixir of Holy Power") ~= nil, true)
  T.eq("enhancement: Greater Arcane Elixir", get("ENHANCEMENT", "SHAMAN", "Greater Arcane Elixir") ~= nil, true)
  T.eq("enhancement dw: Greater Arcane Elixir", get("ENHANCEMENT_DW", "SHAMAN", "Greater Arcane Elixir") ~= nil, true)
  T.eq("fury: no Greater Arcane Elixir", get("FURY", "WARRIOR", "Greater Arcane Elixir"), nil)
  T.eq("holy paladin: no Greater Arcane Elixir", get("HOLY", "PALADIN", "Greater Arcane Elixir"), nil)
  -- Without the spec, forSpec keeps to the role (the catalog's other callers).
  T.eq("no spec: role only", (function()
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = "tank", class = "PALADIN" })) do
      if e.name == "Greater Arcane Elixir" then return true end
    end
    return false
  end)(), false)
end

-- Major Troll's Blood Elixir isn't in the game yet (user 2026-11-30): every spec gets the plain one.
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local function has(spec, name)
    local role = d.ConsumableRoles[spec]
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role], unavailable = d.Excluded })) do
      if e.name == name then return true end
    end
    return false
  end
  T.eq("data: no Major Troll's Blood", has("FERAL_CAT", "Major Troll's Blood Elixir"), false)
  T.eq("data: plain Troll's Blood", has("FERAL_CAT", "Troll's Blood Elixir"), true)
end

-- Class buffs (opts.classBuffs): assumed cast by the raid, so free. They follow the one-buff-per-stat
-- rule like scrolls and elixirs (Arcane Intellect and an Intellect elixir don't stack, seen in game
-- 2026-12-02; FORT and WEAK below are made up to test that rule). Each is a candidate for its stats: planned when it's
-- the best pick, never a row or points (nothing to buy). A pick of its stat's item turns it off;
-- "class:<id>" picks it.
do
  local TW = { Stamina = 1, Strength = 1, Intellect = 1 }
  local function tscore(stats) local s = 0 for k, v in pairs(stats) do s = s + (TW[k] or 0) * v end return s end
  local STAM = { id = 10307, name = "Scroll of Stamina IV", family = "buff", stats = { Stamina = 16 }, duration = 1800 }
  local BRUTE = { id = 13453, name = "Elixir of Brute Force", family = "buff", stats = { Strength = 18, Stamina = 18 }, duration = 3600 }
  local GSTR = { id = 9206, name = "Elixir of Greater Strength", family = "buff", stats = { Strength = 25 }, duration = 3600 }
  local INT = { id = 10308, name = "Scroll of Intellect IV", family = "buff", stats = { Intellect = 16 }, duration = 1800 }
  local GINT = { id = 9179, name = "Elixir of Greater Intellect", family = "buff", stats = { Intellect = 25 }, duration = 3600 }
  local FORT = { id = "fortitude", name = "Power Word: Fortitude", stats = { Stamina = 70 } }
  local AI = { id = "intellect", name = "Arcane Intellect", stats = { Intellect = 31 } }
  local WEAK = { id = "weak", name = "Weak Buff", stats = { Stamina = 5 } }
  local function cplan(o) o.score = tscore; return plan(o) end
  local function active(p) local o = {} for _, c in ipairs(p.classBuffs or {}) do o[#o + 1] = c.id end table.sort(o) return table.concat(o, ",") end

  T.eq("no class buffs: scroll", names(cplan({ catalog = { STAM } }), "buff"), "Scroll of Stamina IV")
  -- Fortitude (70) and Arcane Intellect (31) take their stats: the scrolls and the Intellect elixir go.
  local p = cplan({ catalog = { STAM, INT, GINT }, classBuffs = { FORT, AI } })
  T.eq("class buffs take their stats", names(p, "buff"), "")
  T.eq("class buffs active", active(p), "fortitude,intellect")
  T.eq("no class rows", #p.rows, 0)
  T.eq("no class points", p.bis, 0)
  -- Other stats are untouched: Greater Strength stays beside Fortitude; Brute Force (Stamina too) goes.
  T.eq("other stats kept", names(cplan({ catalog = { STAM, BRUTE, GSTR }, classBuffs = { FORT } }), "buff"), "Elixir of Greater Strength")
  -- A class buff worth less than an item of its stat leaves the item in.
  local w = cplan({ catalog = { STAM }, classBuffs = { WEAK } })
  T.eq("weaker: scroll kept", names(w, "buff"), "Scroll of Stamina IV")
  T.eq("weaker: not active", active(w), "")
  -- Picking the scroll (no priest in the raid) turns Fortitude off and plans the scroll.
  local s = cplan({ catalog = { STAM }, classBuffs = { FORT }, picks = { Stamina = 10307 } })
  T.eq("scroll pick: scroll", names(s, "buff"), "Scroll of Stamina IV")
  T.eq("scroll pick: fort off", active(s), "")
  -- Picking the class buff keeps it on even when an item of its stat scores more.
  local c = cplan({ catalog = { STAM }, classBuffs = { WEAK }, picks = { Stamina = "class:weak" } })
  T.eq("class pick: scroll gone", names(c, "buff"), "")
  T.eq("class pick: active", active(c), "weak")
  T.eq("class pick: once", #c.classBuffs, 1)
  -- "none" on the stat turns the class buff off too.
  T.eq("none: class off", active(cplan({ catalog = { STAM }, classBuffs = { FORT }, picks = { Stamina = "none" } })), "")

  -- A class buff with `blocks` conflicts only with those items, not its whole stat: Fortitude doesn't
  -- stack with Scroll of Stamina but does with elixirs (seen in game 2026-12-02).
  local PWF = { id = "fortitude", name = "Power Word: Fortitude", stats = { Stamina = 70 }, blocks = { 10307 } }
  local b = cplan({ catalog = { STAM, BRUTE }, classBuffs = { PWF } })
  T.eq("blocks: scroll out, elixir stays", names(b, "buff"), "Elixir of Brute Force")
  T.eq("blocks: active", active(b), "fortitude")
  local bs = cplan({ catalog = { STAM, BRUTE }, classBuffs = { PWF }, picks = { Stamina = 10307 } })
  T.eq("blocks: scroll pick", names(bs, "buff"), "Scroll of Stamina IV")
  T.eq("blocks: scroll pick turns it off", active(bs), "")
  local bc = cplan({ catalog = { STAM, BRUTE }, classBuffs = { PWF }, picks = { Stamina = "class:fortitude" } })
  T.eq("blocks: class pick keeps elixirs", names(bc, "buff"), "Elixir of Brute Force")
  T.eq("blocks: class pick active", active(bc), "fortitude")
end

-- Weapon buffs per hand (#85, #86): a dual-wielder's off hand (opts.offHand) gets its own row, `offweapon`.
do
  local ROLES = { melee = true, tank = true }
  local SHARP = { id = 12404, name = "Dense Sharpening Stone", family = "weapon", damage = 8, edge = "sharp", stats = {}, duration = 1800, roles = ROLES }
  local BLUNT = { id = 12643, name = "Dense Weightstone", family = "weapon", damage = 8, edge = "blunt", stats = {}, duration = 1800, roles = ROLES }
  local INSTANT = { id = 8928, name = "Instant Poison VI", family = "weapon", stats = {}, duration = 1800, classes = { ROGUE = true }, imbue = true, always = true, hand = "main" }
  local DEADLY = { id = 8985, name = "Deadly Poison IV", family = "weapon", stats = {}, duration = 1800, classes = { ROGUE = true }, imbue = true, always = true, hand = "off" }
  local ELIXIR = { id = 1, name = "Melee elixir", family = "buff", stats = { Agility = 20 }, duration = 3600 }
  local cat = { SHARP, BLUNT, INSTANT, DEADLY, ELIXIR }
  local function fams(list, family)
    local o = {}
    for _, e in ipairs(list) do if e.family == family then o[#o + 1] = e.id end end
    table.sort(o)
    return table.concat(o, ",")
  end
  local function byFam(list, family, id) for _, e in ipairs(list) do if e.family == family and e.id == id then return e end end end
  local DW = { MainHandDps = 1, OffHandDps = 0.5, Agility = 1 }
  local function dwScore(stats) local s = 0 for k, v in pairs(stats) do s = s + (DW[k] or 0) * v end return s end

  -- Fury, sword in the main hand and a mace in the off hand: each hand gets the stone for its edge, the off hand's
  -- damage as off-hand DPS (at the assumed one-hand speed, or the worn one's).
  local fury = C.forSpec(cat, { role = "melee", class = "WARRIOR", weapon = { edge = "sharp" }, offHand = { edge = "blunt", speed = 2 } })
  T.eq("fury: main hand", fams(fury, "weapon"), "12404")
  T.eq("fury: off hand", fams(fury, "offweapon"), "12643")
  T.near("fury: off-hand stone as off-hand DPS", byFam(fury, "offweapon", 12643).stats.OffHandDps, 8 / 2)
  T.eq("fury: no main-hand DPS on the off-hand copy", byFam(fury, "offweapon", 12643).stats.MainHandDps, nil)
  T.eq("fury: catalog untouched", BLUNT.family, "weapon")
  -- No weapon in the off hand: no off-hand entries.
  T.eq("one hand: no off-hand entries", fams(C.forSpec(cat, { role = "melee", class = "WARRIOR", weapon = { edge = "sharp" } }), "offweapon"), "")
  -- A form never dual-wields: no off hand even if asked.
  T.eq("form: no off hand", fams(C.forSpec(cat, { role = "melee", formAP = 14, offHand = {} }), "offweapon"), "")

  -- The plan: a row per hand; one stack of the same stone serves both, the main hand first.
  local cfury = C.forSpec(cat, { role = "melee", class = "WARRIOR", weapon = { edge = "sharp" }, offHand = { edge = "sharp" } })
  local p = plan({ catalog = cfury, score = dwScore, stock = { [12404] = 8 } })
  T.eq("plan: main-hand row", familyRow(p, "weapon") and familyRow(p, "weapon").item.id, 12404)
  T.eq("plan: off-hand row", familyRow(p, "offweapon") and familyRow(p, "offweapon").item.id, 12404)
  T.eq("plan: main hand needs 6", familyRow(p, "weapon").need, 6)
  T.eq("plan: off hand needs 6", familyRow(p, "offweapon").need, 6)
  T.eq("plan: main hand has 6 of 8", familyRow(p, "weapon").have, 6)
  T.eq("plan: off hand has the other 2", familyRow(p, "offweapon").have, 2)
  T.near("plan: off-hand points", familyRow(p, "offweapon").max, 8 / 2.6 * 0.5)
  T.near("plan: off-hand earned 2 of 6", familyRow(p, "offweapon").points, 8 / 2.6 * 0.5 * 2 / 6)
  -- The weapon pick holds for both hands; "none" drops both.
  T.eq("none: no main hand", familyRow(plan({ catalog = cfury, score = dwScore, picks = { weapon = "none" } }), "weapon"), nil)
  T.eq("none: no off hand", familyRow(plan({ catalog = cfury, score = dwScore, picks = { weapon = "none" } }), "offweapon"), nil)
  -- In a raid each hand's buff is read on its own (Consumables.auraKey).
  local ohEntry = byFam(cfury, "offweapon", 12404)
  T.eq("aura key: main hand by item", C.auraKey(byFam(cfury, "weapon", 12404)), 12404)
  T.eq("aura key: off hand its own", C.auraKey(ohEntry) ~= 12404, true)
  local raid = plan({ catalog = cfury, score = dwScore, auras = { [12404] = true, [C.auraKey(ohEntry)] = false } })
  T.eq("raid: main hand up", familyRow(raid, "weapon").have, 1)
  T.eq("raid: off hand missing", familyRow(raid, "offweapon").have, 0)

  -- Rogues: a class imbue (poisons) takes the slot, so no stone is offered; Instant on the main hand and Deadly on
  -- the off hand by their `hand`, planned at 0 points (`always`) even under the floor.
  local rogue = C.forSpec(cat, { role = "melee", class = "ROGUE", weapon = { edge = "sharp" }, offHand = { edge = "sharp" } })
  T.eq("rogue: main hand poisons only", fams(rogue, "weapon"), "8928,8985")
  T.eq("rogue: off hand poisons only", fams(rogue, "offweapon"), "8928,8985")
  local rp = plan({ catalog = rogue, score = dwScore })
  T.eq("rogue: Instant on the main hand", familyRow(rp, "weapon") and familyRow(rp, "weapon").item.id, 8928)
  T.eq("rogue: Deadly on the off hand", familyRow(rp, "offweapon") and familyRow(rp, "offweapon").item.id, 8985)
  T.eq("rogue: 6 a hand", familyRow(rp, "offweapon").need, 6)
  T.eq("rogue: 0 points", familyRow(rp, "weapon").max + familyRow(rp, "offweapon").max, 0)
  -- Owning only Instant doesn't move Deadly off the off hand; a pick does (for both hands).
  T.eq("rogue: own Instant only", familyRow(plan({ catalog = rogue, score = dwScore, stock = { [8928] = 20 } }), "offweapon").item.id, 8985)
  T.eq("rogue: pick Deadly, off hand", familyRow(plan({ catalog = rogue, score = dwScore, picks = { weapon = 8985 } }), "offweapon").item.id, 8985)
  T.eq("rogue: pick Deadly, main hand", familyRow(plan({ catalog = rogue, score = dwScore, picks = { weapon = 8985 } }), "weapon").item.id, 8985)
  -- Other classes never see poisons.
  T.eq("warrior: no poisons", fams(fury, "weapon"), "12404")

  -- noWeapon (a spec whose own imbue fills the slot: Enhancement's Windfury Weapon): no weapon buff either hand.
  local enh = C.forSpec(cat, { role = "melee", class = "SHAMAN", noWeapon = true, weapon = { edge = "sharp" }, offHand = { edge = "sharp" } })
  T.eq("enhancement: no main-hand buff", fams(enh, "weapon"), "")
  T.eq("enhancement: no off-hand buff", fams(enh, "offweapon"), "")
  T.eq("enhancement: buffs kept", fams(enh, "buff"), "1")
end

-- The real catalog's weapon buffs per class: Rogues poisons only, Enhancement none (ConsumableNoWeapon).
do
  local d = T.load({}, "data/Consumables.lua", "data/Excluded.lua")
  local function weaponIDs(spec, class)
    local role = d.ConsumableRoles[spec]
    local o = {}
    for _, e in ipairs(C.forSpec(d.ConsumableCatalog, { role = role, also = d.ConsumableRoleAlso[role], class = class,
      unavailable = d.Excluded, noWeapon = d.ConsumableNoWeapon[spec] ~= nil })) do
      if e.family == "weapon" then o[#o + 1] = e.id end
    end
    table.sort(o)
    return table.concat(o, ",")
  end
  for _, spec in ipairs({ "ASSASSINATION", "COMBAT", "SUBTLETY" }) do
    T.eq("real: " .. spec .. " poisons", weaponIDs(spec, "ROGUE"), "8928,8985")
  end
  T.eq("real: Enhancement none", weaponIDs("ENHANCEMENT", "SHAMAN"), "")
  T.eq("real: Enhancement DW none", weaponIDs("ENHANCEMENT_DW", "SHAMAN"), "")
  T.eq("real: Fury stones", weaponIDs("FURY", "WARRIOR"), "12404,12643")
  T.eq("real: Retribution stones", weaponIDs("RETRIBUTION", "PALADIN"), "12404,12643")
end

T.done()
