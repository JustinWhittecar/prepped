-- Your own target enchant per slot (Core.setEnchantPick, #215): the pick takes the target's place in the to-do, the
-- score and Core.measure's rows, and is stored per spec and setup as item picks are. Through tools/smoke.lua's stubs
-- and real Druid data; the sim's enchant values are made up in prepped-sim's run format.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
local env = { PREPPED_SMOKE_SETUP = "1" }
local getenv = os.getenv
os.getenv = function(k) return env[k] or getenv(k) end
arg = { [0] = "tools/smoke.lua", "Druid", "-", "-", "FERAL_BEAR" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print, os.getenv = realPrint, getenv
assert(ok, err)
local S = _G.PREPPED_SMOKE
local ns = S.ns
local Core, BEAR = ns.Core, "FERAL_BEAR"
local CRUSADER, ICY, AGI2H, AGI1H = 1900, 1894, 2646, 2564

-- Main hand: Agility +15 leads, Icy Chill adds less, Crusader scores below no enchant.
local function simWith(enchants)
  ns.SimRankings = enchants and { FERAL_BEAR = { preraid = { single = {
    upstream = "v1.0.25", run = "2026-12-06", seed = 20261204, tier = "Pre-raid", encounter = "single target",
    dps = 600, cases = { { filters = { "profession+pvp" }, best = {} } }, slots = {}, enchants = enchants,
    consumables = {}, estimated = {} } } } } or {}
  Core.changed(true)
end
local WEAPON = { [16] = { { AGI1H, 15 }, { ICY, 3 }, { CRUSADER, -2 } } }

local function todo(inv)
  for _, s in ipairs(Core.measure(BEAR).readiness.steps) do if s.kind == "enchant" and s.inv == inv then return s.label, s.gain end end
end
local function row(key)
  for _, e in ipairs(Core.measure(BEAR).enchants) do if e.key == key then return e end end
end
local function entry(inv, id)
  for _, c in ipairs((Core.enchantChoices(BEAR, inv) or {}).list or {}) do if c.id == id then return c end end
end
local function idOf(loc)
  local best
  for id, item in pairs(Core.data().items) do if item.slot == loc and (not best or id < best) then best = id end end
  return best
end
local function wear(inv, id, enchant) S.worn[inv], S.enchants[inv] = id, enchant; Core.changed(true) end
local STAFF, MACE, GLOVES = idOf("INVTYPE_2HWEAPON"), idOf("INVTYPE_WEAPON") or idOf("INVTYPE_WEAPONMAINHAND"), idOf("INVTYPE_HAND")

simWith(WEAPON)
Core.setPick(BEAR, 16, STAFF) -- a two-hander is the target
local label, gain = todo(16)
T.eq("no pick: the sim's best", label, "Agility +15 on two-hand")
local total = Core.specContext(BEAR).total

-- The menu: every enchant with what it adds, one below no enchant included.
local m = Core.enchantChoices(BEAR, 16)
T.eq("menu: Prepped's pick named", m.auto, "Agility +15")
T.eq("menu: nothing picked", m.current, nil)
T.eq("menu: best first", m.list[1].id, AGI1H)
T.eq("menu: its value", m.list[1].simText, "+15 DPS")
T.eq("menu: below no enchant is listed", entry(16, CRUSADER) and entry(16, CRUSADER).simText, "-2 DPS")

-- Crusader picked: the target, at the slot's whole worth, until it's worn.
Core.setEnchantPick(BEAR, 16, CRUSADER)
T.eq("pick saved", Core.enchantPickFor(BEAR, 16), CRUSADER)
T.eq("menu: current", Core.enchantChoices(BEAR, 16).current, CRUSADER)
T.eq("menu: Prepped's pick still named", Core.enchantChoices(BEAR, 16).auto, "Agility +15")
local l2, g2 = todo(16)
T.eq("pick: to-do", l2, "Crusader on two-hand")
T.near("pick: the slot counts the same", g2, gain, 1e-9)
T.near("pick: tooltip total unchanged", Core.specContext(BEAR).total, total, 1e-9)
wear(16, STAFF, AGI1H)
T.eq("Prepped's best worn: to-do stays", (todo(16)), "Crusader on two-hand")
T.eq("Prepped's best worn: row empty", row("twohand").pct, 0)
local before = Core.measure(BEAR).readiness.pct
wear(16, STAFF, CRUSADER)
T.eq("pick worn: no to-do", todo(16), nil)
T.eq("pick worn: row full", row("twohand").pct, 1)
T.eq("pick worn: score up", Core.measure(BEAR).readiness.pct > before, true)

-- An enchant Prepped doesn't know, worn: with a pick it's not the pick; without one it's left out as before.
wear(16, STAFF, 999999)
T.eq("unknown enchant worn: pick's to-do", (todo(16)), "Crusader on two-hand")
Core.setEnchantPick(BEAR, 16, nil)
T.eq("reset: gone from the save", ns.cdb.enchantPicks[BEAR], nil)
T.eq("reset: unknown enchant left out", row("twohand"), nil)
-- One Prepped knows but never lists (Grand Crusader, data/Excluded.lua), worn: the menu has it, so it can be the pick.
T.eq("excluded enchant not worn: not listed", entry(16, 7940), nil)
wear(16, STAFF, 7940)
T.eq("excluded enchant worn: listed", entry(16, 7940) and entry(16, 7940).name, "Grand Crusader")
Core.setEnchantPick(BEAR, 16, 7940)
T.eq("excluded enchant picked and worn: no to-do", todo(16), nil)
wear(16, nil, nil)
T.eq("excluded pick, not worn: still the target", (todo(16)), "Grand Crusader on two-hand")

-- A pick that doesn't go on the slot's target item waits: Prepped's pick stands in, and the pick is back with the item.
Core.setEnchantPick(BEAR, 16, AGI2H)
T.eq("two-hand enchant on a two-hander", (todo(16)), "Agility +25 on two-hand")
Core.setPick(BEAR, 16, MACE)
T.eq("two-hand enchant, one-hander target: Prepped's pick", (todo(16)), "Agility on one-hand")
T.eq("not shown as current", Core.enchantChoices(BEAR, 16).current, nil)
T.eq("still saved", Core.enchantPickFor(BEAR, 16), AGI2H)
Core.setPick(BEAR, 16, STAFF)
T.eq("two-hander again: the pick", (todo(16)), "Agility +25 on two-hand")
Core.setEnchantPick(BEAR, 16, CRUSADER)
Core.setPick(BEAR, 16, MACE)
T.eq("a weapon enchant fits both", (todo(16)), "Crusader on one-hand")
Core.setPick(BEAR, 16, nil)
Core.setEnchantPick(BEAR, 16, nil)

-- An enchant that leaves the data: ignored, no error.
Core.setEnchantPick(BEAR, 10, 987654)
T.eq("unknown pick: Prepped's pick", (todo(10)) ~= nil and Core.enchantChoices(BEAR, 10).current, nil)
T.eq("unknown pick: score computed", type(Core.measure(BEAR).readiness.pct), "number")
Core.setEnchantPick(BEAR, 10, nil)

-- Slots with no enchant row (rings, trinkets, a druid's relic) have no menu.
for _, inv in ipairs({ 11, 12, 13, 18 }) do
  local c, why = Core.enchantChoices(BEAR, inv)
  T.eq("no menu: " .. inv, c, nil)
  T.eq("why: " .. inv, why, "no enchants for that slot")
end

-- "No Nexus Crystals": a hidden enchant is listed with its filter and can still be the pick.
simWith({ [10] = { { 2564, 10.5 }, { 8206, 7.3 } } })
Core.setEnchantPick(BEAR, 10, nil)
ns.cdb.filters.nexus = true
Core.changed(true)
T.eq("nexus filter: Prepped's pick", (todo(10)), "Greater Agility on hands")
T.eq("nexus filter: listed as filtered", entry(10, 2564).filtered, "nexus")
T.eq("nexus filter: others aren't", entry(10, 8206).filtered, nil)
Core.setEnchantPick(BEAR, 10, 2564)
T.eq("nexus filter: the pick stands", (todo(10)), "Superior Agility on hands")
wear(10, GLOVES, 2564)
T.eq("nexus filter: pick worn", todo(10), nil)
wear(10, nil, nil)
ns.cdb.filters.nexus = nil
Core.setEnchantPick(BEAR, 10, nil)

-- A tie the sim can't tell from nothing reads full without a pick; a pick there still has its to-do, however small.
simWith({ [10] = { { 2564, 0.001, true }, { 8206, 0, true } } })
T.eq("tie: no to-do", todo(10), nil)
Core.setEnchantPick(BEAR, 10, 8206)
T.eq("tie: the pick's to-do", (todo(10)), "Greater Agility on hands")
Core.setEnchantPick(BEAR, 10, nil)

-- No sim rankings: the weights' ranking, each with its share of Prepped's pick, unscored ones without a number.
simWith(nil)
m = Core.enchantChoices(BEAR, 10)
T.eq("weights: no sim text", m.list[1].simText, nil)
T.near("weights: the best is 100%", m.list[1].share, 1, 1e-9)
T.eq("weights: second less", m.list[2].share < 1, true)
T.eq("weights: an unscored recipe has no number", entry(10, 846) and entry(10, 846).share, nil)
T.eq("weights: Fishing listed", entry(10, 846) and entry(10, 846).name, "Fishing")
Core.setEnchantPick(BEAR, 10, 846)
T.eq("weights: unscored pick", (todo(10)), "Fishing on hands")
wear(10, GLOVES, 846)
T.eq("weights: unscored pick worn", todo(10), nil)
wear(10, nil, nil)
Core.setEnchantPick(BEAR, 10, nil)

-- Per setup, as item picks: a new setup copies the spec's, keeps its own, and takes them with it when removed.
Core.setEnchantPick(BEAR, 10, 846)
local st = Core.addSetup("Tank", BEAR)
local key = ns.Setups.key(st)
T.eq("new setup: a copy", ns.cdb.enchantPicks[key] and ns.cdb.enchantPicks[key][10], 846)
ns.cdb.enchantPicks[key][10] = 2564
T.eq("the spec keeps its own", ns.cdb.enchantPicks[BEAR][10], 846)
local set = Core.weightSetFor(BEAR, "simgear", key)
T.eq("setup's profile key", set and set.pkey, key)
Core.setSetupSpec(st, "FERAL_CAT")
T.eq("another spec: its picks", ns.cdb.enchantPicks[key], nil)
ns.cdb.enchantPicks[key] = { [10] = 2564 }
Core.removeSetup("Tank")
T.eq("removed with the setup", ns.cdb.enchantPicks[key], nil)
Core.restoreDefaults()
T.eq("restore defaults keeps picks, as item picks", Core.enchantPickFor(BEAR, 10), 846)
Core.setEnchantPick(BEAR, 10, nil)

-- /prep pick <slot> enchant <name>|auto.
_G.PREPPED_RUN_TIMERS()
Core.view.spec = BEAR
local said = {}
Core.print = function(s) said[#said + 1] = s end
local function slash(s) said = {}; SlashCmdList.PREPPED(s); return said[1] end
T.eq("slash: set", slash("pick hands enchant Greater Agility"), "hands enchant: Greater Agility")
T.eq("slash: saved", Core.enchantPickFor(BEAR, 10), 8206)
T.eq("slash: listed", slash("pick"), "hands enchant: Greater Agility")
T.eq("slash: unknown name", slash("pick hands enchant crusader"), "can't pick that: no enchant of that name for this slot")
T.eq("slash: no name", slash("pick hands enchant"), "/prep pick hands enchant <name>|auto")
T.eq("slash: a ring", slash("pick ring1 enchant agility"), "can't pick that: no enchants for that slot")
T.eq("slash: unchanged by errors", Core.enchantPickFor(BEAR, 10), 8206)
T.eq("slash: auto", slash("pick hands enchant auto"), "hands enchant: Prepped's pick")
T.eq("slash: cleared", Core.enchantPickFor(BEAR, 10), nil)
T.eq("slash: items as before", slash("pick hands"), "/prep pick hands <item link or ID>|auto")

-- Below 60 Prepped scores no enchants: no menu, the pick stays saved, and nothing breaks.
Core.setEnchantPick(BEAR, 10, 846)
S.level(55)
local c, why = Core.enchantChoices(BEAR, 10)
T.eq("below 60: no menu", c, nil)
T.eq("below 60: why", why, "enchants are scored from level 60")
T.eq("below 60: view computes", (pcall(Core.compute)), true)
T.eq("below 60: kept", Core.enchantPickFor(BEAR, 10), 846)
S.level(60)
T.eq("at 60: the pick", (todo(10)), "Fishing on hands")

arg = { [0] = testName }
T.done()
