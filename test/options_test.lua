-- The options window's pure rules (Options.lua): which tab opens, the Size labels, the consumable picks'
-- heading and closed summary, the "Best:" labels and which row the Custom weights panel follows.
local T = dofile("test/lib.lua")
local O = T.load({}, "Options.lua").Options

-- Tabs: Gear, Consumables, Display, each with its scope; the saved tab when it's one of them, else Gear.
T.eq("three tabs", #O.TABS, 3)
T.eq("tab 1", O.TABS[1].id .. "/" .. O.TABS[1].label .. "/" .. O.TABS[1].scope, "gear/Gear/this character")
T.eq("tab 2", O.TABS[2].id .. "/" .. O.TABS[2].label .. "/" .. O.TABS[2].scope, "consumables/Consumables/this character")
T.eq("tab 3", O.TABS[3].id .. "/" .. O.TABS[3].label .. "/" .. O.TABS[3].scope, "display/Display/all characters")
T.eq("first open: Gear", O.tabOf(nil), "gear")
T.eq("saved tab kept", O.tabOf("display"), "display")
T.eq("unknown tab: Gear", O.tabOf("about"), "gear")
T.eq("valid ids", O.isTab("consumables") and not O.isTab("x") and not O.isTab(nil), true)

-- Size: the tracker scales the old cycle offered, as percentages.
T.eq("sizes", table.concat(O.SIZES, ","), "0.8,0.9,1,1.1,1.25,1.5")
T.eq("size 100%", O.sizeLabel(1), "100%")
T.eq("size 125%", O.sizeLabel(1.25), "125%")
T.eq("size 80%", O.sizeLabel(0.8), "80%")

-- Buff bar values on the Display tab (the saved values are unchanged).
T.eq("buff bar labels", O.BUFF_BAR[1][1] .. "=" .. O.BUFF_BAR[1][2] .. "," .. O.BUFF_BAR[2][1] .. "=" .. O.BUFF_BAR[2][2]
  .. "," .. O.BUFF_BAR[3][1] .. "=" .. O.BUFF_BAR[3][2], "never=Off,instances=Dungeons and raids,always=Everywhere")

-- Picks heading: the setup's name, else the spec's.
T.eq("picks for a setup", O.picksTitle({ setup = { name = "Cat" } }, "Feral (Cat)"), "Picks for Cat")
T.eq("picks for a spec", O.picksTitle({ key = "FERAL_CAT" }, "Feral (Cat)"), "Picks for Feral (Cat)")
T.eq("picks, nothing scored", O.picksTitle(nil, nil), "Picks")

-- Closed summary: the stat rows (not flask, food, extra food or weapon), then the rows with a pick of yours.
local rows = { { key = "flask" }, { key = "Agility" }, { key = "AttackPower" }, { key = "Strength" }, { key = "food" },
  { key = "extra" }, { key = "weapon" } }
T.eq("summary: all best", O.picksSummary(rows, {}), "3 stats · all Best for you")
T.eq("summary: one pick", O.picksSummary(rows, { flask = 13510 }), "3 stats · 1 your pick")
T.eq("summary: picks", O.picksSummary(rows, { flask = 13510, Agility = "none", food = 21023 }), "3 stats · 3 your picks")
T.eq("summary: a pick for a row not offered doesn't count", O.picksSummary(rows, { Spirit = 1 }), "3 stats · all Best for you")
T.eq("summary: one stat", O.picksSummary({ { key = "Agility" } }, nil), "1 stat · all Best for you")
T.eq("summary: nothing to pick", O.picksSummary({}, {}), "")

-- The "Best for you" entry: the item that fills the row, or the pick under another row that covers it.
T.eq("best: item", O.bestLabel({ name = "Flask of the Titans" }, false), "Best: Flask of the Titans")
T.eq("best: covered", O.bestLabel({ name = "Elixir of the Mongoose" }, true), "Covered by Elixir of the Mongoose")
T.eq("best: nothing fills it", O.bestLabel(nil, false), "Best for you")

-- Custom weights panel: the row last set to Custom while it still is, else the scored row when it's on Custom, else
-- the first row on Custom; nil when none is.
local table1 = { { key = "setup:1", choice = "simgear" }, { key = "setup:2", choice = "custom" }, { key = "FERAL_CAT", choice = "custom" } }
T.eq("panel: last set to Custom", O.customTarget(table1, "FERAL_CAT", "setup:1").key, "FERAL_CAT")
T.eq("panel: last set no longer Custom -> scored", O.customTarget(table1, "setup:1", "FERAL_CAT").key, "FERAL_CAT")
T.eq("panel: scored not Custom -> first Custom row", O.customTarget(table1, nil, "setup:1").key, "setup:2")
T.eq("panel: none on Custom", O.customTarget({ { key = "a", choice = "simgear" } }, "a", "a"), nil)
T.eq("panel: no rows", O.customTarget({}, nil, nil), nil)

T.done()
