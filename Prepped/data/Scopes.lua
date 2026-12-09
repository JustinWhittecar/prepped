-- Ranged scopes: Engineering items that enchant a bow, gun or crossbow (inventory slot 18). SimGear's enchant table
-- is Enchanting recipes only, so the ranged weapon had no enchant row and a Hunter's unscoped bow read 100%
-- (issue #92). This adds the slot and the scopes in EnchantData's row shape, as data/Arcanums.lua does for head
-- and legs, so Enchants.forSlot scores them like any other enchant.
--
-- Sources:
--   enchant IDs, use spells and damage: wowsims Forever database (assets/database/db.json, `enchants`, type 14:
--     effectId, spellId, weaponDamage), read 2026-12-09.
--   tooltips: Wowhead Forever (nether.wowhead.com/forever/tooltip/item/<id>), read 2026-12-09. Sniper Scope 10548
--     "increases its damage by 7", Deadly Scope 10546 "by 5". Schematic: Deadly Scope (10602) is sold by NPCs;
--     Schematic: Sniper Scope (10608) drops.
-- Not listed: Biznicks 247x128 Accurascope (18283, +3% hit) takes Lava Core, a Molten Core material (Wowhead Forever
-- recipe spell 22793); SAF-T Ultra Precision Scope (279272, +2% crit, Forever's own, requires level 60) until its
-- schematic's source is known.
--
-- A scope's damage is per shot, so it's ranged DPS at the weapon's speed. A row's own stats use an assumed 3.0 sec
-- bow (SPEED); ScopeRanking re-values them at the speed of the weapon it goes on (Core.enchantRanking: the
-- equipped ranged weapon, else the BiS one; owner, PR #114).
local _, ns = ...

local SPEED = 3.0

-- enchant: SpellItemEnchantment (the number in an item link); spell: the scope item's use spell; damage: per shot.
local SCOPES = {
  { enchant = 664, spell = 12460, item = 10548, name = "Sniper Scope", damage = 7 },
  { enchant = 663, spell = 12459, item = 10546, name = "Deadly Scope", damage = 5 },
  { enchant = 33, spell = 3976, item = 4407, name = "Accurate Scope", damage = 3 },
  { enchant = 32, spell = 3975, item = 4406, name = "Standard Scope", damage = 2 },
  { enchant = 30, spell = 3974, item = 4405, name = "Crude Scope", damage = 1 },
}
ns.Scopes = SCOPES

local hasSlot = false
for _, s in ipairs(ns.Enchants.SLOTS) do if s.key == "ranged" then hasSlot = true end end
if not hasSlot then
  table.insert(ns.Enchants.SLOTS, { key = "ranged", inv = 18, label = "Ranged",
    icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Ranged" })
end
-- Bows are INVTYPE_RANGED; guns and crossbows INVTYPE_RANGEDRIGHT. A relic, libram or idol never fits.
ns.Enchants.LOCS.ranged = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true }

local rows = ns.EnchantData.rows
local present = false
for _, r in ipairs(rows) do if r.scope then present = true; break end end
if not present then
  for _, s in ipairs(SCOPES) do
    rows[#rows + 1] = { spell = s.spell, enchant = s.enchant, name = s.name, slot = "ranged",
      text = "+" .. s.damage .. " Damage", stats = { RangedDps = s.damage / SPEED }, scope = { item = s.item, damage = s.damage } }
  end
end

-- r: Enchants.forSlot("ranged", ...)'s result. Re-values each scope at `speed` (seconds; nil keeps SPEED) with
-- score(stats) and re-ranks r.list, best first (ties to the lower spell ID, Rank.ahead). Returns r.
function ns.ScopeRanking(r, speed, score)
  speed = speed and speed > 0 and speed or SPEED
  for _, e in ipairs(r.list) do
    local scope = e.row.scope
    if scope then
      e.stats = { RangedDps = scope.damage / speed }
      e.value = score(e.stats)
      e.worth, e.sim, e.se, e.seWorth = e.value, nil, nil, nil
    end
  end
  local kept = {}
  for _, e in ipairs(r.list) do if e.value > 0 then kept[#kept + 1] = e end end
  table.sort(kept, function(x, y) return ns.Rank.ahead(x.value, x.row.spell, y.value, y.row.spell) end)
  r.list, r.best = kept, kept[1]
  r.nothing = r.best == nil
  return r
end
