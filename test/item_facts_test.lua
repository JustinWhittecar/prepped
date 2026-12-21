-- data/ItemFacts.lua (tools/build_item_facts.py): the facts db.json lacks, and that every craft in the item data was
-- checked for raid reagents.
local T = dofile("test/lib.lua")
local F = T.load({}, "data/ItemFacts.lua").ItemFacts
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }

T.eq("rank: Senior Sergeant's Insignia", F.pvpRank[15200], 4)
T.eq("rank: Grand Marshal's Longsword", F.pvpRank[12584], 14)
T.eq("raid craft: Grovekeeper Trousers", F.raidCrafts[273884], 274030)
T.eq("raid craft: not Lionheart Helm", F.raidCrafts[12640], nil)
T.eq("Warsong: Legionnaire's Band, Horde Honored", F.warsong[19510].Horde, 5)
T.eq("Warsong: Legionnaire's Band, not Alliance", F.warsong[19510].Alliance, nil)
T.eq("Warsong: Berserker Bracers, both sides Exalted", F.warsong[19578].Horde .. " " .. F.warsong[19578].Alliance, "7 7")
T.eq("quest level: For The Horde!", F.questLevel[4974], 60)

local checked, spells = {}, 0
for line in io.lines("tools/crafts-checked.txt") do
  local id = tonumber(line)
  if id then checked[id], spells = true, spells + 1 end
end
T.eq("crafts checked: read (" .. spells .. ")", spells > 900, true)
local crafts, unchecked, noName = 0, {}, {}
for _, class in ipairs(CLASSES) do
  _G.PreppedItemData = nil
  assert(loadfile("PreppedData_" .. class .. "/Data.lua"))("PreppedData_" .. class, {})
  for id, it in pairs(_G.PreppedItemData[class:upper()].items.items) do
    for _, s in ipairs(it.sources) do
      if s.type == "crafted" then
        crafts = crafts + 1
        if not checked[s.spell] then unchecked[#unchecked + 1] = id .. " " .. it.name end
      elseif s.type == "reputation" and not F.factions[s.repFaction] then
        noName[#noName + 1] = tostring(s.repFaction)
      end
    end
  end
end
T.eq("crafts in the item data: some", crafts > 0, true)
T.eq("every craft was checked for raid reagents (else rerun tools/build_item_facts.py)", table.concat(unchecked, ", "), "")
T.eq("every reputation has a name (else rerun tools/build_item_facts.py)", table.concat(noName, ", "), "")
T.done()
