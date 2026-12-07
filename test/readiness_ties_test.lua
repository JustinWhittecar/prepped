-- Readiness to-dos with equal gains follow Rank.lua's rule, as every other ranking does: gains compare rounded
-- to 1e-6 (Rank.round); on a tie an item comes before an enchant, then the lower ID (an item's ID, an enchant's
-- spell ID: Rank.lowerID), then the lower slot. Before, table.sort (not stable) decided, so the order of two tied
-- steps changed with the steps around them: Feral cat's Lesser Arcanum of Voracity came "on legs" first, Beast
-- Mastery's "on head" first, for the same two equal steps.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Rank.lua", "Readiness.lua")
local R = ns.Readiness

local PARTS = {
  gear        = { have = 0, bis = 100 },
  enchants    = { have = 0, bis = 50 },
  consumables = { have = 0, bis = 0 },
}
local function labels(steps, only)
  local out = {}
  for _, s in ipairs(steps) do if not only or only[s.label] then out[#out + 1] = s.label end end
  return table.concat(out, ", ")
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

-- The same arcanum on head and legs (one spell, equal gain): the lower slot, head, first.
local arcHead = { label = "Arcanum on head", gain = 2, inv = 1, kind = "enchant", spell = 22840 }
local arcLegs = { label = "Arcanum on legs", gain = 2, inv = 7, kind = "enchant", spell = 22840 }
-- Two enchants of equal gain on different slots: the lower spell ID first (neck's 99999 is made up, above back's).
local neck = { label = "Agility on neck", gain = 1, inv = 2, kind = "enchant", spell = 99999 }
local back = { label = "Agility on back", gain = 1, inv = 15, kind = "enchant", spell = 13882 }
-- Two items of equal gain (Paladin Protection's Insignias): the lower item ID first.
local stormpike = { label = "Stormpike Insignia Rank 6", gain = 3, id = 17904, inv = 13, kind = "gear" }
local frostwolf = { label = "Frostwolf Insignia Rank 6", gain = 3, id = 17909, inv = 13, kind = "gear" }
-- An item and an enchant of equal gain (Frost Mage's wand and wrist enchant): the item first.
local wand = { label = "Wand of Biting Cold", gain = 4, id = 19108, inv = 18, kind = "gear" }
local wrist = { label = "Greater Spellpower on wrist", gain = 4, inv = 9, kind = "enchant", spell = 1 }
-- Equal worth that differs in the float's last bits ties too.
local a = { label = "A", gain = 0.1 + 0.2, id = 2, inv = 3, kind = "gear" }
local b = { label = "B", gain = 0.3, id = 1, inv = 5, kind = "gear" }

local WANT = "Wand of Biting Cold, Greater Spellpower on wrist, Stormpike Insignia Rank 6, Frostwolf Insignia Rank 6, "
  .. "Arcanum on head, Arcanum on legs, Agility on back, Agility on neck, B, A"
local all = { arcLegs, arcHead, neck, back, frostwolf, stormpike, wrist, wand, a, b }
T.eq("tied steps by the rule", labels(R.compute(PARTS, all).steps), WANT)

-- Whatever the input order: each tied pair in both orders, with and without unrelated steps around it
-- (the unstable sort used to flip a pair as other steps came and went).
local pairsOf = { { arcHead, arcLegs }, { neck, back }, { stormpike, frostwolf }, { wand, wrist }, { a, b } }
for n, pair in ipairs(pairsOf) do
  local want
  for _, order in ipairs(permutations(pair)) do
    for extra = 0, 12 do
      local steps = {}
      for i = 1, extra do steps[#steps + 1] = { label = "big" .. i, gain = 10 + i } end
      for _, s in ipairs(order) do steps[#steps + 1] = s end
      for i = 1, extra do steps[#steps + 1] = { label = "small" .. i, gain = i / 100 } end
      local got = labels(R.compute(PARTS, steps).steps, { [pair[1].label] = true, [pair[2].label] = true })
      want = want or got
      T.eq("pair " .. n .. ", " .. order[1].label .. " first, " .. extra .. " extra", got, want)
    end
  end
end

-- An enchant still follows its own slot's item, and tier 0.5 steps still keep chain order.
local r = R.compute(PARTS, {
  { label = "Crusader on main hand", gain = 5, inv = 16, kind = "enchant", spell = 20034 },
  { label = "Bonecrusher", gain = 5, inv = 16, kind = "gear", id = 18420 },
})
T.eq("gear before its enchant on a tie", labels(r.steps), "Bonecrusher, Crusader on main hand")

T.done()
