-- Enchants Prepped never recommends, lists or counts (data/Excluded.lua's ExcludedEnchants): the Grand
-- weapon enchants are on Forever's PTR only. Core's enchant table is filtered once, so the to-dos, the
-- Enchants rows (Prep %), sheet sync and the sim export all read it without them. Fire Mage, nothing worn:
-- before the exclusion its one-hand to-do was Grand Sorcerer.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Mage", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS

local GRAND = { [1231128] = "Grand Crusader", [1231164] = "Grand Sorcerer", [1231139] = "Grand Arcanist",
  [1232172] = "Grand Inquisitor" }

-- Listed, with the hand-kept reason kind, and each one a real enchant row (a typo'd ID would never match).
for spell, name in pairs(GRAND) do
  local why = ns.ExcludedEnchants and ns.ExcludedEnchants[spell]
  T.eq(name .. " excluded as not in game yet", type(why) == "string" and why:find("^not in game yet") ~= nil, true)
end
local fullRows = {}
for _, r in ipairs(T.load({}, "vendor/SimGear/EnchantData.lua").EnchantData.rows) do fullRows[r.spell] = true end
for spell in pairs(ns.ExcludedEnchants or {}) do
  T.eq("excluded spell " .. spell .. " is an enchant row", fullRows[spell], true)
end

local function weaponTodo(m)
  for _, s in ipairs(m.readiness.steps) do
    if s.kind == "enchant" and s.inv == 16 then return s.label end
  end
end

local m = ns.Core.measure("FIRE")
local todo = weaponTodo(m)
T.eq("Fire one-hand to-do is an enchant", todo ~= nil, true)
T.eq("Fire one-hand to-do is not Grand Sorcerer", todo and todo:find("Grand") == nil, true)
for _, s in ipairs(m.readiness.steps) do
  if s.kind == "enchant" then T.eq("no Grand to-do: " .. s.label, s.label:find("Grand"), nil) end
end

-- The filtered table every consumer reads (Enchants.forSlot, the sim export) has none of them.
local left = {}
for _, r in ipairs(ns.EnchantData.rows) do if GRAND[r.spell] then left[#left + 1] = r.name end end
T.eq("filtered rows: no Grand enchant", table.concat(left, ", "), "")

-- Nothing for any weights on weapon or two-hand: not best, not listed, not a proc or utility row.
local sets = {
  caster = { source = { kind = "test" }, weights = { SpellPower = 1, FirePower = 1 } },
  strength = { source = { kind = "test" }, weights = { Strength = 2, AttackPower = 1 } },
}
for setName, ws in pairs(sets) do
  for _, key in ipairs({ "weapon", "twohand" }) do
    local r = ns.Enchants.forSlot(key, ws, { n = 50 })
    local seen = {}
    -- list: scored rows; the other buckets hold names.
    for _, bucket in ipairs({ "list", "procs", "noGain", "schools", "utility" }) do
      for _, e in ipairs(r[bucket] or {}) do
        local name = type(e) == "table" and e.row.name or e
        if name:find("Grand") then seen[#seen + 1] = bucket .. ":" .. name end
      end
    end
    T.eq(setName .. " " .. key .. ": no Grand enchant offered", table.concat(seen, ", "), "")
  end
end

arg = { [0] = testName }
T.done()
