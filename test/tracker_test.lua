local T = dofile("test/lib.lua")
local ns = T.load({}, "Leveling.lua", "Tracker.lua")
local Tr = ns.Tracker

local function texts(view) local o = {} for i, l in ipairs(view.lines) do o[i] = l.text end return table.concat(o, " | ") end

-- Below 50 (#73): quiet, the header only, whatever else the state holds.
local v = Tr.lines({ level = 30, badge = "SimGear live", blockers = { { text = "x" } } })
T.eq("level 30 header", v.header, "Prepped · pre-raid planning from level 50")
T.eq("level 30 no lines", #v.lines, 0)
v = Tr.lines({ level = 49 })
T.eq("level 49 quiet", v.header, "Prepped · pre-raid planning from level 50")
v = Tr.lines({ level = 10, specChoices = { { label = "Cat", spec = "FERAL_CAT" } } })
T.eq("level 10 no spec question", #v.lines, 0)

-- 50-59: pre-raid BiS owned out of the targets, the level and the badge; blockers, then targets usable now, then the rest summed up.
local pre = { owned = 4, total = 16, now = {
  { id = 12553, name = "Swiftwalker Boots", where = "Blackrock Depths", inv = 8 },
  { id = 19044, name = "Might of the Timbermaw", where = "Leatherworking or Auction House", inv = 5 },
  { id = 99, name = "No Source" } }, later = { count = 6, min = 56, max = 60 } }
local drake = { text = "Blocked: Drakefire Amulet missing for Onyxia", done = 3, total = 16, next = "The True Masters" }
v = Tr.lines({ level = 55, badge = "SimGear live", preraid = pre, blockers = { drake } })
T.eq("level 55 header", v.header, "Pre-raid BiS 4/16 · Lv 55 · SimGear live")
T.eq("level 55 lines", texts(v), "Blocked: Drakefire Amulet missing for Onyxia (3/16, next: The True Masters) | "
  .. "Swiftwalker Boots · Blackrock Depths | Might of the Timbermaw · Leatherworking or Auction House | No Source | +6 more at 56-60")
T.eq("level 55 target kind", v.lines[2].kind, "gear")
T.eq("level 55 target item", v.lines[2].itemID, 12553)
T.eq("level 55 more kind", v.lines[5].kind, "more")
T.eq("level 55 no %", (v.header .. texts(v)):find("%%") == nil, true)
v = Tr.lines({ level = 50, badge = "Snapshot", preraid = { owned = 0, total = 16, now = {}, later = { count = 16, min = 52, max = 60 } } })
T.eq("level 50 header", v.header, "Pre-raid BiS 0/16 · Lv 50 · Snapshot")
T.eq("level 50 lines", texts(v), "+16 more at 52-60")
v = Tr.lines({ level = 59, preraid = { owned = 16, total = 16, now = {}, later = { count = 0 } } })
T.eq("level 59 all owned", v.header, "Pre-raid BiS 16/16 · Lv 59")
T.eq("level 59 nothing to list", #v.lines, 0)
-- No more than 8 target lines; the rest go into the summary.
local many = {}
for i = 1, 11 do many[i] = { id = i, name = "Item " .. i, where = "Zone" } end
v = Tr.lines({ level = 58, preraid = { owned = 0, total = 14, now = many, later = { count = 3, min = 59, max = 60 } } })
T.eq("level 58 capped", #v.lines, 9)
T.eq("level 58 overflow summed", v.lines[9].text, "+6 more")
-- Collapsed: header only. No data or spec: the header still says where you are.
v = Tr.lines({ level = 55, preraid = pre, collapsed = true })
T.eq("collapsed 55: header only", #v.lines, 0)
v = Tr.lines({ level = 55, badge = "No gear data" })
T.eq("no data at 55", v.header, "Pre-raid BiS · Lv 55 · No gear data")
-- A spec to choose from 50: the list needs one.
v = Tr.lines({ level = 52, specChoices = { { label = "Cat", spec = "FERAL_CAT" } }, collapsed = true })
T.eq("choose spec at 52", v.lines[1] and v.lines[1].text, "Choose spec:")

-- At 60 the header carries the readiness % (rounded) and the data status badge.
v = Tr.lines({ level = 60, prep = 0.874, badge = "SimGear live" })
T.eq("header", v.header, "Prep 87% · SimGear live")
v = Tr.lines({ level = 60, prep = 0.875, badge = "Snapshot" })
T.eq("rounds half up", v.header, "Prep 88% · Snapshot")
v = Tr.lines({ level = 60, prep = nil, badge = "Est. weights" })
T.eq("no score -> no number", v.header, "Prep: not scored · Est. weights")
v = Tr.lines({ level = 60, prep = 1, badge = "Snapshot · Est. weights" })
T.eq("longest header", v.header, "Prep 100% · Snapshot · Est. weights")
-- In a raid the badge stays in the hover only (P5b): the header is the two scores.
v = Tr.lines({ level = 60, prep = 0.85, raidNow = 0.72, inRaid = true, badge = "Snapshot · Est. weights" })
T.eq("raid: no badge", v.header, "Raid now 72% · Prep 85%")
v = Tr.lines({ level = 60, prep = nil, inRaid = true, badge = "No gear data" })
T.eq("raid, not scored: no badge", v.header, "Prep: not scored")

-- Blockers first, as Attune gives them, with chain progress; at most 3, then "+n more".
local ony = { text = "Blocked: Drakefire Amulet missing for Onyxia", done = 3, total = 16, next = "Marshal Windsor" }
local bank = { text = "Blocked: Drakefire Amulet is in your bank (carry it into Onyxia)" }
v = Tr.lines({ level = 60, prep = 0.5, blockers = { ony, bank } })
T.eq("blocker lines", texts(v), "Blocked: Drakefire Amulet missing for Onyxia (3/16, next: Marshal Windsor) | Blocked: Drakefire Amulet is in your bank (carry it into Onyxia)")
T.eq("blocker kind", v.lines[1].kind, "blocker")
local five = {}
for i = 1, 5 do five[i] = { text = "Blocked: raid " .. i } end
v = Tr.lines({ level = 60, prep = 0.5, blockers = five })
T.eq("capped at 3 + more", texts(v), "Blocked: raid 1 | Blocked: raid 2 | Blocked: raid 3 | +2 more")

-- Consumables short for raid night come next, as have/need; full, None and unknown slots are left out.
local cons = {
  { slot = "flask", item = { name = "Flask of the Titans" }, have = 2, need = 2 },
  { slot = "agility", item = { name = "Elixir of the Mongoose" }, have = 1, need = 3 },
  { slot = "food", item = nil, have = 0, need = 0 },                        -- None
  { slot = "strength", item = { name = "Juju Power" }, unknown = true, have = 0, need = 0 },
}
v = Tr.lines({ level = 60, prep = 0.5, blockers = { bank }, consumables = cons })
T.eq("blockers then consumables", texts(v), "Blocked: Drakefire Amulet is in your bank (carry it into Onyxia) | Elixir of the Mongoose 1/3")
T.eq("consumable kind", v.lines[2].kind, "consumable")

-- Gear to-dos last (Readiness steps, already biggest first), at most 8, each with its gain in %.
local todos = { { label = "Superior Agility on bracers", gain = 0.03 }, { label = "Hand of Justice", gain = 0.004 } }
v = Tr.lines({ level = 60, prep = 0.5, consumables = cons, todos = todos })
T.eq("consumables then gear", texts(v), "Elixir of the Mongoose 1/3 | Superior Agility on bracers (+3%) | Hand of Justice (+<1%)")
T.eq("gear kind", v.lines[2].kind, "gear")

-- A line about an item carries its ID, so hovering it can show the item's tooltip.
v = Tr.lines({ level = 60, prep = 0.5, consumables = { { slot = "buff", item = { id = 13452, name = "Elixir of the Mongoose" }, have = 1, need = 3 } },
  todos = { { label = "Hand of Justice", gain = 0.01, id = 11815 }, { label = "Crusader on weapon", gain = 0.02 } } })
T.eq("consumable item id", v.lines[1].itemID, 13452)
T.eq("gear item id", v.lines[2].itemID, 11815)
T.eq("enchant line has none", v.lines[3].itemID, nil)
-- A pooled row (Dark and Demonic Runes) shows the pool's label, not the first member's name.
v = Tr.lines({ level = 60, prep = 0.5, consumables = { { slot = "potion", item = { id = 12662, name = "Demonic Rune" },
  label = "Demonic or Dark Rune", pool = { 12662, 20520 }, have = 4, need = 9 } } })
T.eq("pooled consumable label", v.lines[1].text, "Demonic or Dark Rune 4/9")
local ten = {}
for i = 1, 10 do ten[i] = { label = "Item " .. i, gain = 0.01 } end
v = Tr.lines({ level = 60, prep = 0.5, todos = ten })
T.eq("gear capped at 8", #v.lines, 8)
T.eq("gear keeps order", v.lines[8].text, "Item 8 (+1%)")

-- In a raid: "Raid now" beside "Prep" in the header, and the tracker collapses to it.
v = Tr.lines({ level = 60, prep = 0.91, raidNow = 0.82, inRaid = true, badge = "SimGear live", consumables = cons, todos = todos })
T.eq("raid header", v.header, "Raid now 82% · Prep 91%")
T.eq("raid collapses", #v.lines, 0)
-- Collapsed by the player (and on first run): header only.
v = Tr.lines({ level = 60, prep = 0.5, collapsed = true, todos = todos })
T.eq("collapsed header", v.header, "Prep 50%")
T.eq("collapsed lines", #v.lines, 0)

-- Spec unclear: a one-line prompt with buttons comes first, and shows even while collapsed.
local choices = { { label = "Cat", spec = "FERAL_CAT" }, { label = "Bear", spec = "FERAL_BEAR" } }
v = Tr.lines({ level = 60, specChoices = choices, blockers = { bank }, collapsed = true })
T.eq("prompt first", v.lines[1] and v.lines[1].text, "Choose spec:")
T.eq("prompt kind", v.lines[1] and v.lines[1].kind, "choose")
T.eq("buttons", v.lines[1] and v.lines[1].buttons and (v.lines[1].buttons[1].label .. "/" .. v.lines[1].buttons[2].spec), "Cat/FERAL_BEAR")
T.eq("collapsed: only the prompt", #v.lines, 1)
v = Tr.lines({ level = 60, specChoices = choices, blockers = { bank } })
T.eq("expanded: prompt then blockers", texts(v), "Choose spec: | Blocked: Drakefire Amulet is in your bank (carry it into Onyxia)")

T.done()
