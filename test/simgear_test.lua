local T = dofile("test/lib.lua")
local ns = T.load({}, "SimGear.lua")
local S = ns.SimGear

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-- The real installed Druid data normalizes into Prepped's shape.
local global = T.simgearGlobal("Druid")
print("source: " .. (T.DATA == "backup" and "PreppedBackup_Druid/Data.lua (snapshot)" or (T.SIMGEAR_DIR .. "/SimGearForever_Druid")))
local data, why = S.load(global, "DRUID")
T.eq("loads", why, nil)
local items = count(data and data.items)
print("druid items: " .. items)
T.eq("thousands of items, not a stub", items > 1000, true)
T.eq("cat weight sets", data and type(data.specs.FERAL_CAT), "table")
T.eq("bear weight sets", data and type(data.specs.FERAL_BEAR), "table")
T.eq("generated date is a date", data and tostring(data.generated):match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil, true)

-- Anything not shaped like SimGear's data -> nil and a reason (caller falls back to the backup copy).
local function good()
  return { DRUID = {
    items = { items = { [1] = { stats = {}, slot = "INVTYPE_HEAD" } }, meta = {} },
    weights = { sets = { FERAL_CAT = { { weights = { Agility = 2 }, source = { kind = "sim" } } } },
                meta = { generated = "2026-11-05" } },
  } }
end
T.eq("small good fixture loads", select(2, S.load(good(), "DRUID")), nil)
local cases = {
  { "SimGear not installed", function() return nil end },
  { "class not loaded", function(g) g.DRUID = nil return g end },
  { "weights without sets", function(g) g.DRUID.weights = { FERAL_CAT = {} } return g end },
  { "items not under .items", function(g) g.DRUID.items = { [1] = {} } return g end },
  { "weight set without source", function(g) g.DRUID.weights.sets.FERAL_CAT[1].source = nil return g end },
  { "weight set without weights", function(g) g.DRUID.weights.sets.FERAL_CAT[1].weights = nil return g end },
}
for _, c in ipairs(cases) do
  local d, reason = S.load(c[2](good()), "DRUID")
  T.eq(c[1] .. " -> nil", d, nil)
  T.eq(c[1] .. " -> has a reason", type(reason), "string")
end

-- Weapon speeds and the dagger flag (SimGear 0.19: its extras, not its item records) come through as read.
local wg = good()
wg.DRUID.extras = { speeds = { [1] = 2.6 }, daggers = { [1] = true } }
local wd = S.load(wg, "DRUID")
T.eq("speeds from the extras", wd and wd.speeds and wd.speeds[1], 2.6)
T.eq("daggers from the extras", wd and wd.daggers and wd.daggers[1], true)
T.eq("no extras -> no speeds", S.load(good(), "DRUID").speeds, nil)

-- Every installed class loads, not just Druid.
for _, cls in ipairs({ "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }) do
  local key = cls:upper()
  local d, reason = S.load(T.simgearGlobal(cls), key)
  local n = count(d and d.items)
  print(string.format("  %-8s items %5d  specs %d  %s", cls, n, count(d and d.specs), reason or ""))
  T.eq(cls .. " loads", reason, nil)
  T.eq(cls .. " has thousands of items", n > 1000, true)
  -- Every class's data (and the backup, from the same) carries weapon speeds: a weapon-using class without
  -- them would score no speed at all. Paladins can't use daggers, so theirs is empty.
  T.eq(cls .. " has weapon speeds", count(d and d.speeds) > 100, true)
  T.eq(cls .. " daggers", count(d and d.daggers) > 0, key ~= "PALADIN")
end

-- SimGear's item sets in Bis's shape for one weight set: each bonus worth its simmed value where
-- SimGear sims it (a proc no stat covers), else its stats' value; bonuses worth nothing left out.
local function value(stats) local v = 0 for k, n in pairs(stats) do v = v + ({ AttackPower = 0.5, SpellPower = 0.1 })[k] * n end return v end
local bySet = {
  [184] = { name = "Shadowcraft Armor", items = { 16713, 16711 }, bonuses = {
    { n = 2, stats = { AttackPower = 40 } }, { n = 4, stats = {}, unscored = true }, { n = 6, stats = {}, unscored = true } } },
  [144] = { name = "Ironfeather Armor", items = { 15066, 15067 }, bonuses = { { n = 2, stats = { SpellPower = 20 } } } },
  [65] = { name = "Spider's Kiss", items = { 13218, 13183 }, bonuses = { { n = 2, stats = {}, unscored = true } } },
}
local sims = { [184] = { [4] = { v = 9.264, se = 0.27 } } }
local sets = S.setBonuses(bySet, sims, value)
T.eq("items as a lookup", sets[184] and sets[184].items[16711], true)
T.eq("name", sets[184] and sets[184].name, "Shadowcraft Armor")
T.eq("stat bonus and simmed proc", sets[184] and #sets[184].bonuses, 2)
T.eq("stat bonus points", sets[184] and sets[184].bonuses[1].points, 20)
T.eq("simmed bonus points", sets[184] and sets[184].bonuses[2].count, 4)
T.near("simmed value", sets[184] and sets[184].bonuses[2].points, 9.264)
T.near("another set's stats", sets[144] and sets[144].bonuses[1].points, 2)
T.eq("nothing scorable -> no set", sets[65], nil)
T.eq("no sims for the spec", S.setBonuses(bySet, nil, value)[184] and #S.setBonuses(bySet, nil, value)[184].bonuses, 1)
-- The sims for a weight set: the level and spec it was simmed on, as SimGear attaches them.
local raw = { [60] = { meta = {}, FERAL_CAT = sims } }
T.eq("sims for a sim set", S.setSims(raw, { spec = "FERAL_CAT", source = { kind = "sim", maxLevel = 60 } }, "FERAL_CAT"), sims)
T.eq("by the list's spec key", S.setSims(raw, { source = { kind = "sim", maxLevel = 60 } }, "FERAL_CAT"), sims)
T.eq("none for another level", S.setSims(raw, { source = { kind = "sim", maxLevel = 40 } }, "FERAL_CAT"), nil)
T.eq("none for a non-sim set", S.setSims(raw, { source = { kind = "guide", maxLevel = 60 } }, "FERAL_CAT"), nil)

-- Crafts the reputation filter covers: made from a recipe that needs a reputation (SimGear's reps,
-- or Prepped's reputation list) and binding on pickup (not in SimGear's tradable list).
local craftItems = {
  [1] = { name = "BoP rep craft", sources = { { type = "crafted", recipe = 101 } } },
  [2] = { name = "BoE rep craft", sources = { { type = "crafted", recipe = 102 } } },
  [3] = { name = "BoP craft, recipe from a trainer", sources = { { type = "crafted", recipe = 103 } } },
  [4] = { name = "BoP craft, recipe on Prepped's list", sources = { { type = "crafted", recipe = 104 } } },
  [5] = { name = "Drop", sources = { { type = "drop" } } },
}
local tagged = S.repCrafts(craftItems, { [101] = { 576, 5 }, [102] = { 576, 5 } }, { 2 }, { [104] = 59 })
T.eq("BoP rep craft tagged", tagged[1], 576)
T.eq("BoE rep craft not tagged", tagged[2], nil)
T.eq("trainer recipe not tagged", tagged[3], nil)
T.eq("recipe on Prepped's list", tagged[4], 59)
T.eq("drops not tagged", tagged[5], nil)
T.eq("loads reps and tradable", type(data.reps) == "table" and type(data.tradable) == "table", true)

-- SimGear's reputation items (its reps and factions): each tagged for the reputation filter, given
-- a source naming the faction and standing (BiS drops items with none), and the other side's
-- factions marked so they're never targets.
local reps = { [272059] = { 2798, 4 }, [272200] = { 2799, 5 }, [16000] = { 576, 7 } }
local factions = { [2798] = { name = "Darkspear Raiders", side = "Horde" }, [2799] = { name = "Theramore Expeditionary Force", side = "Alliance" },
  [576] = { name = "Timbermaw Hold" } }
local r = S.repItems(reps, factions, "Alliance")
T.eq("tagged with its faction", r.tagged[272059], 2798)
T.eq("neutral faction tagged", r.tagged[16000], 576)
T.eq("source names faction and standing", r.sources[272200] and r.sources[272200].text, "Theramore Expeditionary Force, Honored")
T.eq("source kind", r.sources[272200] and r.sources[272200].kind, "reputation")
T.eq("exalted", r.sources[16000] and r.sources[16000].text, "Timbermaw Hold, Exalted")
T.eq("other side's faction never a target", r.wrongSide[272059], true)
T.eq("own side's faction allowed", r.wrongSide[272200], nil)
T.eq("neutral faction allowed", r.wrongSide[16000], nil)
T.eq("no side known: nothing ruled out", S.repItems(reps, factions, nil).wrongSide[272059], nil)

-- Items only the other side can get: every source is marked for the other faction (a Horde quest).
local sided = {
  [12544] = { name = "Thrall's Resolve", sources = { { type = "quest", faction = "Horde" } } },
  [2] = { name = "Both sides' quests", sources = { { type = "quest", faction = "Horde" }, { type = "quest", faction = "Alliance" } } },
  [3] = { name = "Horde quest or a drop", sources = { { type = "quest", faction = "Horde" }, { type = "drop" } } },
  [4] = { name = "Alliance quest", sources = { { type = "quest", faction = "Alliance" } } },
  [5] = { name = "No sources", sources = {} },
}
local other = S.otherSide(sided, "Alliance")
T.eq("Horde-only item ruled out", other[12544], true)
T.eq("either side's quest kept", other[2], nil)
T.eq("unsided source kept", other[3], nil)
T.eq("own side kept", other[4], nil)
T.eq("no sources: not this rule's call", other[5], nil)
T.eq("no side known: nothing", S.otherSide(sided, nil)[12544], nil)

-- A weight set's item effects as SimGear's Data.attachItemEffects layers them: the set's own, then the
-- effects simmed at its level for its spec, with each one's kind ("on hit": main hand only, Score.effectOf).
local raw = { spec = "FURY_DW", source = { kind = "sim", maxLevel = 60 }, effects = { [1] = 10 }, effectKinds = { [1] = "on use" } }
local sims = { [60] = { FURY_DW = { [1] = { v = 99, kind = "on hit" }, [2] = { v = 30, kind = "on hit" }, [3] = { v = 5 } },
  FURY = { [4] = { v = 7, kind = "equip" } } }, [50] = { FURY_DW = { [5] = { v = 1, kind = "equip" } } } }
local fx, kinds = S.effectsFor(raw, sims, "FURY")
T.eq("set's own effect kept", fx[1], 10)
T.eq("set's own kind kept", kinds[1], "on use")
T.eq("simmed effect added", fx[2], 30)
T.eq("simmed effect's kind", kinds[2], "on hit")
T.eq("simmed effect with no kind", fx[3] == 5 and kinds[3] == nil, true)
T.eq("set.spec names the sims, not the key", fx[4], nil)
T.eq("other levels left out", fx[5], nil)
T.eq("raw set untouched", raw.effects[2] == nil and raw.effectKinds[2] == nil, true)
local fx2, kinds2 = S.effectsFor({ source = { kind = "imported" } }, sims, "FURY_DW")
T.eq("not a sim set: no simmed effects", next(fx2) == nil and next(kinds2) == nil, true)

-- PvP rank gear names its side only in the vendor's zone ("Horde PVP Barracks").
local pvp = S.otherSide({
  [16550] = { name = "Warlord's Dragonhide Helmet", sources = { { type = "vendor", zone = "Horde PVP Barracks" } } },
  [16451] = { name = "Field Marshal's Dragonhide Helmet", sources = { { type = "vendor", zone = "Alliance PVP Barracks" } } },
}, "Alliance")
T.eq("Horde barracks vendor ruled out", pvp[16550], true)
T.eq("Alliance barracks vendor kept", pvp[16451], nil)

-- Reputation rewards Prepped's own list (data/Lists.lua) tags and SimGear's reps don't cover: Alterac Valley's and
-- Arathi Basin's factions name their side (SimGear.FACTION_SIDES). The bear's first sim run wore both insignias
-- (2026-12-07): only one side can earn each. Warsong Gulch's tags aren't trusted (the list tags both sides' rewards
-- Warsong Outriders); SimGear's reps decide an item they cover.
local listed = { [17904] = 730, [17909] = 729, [20052] = 509, [20169] = 510, [19538] = 889, [18169] = 529,
  [20073] = 509, [20068] = 510, [19325] = 730, [19084] = 730, [20310] = 67 }
local avVendors = {
  { type = "vendor", id = 13216 }, { type = "vendor", id = 13217 }, { type = "vendor", id = 13218 }, { type = "vendor", id = 13219 },
}
local listedItems = {
  [19325] = { name = "Don Julio's Band", sources = avVendors },
  [19084] = { name = "Stormpike Soldier's Cloak", sources = { { type = "vendor", id = 13216 }, { type = "vendor", id = 13217 } } },
}
local listOther = S.listedOtherSide(listed, { [20169] = { 510, 5 } }, listedItems, "Alliance")
T.eq("Frostwolf Insignia: Horde only", listOther[17909], true)
T.eq("Stormpike Insignia: kept for Alliance", listOther[17904], nil)
T.eq("Highlander's: kept for Alliance", listOther[20052], nil)
T.eq("an item SimGear's reps cover: theirs to decide", listOther[20169], nil)
T.eq("Warsong Gulch's tag: not trusted", listOther[19538], nil)
T.eq("Argent Dawn: either side", listOther[18169], nil)
-- Issue #76: Arathi Basin's sides held only in a copy of this function that never ran.
T.eq("a Defilers item SimGear's reps miss: Horde only", listOther[20068], true)
T.eq("the Horde faction's own item: Horde only", listOther[20310], true)
local hordeOther = S.listedOtherSide(listed, {}, listedItems, "Horde")
T.eq("for Horde, Stormpike is the other side", hordeOther[17904], true)
T.eq("for Horde, a League of Arathor item is the other side", hordeOther[20073], true)
-- Issue #80: cMaNGOS tags each item with one faction, so the rewards both Alterac Valley quartermasters sell read as
-- Stormpike's. A vendor of the player's own side (SimGear.VENDOR_SIDES) keeps them.
T.eq("Don Julio's Band: Horde's quartermasters sell it too", hordeOther[19325], nil)
T.eq("Don Julio's Band: kept for Alliance", listOther[19325], nil)
T.eq("a reward only Stormpike's quartermasters sell: still Alliance only", hordeOther[19084], true)
T.eq("no side known: nothing", next(S.listedOtherSide(listed, {}, listedItems, nil)), nil)

-- The same on the real data: Prepped's list against SimGear's Druid items and reps.
local lists = T.load({}, "data/Lists.lua").Lists.reputation
local realHorde = S.listedOtherSide(lists, data.reps, data.items, "Horde")
local realAlliance = S.listedOtherSide(lists, data.reps, data.items, "Alliance")
T.eq("real data: Don Julio's Band kept for Horde", data.items[19325] ~= nil and realHorde[19325], nil)
T.eq("real data: The Unstoppable Force kept for Horde", data.items[19323] ~= nil and realHorde[19323], nil)
T.eq("real data: Stormpike Insignia still Alliance only", realHorde[17904], true)
T.eq("real data: Frostwolf Insignia still Horde only", realAlliance[17909], true)
T.eq("real data: Don Julio's Band kept for Alliance", realAlliance[19325], nil)

-- Crafts that bind on pickup, for the profession filter: crafted and not in SimGear's tradable list.
-- Forever's own crafts (Legionite Glaive, 250619) are missing from Prepped's cMaNGOS list.
local bop = S.bopCrafts({
  [250619] = { name = "Legionite Glaive", sources = { { type = "crafted", recipe = 251471 } } },
  [252484] = { name = "Timbermaw Tunic", sources = { { type = "crafted", recipe = 252893 } } },
  [13340] = { name = "Cape of the Black Baron", sources = { { type = "drop" } } },
}, { 252484 })
T.eq("BoP craft tagged", bop[250619], true)
T.eq("tradable craft not tagged", bop[252484], nil)
T.eq("drop not tagged", bop[13340], nil)

-- World boss loot (a raid group's kill, not Pre-raid gear): items whose every source is a drop
-- from one of the bosses named.
local bosses = { [14889] = "Emeriss", [12397] = "Lord Kazzak" }
local wb = S.dropsOnlyFrom({
  [20624] = { name = "Ring of the Unliving", sources = { { type = "drop", id = 14889 } } },
  [2] = { name = "Kazzak or a quest", sources = { { type = "drop", id = 12397 }, { type = "quest", id = 99 } } },
  [3] = { name = "Dungeon drop", sources = { { type = "drop", id = 10440 } } },
  [4] = { name = "No sources", sources = {} },
}, bosses)
T.eq("world boss only", wb[20624], "Emeriss")
T.eq("another way to get it", wb[2], nil)
T.eq("other drops kept", wb[3], nil)
T.eq("no sources: not this rule's call", wb[4], nil)

-- Quests SimGear found only in cMaNGOS, not in Forever's client: their rewards aren't on Forever
-- when no other source gives them.
local q = S.cmangosQuestOnly({
  [22066] = { name = "Sorcerer's Gloves", sources = { { type = "quest", origin = "cmangos" }, { type = "quest", origin = "cmangos" } } },
  [2] = { name = "Client quest", sources = { { type = "quest", origin = "client" } } },
  [3] = { name = "cMaNGOS quest or a drop", sources = { { type = "quest", origin = "cmangos" }, { type = "drop", origin = "cmangos" } } },
  [4] = { name = "No sources", sources = {} },
})
T.eq("cMaNGOS-only quest reward", q[22066], true)
T.eq("Forever's client quest kept", q[2], nil)
T.eq("another source kept", q[3], nil)
T.eq("no sources: not this rule's call", q[4], nil)

-- Rewards of given quests only (the classic tier 0.5 quests Forever replaced): gone when no other source gives them.
local only = S.questsOnly({
  [21994] = { name = "Belt of Heroism", sources = { { type = "quest", id = 8937 }, { type = "quest", id = 8944 } } },
  [226864] = { name = "Belt of Heroism", sources = { { type = "quest", id = 84170 }, { type = "quest", id = 84178 } } },
  [3] = { name = "Classic quest or a drop", sources = { { type = "quest", id = 8937 }, { type = "drop", id = 8937 } } },
  [4] = { name = "No sources", sources = {} },
}, { [8937] = true, [8944] = true })
T.eq("classic quest reward", only[21994], true)
T.eq("Forever's quest reward kept", only[226864], nil)
T.eq("another source kept", only[3], nil)
T.eq("no sources: not this rule's call", only[4], nil)

-- Raid loot: items whose every source is in a raid (Onyxia's Eskhandar's Collar) aren't Pre-raid gear.
local raid = S.raidOnly({
  [18205] = { name = "Eskhandar's Collar", sources = { { type = "boss", id = 10184, instance = "raid" } } },
  [2] = { name = "Raid or dungeon", sources = { { type = "boss", instance = "raid" }, { type = "boss", instance = "dungeon" } } },
  [3] = { name = "Dungeon boss", sources = { { type = "boss", instance = "dungeon" } } },
  [4] = { name = "No sources", sources = {} },
  [5] = { name = "Quest", sources = { { type = "quest" } } },
})
T.eq("raid only", raid[18205], true)
T.eq("also in a dungeon: kept", raid[2], nil)
T.eq("dungeon kept", raid[3], nil)
T.eq("no sources: not this rule's call", raid[4], nil)
T.eq("quest kept", raid[5], nil)

-- Raid reagents: items whose every source is a craft taking one of `reagents` ({ [item] = why }), such as Forever's
-- Malleable Essence of Nature (274030, disenchanted from raid loot), need a raid first. { [id] = the reagent's ID }.
local R = S.needsReagent({
  [279250] = { name = "Idol of Swiftness", sources = { { type = "crafted", name = "Enchanting", reagents = { { 274030, 1 }, { 20725, 2 } } } } },
  [273884] = { name = "Grovekeeper Trousers", sources = { { type = "crafted", name = "Leatherworking", reagents = { { 15407, 4 }, { 274030, 5 } } } } },
  [2] = { name = "Crafted, no raid reagent", sources = { { type = "crafted", reagents = { { 15407, 4 } } } } },
  [3] = { name = "Crafted or a drop", sources = { { type = "crafted", reagents = { { 274030, 1 } } }, { type = "drop" } } },
  [4] = { name = "No sources", sources = {} },
  [5] = { name = "Two recipes, one without", sources = { { type = "crafted", reagents = { { 274030, 1 } } }, { type = "crafted", reagents = { { 1, 1 } } } } },
}, { [274030] = "Malleable Essence of Nature" })
T.eq("crafted from the raid reagent", R[279250], 274030)
T.eq("any quantity counts", R[273884], 274030)
T.eq("crafted without it: kept", R[2], nil)
T.eq("another source: kept", R[3], nil)
T.eq("no sources: not this rule's call", R[4], nil)
T.eq("another recipe without it: kept", R[5], nil)

T.done()
