local T = dofile("test/lib.lua")
local ns = T.load({}, "SimGearShim.lua", "vendor/SimGear/Classes.lua", "vendor/SimGear/Spec.lua", "vendor/SimGear/Stats.lua", "vendor/SimGear/HitCap.lua", "vendor/SimGear/Score.lua", "Rank.lua", "Bis.lua")
local B = ns.Bis

local CAT = { weights = { Agility = 2, Strength = 2, Stamina = 0.5 }, source = { kind = "sim" } }
local function item(slot, stats, extra)
  local it = { slot = slot, stats = stats, req = 60, sources = { { type = "boss" } } }
  for k, v in pairs(extra or {}) do it[k] = v end
  return it
end

-- Each slot gets its highest-scoring item.
local items = {
  [101] = item("INVTYPE_HEAD", { Agility = 20 }),             -- 40
  [102] = item("INVTYPE_HEAD", { Agility = 10, Stamina = 30 }), -- 35
  [201] = item("INVTYPE_HAND", { Strength = 5 }),            -- 10
}
local bis = B.pick({ items = items, weightSet = CAT })
T.eq("head is the top scorer", bis[1] and bis[1].id, 101)
T.eq("head points", bis[1] and bis[1].points, 40)
T.eq("hands", bis[10] and bis[10].id, 201)
T.eq("no item -> empty slot", bis[5], nil)

-- Rings and trinkets: the two best different items fill the pair of slots.
bis = B.pick({ items = {
  [301] = item("INVTYPE_FINGER", { Agility = 10 }), -- 20
  [302] = item("INVTYPE_FINGER", { Agility = 15 }), -- 30
  [303] = item("INVTYPE_FINGER", { Agility = 5 }),  -- 10
  [401] = item("INVTYPE_TRINKET", { Strength = 8 }),
}, weightSet = CAT })
T.eq("ring 1 = best", bis[11] and bis[11].id, 302)
T.eq("ring 2 = second best", bis[12] and bis[12].id, 301)
T.eq("one trinket fills slot 13", bis[13] and bis[13].id, 401)
T.eq("no second trinket", bis[14], nil)

-- Trinket effects simmed by SimGear count on top of stats.
local CAT_FX = { weights = CAT.weights, source = CAT.source, effects = { [502] = 50 } }
bis = B.pick({ items = {
  [501] = item("INVTYPE_TRINKET", { Agility = 10 }), -- 20
  [502] = item("INVTYPE_TRINKET", {}),               -- 0 + effect 50
  [503] = item("INVTYPE_TRINKET", { Agility = 5 }),  -- 10
}, weightSet = CAT_FX })
T.eq("proc trinket first", bis[13] and bis[13].id, 502)
T.eq("its points include the effect", bis[13] and bis[13].points, 50)
T.eq("stat trinket second", bis[14] and bis[14].id, 501)

-- Filters: excluded kinds of item never become the target.
local heads = {
  [601] = item("INVTYPE_HEAD", { Agility = 30 }, { pvpRank = 10 }), -- 60, PvP rank reward
  [602] = item("INVTYPE_HEAD", { Agility = 25 }, { pvp = true }),   -- 50, PvP item
  [603] = item("INVTYPE_HEAD", { Agility = 20 }),                   -- 40, reputation (per Prepped's list)
  [604] = item("INVTYPE_HEAD", { Agility = 15 }),                   -- 30, profession BoP (per list)
  [605] = item("INVTYPE_HEAD", { Agility = 10 }),                   -- 20, Darkmoon Faire (per list)
  [606] = item("INVTYPE_HEAD", { Agility = 5 }),                    -- 10
}
local tagged = { reputation = { [603] = true }, profession = { [604] = true }, darkmoon = { [605] = true } }
local function head(filters) return B.pick({ items = heads, weightSet = CAT, filters = filters, tagged = tagged })[1].id end
T.eq("no filters -> PvP rank head", head(nil), 601)
T.eq("pvp excluded -> reputation head", head({ pvp = true }), 603)
T.eq("pvp + reputation excluded", head({ pvp = true, reputation = true }), 604)
T.eq("pvp, reputation, profession excluded", head({ pvp = true, reputation = true, profession = true }), 605)
T.eq("darkmoon excluded too", head({ pvp = true, reputation = true, profession = true, darkmoon = true }), 606)

-- Items above level 60 never count.
bis = B.pick({ items = { [701] = item("INVTYPE_NECK", { Agility = 99 }, { req = 61 }), [702] = item("INVTYPE_NECK", { Agility = 1 }) }, weightSet = CAT })
T.eq("level 61 item skipped", bis[2] and bis[2].id, 702)

-- Weapons: a two-hander against the best main hand + off hand pair.
local MELEE = { weights = { Agility = 2, TwoHandDps = 10, MainHandDps = 10, OffHandDps = 3, RangedDps = 1 }, source = { kind = "sim" } }
local function weapons(extra, dualWield)
  local list = {
    [801] = item("INVTYPE_2HWEAPON", { TwoHandDps = 20 }),   -- 200
    [802] = item("INVTYPE_WEAPON", { MainHandDps = 15 }),    -- 150 in the main hand
    [803] = item("INVTYPE_WEAPON", { MainHandDps = 12 }),    -- 120 main, 36 off hand
    [804] = item("INVTYPE_BOW", { RangedDps = 30 }),         -- not a real equip loc: ignored
    [805] = item("INVTYPE_RANGED", { RangedDps = 30 }),      -- 30
  }
  for id, it in pairs(extra) do list[id] = it end
  return B.pick({ items = list, weightSet = MELEE, dualWield = dualWield })
end
bis = weapons({ [811] = item("INVTYPE_HOLDABLE", { Agility = 30 }) }) -- 150 + 60 = 210 beats 200
T.eq("1H + held item beats 2H: main", bis[16] and bis[16].id, 802)
T.eq("1H + held item beats 2H: off", bis[17] and bis[17].id, 811)
bis = weapons({ [811] = item("INVTYPE_HOLDABLE", { Agility = 20 }) }) -- 150 + 40 = 190 loses to 200
T.eq("2H wins", bis[16] and bis[16].id, 801)
T.eq("2H leaves the off hand empty", bis[17], nil)
T.eq("ranged slot", bis[18] and bis[18].id, 805)
bis = weapons({}, false)
T.eq("no dual wield: 1H never in the off hand", bis[16] and bis[16].id, 801)
bis = weapons({}, true) -- 150 + 36 = 186 loses to 200
T.eq("dual wield pair loses to 2H", bis[16] and bis[16].id, 801)
bis = weapons({ [801] = item("INVTYPE_2HWEAPON", { TwoHandDps = 18 }) }, true) -- 180 < 186
T.eq("dual wield: main", bis[16] and bis[16].id, 802)
T.eq("dual wield: second weapon in the off hand", bis[17] and bis[17].id, 803)
T.eq("off hand valued as off hand", bis[17] and bis[17].points, 36)

-- A weapon effect simmed in the main hand ("on hit", "equip": SimGear 0.19 Score.MAIN_HAND_EFFECT) counts
-- only there: in the off hand the weapon is worth its stats alone. Other effects count in either hand.
local MELEE_FX = { weights = MELEE.weights, source = MELEE.source, effects = { [821] = 100, [822] = 100 },
  effectKinds = { [821] = "on hit", [822] = "on use" } }
bis = B.pick({ items = {
  [802] = item("INVTYPE_WEAPON", { MainHandDps = 25 }),   -- 250 main, 75 off
  [821] = item("INVTYPE_WEAPON", { MainHandDps = 10 }),   -- 100 + 100 main; off: 30 (on hit: main hand only)
  [822] = item("INVTYPE_WEAPON", { MainHandDps = 5 }),    -- 50 + 100 main; off: 15 + 100
}, weightSet = MELEE_FX, dualWield = true })
T.eq("main hand: the best one", bis[16] and bis[16].id, 802)
T.eq("off hand: the on-use weapon, not the on-hit one", bis[17] and bis[17].id, 822)
T.eq("off hand points include its on-use effect", bis[17] and bis[17].points, 115)
bis = B.pick({ items = { [821] = item("INVTYPE_WEAPON", { MainHandDps = 10 }) }, weightSet = MELEE_FX, dualWield = true })
T.eq("on-hit weapon alone: main hand, with its effect", bis[16] and bis[16].points, 200)

-- An item with no known source is never the target: Prepped couldn't say where to get it.
bis = B.pick({ items = {
  [901] = { slot = "INVTYPE_WAIST", stats = { Agility = 50 }, req = 60, sources = {} },
  [902] = item("INVTYPE_WAIST", { Agility = 5 }, { sources = { { type = "boss", name = "Lord Roccor" } } }),
}, weightSet = CAT })
T.eq("sourceless item skipped", bis[6] and bis[6].id, 902)

-- One quest chain hands out the same-named ring at each step (Bronze Dragonflight signet): only one fits.
bis = B.pick({ items = {
  [951] = item("INVTYPE_FINGER", { Agility = 24 }, { name = "Signet Ring of the Bronze Dragonflight" }),
  [952] = item("INVTYPE_FINGER", { Agility = 22 }, { name = "Signet Ring of the Bronze Dragonflight" }),
  [953] = item("INVTYPE_FINGER", { Agility = 10 }, { name = "Tarnished Elven Ring" }),
}, weightSet = CAT })
T.eq("best signet in ring 1", bis[11] and bis[11].id, 951)
T.eq("ring 2 is a different ring", bis[12] and bis[12].id, 953)

-- Unavailable items (raid-kill rewards, content Forever hasn't opened) are excluded whatever the filters say.
bis = B.pick({ items = {
  [961] = item("INVTYPE_NECK", { Agility = 40 }, { name = "Onyxia Tooth Pendant" }),
  [962] = item("INVTYPE_NECK", { Agility = 10 }),
}, weightSet = CAT, tagged = { unavailable = { [961] = "Onyxia head quest" } } })
T.eq("unavailable skipped with no filters", bis[2] and bis[2].id, 962)

-- Real data: cat and bear BiS at 60 from the installed SimGear Druid data.
local SG = T.load(ns, "SimGear.lua").SimGear
local data = assert(SG.load(T.simgearGlobal("Druid"), "DRUID"))
print("source: SimGear Druid data, generated " .. tostring(data.generated))
for _, spec in ipairs({ "FERAL_CAT", "FERAL_BEAR" }) do
  local real = B.pick({ items = data.items, weightSet = ns.Score.pickSet(data.specs[spec], 60), filters = { pvp = true } })
  local filled, sourceless = 0, 0
  for slot = 1, 18 do
    local b = real[slot]
    if b then
      filled = filled + 1
      if #b.item.sources == 0 then sourceless = sourceless + 1 end
    end
  end
  T.eq(spec .. ": every pick has a source", sourceless, 0)
  T.eq(spec .. ": rings differ by name", real[11] and real[12] and real[11].item.name ~= real[12].item.name, true)
  T.eq(spec .. ": at least 16 of slots 1-18 filled", filled >= 16, true)
end

-- Real data with Prepped's lists: filters on -> no reputation, profession or PvP item is BiS.
T.load(ns, "data/Lists.lua", "data/Excluded.lua")
print("lists: " .. ns.Lists.source)
local UNAVAILABLE = {}
for id, why in pairs(ns.Lists.raidOnly) do UNAVAILABLE[id] = why end
for id, why in pairs(ns.Excluded) do UNAVAILABLE[id] = why end
-- Season of Discovery Tailoring items in SimGear's data (recipes in the client), not in Forever (prepped-sim triage 2026-12-06).
do
  local sod = {}
  for _, id in ipairs({ 210781, 215365, 215366 }) do
    if not (ns.Excluded[id] or ""):match("^not on Forever: Season of Discovery") then sod[#sod + 1] = id end
  end
  T.eq("Season of Discovery items excluded", table.concat(sod, " "), "")
end
local TAGGED = os.getenv("NO_LISTS") and {} or { reputation = ns.Lists.reputation, profession = ns.Lists.profession, darkmoon = ns.Lists.darkmoon, unavailable = UNAVAILABLE }
for _, spec in ipairs({ "FERAL_CAT", "FERAL_BEAR" }) do
  local real = B.pick({ items = data.items, weightSet = ns.Score.pickSet(data.specs[spec], 60),
    filters = { pvp = true, reputation = true, profession = true, darkmoon = true }, tagged = TAGGED })
  local bad = {}
  for slot = 1, 18 do
    local b = real[slot]
    if b and (ns.Lists.reputation[b.id] or ns.Lists.darkmoon[b.id] or UNAVAILABLE[b.id] or ns.Lists.profession[b.id] or b.item.pvp or b.item.pvpRank) then bad[#bad + 1] = b.item.name end
  end
  T.eq(spec .. ": filtered picks", table.concat(bad, ", "), "")
end

-- Set bonuses: pieces of a set swap in where the bonuses they complete outweigh what the swaps
-- lose. opts.sets: { [setID] = { items = {[id] = true}, bonuses = { {count, points} } } }.
local SET = { [7] = { items = { [602] = true, [604] = true, [606] = true }, bonuses = { { count = 2, points = 15 }, { count = 3, points = 100 } } } }
local setItems = {
  [601] = item("INVTYPE_HEAD", { Agility = 30 }),  -- 60
  [602] = item("INVTYPE_HEAD", { Agility = 25 }),  -- 50, set: loses 10
  [603] = item("INVTYPE_HAND", { Agility = 20 }),  -- 40
  [604] = item("INVTYPE_HAND", { Agility = 12 }),  -- 24, set: loses 16
  [605] = item("INVTYPE_FEET", { Agility = 20 }),  -- 40
  [606] = item("INVTYPE_FEET", { Agility = 15 }),  -- 30, set: loses 10
}
-- 2 pieces: +15 for a loss of 20, not worth it; 3 pieces: +100 for a loss of 36, worth it.
bis = B.pick({ items = setItems, weightSet = CAT, sets = SET })
T.eq("set head", bis[1] and bis[1].id, 602)
T.eq("set hands", bis[10] and bis[10].id, 604)
T.eq("set feet", bis[8] and bis[8].id, 606)
T.eq("bonus reported", bis.sets and bis.sets[7] and bis.sets[7].points, 115)
T.eq("pieces reported", bis.sets and bis.sets[7] and bis.sets[7].count, 3)
-- Only the 2-piece bonus on offer: the swaps cost more than it gives, so nothing changes.
bis = B.pick({ items = setItems, weightSet = CAT, sets = { [7] = { items = SET[7].items, bonuses = { { count = 2, points = 15 } } } } })
T.eq("no swap when it doesn't pay", bis[1] and bis[1].id, 601)
T.eq("no set bonus", bis.sets and bis.sets[7] and bis.sets[7].points or 0, 0)

-- Two sets wanting the same slot: the better combination wins, and each set reports the pieces it
-- ends up with, whichever set is looked at first (set IDs swapped below).
local overlap = {
  [701] = item("INVTYPE_HEAD", { Agility = 30 }), [702] = item("INVTYPE_HEAD", { Agility = 29 }),  -- 702: set A
  [703] = item("INVTYPE_CHEST", { Agility = 30 }), [704] = item("INVTYPE_CHEST", { Agility = 29 }), -- 704: set A
  [705] = item("INVTYPE_CHEST", { Agility = 29 }),                                                  -- 705: set B
  [706] = item("INVTYPE_LEGS", { Agility = 30 }), [707] = item("INVTYPE_LEGS", { Agility = 29 }),   -- 707: set B
}
local A = { items = { [702] = true, [704] = true }, bonuses = { { count = 2, points = 20 } } }
local Bset = { items = { [705] = true, [707] = true }, bonuses = { { count = 2, points = 50 } } }
for _, ids in ipairs({ { 1, 2 }, { 2, 1 } }) do
  local a, b = ids[1], ids[2]
  bis = B.pick({ items = overlap, weightSet = CAT, sets = { [a] = A, [b] = Bset } })
  local tag = " (A=" .. a .. ")"
  T.eq("chest goes to the better set" .. tag, bis[5] and bis[5].id, 705)
  T.eq("its other piece" .. tag, bis[7] and bis[7].id, 707)
  T.eq("head keeps the better item" .. tag, bis[1] and bis[1].id, 701)
  T.eq("better set's bonus" .. tag, bis.sets[b] and bis.sets[b].points, 50)
  T.eq("other set has no bonus" .. tag, bis.sets[a] and bis.sets[a].points or 0, 0)
end

-- Unique-equipped groups ("Unique-Equipped: Undermine Trinkets (1)"): a pair of slots takes at most
-- one item of a group, so the second-best of the group gives way to the next item outside it.
-- opts.unique: { [id] = group name }.
local trinkets = {
  [801] = item("INVTYPE_TRINKET", { Agility = 30 }), [802] = item("INVTYPE_TRINKET", { Agility = 29 }), -- both Undermine
  [803] = item("INVTYPE_TRINKET", { Agility = 10 }),
}
bis = B.pick({ items = trinkets, weightSet = CAT })
T.eq("without the rule both go in", (bis[13] and bis[13].id or 0) + (bis[14] and bis[14].id or 0), 801 + 802)
bis = B.pick({ items = trinkets, weightSet = CAT, unique = { [801] = "Undermine Trinkets", [802] = "Undermine Trinkets" } })
T.eq("best of the group", bis[13] and bis[13].id, 801)
T.eq("next item outside it", bis[14] and bis[14].id, 803)
-- The Watchers signets (issue #83), with the groups Prepped ships (data/UniqueEquipped.lua): a spec whose top two
-- rings are Warden's and Watcher's gets Warden's plus the best ring outside the group.
do
  local U = T.load({}, "data/UniqueEquipped.lua").UniqueEquipped
  local rings = {
    [275981] = item("INVTYPE_FINGER", { Agility = 20 }, { name = "Warden's Signet of Ferocity" }),
    [275976] = item("INVTYPE_FINGER", { Agility = 18 }, { name = "Watcher's Signet of Ferocity" }),
    [18821] = item("INVTYPE_FINGER", { Agility = 10 }, { name = "Quick Strike Ring" }),
  }
  bis = B.pick({ items = rings, weightSet = CAT, unique = U })
  T.eq("Warden's Signet", bis[11] and bis[11].id, 275981)
  T.eq("not Watcher's beside it", bis[12] and bis[12].id, 18821)
end

-- Your picks (opts.locked = { [inv] = id }): a slot you pin takes that item whatever its score or the
-- filters, and is marked locked. The pair's other slot takes the best other item; the set pass never
-- swaps a pinned slot, and pinned set pieces count toward their set's bonus.
local pinItems = {
  [901] = item("INVTYPE_LEGS", { Agility = 30 }),                  -- 60, the auto pick
  [902] = item("INVTYPE_LEGS", { Agility = 20 }, { pvpRank = 10 }), -- 40, filtered out
  [903] = item("INVTYPE_HAND", { Agility = 25 }),                  -- 50
  [904] = item("INVTYPE_HAND", { Agility = 10 }),                  -- 20, set piece
  [905] = item("INVTYPE_LEGS", { Agility = 10 }),                  -- 20, set piece
  [911] = item("INVTYPE_FINGER", { Agility = 15 }),                -- 30
  [912] = item("INVTYPE_FINGER", { Agility = 10 }),                -- 20
  [913] = item("INVTYPE_FINGER", { Agility = 5 }),                 -- 10
}
bis = B.pick({ items = pinItems, weightSet = CAT, filters = { pvp = true }, locked = { [7] = 902 } })
T.eq("pinned legs win over the auto pick", bis[7] and bis[7].id, 902)
T.eq("pinned even when filtered", bis[7] and bis[7].points, 40)
T.eq("pinned is marked", bis[7] and bis[7].locked, true)
T.eq("other slots unchanged", bis[10] and bis[10].id, 903)
T.eq("unpinned not marked", bis[10] and bis[10].locked, nil)
bis = B.pick({ items = pinItems, weightSet = CAT, locked = { [11] = 913 } })
T.eq("pinned ring stays in its slot", bis[11] and bis[11].id, 913)
T.eq("other ring = best other", bis[12] and bis[12].id, 911)
bis = B.pick({ items = pinItems, weightSet = CAT, locked = { [12] = 911 } })
T.eq("pinning the best ring in slot 12", bis[12] and bis[12].id, 911)
T.eq("slot 11 takes the next", bis[11] and bis[11].id, 912)
-- An unknown or wrong-slot item is ignored rather than breaking the slot.
bis = B.pick({ items = pinItems, weightSet = CAT, locked = { [7] = 903, [1] = 99999 } })
T.eq("wrong-slot pin ignored", bis[7] and bis[7].id, 901)
-- Sets: the 2-piece bonus (+15) doesn't pay for the auto picks, but pinned pieces still earn it,
-- and the set pass doesn't swap a pinned slot away.
local pinSet = { [9] = { items = { [904] = true, [905] = true }, bonuses = { { count = 2, points = 15 } } } }
bis = B.pick({ items = pinItems, weightSet = CAT, sets = pinSet })
T.eq("unpinned: no set", bis.sets[9] and bis.sets[9].points or 0, 0)
bis = B.pick({ items = pinItems, weightSet = CAT, sets = pinSet, locked = { [7] = 905, [10] = 904 } })
T.eq("pinned set pieces earn the bonus", bis.sets[9] and bis.sets[9].points, 15)
local swapSet = { [9] = { items = { [904] = true, [905] = true }, bonuses = { { count = 2, points = 500 } } } }
bis = B.pick({ items = pinItems, weightSet = CAT, sets = swapSet, locked = { [7] = 901 } })
T.eq("set pass leaves a pinned slot", bis[7] and bis[7].id, 901)
T.eq("so no half-set swap in hands", bis[10] and bis[10].id, 903)
bis = B.pick({ items = pinItems, weightSet = CAT, sets = swapSet, locked = { [11] = 913 } })
T.eq("a pin elsewhere: set pass still swaps legs", bis[7] and bis[7].id, 905)
T.eq("and hands", bis[10] and bis[10].id, 904)

-- Weapons: a pinned two-hander empties the off hand; a pinned main hand keeps the best off hand.
local pinWeapons = {
  [921] = item("INVTYPE_2HWEAPON", { Agility = 50 }),       -- 100
  [922] = item("INVTYPE_WEAPONMAINHAND", { Agility = 20 }), -- 40
  [923] = item("INVTYPE_HOLDABLE", { Agility = 10 }),       -- 20
  [924] = item("INVTYPE_HOLDABLE", { Agility = 5 }),        -- 10
}
bis = B.pick({ items = pinWeapons, weightSet = CAT, locked = { [16] = 922 } })
T.eq("pinned main hand", bis[16] and bis[16].id, 922)
T.eq("best off hand beside it", bis[17] and bis[17].id, 923)
bis = B.pick({ items = pinWeapons, weightSet = CAT, locked = { [17] = 924 } })
T.eq("pinned off hand", bis[17] and bis[17].id, 924)
T.eq("best main hand beside it", bis[16] and bis[16].id, 922)
bis = B.pick({ items = pinWeapons, weightSet = CAT, locked = { [16] = 921, [17] = 923 } })
T.eq("pinned two-hander", bis[16] and bis[16].id, 921)
T.eq("two-hander drops the off hand pin", bis[17], nil)

-- The choices for one slot, best first, for the pick menu: obtainable under the filters.
local list = B.candidates({ items = pinItems, weightSet = CAT, filters = { pvp = true } }, 7)
T.eq("candidates best first", list[1] and list[1].id, 901)
T.eq("filtered item not offered", #list, 2)
-- The pick menu also lists what the filters hide (you may want it anyway), named by the filter that hides
-- it; items not in the game (tagged unavailable) stay out.
local hidden = {}
for id, it in pairs(pinItems) do hidden[id] = it end
hidden[906] = item("INVTYPE_LEGS", { Agility = 15 }) -- 30, reputation
hidden[907] = item("INVTYPE_LEGS", { Agility = 40 }) -- 80, not in the game
local tagged = { reputation = { [906] = true }, unavailable = { [907] = true } }
list = B.candidates({ items = hidden, weightSet = CAT, filters = { pvp = true, reputation = true }, tagged = tagged, showFiltered = true }, 7)
local function line(l) local o = {} for _, c in ipairs(l) do o[#o + 1] = c.id .. (c.filtered and (":" .. c.filtered) or "") end return table.concat(o, ",") end
T.eq("filtered items listed, named by filter", line(list), "901,902:pvp,906:reputation,905")
list = B.candidates({ items = hidden, weightSet = CAT, filters = { pvp = true, reputation = true }, tagged = tagged }, 7)
T.eq("without showFiltered: still hidden", line(list), "901,905")
bis = B.pick({ items = hidden, weightSet = CAT, filters = { pvp = true, reputation = true }, tagged = tagged, locked = { [7] = 906 } })
T.eq("a filtered item can be your pick", bis[7] and bis[7].id, 906)
list = B.candidates({ items = pinWeapons, weightSet = CAT }, 16)
T.eq("main hand offers two-handers too", list[1] and list[1].id, 921)
T.eq("and main hands", #list, 2)
list = B.candidates({ items = pinWeapons, weightSet = CAT }, 17)
T.eq("off hand offers off hands", list[1] and list[1].id, 923)

-- opts.score(id, item, offHand): points from somewhere else (sim rankings, for Equip best and the pick menu)
-- in place of the weights; the off hand is scored as an off hand. Equal scores keep what you wear (prefer).
local scored = {
  [951] = item("INVTYPE_HEAD", { Agility = 30 }), -- best by weights
  [952] = item("INVTYPE_HEAD", { Agility = 10 }),
  [953] = item("INVTYPE_HEAD", { Agility = 5 }),
  [961] = item("INVTYPE_2HWEAPON", {}),
  [962] = item("INVTYPE_WEAPON", {}),
  [963] = item("INVTYPE_HOLDABLE", {}),
}
local S = { [951] = 590, [952] = 600, [953] = 600, [961] = 1190, [962] = 600, [963] = 595 }
local offScore = { [963] = 595 }
local function score(id, _, offHand) return offHand and (offScore[id] or 0) or S[id] end
bis = B.pick({ items = scored, weightSet = CAT, score = score, prefer = { [953] = true } })
T.eq("score decides, not weights", bis[1] and bis[1].id, 953)
T.eq("score is the points", bis[1] and bis[1].points, 600)
T.eq("pair beats the two-hander on score", bis[16] and bis[16].id, 962)
T.eq("off hand scored as an off hand", bis[17] and bis[17].points, 595)
list = B.candidates({ items = scored, weightSet = CAT, score = score }, 1)
T.eq("candidates by score: weights' best last", list[3] and list[3].id, 951)

-- Why the filters hide an item (for the sim's best set when no filter case fits): the filter's name, or nil.
T.eq("hiddenBy pvp", B.hiddenBy(1, { pvp = true }, { pvp = true }), "pvp")
T.eq("hiddenBy reputation", B.hiddenBy(2, {}, { reputation = true }, { reputation = { [2] = true } }), "reputation")
T.eq("hiddenBy none", B.hiddenBy(2, {}, { reputation = false }, { reputation = { [2] = true } }), nil)
-- Raid loot (owner 2026-12-10): the other way round, its raid's filter ticked counts it; unticked, it's hidden by that
-- raid's name, like a filtered item. Not in the game at all still wins.
T.eq("hiddenBy raid unticked", B.hiddenBy(3, { raid = "hyjal" }, { pvp = true }), "hyjal")
T.eq("hiddenBy raid, no filters at all", B.hiddenBy(3, { raid = "onyxia" }, nil), "onyxia")
T.eq("hiddenBy raid ticked", B.hiddenBy(3, { raid = "hyjal" }, { hyjal = true }), nil)
T.eq("hiddenBy another raid ticked", B.hiddenBy(3, { raid = "barrow" }, { hyjal = true }), "barrow")
T.eq("hiddenBy raid, unavailable wins", B.hiddenBy(3, { raid = "hyjal" }, { hyjal = true }, { unavailable = { [3] = true } }),
  "unavailable")
T.eq("hiddenBy raid ticked, pvp still hides", B.hiddenBy(3, { raid = "hyjal", pvp = true }, { hyjal = true, pvp = true }), "pvp")
local raidItems = {
  [971] = item("INVTYPE_HEAD", { Agility = 50 }, { raid = "hyjal" }), -- 100
  [972] = item("INVTYPE_HEAD", { Agility = 20 }),                   -- 40
}
bis = B.pick({ items = raidItems, weightSet = CAT, filters = {} })
T.eq("raid unticked: not BiS", bis[1] and bis[1].id, 972)
bis = B.pick({ items = raidItems, weightSet = CAT, filters = { hyjal = true } })
T.eq("raid ticked: BiS", bis[1] and bis[1].id, 971)
list = B.candidates({ items = raidItems, weightSet = CAT, filters = {}, showFiltered = true }, 1)
T.eq("raid unticked: in the pick menu, named by its raid", line(list), "971:hyjal,972")

-- An off-hand-only weapon (Left-Handed Claw) needs Dual Wield: without it (a Druid, a Paladin) the off hand is a
-- held item or a shield, in BiS, the pick menu and a typed pick alike; a Rogue still gets the claw.
local offWeapons = {
  [15907] = item("INVTYPE_WEAPONOFFHAND", { Agility = 20 }), -- 40
  [931] = item("INVTYPE_HOLDABLE", { Agility = 7 }),         -- 14
  [932] = item("INVTYPE_SHIELD", { Agility = 5 }),           -- 10
  [933] = item("INVTYPE_WEAPONMAINHAND", { Agility = 20 }),  -- 40
}
local function offIDs(dualWield)
  local o = {}
  for _, c in ipairs(B.candidates({ items = offWeapons, weightSet = CAT, dualWield = dualWield }, 17)) do o[#o + 1] = c.id end
  return table.concat(o, ",")
end
T.eq("no dual wield: off hand offers no off-hand weapon", offIDs(false), "931,932")
T.eq("dual wield: off hand offers the off-hand weapon", offIDs(true), "15907,931,932")
bis = B.pick({ items = offWeapons, weightSet = CAT, dualWield = false })
T.eq("no dual wield: BiS off hand is a held item", bis[17] and bis[17].id, 931)
bis = B.pick({ items = offWeapons, weightSet = CAT, dualWield = true })
T.eq("dual wield: BiS off hand is the off-hand weapon", bis[17] and bis[17].id, 15907)
bis = B.pick({ items = offWeapons, weightSet = CAT, dualWield = false, locked = { [16] = 933 } })
T.eq("no dual wield, pinned main hand: off hand is a held item", bis[17] and bis[17].id, 931)
bis = B.pick({ items = offWeapons, weightSet = CAT, dualWield = false, locked = { [17] = 15907 } })
T.eq("no dual wield: an off-hand weapon can't be your pick", bis[17] and bis[17].id, 931)
T.eq("fits: off-hand weapon, no dual wield", B.fits(offWeapons[15907], 17, false), false)
T.eq("fits: off-hand weapon, dual wield", B.fits(offWeapons[15907], 17, true), true)
T.eq("fits: shield, no dual wield", B.fits(offWeapons[932], 17, false), true)

-- Weapon speed, as SimGear Forever 0.19 scores it (Score.speedValue). SimGear's item records carry no
-- speed: the class data's extras do (speeds, daggers), and Prepped passes them as opts.speeds and
-- opts.daggers. Worked by hand from SimGear's formulas with real items and real 0.19.2-rc1 lines;
-- the expected values below are arithmetic, not a call into Score.
-- 1) A weight set with a speedSlope for the hand (Warrior Arms at 60: twoHand, at 3.6 s, 14.058 points
--    per second): term = perSecond x (clamp(speed, 2.8, 3.9) - at), only for the slope's weapon kind.
local ARMS = { weights = { TwoHandDps = 3, MainHandDps = 3 }, source = { kind = "sim" },
  speedSlope = { mainHand = { kind = "twoHand", at = 3.6, perSecond = 14.058 } } }
local armsItems = {
  [12784] = item("INVTYPE_2HWEAPON", { TwoHandDps = 50 }, { name = "Arcanite Reaper" }),        -- 3.8 s
  [13017] = item("INVTYPE_2HWEAPON", { TwoHandDps = 50 }, { name = "Hellslayer Battle Axe" }),  -- 2.9 s
  [90001] = item("INVTYPE_2HWEAPON", { TwoHandDps = 50 }, { name = "Slow test two-hander" }),   -- 4.0 s
  [811] = item("INVTYPE_WEAPONMAINHAND", { MainHandDps = 50 }, { name = "Axe of the Deep Woods" }), -- 2.7 s
  [90002] = item("INVTYPE_2HWEAPON", { TwoHandDps = 50 }, { name = "No known speed" }),
}
local armsSpeeds = { [12784] = 3.8, [13017] = 2.9, [90001] = 4.0, [811] = 2.7 }
local armsOpts = { speeds = armsSpeeds }
T.near("slope: Arcanite Reaper 3.8 s = 150 + 14.058 x 0.2", B.points(12784, armsItems[12784], ARMS, armsOpts), 150 + 2.8116)
T.near("slope: Hellslayer 2.9 s = 150 - 14.058 x 0.7", B.points(13017, armsItems[13017], ARMS, armsOpts), 150 - 9.8406)
T.near("slope: 4.0 s clamps to 3.9", B.points(90001, armsItems[90001], ARMS, armsOpts), 150 + 4.2174)
T.near("slope: another kind (one-hander) gets no term", B.points(811, armsItems[811], ARMS, armsOpts), 150)
T.near("slope: no known speed, no term", B.points(90002, armsItems[90002], ARMS, armsOpts), 150)
T.near("no speeds passed: stats only, as before", B.points(12784, armsItems[12784], ARMS), 150)
local armsBis = B.pick({ items = armsItems, weightSet = ARMS, speeds = armsSpeeds })
T.eq("slope: the slow two-hander wins on speed", armsBis[16] and armsBis[16].id, 90001)
T.near("slope: BiS points carry the term", armsBis[16] and armsBis[16].points, 154.2174)
-- Same result when SimGear's own data setup has already written the speed into the record (Data.lua
-- copies extras.speeds into items that have none): Prepped's score doesn't depend on whether it ran.
local setUp = item("INVTYPE_2HWEAPON", { TwoHandDps = 50 }, { speed = 3.8 })
T.near("speed on the record (SimGear set up) = speed from extras", B.points(12784, setUp, ARMS, armsOpts), 150 + 2.8116)
T.near("speed on the record alone", B.points(12784, setUp, ARMS), 150 + 2.8116)

-- 2) A speedCurves set (Rogue Combat at 60: main hand +0.037, off hand -0.0137 per second): term =
--    weapon DPS value x perSecond x (clamp(speed) - ref), ref and clamp by weapon kind: one-hander 2.4
--    (1.5-2.9), dagger 1.7 (1.3-1.9). Thrash Blade 2.7 s, Alcor's Sunrazor 1.3 s (a dagger).
local COMBAT = { weights = { MainHandDps = 2, OffHandDps = 0.8 }, source = { kind = "sim" },
  speedCurves = { mainHand = { kind = "oneHand", ref = 2.4, perSecond = 0.037 }, offHand = { kind = "oneHand", ref = 2.4, perSecond = -0.0137 } } }
local rogueItems = {
  [17705] = item("INVTYPE_WEAPON", { MainHandDps = 35 }, { name = "Thrash Blade" }),
  [14555] = item("INVTYPE_WEAPON", { MainHandDps = 45 }, { name = "Alcor's Sunrazor" }),
}
local rogueOpts = { speeds = { [17705] = 2.7, [14555] = 1.3 }, daggers = { [14555] = true } }
-- 35 x 2 = 70; 70 x 0.037 x 0.3 = 0.777
T.near("curve: Thrash Blade main hand", B.points(17705, rogueItems[17705], COMBAT, rogueOpts), 70.777)
-- off hand: 35 x 0.8 = 28; 28 x -0.0137 x 0.3 = -0.11508
T.near("curve: Thrash Blade off hand", B.points(17705, ns.Score.inOffHand(rogueItems[17705]), COMBAT, rogueOpts), 28 - 0.11508)
-- dagger: 45 x 2 = 90; 90 x 0.037 x (1.3 - 1.7) = -1.332
T.near("curve: a dagger counts from 1.7 s", B.points(14555, rogueItems[14555], COMBAT, rogueOpts), 90 - 1.332)
-- not flagged a dagger: clamped to 1.5 against 2.4: 90 x 0.037 x -0.9 = -2.997
T.near("curve: the dagger flag matters", B.points(14555, rogueItems[14555], COMBAT, { speeds = rogueOpts.speeds }), 90 - 2.997)
-- Bag keys for random-suffix rolls ("id:suffix") find the item's speed by its ID.
T.near("curve: an outfit key finds its ID's speed", B.points("17705:1200", rogueItems[17705], COMBAT, rogueOpts), 70.777)
-- The pair: each hand scored with its own curve. Sunrazor 88.668 main + Thrash 27.88492 off = 116.55292
-- beats Thrash 70.777 main + Sunrazor off (36 x (1 - 0.0137 x (1.3 - 1.7)) = 36.19728) = 106.97428.
local pair = B.pick({ items = rogueItems, weightSet = COMBAT, dualWield = true, speeds = rogueOpts.speeds, daggers = rogueOpts.daggers })
T.eq("curve pair: main hand", pair[16] and pair[16].id, 14555)
T.eq("curve pair: off hand", pair[17] and pair[17].id, 17705)
T.near("curve pair: off hand points", pair[17] and pair[17].points, 27.88492)

-- 3) A spec whose main attack needs a dagger (SimGear 0.19.2 Classes mainDagger: Assassination, Mutilate):
-- opts.mainDagger (the reason) keeps a non-dagger out of the main hand. A one-hander still goes in the
-- off hand; a main-hand-only non-dagger goes nowhere.
local ASSA = { weights = { MainHandDps = 2, OffHandDps = 0.8 }, source = { kind = "sim" } }
local assaItems = {
  [17705] = item("INVTYPE_WEAPON", { MainHandDps = 50 }, { name = "Thrash Blade" }),           -- 100, not a dagger
  [811] = item("INVTYPE_WEAPONMAINHAND", { MainHandDps = 60 }, { name = "Axe of the Deep Woods" }), -- 120, main hand only
  [12582] = item("INVTYPE_WEAPON", { MainHandDps = 40 }, { name = "Keris of Zul'Serak" }),     -- 80, dagger
}
local assaOpts = { items = assaItems, weightSet = ASSA, dualWield = true, daggers = { [12582] = true } }
local free = B.pick(assaOpts)
T.eq("no dagger rule: the axe in the main hand", free[16] and free[16].id, 811)
assaOpts.mainDagger = "Mutilate needs a dagger"
local assa = B.pick(assaOpts)
T.eq("dagger rule: the dagger in the main hand", assa[16] and assa[16].id, 12582)
T.eq("dagger rule: the non-dagger one-hander in the off hand", assa[17] and assa[17].id, 17705)
local mhList = {}
for _, c in ipairs(B.candidates(assaOpts, 16)) do mhList[#mhList + 1] = c.id end
T.eq("dagger rule: the main-hand menu lists daggers only", table.concat(mhList, ","), "12582")
local ohList = {}
for _, c in ipairs(B.candidates(assaOpts, 17)) do ohList[#ohList + 1] = c.id end
T.eq("dagger rule: the off-hand menu keeps one-handers", table.concat(ohList, ","), "17705,12582")
-- Mutilate's rule covers both hands (SimGear's Classes bothHands): no sword in the off hand either (#211).
local both = {}
for k, v in pairs(assaOpts) do both[k] = v end
both.mainDagger = ns.Spec.mainDagger("ASSASSINATION", "ROGUE", true, 60, 60)
both.items = { [17705] = assaItems[17705], [12582] = assaItems[12582],
  [2163] = item("INVTYPE_WEAPON", { MainHandDps = 30 }, { name = "Shadowblade" }) }
both.daggers = { [12582] = true, [2163] = true }
assa = B.pick(both)
T.eq("both hands: the best dagger in the main hand", assa[16] and assa[16].id, 12582)
T.eq("both hands: a dagger in the off hand", assa[17] and assa[17].id, 2163)
both.locked = { [16] = 12582 }
T.eq("both hands: beside your main hand pick too", B.pick(both)[17].id, 2163)
both.locked = nil
ohList = {}
for _, c in ipairs(B.candidates(both, 17)) do ohList[#ohList + 1] = c.id end
T.eq("both hands: the off-hand menu lists daggers only", table.concat(ohList, ","), "12582,2163")
both.owned = true
T.eq("both hands: Equip best too", B.pick(both)[17].id, 2163)
-- A client-loaded item (subclass 15) is a dagger too, as Score.isDagger says.
T.eq("dagger rule: subclass 15 counts", B.pick({ items = { [1] = item("INVTYPE_WEAPON", { MainHandDps = 1 }, { subclassID = 15, classID = 2 }) },
  weightSet = ASSA, mainDagger = "x" })[16] ~= nil, true)

-- The off-hand pick menu keeps the filter mark, as the other slots do (a PvP one-hander says "pvp").
local ohMenu = B.candidates({ items = { [18838] = item("INVTYPE_WEAPON", { MainHandDps = 10 }, { pvpRank = 14 }) },
  weightSet = ASSA, dualWield = true, filters = { pvp = true }, showFiltered = true }, 17)
T.eq("off-hand menu: filter mark kept", ohMenu[1] and ohMenu[1].filtered, "pvp")

-- Tier 0.5 packs: a hand-in quest rewards one pack of your choice ("You will be able to choose one of
-- these rewards", Wowhead Forever quest 84170), and SimGear's source note says which pack a piece is in.
-- BiS takes every piece of one quest from the same pack: the pack worth most with the rest refilled.
local function packItem(slot, stats, pack, quest)
  return item(slot, stats, { sources = {
    { type = "quest", id = 84170, name = quest or "Just Compensation", faction = "Alliance", note = "in the " .. pack .. " Set" },
    { type = "quest", id = 84178, name = quest or "Just Compensation", faction = "Horde", note = "in the " .. pack .. " Set" } } })
end
local packItems = {
  [951] = packItem("INVTYPE_HAND", { Agility = 20 }, "Unstoppable Gloves and Belt"),  -- 40
  [952] = packItem("INVTYPE_WAIST", { Agility = 5 }, "Unstoppable Gloves and Belt"),  -- 10
  [953] = packItem("INVTYPE_HAND", { Agility = 10 }, "Immoveable Gloves and Belt"),  -- 20
  [954] = packItem("INVTYPE_WAIST", { Agility = 25 }, "Immoveable Gloves and Belt"), -- 50
  [955] = item("INVTYPE_WAIST", { Agility = 12 }),                                      -- 24, a drop
}
bis = B.pick({ items = packItems, weightSet = CAT })
-- Unstoppable: 40 + best non-pack belt 24 = 64; Immoveable: 20 + 50 = 70.
T.eq("packs: gloves from the better pack", bis[10] and bis[10].id, 953)
T.eq("packs: belt from the same pack", bis[6] and bis[6].id, 954)
packItems[954].stats = { Agility = 15 } -- 30: Immoveable 50 < Unstoppable 40 + drop 24
bis = B.pick({ items = packItems, weightSet = CAT })
T.eq("packs: the other pack's gloves", bis[10] and bis[10].id, 951)
T.eq("packs: a drop beats the pack's own belt", bis[6] and bis[6].id, 955)
-- Different quests' packs mix freely.
local mixed = { [961] = packItem("INVTYPE_HAND", { Agility = 20 }, "Unstoppable Gloves and Belt"),
  [962] = packItem("INVTYPE_FEET", { Agility = 20 }, "Immoveable Boots, Legs, and Shoulders", "Anthion's Parting Words") }
bis = B.pick({ items = mixed, weightSet = CAT })
T.eq("packs: other quest keeps its piece", bis[8] and bis[8].id, 962)
T.eq("packs: this quest keeps its piece", bis[10] and bis[10].id, 961)
-- Your pick decides the pack; a sim's choice (simLocked) is only a starting point and gets repaired.
packItems[954].stats = { Agility = 25 }
bis = B.pick({ items = packItems, weightSet = CAT, locked = { [10] = 951 } })
T.eq("packs: your pick's pack", bis[6] and bis[6].id, 955)
bis = B.pick({ items = packItems, weightSet = CAT, locked = { [10] = 951, [6] = 954 } })
T.eq("packs: two picks of yours stay as picked", bis[6] and bis[6].id, 954)
bis = B.pick({ items = packItems, weightSet = CAT, locked = { [10] = 951, [6] = 954 }, simLocked = { [10] = true, [6] = true } })
T.eq("packs: a sim's mixed packs repaired (gloves)", bis[10] and bis[10].id, 953)
T.eq("packs: a sim's mixed packs repaired (belt)", bis[6] and bis[6].id, 954)
-- Items you own: you have them, so they wear together.
bis = B.pick({ items = packItems, weightSet = CAT, owned = true })
T.eq("packs: owned items mix", bis[10] and bis[10].id, 951)
-- Set bonuses still count: the set's pieces from one pack.
local packSets = { [1778] = { items = { [951] = true, [952] = true, [953] = true, [954] = true }, bonuses = { { count = 2, points = 15 } } } }
bis = B.pick({ items = packItems, weightSet = CAT, sets = packSets })
T.eq("packs with a set: gloves", bis[10] and bis[10].id, 953)
T.eq("packs with a set: belt", bis[6] and bis[6].id, 954)
T.eq("packs with a set: bonus counted", bis.sets[1778] and bis.sets[1778].count, 2)

T.done()
