-- Sources.lua: Prepped's own item data completed (words, ranks, standings, levels) and what its sources say.
local T = dofile("test/lib.lua")
local ns = T.load({}, "data/ItemFacts.lua", "Sources.lua", "SlotPanel.lua")
local S = ns.Sources
local FACTS = { pvpRank = { [6] = 3 }, raidCrafts = { [3] = 274030 }, warsong = { [5] = { Alliance = 7, Horde = 7 } },
  questLevel = { [70] = 58, [71] = 55 }, factions = { [529] = "Argent Dawn", [889] = "Warsong Outriders", [890] = "Silverwing Sentinels" } }
local function ids(t) local o = {} for id in pairs(t) do o[#o + 1] = id end table.sort(o) return table.concat(o, " ") end

local items = {
  [1] = { name = "BoE, no source", bind = 2, req = 55, sources = {} },
  [2] = { name = "BoP, no source", bind = 1, req = 60, sources = {} },
  [3] = { name = "raid craft", bind = 2, req = 60, sources = { { type = "crafted", name = "Leatherworking", spell = 9 } } },
  [4] = { name = "BoP craft", bind = 1, req = 60, sources = { { type = "crafted", name = "Blacksmithing", spell = 10 } } },
  [5] = { name = "Warsong", bind = 1, req = 60, sources = { { type = "vendor", id = 1, name = "A", zone = "Z", faction = "Alliance" }, { type = "vendor", id = 2, name = "H", zone = "Y", faction = "Horde" } } },
  [6] = { name = "ranked", bind = 1, req = 60, sources = { { type = "vendor", id = 3, name = "H", faction = "Horde" }, { type = "pvp" } } },
  [7] = { name = "Premier", bind = 1, req = 60, side = "Horde", sources = { { type = "pvp" } } },
  [8] = { name = "quest", bind = 1, req = 0, ilvl = 60, sources = { { type = "quest", id = 70, name = "Q", zone = "W" }, { type = "quest", id = 71, name = "R" } } },
  [9] = { name = "Forever quest", bind = 1, req = 0, ilvl = 63, sources = { { type = "quest", id = 99, name = "Q" } } },
  [10] = { name = "raid drop", bind = 1, req = 60, sources = { { type = "drop", id = 50, name = "Boss", zone = "Raid", instance = "raid" } } },
  [11] = { name = "world BoP", bind = 1, req = 50, sources = { { type = "world" } } },
  [12] = { name = "rep", bind = 1, req = 60, sources = { { type = "reputation", repFaction = 529, standing = 6 } } },
  [13] = { name = "world BoE", bind = 2, req = 50, sources = { { type = "world" } } },
}
local function global() return { DRUID = { items = { items = items }, weights = { sets = { FERAL_CAT = { {} } }, meta = { generated = "2026-12-01" } }, upstream = "v1.0.111" } } end
local g = global()
local d, why = S.load(g, "DRUID", FACTS)
T.eq("loads", why, nil)
T.eq("upstream tag", d.upstream, "v1.0.111")
local text = function(id) return ns.SlotPanel.sourcesText(items[id], items[id].bind ~= 1) end
-- Upstream names its world drops: no source means nobody has seen it (test items, Abyssal Council loot).
T.eq("BoE without a source stays without", #items[1].sources, 0)
T.eq("BoE world drop", text(13), "World drop or Auction House")
T.eq("BoP without a source stays without", #items[2].sources, 0)
T.eq("craft that can be traded", text(3), "Crafted: Leatherworking · or Auction House")
T.eq("BoP craft", text(4), "Crafted: Blacksmithing")
T.eq("Warsong standings, both sides", items[5].sources[1].text .. "; " .. items[5].sources[2].text, "Silverwing Sentinels, Exalted; Warsong Outriders, Exalted")
T.eq("rank", text(6), "Vendor: H · needs PvP Rank 3")
T.eq("PvP alone", text(7), "PvP")
T.eq("quest's level", items[8].level, 55)
T.eq("Forever quest: the item's level, 60 at most", items[9].level, 60)
T.eq("item with a required level has none", items[1].level, nil)
T.eq("BoP world drop", text(11), "World drop")
T.eq("reputation", text(12), "Argent Dawn, Revered")
S.load(g, "DRUID", FACTS)
T.eq("loading again adds nothing", #items[5].sources, 4)

T.eq("other side, Alliance", ids(S.otherSide(items, "Alliance")), "6 7")
T.eq("other side, Horde", ids(S.otherSide(items, "Horde")), "")
T.eq("other side, unknown", ids(S.otherSide(items, nil)), "")
local mine = S.forSide(items, "Horde")
T.eq("own side's sources", ns.SlotPanel.sourcesText(mine[5]), "Warsong Outriders, Exalted; Vendor: H (Y)")
T.eq("the shared record is untouched", #items[5].sources, 4)
T.eq("side unknown: the same table", S.forSide(items, nil), items)
T.eq("reputation filter", S.reputation(items)[12], 529)
T.eq("reputation filter: a drop isn't", S.reputation(items)[10], nil)
T.eq("BoP crafts", ids(S.bopCrafts(items)), "4")
T.eq("world boss", ids(S.dropsOnlyFrom(items, { [50] = "Boss" })), "10")
T.eq("raid reagent", ids(S.needsReagent(items, { [274030] = "x" })), "3")
T.eq("raid only", ids(S.raidOnly(items)), "10")
T.eq("one quest of two", ids(S.questsOnly(items, { [70] = true })), "")
T.eq("both quests", ids(S.questsOnly(items, { [70] = true, [71] = true })), "8")

-- What isn't Prepped's data: nil and a reason, never a stub.
for name, bad in pairs({ ["no global"] = function() return nil end, ["no class"] = function() return {} end,
  ["no items"] = function() local x = global(); x.DRUID.items = { items = {} } return x end,
  ["no weights"] = function() local x = global(); x.DRUID.weights = { sets = {} } return x end }) do
  local got, reason = S.load(bad(), "DRUID", FACTS)
  T.eq(name .. " -> nil", got, nil)
  T.eq(name .. " -> a reason", type(reason), "string")
end

-- The real data, every class.
for _, class in ipairs({ "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }) do
  _G.PreppedItemData = nil
  for _, f in ipairs({ "Data", "Weights" }) do assert(loadfile("PreppedData_" .. class .. "/" .. f .. ".lua"))("PreppedData_" .. class, {}) end
  local real, reason = S.load(_G.PreppedItemData, class:upper(), ns.ItemFacts)
  T.eq(class .. " loads", reason, nil)
  local wordless = {}
  for _, it in pairs(real and real.items or {}) do
    local s = ns.SlotPanel.sourcesText(it, it.bind ~= 1)
    if s:find("faction %d") or s:find("%?") and not it.name:find("%?") and not s:find("Quest: ") then wordless[#wordless + 1] = it.name .. ": " .. s end
  end
  T.eq(class .. " sources all have words", table.concat(wordless, " | "):sub(1, 200), "")
end
T.done()
