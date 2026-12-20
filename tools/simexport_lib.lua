-- Prepped's candidate items for prepped-sim (docs/prepped-sim-spec.md §3), in upstream wowsims/forever's terms.
-- Pure: tools/sim_export.lua feeds it Prepped's loaded data.
local X = {}

-- Prepped (SimGear) stat -> the upstream proto Stats it is, with the factor. Each rule is what upstream's
-- db.json does with the same items (checked against all 6840 items both have, 2026-12-04).
local TO_UPSTREAM = {
  Strength = { StatStrength = 1 }, Agility = { StatAgility = 1 }, Stamina = { StatStamina = 1 },
  Intellect = { StatIntellect = 1 }, Spirit = { StatSpirit = 1 },
  -- Prepped's armor is one number; upstream splits it into Armor and BonusArmor (prepped-sim compares the sum).
  Armor = { StatArmor = 1 },
  AttackPower = { StatAttackPower = 1, StatRangedAttackPower = 1 },
  RangedAttackPower = { StatRangedAttackPower = 1 },
  -- Prepped's crit and hit are percent; one rating line counts as Melee and Spell alike, so only one goes over.
  MeleeCrit = { StatCritRating = 14 }, SpellCrit = {},
  MeleeHit = { StatHitRating = 10 }, SpellHit = {},
  -- Ranged-only hit ("with ranged weapons"): upstream keeps it as a pseudo-stat (ranged hit %), not in its stats.
  RangedHit = {},
  Dodge = { StatDodgeRating = 12 }, Parry = { StatParryRating = 15 }, Block = { StatBlockRating = 5 },
  BlockValue = { StatBlockValue = 1 }, Defense = { StatDefenseRating = 1 },
  Mp5 = { StatMP5 = 1 },
  -- SpellPower is "spell damage" or "spell damage and healing", which Prepped can't tell apart: only the damage
  -- is certain. HealingPower is healing alone.
  SpellPower = { StatSpellDamage = 1 }, HealingPower = { StatHealingPower = 1 },
  ArcanePower = { StatArcaneDamage = 1 }, FirePower = { StatFireDamage = 1 }, FrostPower = { StatFrostDamage = 1 },
  HolyPower = { StatHolyDamage = 1 }, ShadowPower = { StatShadowDamage = 1 },
  -- Expertise (SimGear 0.19.3) is rating on both sides: SimGear keeps the client's ITEM_MOD_EXPERTISE_RATING as it
  -- is (its Stats.lua), and upstream v1.0.30 has StatExpertiseRating (proto/common.proto:249), which it turns into
  -- dodge/parry reduction at 10 rating per percent (sim/core/base_stats_auto_gen.go:12). 18 of the 19 items both
  -- have agree 1:1 (db.json stat 21, 2026-12-09).
  Expertise = { StatExpertiseRating = 1 },
  -- Haste (SimGear 0.24, its T49) is rating on both sides: SimGear keeps ITEM_MOD_HASTE_RATING as it is, upstream has
  -- StatHasteRating (proto/common.proto:245). The 4 items both have agree 1:1 (db.json stat 19, v1.0.75, 2026-12-16;
  -- Shard of the Defiler 17142: 150 and 150).
  Haste = { StatHasteRating = 1 },
  -- Weapon DPS is the weapon's damage, which upstream keeps outside its stats.
  MainHandDps = {}, OffHandDps = {}, TwoHandDps = {}, RangedDps = {},
}

function X.stats(stats)
  local out = {}
  for k, v in pairs(stats) do
    local rule = TO_UPSTREAM[k] or error("no upstream rule for stat " .. tostring(k), 2)
    for name, f in pairs(rule) do out[name] = (out[name] or 0) + v * f end
  end
  return out
end

-- One list per slot group, in paper-doll order: the second ring and trinket slots share the first's list.
local GROUPS = {
  { 1, "head" }, { 2, "neck" }, { 3, "shoulder" }, { 15, "back" }, { 5, "chest" }, { 9, "wrist" }, { 10, "hands" },
  { 6, "waist" }, { 7, "legs" }, { 8, "feet" }, { 11, "finger" }, { 13, "trinket" },
  { 16, "main hand" }, { 17, "off hand" }, { 18, "ranged" },
}
local FILTERS = { pvp = true, reputation = true, profession = true, darkmoon = true }
-- The raid filters (Prepped's Sim.RAIDS): a ticked raid's drops count, the other way round from FILTERS.
local RAIDS = { barrow = true, hyjal = true, onyxia = true }

-- The raids an export ticks, { [raid] = true }: "all" (sim_export.lua's raids mode), or a comma-separated list of raid filters
-- ("onyxia,hyjal"); none when unset or empty. An unknown name fails: a typo would quietly export no raid loot.
function X.raids(s)
  local out = {}
  if s == "all" then
    for r in pairs(RAIDS) do out[r] = true end
    return out
  end
  for r in tostring(s or ""):gmatch("[^,%s]+") do
    if not RAIDS[r] then error("unknown raid " .. r .. " (barrow, hyjal, onyxia or all)", 2) end
    out[r] = true
  end
  return out
end

-- Every filter that would hide the item (Bis names only the first), sorted; nil for none.
local function filtersOf(id, item, tagged)
  local out = {}
  if item.pvp or item.pvpRank then out[#out + 1] = "pvp" end
  for _, kind in ipairs({ "reputation", "profession", "darkmoon" }) do
    if tagged and tagged[kind] and tagged[kind][id] then out[#out + 1] = kind end
  end
  table.sort(out)
  return #out > 0 and out or nil
end

-- Whether the spec holds a weapon in each hand in the sim: at level 60, seen from no character (Spec.canDualWield's
-- baseline view, ownLevel 0), so a class that trains Dual Wield has it and a Shaman, who has to know the spell, doesn't.
-- The export runs on smoke.lua's stubs, which know no spells, so the addon's own `knows(674)` is always false there.
function X.dualWield(Spec, spec, class)
  return Spec.canDualWield(spec, class, false, 60, 0)
end

-- Why a non-dagger can't be the spec's main hand in the sim, or nil: as Dual Wield, the level-60 simulated build seen
-- from no character (Spec.mainDagger's baseline view), so Assassination's main hand is daggers only (Mutilate).
function X.mainDagger(Spec, spec, class)
  return Spec.mainDagger(spec, class, nil, 60, 0)
end

-- Every candidate for a spec: Bis's own ranking (opts as Core's bisOpts: items, weightSet, tagged, dualWield),
-- with every filter on and showFiltered, so what a filter hides is kept, tagged `filters` with every filter's name.
-- raids ({ [raid] = true }, X.raids): the raids ticked, whose drops are candidates too; any other raid's are left out.
-- Each: { id, name, slot, weightRank (1 = best in the slot by Prepped's weights), filters, stats (upstream's),
-- setID (opts.sets: the item set it is in; else the item's own, data/RaidLoot.lua's Tier 1), twoHand, unique
-- (opts.unique: its unique-equipped group, so the search wears at most one of it), raid (raid loot: its raid's filter;
-- a candidate only where that raid is ticked) }.
function X.candidates(Bis, opts, raids)
  local o = {}
  for k, v in pairs(opts) do o[k] = v end
  o.filters, o.showFiltered = {}, true
  for k in pairs(FILTERS) do o.filters[k] = true end
  for k in pairs(raids or {}) do o.filters[k] = true end
  local setOf = {}
  for setID, set in pairs(opts.sets or {}) do
    for id in pairs(set.items or {}) do setOf[id] = setID end
  end
  local out = {}
  for _, g in ipairs(GROUPS) do
    local rank = 0
    for _, c in ipairs(Bis.candidates(o, g[1])) do
      -- An off-hand-only weapon needs Dual Wield (opts.dualWield): without it the off hand is a held item or a shield.
      -- Bis.fits lets one in for anyone, so the pick menu offers it too; here it's a candidate the class can't equip.
      -- Raid loot of a raid not ticked: showFiltered keeps it (the pick menu lists it), but it isn't a candidate.
      local otherRaid = c.item.raid and not (raids and raids[c.item.raid])
      if not otherRaid and not (g[1] == 17 and c.item.slot == "INVTYPE_WEAPONOFFHAND" and not opts.dualWield) then
        rank = rank + 1
        out[#out + 1] = { id = c.id, name = c.item.name, slot = g[2], weightRank = rank, filters = filtersOf(c.id, c.item, opts.tagged),
          stats = X.stats(c.item.stats or {}), setID = setOf[c.id] or c.item.setID,
          twoHand = c.item.slot == "INVTYPE_2HWEAPON" or nil, unique = opts.unique and opts.unique[c.id] or nil,
          raid = c.item.raid }
      end
    end
  end
  return out
end

-- The consumables for the sim (spec §4): the plan's rows in order (Consumables.plan, so its role, floor and Jujus rules
-- hold), each { id, name, family }. Class buffs come from the raid and aren't rows. The weapon row becomes every weapon
-- buff in the spec's catalog, the plan's pick first, then best by score(stats): which one fits depends on the weapon
-- the sim picks, so prepped-sim takes the first that fits the main hand. The off hand's row (offweapon) is a weapon
-- buff to prepped-sim too, listed once: prepped-sim puts a stone on each hand it fits and the poisons one to a hand
-- in this order (Rogue: Instant Poison, then Deadly Poison).
function X.consumables(plan, catalog, score)
  local out, seen = {}, {}
  local function add(e)
    local family = e.family == "offweapon" and "weapon" or e.family
    local key = family .. ":" .. e.id
    if seen[key] then return end
    seen[key] = true
    out[#out + 1] = { id = e.id, name = e.name, family = family }
  end
  for _, r in ipairs(plan.rows) do
    add(r.item)
    if r.slot == "weapon" then
      local others = {}
      for _, e in ipairs(catalog) do
        if e.family == "weapon" and e.id ~= r.item.id then others[#others + 1] = e end
      end
      table.sort(others, function(a, b)
        local sa, sb = score(a.stats or {}), score(b.stats or {})
        if sa ~= sb then return sa > sb end
        return a.id < b.id
      end)
      for _, e in ipairs(others) do add(e) end
    end
  end
  return out
end

-- Prepped's enchant slot rows (Enchants.SLOTS keys) -> the candidate export's slot names. Both weapon rows are the
-- main hand and both off-hand rows the off hand: which one applies depends on the item the sim puts there.
local ENCHANT_SLOT = { head = "head", neck = "neck", back = "back", chest = "chest", wrist = "wrist", hands = "hands",
  legs = "legs", feet = "feet", finger = "finger", weapon = "main hand", twohand = "main hand",
  shield = "off hand", offhand = "off hand", offweapon = "off hand", ranged = "ranged" }

-- The filters that would hide an enchant row (a set): its formula item tagged in Prepped's lists, as an item is; a ring
-- enchant goes only on the enchanter's own ring, so it needs the profession; a recipe that needs Nexus Crystal
-- (nexus(row), Prepped's Nexus.needs) is hidden by "Exclude Nexus Crystal enchants".
local function enchantFilters(row, tagged, nexus)
  local out = {}
  local item = row.formula and row.formula.item
  for _, kind in ipairs({ "reputation", "profession", "darkmoon" }) do
    if item and tagged and tagged[kind] and tagged[kind][item] then out[kind] = true end
  end
  if row.slot == "finger" then out.profession = true end
  if nexus and nexus(row) then out.nexus = true end
  return out
end

-- The enchants for the sim's enchant pass (spec §5 step 4), per slot in Prepped's own order (its default pick first,
-- so the first that fits an item is the seed). opts.slots: the spec's Enchants slot rows (Enchants.slotsFor);
-- opts.rank(key): Prepped's ranking of a slot row (Enchants.forSlot's result, as the addon's enchant to-dos use it);
-- opts.rows: the enchant rows it ranked (EnchantData.rows), for the ones it names but can't score.
-- opts.twoHandFirst: Prepped's BiS main hand is a two-hander, so the two-hand row's ranking leads the main hand (it
-- holds the one-hand enchants too), as the addon's enchant to-do follows the BiS weapon; else the one-hand row's.
-- opts.tagged: Prepped's filter lists by item ID (Core.bisOptions' tagged). opts.nexus(row): the recipe needs Nexus
-- Crystal (Nexus.needs).
-- Each: { id (SpellItemEnchantment, EnchantData's `enchant`), name, slot, filters (sorted, nil for none) }. An enchant
-- ID is listed once per slot, at its first place; it's hidden only by the filters every recipe for it has.
function X.enchants(opts)
  local slots = {}
  for i, s in ipairs(opts.slots) do slots[i] = s end
  local first = opts.twoHandFirst and "twohand" or "weapon"
  local function at(key) for i, s in ipairs(slots) do if s.key == key then return i end end end
  local a, b = at("weapon"), at("twohand")
  if a and b and slots[math.max(a, b)].key == first then slots[a], slots[b] = slots[b], slots[a] end
  local out, seen = {}, {}
  for _, s in ipairs(slots) do
    local slot = ENCHANT_SLOT[s.key] or error("no export slot for enchant row " .. tostring(s.key), 2)
    seen[slot] = seen[slot] or {}
    local r = opts.rank(s.key)
    local rows = {}
    for _, e in ipairs(r.list) do rows[#rows + 1] = e.row end
    -- Then what Prepped lists by name, unscored, in its order: the sim can measure a proc or attack speed.
    for _, list in ipairs({ "procs", "noGain", "schools", "utility" }) do
      for _, name in ipairs(r[list] or {}) do
        for _, row in ipairs(opts.rows) do
          if row.name == name and (row.slot == s.key or ((s.key == "twohand" or s.key == "offweapon") and row.slot == "weapon")) then
            rows[#rows + 1] = row
          end
        end
      end
    end
    for _, row in ipairs(rows) do
      local hides = enchantFilters(row, opts.tagged, opts.nexus)
      local e = seen[slot][row.enchant]
      if not e then
        e = { id = row.enchant, name = row.name, slot = slot, hides = hides }
        seen[slot][row.enchant] = e
        out[#out + 1] = e
      else -- the same enchant from another recipe: hidden only by what hides both
        for k in pairs(e.hides) do if not hides[k] then e.hides[k] = nil end end
      end
    end
  end
  for _, e in ipairs(out) do
    local f = {}
    for k in pairs(e.hides) do f[#f + 1] = k end
    table.sort(f)
    e.hides, e.filters = nil, #f > 0 and f or nil
  end
  return out
end

-- The whole-set race (prepped-sim #40, sim_export.lua's setrace mode): Bis.pick's weights-only set and the sim's best
-- set, raced whole in prepped-sim. prepped-sim's set position for each inventory slot (search.Set's keys).
local POSITIONS = {
  [1] = "head", [2] = "neck", [3] = "shoulder", [5] = "chest", [6] = "waist", [7] = "legs", [8] = "feet", [9] = "wrist",
  [10] = "hands", [11] = "finger 1", [12] = "finger 2", [13] = "trinket 1", [14] = "trinket 2", [15] = "back",
  [16] = "main hand", [17] = "off hand", [18] = "ranged",
}

-- A set by inventory slot (Bis.pick's { [inv] = { id } } or a sim case's best, { [inv] = item ID }) by position.
function X.positions(set)
  local out = {}
  for inv, pos in pairs(POSITIONS) do
    local v = set[inv]
    local id = type(v) == "table" and v.id or v
    if id then out[pos] = id end
  end
  return out
end

-- The saved filters for a case's filter combination ("darkmoon+profession+pvp"): base's, with exactly the key's gear
-- filters ticked (the item filters hide, the raid filters let a raid's loot in) and every other gear filter unticked.
local GEAR_FILTERS = { "barrow", "darkmoon", "hyjal", "onyxia", "profession", "pvp", "reputation" }
function X.filtersFor(base, key)
  local out = {}
  for k, v in pairs(base or {}) do out[k] = v end
  for _, k in ipairs(GEAR_FILTERS) do out[k] = false end
  for k in tostring(key):gmatch("[^+]+") do out[k] = true end
  return out
end

-- The cases the race compares (owner 2026-12-10, SPEC §7): the reference (cases[1]) and the raid case (the first whose
-- filters hold hyjal), each { name, key (its first filter combination), best }. No raid case in data from before it.
function X.setraceCases(run)
  local out = {}
  local ref = run.cases and run.cases[1]
  if ref then out[1] = { name = "reference", key = ref.filters[1], best = ref.best } end
  for _, c in ipairs(run.cases or {}) do
    if c.filters and c.filters[1] and c.filters[1]:find("hyjal", 1, true) then
      out[#out + 1] = { name = "raid", key = c.filters[1], best = c.best }
      break
    end
  end
  return out
end

local function encode(v)
  local t = type(v)
  if t == "number" then
    return v == math.floor(v) and string.format("%d", v) or string.format("%.14g", v)
  elseif t == "boolean" then
    return tostring(v)
  elseif t == "string" then
    local esc = v:gsub('[%c"\\]', function(ch)
      if ch == '"' or ch == "\\" then return "\\" .. ch end
      return string.format("\\u%04x", ch:byte())
    end)
    return '"' .. esc .. '"'
  elseif t == "table" then
    if #v > 0 then -- a list: a JSON array, in order
      local parts = {}
      for i, x in ipairs(v) do parts[i] = encode(x) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = encode(tostring(k)) .. ":" .. encode(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  error("can't encode a " .. t)
end

-- One value as JSON (tables: a list as an array, else an object, keys sorted).
X.encode = encode

-- The candidates as JSON for prepped-sim (crosscheck.Candidate): one per line, keys sorted.
function X.json(cands)
  local lines = {}
  for i, c in ipairs(cands) do lines[i] = encode(c) end
  return "[\n" .. table.concat(lines, ",\n") .. "\n]\n"
end

return X
