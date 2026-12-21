-- Tier 0.5 on Forever (#97, #109): Forever reissued the pieces (2268xx-2270xx) under its own hand-in quests
-- (841xx), so the classic pieces (21994-22113) and their classic quests (8905-9022) aren't in the game. The classic
-- pieces are never targets or pick menu entries, and a quest reads done when the game flags Forever's quest.
-- Through tools/smoke.lua's stubs and the real Warrior data (Alliance).
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Warrior", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core = ns.Core

local unavailable = Core.unavailableItems()
T.eq("classic Belt of Heroism isn't in the data", Core.data().items[21994], nil)
T.eq("Forever's Belt of Heroism isn't", unavailable[226864], nil)
T.eq("Forever's Waistguard of Heroism isn't", unavailable[226866], nil)

-- No classic piece in any slot's pick menu or BiS, for any spec.
local classic = ns.TradeIns.classicQuests(ns.TradeInData)
local items = Core.data().items
local function isClassic(id)
  for _, s in ipairs(items[id] and type(items[id].sources) == "table" and items[id].sources or {}) do
    if s.type == "quest" and classic[s.id] then return true end
  end
  return false
end
-- Every piece of Forever's three sets has its quest, those db.json has among them (it names only the NPC).
local pieces, plain = 0, {}
for id, r in pairs(ns.ForeverItemData) do
  if r.set and r.classes and r.classes.WARRIOR then
    pieces = pieces + 1
    local it = items[id]
    if not (it and it.tradeIn and it.sources[1].text:find("^Quest: .+ %(Deliana%) · hand in ")) then plain[#plain + 1] = id end
  end
end
T.eq("Warrior's tier 0.5 pieces", pieces, 24)
T.eq("each with its hand-in quest", table.concat(plain, " "), "")
local menus, found = 0, {}
for _, spec in ipairs(ns.Spec.specsOf("WARRIOR")) do
  for inv, b in pairs(Core.bisReport(spec).slots) do
    if isClassic(b.id) then found[#found + 1] = spec .. " BiS " .. b.id end
    for _, c in ipairs(Core.pickChoices(spec, inv, 1000) or {}) do
      menus = menus + 1
      if isClassic(c.id) then found[#found + 1] = spec .. " menu " .. inv .. " " .. c.id end
    end
  end
end
T.eq("pick menus checked", menus > 100, true)
T.eq("no classic piece in BiS or a pick menu", table.concat(found, ", "), "")

-- Done: Forever's quest flagged by the game, or the classic one; nothing owned.
local gloves = ns.TradeIns.forSlot(ns.TradeInData, "WARRIOR", "Alliance", "INVTYPE_HAND")
local flags = {}
_G.C_QuestLog = { IsQuestFlaggedCompleted = function(q) return flags[q] == true end }
T.eq("not done", Core.tradeInDone(gloves), false)
flags = { [84170] = true }
T.eq("Forever's quest flagged: done", Core.tradeInDone(gloves), true)
flags = { [8937] = true }
T.eq("classic quest flagged: done", Core.tradeInDone(gloves), true)

arg = { [0] = testName }
T.done()
