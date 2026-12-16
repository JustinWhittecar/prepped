-- tools/simexport_lib.lua: Prepped's candidates for prepped-sim, in upstream wowsims/forever's terms.
-- Expected values are upstream's own records (assets/database/db.json at v1.0.25), not recomputed here.
local T = dofile("test/lib.lua")
local X = dofile("tools/simexport_lib.lua")

-- "StatA=1 StatB=2", sorted: a stat table in one comparable line.
local function line(stats)
  local out = {}
  for k, v in pairs(stats or {}) do out[#out + 1] = k .. "=" .. tostring(v) end
  table.sort(out)
  return table.concat(out, " ")
end

-- Cape of the Black Baron (13340): SimGear has AttackPower 20; upstream stores it as melee and ranged.
T.eq("cape", line(X.stats({ Agility = 15, Armor = 45, AttackPower = 20 })),
  "StatAgility=15 StatArmor=45 StatAttackPower=20 StatRangedAttackPower=20")

-- Bonecrusher (18420): one crit rating is both MeleeCrit and SpellCrit in Prepped (1% = 14 rating); its weapon
-- DPS is weapon damage, not a stat.
T.eq("bonecrusher", line(X.stats({ MeleeCrit = 1, SpellCrit = 1, Strength = 26, TwoHandDps = 53.833332061768 })),
  "StatCritRating=14 StatStrength=26")

-- One real item per remaining stat: Prepped's (SimGear's) stats, and upstream's record for the same item.
for _, c in ipairs({
  { 1447, "Ring of Saviors", { Stamina = 15 }, "StatStamina=15" },
  { 4984, "Skull of Impending Doom", { Intellect = 7 }, "StatIntellect=7" },
  { 744, "Thunderbrew's Boot Flask", { Spirit = 8 }, "StatSpirit=8" },
  { 10510, "Mithril Heavy-bore Rifle", { RangedDps = 20.17241287231445, RangedAttackPower = 14 }, "StatRangedAttackPower=14" },
  { 4130, "Smotts' Compass", { Dodge = 1 }, "StatDodgeRating=12" },
  { 12469, "Mutilator", { TwoHandDps = 41.2, Parry = 1 }, "StatParryRating=15" },
  { 7963, "Steel Breastplate", { Block = 2, Armor = 231, Stamina = 12 }, "StatArmor=231 StatBlockRating=10 StatStamina=12" },
  { 18466, "Royal Seal of Eldre'Thalas", { BlockValue = 30 }, "StatBlockValue=30" },
  { 10779, "Demon's Blood", { Defense = 4 }, "StatDefenseRating=4" },
  { 10659, "Shard of the Splithooves", { Mp5 = 6 }, "StatMP5=6" },
  { 12984, "Skycaller", { RangedDps = 21.5625, ArcanePower = 6 }, "StatArcaneDamage=6" },
  { 2565, "Rod of Molten Fire", { FirePower = 13 }, "StatFireDamage=13" },
  { 942, "Freezing Band", { FrostPower = 13 }, "StatFrostDamage=13" },
  { 20006, "Circle of Hope", { HolyPower = 21 }, "StatHolyDamage=21" },
  { 19989, "Tome of Devouring Shadows", { ShadowPower = 20 }, "StatShadowDamage=20" },
  { 11302, "Uther's Strength", { SpellPower = 6, HealingPower = 18 }, "StatHealingPower=18 StatSpellDamage=6" },
  { 13213, "Smolderweb's Eye", { SpellHit = 1, MeleeHit = 1 }, "StatHitRating=10" },
  { 754, "Shortsword of Vengeance", { MainHandDps = 31.66666603088379 }, "" },
  { 13399, "Gargoyle Shredder Talons", { OffHandDps = 40.83333206176758 }, "" },
  -- Ranged-only hit: upstream keeps it as a pseudo-stat (ranged hit %), outside the stats prepped-sim compares.
  { 18296, "Marksman Bands", { Agility = 12, Armor = 146, RangedHit = 1, Stamina = 8 }, "StatAgility=12 StatArmor=146 StatStamina=8" },
  -- Expertise is rating in SimGear (0.19.3's Stats.lua) and upstream (StatExpertiseRating); upstream's db.json at
  -- v1.0.30 has 11 for this trinket.
  { 272437, "Adaptive Combat Assistant", { Expertise = 11 }, "StatExpertiseRating=11" },
}) do
  local ok, got = pcall(X.stats, c[3])
  T.eq(c[1] .. " " .. c[2], ok and line(got) or got, c[4])
end

-- A Prepped stat with no rule fails closed, named: never dropped quietly.
local ok, err = pcall(X.stats, { Agility = 3, Resilience = 1 })
T.eq("unknown stat fails", ok, false)
T.eq("unknown stat named", tostring(err):match("no upstream rule for stat Resilience") ~= nil, true)
-- Haste (SimGear 0.24) is haste rating, 1:1 (Shard of the Defiler: 150 on both sides).
local okH, hasted = pcall(X.stats, { Haste = 150 })
T.eq("haste: rating 1:1", okH and hasted.StatHasteRating, 150)

-- The candidate list: each slot's items best first by Prepped's weights, with what a filter hides kept and
-- tagged with the filter, stats in upstream's terms. Rings are one list, not two.
local ns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Stats.lua", "vendor/SimGear/HitCap.lua", "vendor/SimGear/Score.lua", "Rank.lua", "Bis.lua")
local CAT = { weights = { Agility = 2, Strength = 1 }, source = { kind = "sim" } }
local function item(name, slot, stats)
  return { name = name, slot = slot, stats = stats, req = 60, sources = { { type = "boss" } } }
end
local cands = X.candidates(ns.Bis, {
  items = {
    [101] = item("Plain Helm", "INVTYPE_HEAD", { Agility = 10 }),        -- 20
    [102] = item("Rep Helm", "INVTYPE_HEAD", { Agility = 15 }),          -- 30, reputation
    [103] = item("Strong Helm", "INVTYPE_HEAD", { Strength = 25 }),      -- 25
    [301] = item("Band", "INVTYPE_FINGER", { Agility = 4 }),
  },
  weightSet = CAT,
  tagged = { reputation = { [102] = true } },
})
local rows = {}
for _, c in ipairs(cands) do
  rows[#rows + 1] = table.concat({ c.slot, c.weightRank, c.id, c.name, c.filters and table.concat(c.filters, ",") or "-", line(c.stats) }, " ")
end
T.eq("candidates", table.concat(rows, " | "),
  "head 1 102 Rep Helm reputation StatAgility=15 | head 2 103 Strong Helm - StatStrength=25 | " ..
  "head 3 101 Plain Helm - StatAgility=10 | finger 1 301 Band - StatAgility=4")

-- What the search groups by: a two-hander (it fills both hands) and the item set a piece belongs to.
cands = X.candidates(ns.Bis, {
  items = {
    [401] = item("Big Club", "INVTYPE_2HWEAPON", { Strength = 30 }),
    [402] = item("Set Hood", "INVTYPE_HEAD", { Agility = 5 }),
  },
  weightSet = CAT,
  sets = { [77] = { items = { [402] = true }, bonuses = {} } },
})
rows = {}
for _, c in ipairs(cands) do rows[#rows + 1] = c.id .. " twoHand=" .. tostring(c.twoHand) .. " setID=" .. tostring(c.setID) end
T.eq("groups", table.concat(rows, " | "), "402 twoHand=nil setID=77 | 401 twoHand=true setID=nil")

-- Its unique-equipped group (opts.unique, issue #83), so prepped-sim's search never wears two of one.
cands = X.candidates(ns.Bis, {
  items = {
    [275981] = item("Warden's Signet of Ferocity", "INVTYPE_FINGER", { Agility = 20 }),
    [275976] = item("Watcher's Signet of Ferocity", "INVTYPE_FINGER", { Agility = 18 }),
    [18821] = item("Quick Strike Ring", "INVTYPE_FINGER", { Agility = 10 }),
  },
  weightSet = CAT,
  unique = { [275981] = 710, [275976] = 710 },
})
rows = {}
for _, c in ipairs(cands) do rows[#rows + 1] = c.id .. " unique=" .. tostring(c.unique) end
T.eq("unique groups", table.concat(rows, " | "), "275981 unique=710 | 275976 unique=710 | 18821 unique=nil")

-- Every filter that hides an item, not just the first: a reputation recipe that binds on pickup is both.
cands = X.candidates(ns.Bis, {
  items = {
    [601] = item("Rep Craft", "INVTYPE_HEAD", { Agility = 9 }),
    [602] = item("Marshal's Cap", "INVTYPE_HEAD", { Agility = 8 }),
  },
  weightSet = CAT,
  tagged = { reputation = { [601] = true }, profession = { [601] = true } },
})
rows = {}
for _, c in ipairs(cands) do rows[#rows + 1] = c.id .. " " .. table.concat(c.filters or {}, ",") end
T.eq("all filters", table.concat(rows, " | "), "601 profession,reputation | 602 ")
do
  local pvp = X.candidates(ns.Bis, { items = { [603] = (function() local i = item("PvP Cap", "INVTYPE_HEAD", { Agility = 8 }); i.pvpRank = 13; return i end)() },
    weightSet = CAT })
  T.eq("pvp filter", table.concat(pvp[1].filters or {}, ","), "pvp")
end

-- Raid loot (owner 2026-12-10): exported only for the raids ticked for the export (X.raids: sim_export.lua's raids mode ticks all), each
-- tagged `raid` with its raid's filter: the other way round from `filters`, it's a candidate only in a case that has
-- its raid ticked. Without raids the export is what it was.
do
  local function raidItem(name, raid, stats)
    local i = item(name, "INVTYPE_HEAD", stats)
    i.raid = raid
    return i
  end
  local raidItems = {
    [701] = raidItem("Hyjal Helm", "hyjal", { Agility = 30 }),
    [702] = raidItem("Ony Helm", "onyxia", { Agility = 20 }),
    [703] = item("Plain Helm", "INVTYPE_HEAD", { Agility = 10 }),
  }
  local function ids(list)
    local out = {}
    for _, c in ipairs(list) do out[#out + 1] = c.id .. (c.raid and (":" .. c.raid) or "") .. (c.filters and ("[" .. table.concat(c.filters, ",") .. "]") or "") end
    return table.concat(out, " ")
  end
  T.eq("no raids: no raid loot", ids(X.candidates(ns.Bis, { items = raidItems, weightSet = CAT })), "703")
  T.eq("hyjal: its loot, tagged", ids(X.candidates(ns.Bis, { items = raidItems, weightSet = CAT }, { hyjal = true })),
    "701:hyjal 703")
  T.eq("every raid", ids(X.candidates(ns.Bis, { items = raidItems, weightSet = CAT }, X.raids("all"))),
    "701:hyjal 702:onyxia 703")
  T.eq("raids: all", table.concat((function() local o = {} for k in pairs(X.raids("all")) do o[#o + 1] = k end table.sort(o) return o end)(), ","),
    "barrow,hyjal,onyxia")
  T.eq("raids: a list", X.raids("onyxia, hyjal").hyjal and X.raids("onyxia,hyjal").onyxia, true)
  T.eq("raids: unset", next(X.raids(nil)), nil)
  T.eq("raids: empty", next(X.raids("")), nil)
  T.eq("raids: an unknown name fails", pcall(X.raids, "naxx"), false)
end

-- Dual Wield for the export: the spec at level 60 seen from no character (Spec.canDualWield's baseline view), so the
-- trainer classes have it and a Shaman (who needs the spell known) and a Druid don't.
do
  local sns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Classes.lua", "vendor/SimGear/Spec.lua")
  local got = {}
  for _, cs in ipairs({ { "ROGUE", "COMBAT" }, { "WARRIOR", "FURY" }, { "WARRIOR", "PROTECTION" }, { "HUNTER", "SURVIVAL_MELEE" },
    { "SHAMAN", "ENHANCEMENT" }, { "DRUID", "FERAL_CAT" } }) do
    got[#got + 1] = cs[2] .. "=" .. tostring(X.dualWield(sns.Spec, cs[2], cs[1]))
  end
  T.eq("dual wield at 60", table.concat(got, " "),
    "COMBAT=true FURY=true PROTECTION=false SURVIVAL_MELEE=true ENHANCEMENT=false FERAL_CAT=false")
end

-- The dagger rule for the export: as Dual Wield, the level-60 simulated build seen from no character (Spec.mainDagger's
-- baseline view), so Assassination's main hand is daggers only, as Prepped's BiS has it once Mutilate is known. The
-- export runs on smoke.lua's stubs, which know no spells: Core's own mainDagger would say nil there.
do
  local sns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Classes.lua", "vendor/SimGear/Spec.lua")
  T.eq("dagger rule: Assassination", X.mainDagger(sns.Spec, "ASSASSINATION", "ROGUE") ~= nil, true)
  T.eq("dagger rule: Combat", X.mainDagger(sns.Spec, "COMBAT", "ROGUE"), nil)
  T.eq("dagger rule: Fury", X.mainDagger(sns.Spec, "FURY", "WARRIOR"), nil)
end

-- The off hand: an off-hand-only weapon needs Dual Wield (opts.dualWield, Spec.canDualWield), so a Druid gets
-- held-in-off-hand items and shields only (prepped-sim triage 2026-12-06: 15906/15907 were cat's top-5 "misses").
do
  local offItems = {
    [15907] = item("Left-Handed Claw", "INVTYPE_WEAPONOFFHAND", { Agility = 20 }),
    [4984] = item("Skull of Impending Doom", "INVTYPE_HOLDABLE", { Agility = 7 }),
    [1168] = item("Skullflame Shield", "INVTYPE_SHIELD", { Agility = 5 }),
  }
  local function offHand(dualWield)
    local ids = {}
    for _, c in ipairs(X.candidates(ns.Bis, { items = offItems, weightSet = CAT, dualWield = dualWield })) do
      if c.slot == "off hand" then ids[#ids + 1] = c.id end
    end
    return table.concat(ids, " ")
  end
  T.eq("off hand, no dual wield", offHand(false), "4984 1168")
  T.eq("off hand, dual wield", offHand(true), "15907 4984 1168")
end

-- JSON for prepped-sim's crosscheck.Candidate (field names are its json tags). Keys sorted, so the file diffs cleanly.
T.eq("json", X.json({ { id = 102, name = 'Rep "Helm"', slot = "head", weightRank = 1, filters = { "reputation" },
  stats = { StatAgility = 15, StatArmor = 120.5 } } }),
  '[\n{"filters":["reputation"],"id":102,"name":"Rep \\"Helm\\"","slot":"head","stats":{"StatAgility":15,"StatArmor":120.5},"weightRank":1}\n]\n')

-- A two-hander's flag goes over as a JSON boolean.
local ok2, js = pcall(X.json, { { id = 18420, name = "Bonecrusher", slot = "main hand", weightRank = 1, twoHand = true, stats = {} } })
T.eq("json boolean", ok2 and js or tostring(js),
  '[\n{"id":18420,"name":"Bonecrusher","slot":"main hand","stats":{},"twoHand":true,"weightRank":1}\n]\n')

-- Consumables: Prepped's plan rows in order (class buffs come from the raid, so they aren't rows). The weapon row
-- becomes every weapon buff open to the spec, the plan's pick first, then by score: the sim fits one to the main hand.
do
  local function e(id, name, family, ap) return { id = id, name = name, family = family, stats = { AttackPower = ap } } end
  local steak, stone, weight, oil = e(1, "Steak", "food", 0), e(2, "Sharp Stone", "weapon", 112), e(3, "Weightstone", "weapon", 112), e(4, "Oil", "weapon", 40)
  local plan = { rows = {
    { slot = "food", item = steak }, { slot = "weapon", item = stone },
    { slot = "potion", item = e(5, "Rune", "potion", 0), pool = { 5, 6 } },
  }, classBuffs = { { id = "ai", name = "Arcane Intellect" } } }
  local rows = {}
  for _, c in ipairs(X.consumables(plan, { steak, oil, stone, weight }, function(st) return st.AttackPower or 0 end)) do
    rows[#rows + 1] = c.id .. " " .. c.name .. " " .. c.family
  end
  T.eq("consumables", table.concat(rows, " | "), "1 Steak food | 2 Sharp Stone weapon | 3 Weightstone weapon | 4 Oil weapon | 5 Rune potion")
end

-- A dual-wielder's off-hand row (offweapon) is a weapon buff to prepped-sim, listed once: a Rogue's Instant Poison on
-- the main hand and Deadly Poison on the off hand come out in that order, each once.
do
  local instant = { id = 8928, name = "Instant Poison VI", family = "weapon", stats = {} }
  local deadly = { id = 8985, name = "Deadly Poison IV", family = "weapon", stats = {} }
  local deadlyOff = { id = 8985, name = "Deadly Poison IV", family = "offweapon", stats = {} }
  local plan = { rows = { { slot = "weapon", item = instant }, { slot = "offweapon", item = deadlyOff } } }
  local rows = {}
  for _, c in ipairs(X.consumables(plan, { instant, deadly, deadlyOff }, function() return 0 end)) do
    rows[#rows + 1] = c.id .. " " .. c.family
  end
  T.eq("consumables: off hand as weapon, once", table.concat(rows, " | "), "8928 weapon | 8985 weapon")
end

-- Enchants for the sim's enchant pass (spec §5 step 4): per slot, what Prepped's own enchant rules rank
-- (Enchants.forSlot: rows worth nothing to the spec are left out), its default pick first. id is the
-- SpellItemEnchantment effect (EnchantData's `enchant`), slot the candidate export's name.
local ens = T.load({}, "vendor/SimGear/Stats.lua", "vendor/SimGear/Score.lua",
  "vendor/SimGear/Enchants.lua", "vendor/SimGear/EnchantData.lua", "data/Arcanums.lua", "data/Nexus.lua")
local catW = { source = { kind = "test" }, weights = { Agility = 2.75, Strength = 2.43, Stamina = 0.1, AttackPower = 1, Dodge = 0, Armor = 0 } }
local function enchantRows(keys, extra)
  local slots = {}
  for i, k in ipairs(keys) do slots[i] = { key = k } end
  local o = { slots = slots, rank = function(k) return ens.Enchants.forSlot(k, catW, { n = 50 }) end, rows = ens.EnchantData.rows }
  for k, v in pairs(extra or {}) do o[k] = v end
  local out = {}
  for _, e in ipairs(X.enchants(o)) do
    out[#out + 1] = e.slot .. ":" .. e.id .. (e.filters and ("[" .. table.concat(e.filters, ",") .. "]") or "")
  end
  return table.concat(out, " ")
end
do
  local ok, got = pcall(enchantRows, { "wrist" })
  T.eq("enchants: wrist in Prepped's order", ok and got or tostring(got),
    "wrist:7656 wrist:1885 wrist:1887 wrist:927 wrist:904 wrist:856 wrist:8204 wrist:823 wrist:247 wrist:248 " ..
    "wrist:1886 wrist:929 wrist:852 wrist:254 wrist:66 wrist:41")
end

-- Both weapon rows are the main hand and both off-hand rows the off hand. The main hand follows Prepped's BiS weapon,
-- as the addon's enchant to-do does: a two-hander puts the two-hand ranking first (which holds the one-hand enchants
-- too), a one-hander the one-hand ranking.
do
  local keys = { "weapon", "twohand", "shield", "offhand" }
  T.eq("enchants: hands, two-hander", enchantRows(keys, { twoHandFirst = true }),
    "main hand:2646 main hand:8215 main hand:2564 main hand:2563 main hand:2618 " ..
    "main hand:7941 main hand:7943 main hand:1900 main hand:912 main hand:803 main hand:7940 main hand:7942 main hand:1894 " ..
    "main hand:8216 main hand:1898 main hand:8721 main hand:8217 main hand:1899 main hand:853 main hand:854 main hand:249 " ..
    "off hand:7663 off hand:1886 off hand:929 off hand:852 off hand:66 off hand:926")
  T.eq("enchants: hands, one-hander", enchantRows(keys, { twoHandFirst = false }),
    "main hand:2564 main hand:2563 main hand:1900 main hand:912 main hand:803 main hand:7940 main hand:7942 main hand:1894 " ..
    "main hand:8216 main hand:1898 main hand:8721 main hand:8217 main hand:1899 main hand:853 main hand:854 main hand:249 " ..
    "main hand:2646 main hand:8215 main hand:2618 main hand:7941 main hand:7943 " ..
    "off hand:7663 off hand:1886 off hand:929 off hand:852 off hand:66 off hand:926")
end

-- What Prepped can't score but lists by name (procs, procs its sims found no gain from, unsimmed spell schools,
-- utility such as attack speed) comes after the ranked enchants, in Prepped's own order: the sim can measure them.
T.eq("enchants: chest procs after the ranked", enchantRows({ "chest" }),
  "chest:1891 chest:928 chest:866 chest:847 chest:1892 chest:908 chest:850 chest:254 chest:242 chest:41 " ..
  "chest:8220 chest:63 chest:44")
T.eq("enchants: head arcanums, utility last", enchantRows({ "head" }),
  "head:1508 head:1506 head:1507 head:2543 head:1503 head:1505 head:1483")

-- filters: the Prepped filters that would hide the enchant, from its formula item in the same tagged lists the gear
-- uses (a Timbermaw or Argent Dawn formula is reputation). An enchant ID one row gives without a filter isn't hidden.
do
  local tagged = { reputation = { [22392] = true, [19444] = true, [19445] = true }, profession = {}, darkmoon = {} }
  local got = enchantRows({ "twohand" }, { tagged = tagged, twoHandFirst = true })
  local want = "main hand:2646[reputation] main hand:8215 main hand:2564[reputation] main hand:2563 main hand:2618 "
  T.eq("enchants: rep formulas tagged", got:sub(1, #want), want)
end
-- A ring enchant goes on your own ring only: it needs Enchanting, so the profession filter hides it.
do
  local ring = { enchant = 9001, name = "Enchant Ring - Test", slot = "finger" }
  local rows = X.enchants({ slots = { { key = "finger" } }, rows = { ring },
    rank = function() return { list = { { row = ring } } } end, tagged = {} })
  T.eq("enchants: ring needs Enchanting", rows[1] and table.concat(rows[1].filters or {}, ","), "profession")
end

-- An enchant whose recipe needs Nexus Crystal (data/Nexus.lua, by recipe spell) is tagged "nexus": Prepped's
-- "Exclude Nexus Crystal enchants" filter hides it. It stays in its place: it's BiS, the tag only says what hides it.
do
  local got = enchantRows({ "hands" }, { nexus = ens.Nexus.needs, tagged = {} })
  local want = "hands:2564[nexus] hands:2563[nexus] hands:8206 "
  T.eq("enchants: Nexus gloves tagged", got:sub(1, #want), want)
  -- Strength +15 (enchant 2563) on a weapon is a recipe without Nexus Crystal; Grand Crusader needs it.
  local mh = enchantRows({ "weapon" }, { nexus = ens.Nexus.needs, tagged = {} })
  T.eq("enchants: weapon Strength untagged", mh:sub(1, 30), "main hand:2564 main hand:2563 ")
  T.eq("enchants: Grand Crusader tagged", mh:find("main hand:7940[nexus]", 1, true) ~= nil, true)
end

-- The whole-set race (prepped-sim #40): the weights-only BiS and the sim's best set per case, in prepped-sim's set
-- positions (search.Set), so both can be raced whole.
do
  local P = X.positions({ [1] = { id = 101 }, [11] = { id = 301 }, [12] = { id = 302 }, [13] = 401, [16] = { id = 501 },
    [18] = { id = 601 } })
  T.eq("positions: head", P.head, 101)
  T.eq("positions: rings", P["finger 1"] .. "," .. P["finger 2"], "301,302")
  T.eq("positions: a plain ID (a sim best set)", P["trinket 1"], 401)
  T.eq("positions: main hand", P["main hand"], 501)
  T.eq("positions: an empty slot stays out", P["off hand"], nil)
  T.eq("positions: ranged", P.ranged, 601)

  local F = X.filtersFor({ juju = true, pvp = false, onyxia = true, reputation = true }, "darkmoon+profession+pvp")
  T.eq("filtersFor: the key's filters ticked", F.darkmoon and F.profession and F.pvp, true)
  T.eq("filtersFor: other gear filters unticked", F.onyxia or F.reputation, false)
  T.eq("filtersFor: a consumable filter kept", F.juju, true)
  local R = X.filtersFor({}, "barrow+darkmoon+hyjal+onyxia+profession+pvp")
  T.eq("filtersFor: raids ticked", R.barrow and R.hyjal and R.onyxia, true)

  local run = { cases = {
    { filters = { "darkmoon+profession+pvp", "profession+pvp" }, best = { [1] = 1 } },
    { filters = { "pvp" }, best = { [1] = 2 } },
    { filters = { "barrow+darkmoon+hyjal+onyxia+profession+pvp", "barrow+hyjal+onyxia+profession+pvp" }, best = { [1] = 3 } },
  } }
  local C = X.setraceCases(run)
  T.eq("setraceCases: two", #C, 2)
  T.eq("setraceCases: the reference first", C[1].name .. " " .. C[1].key .. " " .. C[1].best[1], "reference darkmoon+profession+pvp 1")
  T.eq("setraceCases: the raid case", C[2].name .. " " .. C[2].key .. " " .. C[2].best[1], "raid barrow+darkmoon+hyjal+onyxia+profession+pvp 3")
  T.eq("setraceCases: no raid case in older data", #X.setraceCases({ cases = { run.cases[1] } }), 1)
end

T.done()
