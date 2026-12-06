-- Enchants that need Nexus Crystal (item 20725): BiS, but a player can skip them (filters.nexus).
local T = dofile("test/lib.lua")
local ns = T.load({}, "vendor/SimGear/Stats.lua", "vendor/SimGear/Score.lua",
  "vendor/SimGear/Enchants.lua", "vendor/SimGear/EnchantData.lua", "data/Nexus.lua")

local function row(spell)
  for _, r in ipairs(ns.EnchantData.rows) do if r.spell == spell then return r end end
end

-- A recipe needs Nexus Crystal by its spell, not its enchant: Superior Strength on gloves (1248640) needs it,
-- the weapon's Strength (23799) puts the same enchant (2563) on without it.
T.eq("gloves Superior Agility needs Nexus", ns.Nexus.needs(row(25080)), true)
T.eq("gloves Superior Strength needs Nexus", ns.Nexus.needs(row(1248640)), true)
T.eq("Grand Crusader needs Nexus", ns.Nexus.needs(row(1231128)), true)
T.eq("gloves Greater Agility doesn't", ns.Nexus.needs(row(20012)), false)
T.eq("weapon Strength (same enchant 2563) doesn't", ns.Nexus.needs(row(23799)), false)
T.eq("no row", ns.Nexus.needs(nil), false)

-- Every listed recipe is one Prepped has: a typo'd spell ID would never match.
for spell in pairs(ns.Nexus.spells) do
  T.eq("listed spell " .. spell .. " is an enchant row", row(spell) ~= nil, true)
end

local cat = { source = { kind = "test" }, weights = { Agility = 2.75, Strength = 2.43, AttackPower = 1 } }

-- Kept: Superior Agility (25080) is the cat's best on hands.
local r = ns.Enchants.forSlot("hands", cat, { n = 50 })
T.eq("hands best with Nexus", r.best and r.best.row.spell, 25080)
-- Skipped: Greater Agility (20012, +10) is the best that needs no Nexus Crystal.
local s = ns.Nexus.skip(ns.Enchants.forSlot("hands", cat, { n = 50 }))
T.eq("hands best without Nexus", s.best and s.best.row.spell, 20012)
local left = false
for _, e in ipairs(s.list) do if ns.Nexus.needs(e.row) then left = true end end
T.eq("no Nexus enchant left in the list", left, false)

-- A slot whose every scored enchant needs Nexus Crystal has nothing to recommend.
local only = ns.Nexus.skip({ list = { { row = row(25080), value = 1 } }, procs = {}, noGain = {}, schools = {}, utility = {} })
T.eq("all Nexus: no best", only.best, nil)
T.eq("all Nexus: nothing", only.nothing, true)

T.done()
