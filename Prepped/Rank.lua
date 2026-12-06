-- The one ranking rule, for every list of candidates and every single winner (BiS and its pairs and
-- weapons, the pick menu, Equip best, enchants, consumables, and tools/backup_lib.lua's backup build):
-- more points first, and ties go to the lower item ID (an enchant's spell ID), so an exact tie never
-- depends on table order (pairs() over a copied table iterates in another order). Points are compared
-- rounded to 1e-6 (Rank.round): SimGear's stats sum in table order, so one item scored by two paths can
-- differ in the last bits of the float, and those must tie too.
local _, ns = ...
local Rank = {}
ns.Rank = Rank

Rank.PRECISION = 1e6

-- Points rounded to 1e-6, as every ranking compares them.
function Rank.round(p)
  return math.floor(p * Rank.PRECISION + 0.5) / Rank.PRECISION
end

-- An ID's sort key: an item ID, or an outfit key ("id:suffix", a random-suffix roll) by its item ID and
-- then its suffix; anything else (a class buff's "class:..." key) after every number, as text.
local function idKey(id)
  if type(id) == "number" then return id, "" end
  local s = tostring(id)
  local n, rest = s:match("^(%d+)(.*)$")
  if n then return tonumber(n), rest end
  return math.huge, s
end

-- Whether ID a sorts before ID b: the lower item ID.
function Rank.lowerID(a, b)
  local na, ra = idKey(a)
  local nb, rb = idKey(b)
  if na ~= nb then return na < nb end
  return ra < rb
end

-- Whether (points pa, ID ida) ranks ahead of (pb, idb): more points rounded to 1e-6, then the lower ID.
-- A strict order for table.sort; the same ID is never ahead of itself.
function Rank.ahead(pa, ida, pb, idb)
  local ra, rb = Rank.round(pa), Rank.round(pb)
  if ra ~= rb then return ra > rb end
  return Rank.lowerID(ida, idb)
end
