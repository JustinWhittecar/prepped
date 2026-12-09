-- Below 60 (#73): when a pre-raid BiS target comes into reach, how it's worded, and the tracker's target list.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Leveling.lua")
local L = ns.Leveling

-- Items shaped as SimGear has them (req, sources), from the live data.
local cape = { name = "Cape of the Black Baron", req = 58,
  sources = { { type = "boss", level = 62, zone = "Stratholme", name = "Baron Rivendare" } } }
local boots = { name = "Swiftwalker Boots", req = 54,
  sources = { { type = "drop", level = 58, zone = "Blackrock Depths", name = "Princess Moira Bronzebeard" } } }
-- A quest reward: the item has no level (req 0), its quest does.
local cap = { name = "Darkmantle Cap", req = 0,
  sources = { { type = "quest", level = 60, zone = "Ironforge", name = "Saving the Best for Last", faction = "Alliance" },
    { type = "quest", level = 58, zone = "Orgrimmar", name = "Saving the Best for Last", faction = "Horde" } } }
local mark = { name = "Mark of Fordring", req = 0,
  sources = { { type = "quest", level = 60, zone = "Western Plaguelands", name = "In Dreams" } } }
-- req 0 and no quest: usable at any level (Blackhand's Breadth).
local breadth = { name = "Blackhand's Breadth", req = 0,
  sources = { { type = "boss", level = 62, zone = "Blackrock Spire", name = "General Drakkisath" } } }
local might = { name = "Might of the Timbermaw", req = 53, sources = { { type = "crafted", name = "Leatherworking", skill = 285 } } }
local band = { name = "Don Julio's Band", req = 55,
  sources = { { type = "vendor", zone = "Alterac Valley", name = "Gaelden Hammersmith" } } }

-- reach: the item's req; for a req-0 quest reward, its quest's level (the faction's quest), never 0.
T.eq("reach: req", L.reach(cape), 58)
T.eq("reach: quest reward = quest level, not 0", L.reach(mark), 60)
T.eq("reach: the faction's quest", L.reach(cap, "Horde"), 58)
T.eq("reach: Alliance quest", L.reach(cap, "Alliance"), 60)
T.eq("reach: no faction = the lowest quest", L.reach(cap), 58)
T.eq("reach: req 0, no quest = now", L.reach(breadth), 0)
T.eq("reach: a boss's level is not a quest level", L.reach(cape), 58)

-- The words, at levels 30, 55, 59, 60.
T.eq("usable at 58 (lv 55)", L.usable(cape, 55), "usable at 58")
T.eq("usable now (lv 58 item at 59)", L.usable(cape, 59), "usable now")
T.eq("usable now at 60", L.usable(cape, 60), "usable now")
T.eq("quest reward at 30: from a level-60 quest", L.usable(mark, 30), "from a level-60 quest")
T.eq("quest reward at 59 is never usable now", L.usable(mark, 59), "from a level-60 quest")
T.eq("quest reward at 60: usable now", L.usable(mark, 60), "usable now")
T.eq("req 0 no quest at 30: usable now", L.usable(breadth, 30), "usable now")
T.eq("usable at 54 (lv 30)", L.usable(boots, 30), "usable at 54")

-- The tooltip line below 60: always says whose target it is.
T.eq("tooltip line", L.tooltipLine("Cat", cape, 55), "Prepped (Cat): pre-raid BiS · usable at 58")
T.eq("tooltip line now", L.tooltipLine("Cat", boots, 55), "Prepped (Cat): pre-raid BiS · usable now")
T.eq("tooltip line quest", L.tooltipLine("Combat", cap, 55, "Alliance"), "Prepped (Combat): pre-raid BiS · from a level-60 quest")

-- The slot panel's status cell.
T.eq("status worn", L.status("worn", cape, 55), "✓ worn")
T.eq("status bags", L.status("bags", cape, 55), "✓ bags")
T.eq("status bank", L.status("bank", cape, 55), "✓ bank")
T.eq("status now", L.status(nil, boots, 55), "now")
T.eq("status level", L.status(nil, cape, 55), "Lv58")
T.eq("status quest", L.status(nil, mark, 55), "quest Lv60")
T.eq("status quest reached", L.status(nil, mark, 60), "now")

-- Where to get it, short: a drop's or vendor's zone, a craft's profession.
T.eq("where: drop", L.where(boots), "Blackrock Depths")
T.eq("where: vendor", L.where(band), "Alterac Valley")
T.eq("where: craft, tradable", L.where(might, nil, true), "Leatherworking or Auction House")
T.eq("where: craft, bound", L.where(might, nil, false), "Leatherworking")
T.eq("where: quest of your faction", L.where(cap, "Horde"), "Quest: Saving the Best for Last")
T.eq("where: Prepped's own text", L.where({ sources = { { text = "Vendor: Pix Xizzix" } } }), "Vendor: Pix Xizzix")
T.eq("where: nothing", L.where({ sources = {} }), nil)

-- The tracker's plan: owned anywhere out of every target; missing usable-now targets by gain; the rest summed up.
local bis = {
  [1] = { id = 1, item = cap }, [8] = { id = 8, item = boots }, [15] = { id = 15, item = cape },
  [2] = { id = 2, item = mark }, [13] = { id = 13, item = breadth }, [5] = { id = 5, item = might },
  [11] = { id = 11, item = band }, sets = { [1] = { count = 2 } }, -- non-slot keys are skipped
}
local places = { [13] = "bank", [5] = "bags" }
local p = L.plan({ bis = bis, level = 55, faction = "Alliance", place = function(id) return places[id] end,
  gains = { [8] = 0.01, [11] = 0.03 } })
T.eq("plan: total targets", p.total, 7)
T.eq("plan: owned (bags and bank)", p.owned, 2)
T.eq("plan: usable now, biggest gain first", #p.now, 2)
T.eq("plan: first", p.now[1].name, "Don Julio's Band")
T.eq("plan: first where", p.now[1].where, "Alterac Valley")
T.eq("plan: second", p.now[2].name, "Swiftwalker Boots")
T.eq("plan: second id", p.now[2].id, 8)
T.eq("plan: later count", p.later.count, 3)
T.eq("plan: later from", p.later.min, 58)
T.eq("plan: later to", p.later.max, 60)
places[8] = "worn"
p = L.plan({ bis = bis, level = 55, faction = "Alliance", place = function(id) return places[id] end, gains = {} })
T.eq("plan: worn counts", p.owned, 3)
T.eq("plan: worn item not listed", #p.now, 1)
-- At 30 nothing is in reach but the level-free piece.
places = {}
p = L.plan({ bis = bis, level = 30, faction = "Horde", place = function() return nil end, gains = {} })
T.eq("plan 30: owned", p.owned, 0)
T.eq("plan 30: now = the req-0 drop", #p.now, 1)
T.eq("plan 30: later", p.later.count, 6)
T.eq("plan 30: later from", p.later.min, 53)

-- Tracker words for the later group.
T.eq("more text range", L.moreText({ count = 6, min = 56, max = 60 }), "+6 more at 56-60")
T.eq("more text one level", L.moreText({ count = 2, min = 60, max = 60 }), "+2 more at 60")
T.eq("more text none", L.moreText({ count = 0 }), nil)

-- The loot alert below 60: "keep" wording, no %.
T.eq("loot dropped, later", L.lootMessage("[Cape of the Black Baron]", { "Cat" }, cape, 55),
  "[Cape of the Black Baron] dropped: pre-raid BiS for Cat (usable at 58), keep it")
T.eq("loot roll, now, two specs", L.lootMessage("[Swiftwalker Boots]", { "Cat", "Bear" }, boots, 55, "roll"),
  "[Swiftwalker Boots] up for roll: pre-raid BiS for Cat, Bear")
T.eq("loot dropped, now", L.lootMessage("[Swiftwalker Boots]", { "Cat" }, boots, 55),
  "[Swiftwalker Boots] dropped: pre-raid BiS for Cat, keep it")
T.eq("loot no specs", L.lootMessage("[X]", {}, boots, 55), nil)

-- Level 60 ding line (after Core.print's "Prepped: ").
T.eq("ding line", L.dingText(0.47), "level 60. Readiness scoring is on: Prep 47%.")
T.eq("ding line unscored", L.dingText(nil), "level 60. Readiness scoring is on.")
T.eq("equip text", L.EQUIP_BEST, "equip best: from level 60. For leveling gear, SimGear's Gear tab picks for your level.")

T.eq("band", L.band(10), "quiet")
T.eq("band 49", L.band(49), "quiet")
T.eq("band 50", L.band(50), "preraid")
T.eq("band 59", L.band(59), "preraid")
T.eq("band 60", L.band(60), "raid")
T.eq("band nil", L.band(nil), "quiet")

T.done()
