-- Prepped's item data from wowsims/forever (#271): PreppedData_<Class>/Data.lua and data/EnchantData.lua hold what
-- tools/build_items.py says they do, no class's pool drops unnoticed, and the tool refuses bad inputs.
local T = dofile("test/lib.lua")

-- Items per class at v1.0.111. A tag bump may move these a little; a class outside 95%-115% of its count fails, so look
-- at what upstream added or removed (git diff after a --write) before changing a number here.
local COUNT = { Druid = 3648, Hunter = 4470, Mage = 2510, Paladin = 5297, Priest = 2546, Rogue = 3475, Shaman = 4693,
  Warlock = 2517, Warrior = 5672 }
local SLOTS = {}
for s in ("HEAD NECK SHOULDER CHEST WAIST LEGS FEET WRIST HAND CLOAK FINGER TRINKET 2HWEAPON WEAPON WEAPONMAINHAND"
  .. " WEAPONOFFHAND SHIELD HOLDABLE RANGED RANGEDRIGHT THROWN RELIC"):gmatch("%S+") do SLOTS["INVTYPE_" .. s] = true end
local KINDS = { reputation = true, vendor = true, quest = true, crafted = true, drop = true, world = true, pvp = true }
local WEAPON = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true,
  INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }

local function inBand(n, want) return n >= want * 0.95 and n <= want * 1.15 end
T.eq("band: a tenth fewer fails", inBand(math.floor(3648 * 0.9), 3648), false)

local tags, all, all_druid = {}, {}, nil
for class, want in pairs(COUNT) do
  _G.PreppedItemData = nil
  assert(loadfile("PreppedData_" .. class .. "/Data.lua"))("PreppedData_" .. class, {})
  assert(loadfile("PreppedData_" .. class .. "/Weights.lua"))("PreppedData_" .. class, {})
  local d = _G.PreppedItemData[class:upper()]
  tags[d.upstream] = true
  local n, bad = 0, {}
  for id, it in pairs(d.items.items) do
    n = n + 1
    all[id] = it
    local why = not SLOTS[it.slot] and "slot" or type(it.name) ~= "string" and "name" or it.phase ~= 1 and "phase"
      or type(it.stats) ~= "table" and "stats" or it.req > 60 and "req" or type(it.sources) ~= "table" and "sources"
      or (it.slot ~= "INVTYPE_TRINKET" and it.slot ~= "INVTYPE_RELIC" and it.ilvl < 25) and "ilvl"
      or (WEAPON[it.slot] and not it.speed) and "speed" or nil
    for _, s in ipairs(it.sources or {}) do 
      if not KINDS[s.type] then why = "source " .. tostring(s.type) end
      if s.name and s.name ~= s.name:match("^%s*(.-)%s*$") then why = "source name '" .. s.name .. "'" end
    end
    if why then bad[#bad + 1] = id .. " " .. why end
  end
  if class == "Druid" then all_druid = n end
  T.eq(class .. ": item count in band (" .. n .. ", want about " .. want .. ")", inBand(n, want), true)
  T.eq(class .. ": every item well formed", table.concat(bad, ", "), "")
  -- What Core reads besides items, in the shape Sources.load checks.
  local ns = T.load({}, "data/ItemFacts.lua", "Sources.lua")
  local loaded, why = ns.Sources.load(_G.PreppedItemData, class:upper(), ns.ItemFacts)
  T.eq(class .. ": loads (" .. tostring(why) .. ")", loaded ~= nil, true)
  T.eq(class .. ": has item sets", next(loaded and loaded.sets or {}) ~= nil, true)
  local toc = assert(io.open("PreppedData_" .. class .. "/PreppedData_" .. class .. ".toc")):read("*a")
  T.eq(class .. ": toc names the same upstream tag", toc:match("## Version: (%S+)"), d.upstream)
  T.eq(class .. ": loads on demand", toc:find("## LoadOnDemand: 1", 1, true) ~= nil, true)
end
local ens = T.load({}, "data/EnchantData.lua")
tags[ens.EnchantData.upstream] = true
local n = 0
for _ in pairs(tags) do n = n + 1 end
T.eq("one upstream tag for every file", n, 1)

-- Items picked by hand from db.json.
local function first(id) return all[id].sources[1] or {} end
T.eq("phase 2 rank gear left out (Grand Marshal's Longsword)", all[12584], nil)
T.eq("Lionheart Helm binds on equip", all[12640].bind, 2)
T.eq("Lionheart Helm: crafted", first(12640).type .. " " .. first(12640).name, "crafted Blacksmithing")
T.eq("Blackhand's Breadth: percent stats read", all[13965].stats.MeleeCrit, 1)
T.eq("Trueaim Gauntlets: ranged hit", all[13255].stats.RangedHit, 3)
T.eq("Girdle of Living Granite: haste", all[278268].stats.Haste, 20)
T.eq("Don Julio's Band: each side's vendors", first(19325).faction .. " " .. all[19325].sources[3].faction, "Alliance Horde")
T.eq("Premier High Warlord's Blade: Horde", all[272452].side, "Horde")
T.eq("Premier High Warlord's Blade: PvP", all[272452].pvp, true)
T.eq("Premier Grand Marshal's Tome of Power: Alliance", all[278158].side, "Alliance")
T.eq("Champion's Leggings (a world drop) isn't PvP gear", all[7539].pvp, nil)
T.eq("Champion's Leggings: no side", all[7539].side, nil)
T.eq("Champion's Leggings: a world drop", first(7539) and first(7539).type, "world")
T.eq("Premier Dragonhide Helm: Horde", all[272471].side, "Horde")
T.eq("Premier Mortarplate Boots: Horde", all[272477].side, "Horde")
-- db.json says so, and each has its side's cape art; SimGear and the name said the other side.
T.eq("Premier Sergeant's Cape 272589: Horde", all[272589].side, "Horde")
T.eq("Premier Sergeant's Cloak 272698: Alliance", all[272698].side, "Alliance")
local unsided = {}
for id, x in pairs(all) do if x.pvp and x.name:find("^Premier ") and not x.side then unsided[#unsided + 1] = id end end
T.eq("every Premier piece has a side", table.concat(unsided, " "), "")
T.eq("Highlander's Plate Girdle: reputation first", first(20041).type .. " " .. first(20041).repFaction .. " " .. first(20041).standing,
  "reputation 509 5")

-- Enchants: the whole list, one row per recipe.
local recipes, twice = 0, {}
local keys = {}
for _, r in ipairs(ens.EnchantData.rows) do
  local k = r.spell .. ":" .. r.enchant
  if keys[k] then twice[#twice + 1] = k end
  keys[k], recipes = true, recipes + 1
end
-- A band, as for the items: an exact count would fail a weekly data update for one new recipe, after its sims ran.
T.eq("enchants: recipe count in band (" .. recipes .. ", want about 176)", inBand(recipes, 176), true)
T.eq("enchants: none twice", table.concat(twice, " "), "")

-- The tool's refusals: a message, a failed exit, and nothing written.
local function run(cmd)
  local p = assert(io.popen(cmd .. " 2>&1; echo \"#rc=$?\""))
  local out = p:read("*a")
  p:close()
  return tonumber(out:match("#rc=(%d+)%s*$")), out
end
local function write(path, text) local f = assert(io.open(path, "w")); f:write(text); f:close() end
local tmp = assert(io.popen("mktemp -d"):read("*l"))
local item = [[{"id": %d, "name": "%s", "type": %d, "armorType": 2, "reqLvl": 60, "phase": 1, "quality": 3, "bindType": %d,
  "scalingOptions": {"0": {"ilvl": 60, "stats": {"1": 10}}}, "sources": [%s]}]]
local function db(items, enchants)
  return '{"items": [' .. items .. '], "enchants": [' .. (enchants or "") .. [[], "zones": [{"id": 1, "name": "Test Zone"}],
    "npcs": [{"id": 1, "name": "Test Boss"}]}]]
end
local enchant = [[{"effectId": 1, "spellId": 1, "name": "Enchant Cloak - Test", "type": 4, "phase": 1, "unitStats": {}}]]
local PY = "python3 -I tools/build_items.py"
local function refuses(name, args, message)
  local rc, out = run(PY .. " --write " .. args .. " --out " .. tmp)
  T.eq(name .. ": fails", rc ~= 0, true)
  T.eq(name .. ": says so", out:find(message, 1, true) ~= nil or out, true)
  T.eq(name .. ": writes nothing", (select(2, run("ls -d " .. tmp .. "/Prepped*"))):find("PreppedData_Druid", 1, true), nil)
end
refuses("no db.json", tmp .. "/nope.json --tag v1.0.111", "db.json not found: " .. tmp .. "/nope.json")
write(tmp .. "/blank.json", "")
refuses("an empty db.json", tmp .. "/blank.json --tag v1.0.111", "db.json unreadable")
write(tmp .. "/noitems.json", '{"enchants": [' .. enchant .. "]}")
refuses("db.json without items", tmp .. "/noitems.json --tag v1.0.111", "db.json has no items rows")
write(tmp .. "/noenchants.json", db(item:format(1, "Test Hat", 1, 1, "")))
refuses("db.json without enchants", tmp .. "/noenchants.json --tag v1.0.111", "db.json has no enchants rows")
write(tmp .. "/small.json", db(item:format(1, "Test Hat", 1, 1, ""), enchant))
refuses("a class with too few items", tmp .. "/small.json --tag v1.0.111", "Druid has 1 items in db.json, want 1500 or more")
local necks = {}
for i = 1, 1600 do necks[i] = item:format(i, "Test Neck " .. i, 2, 1, "") end
write(tmp .. "/drop.json", db(table.concat(necks, ","), enchant))
refuses("a class that lost over 5% of its items", tmp .. "/drop.json --tag v1.0.112",
  "Druid has 1600 items at v1.0.112, " .. all_druid .. " in the files it replaces: more than 5% fewer")
local _, allowed = run(PY .. " --write " .. tmp .. "/drop.json --tag v1.0.112 --allow-count --out " .. tmp)
T.eq("--allow-count: the count check lets it by", allowed:find("more than 5% fewer", 1, true), nil)
T.eq("--allow-count: the other checks still run", allowed:find("LATER_ENCHANTS", 1, true) ~= nil or allowed, true)
refuses("no tag", tmp .. "/small.json", "--write needs --tag")

-- One item per source kind, through --print (the same item writer).
write(tmp .. "/kinds.json", db(table.concat({
  item:format(1, "Raid Hat", 1, 1, '{"drop": {"npcId": 1, "zoneId": 1, "difficulty": 2}}'),
  item:format(2, "Trash Hat", 1, 1, '{"drop": {"otherName": "Trash", "zoneId": 1, "difficulty": 1}}'),
  item:format(3, "World Hat", 1, 2, '{"drop": {"otherName": "World Drop"}}'),
  item:format(4, "Sold Hat", 1, 1, '{"pvp": {}}, {"soldBy": {"npcId": 7, "npcName": "Seller", "zoneId": 1, "faction": 2}}'),
  item:format(5, "Field Marshal's Hat", 1, 1, '{"pvp": {}}'),
  item:format(6, "Marshal's Hat", 1, 2, '{"pvp": {}}'),
  item:format(7, "Premier Hat", 1, 1, '{"pvp": {"rankGear": true, "faction": 2}}'),
  item:format(8, "Premier Sergeant's Cloak", 4, 1, '{"pvp": {"rankGear": true, "faction": 1}}'),
}, ","), enchant))
local rc, out = run("{ " .. PY .. " --print " .. tmp .. "/kinds.json --class Druid >" .. tmp .. "/Druid.lua; }")
if rc ~= 0 then print(out) end
local env = {}
setfenv(assert(loadfile(tmp .. "/Druid.lua")), env)()
local items = env.PreppedDbItems
local function src(id, i) return items[id].sources[i or 1] or {} end
T.eq("raid drop: instance raid", src(1).instance, "raid")
T.eq("raid drop: the boss and zone", src(1).name .. ", " .. src(1).zone, "Test Boss, Test Zone")
T.eq("trash drop: no name", src(2).name, nil)
T.eq("dungeon drop: no raid instance", src(2).instance, nil)
T.eq("world drop", src(3).type, "world")
T.eq("vendor before PvP", src(4).type .. " " .. src(4).faction .. " " .. src(4, 2).type, "vendor Horde pvp")
T.eq("sold: not PvP-only", items[4].pvp, nil)
T.eq("rank name: Alliance", items[5].side, "Alliance")
T.eq("rank name: PvP-only", items[5].pvp, true)
T.eq("binds on equip: a world drop", tostring(items[6].pvp) .. tostring(items[6].side) .. src(6).type .. #items[6].sources, "nilnilworld1")
T.eq("no rank in the name: db.json's side", items[7].side, "Horde")
T.eq("db.json's side before the name's", items[8].side, "Alliance")
run("rm -rf " .. tmp)
T.done()
