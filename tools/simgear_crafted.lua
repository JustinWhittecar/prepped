-- Prints every item the last SimGear snapshot (PreppedBackup_<Class>) lists as crafted, across all classes: one line per item,
-- the item ID followed by its reagent item IDs.
-- Usage (repo root): luajit tools/simgear_crafted.lua
local seen = {}
for _, cls in ipairs({ "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }) do
  _G.PreppedBackupData = nil
  assert(loadfile("PreppedBackup_" .. cls .. "/Data.lua"))("PreppedBackup_" .. cls, {})
  for id, it in pairs(_G.PreppedBackupData[cls:upper()].items.items) do
    for _, s in ipairs(it.sources or {}) do
      if s.type == "crafted" and not seen[id] then
        seen[id] = true
        local line = { id }
        for _, r in ipairs(s.reagents or {}) do line[#line + 1] = r[1] end
        print(table.concat(line, " "))
      end
    end
  end
end
