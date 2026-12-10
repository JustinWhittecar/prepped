local T = dofile("test/lib.lua")
local ns = T.load({}, "Sim.lua", "Leveling.lua", "SlotPanel.lua")
local SP = ns.SlotPanel

local function item(name, sources, slot) return { name = name, sources = sources or {}, slot = slot } end
local function b(id, name, points, sources, slot) return { id = id, item = item(name, sources, slot), points = points } end
local function byInv(rows) local o = {} for _, r in ipairs(rows) do o[r.inv] = r end return o end

-- Paper-doll order, left column then right then weapons.
local panel = SP.build({ spec = "FERAL_CAT", state = { badge = "SimGear live" }, slotData = { bis = {}, worn = {}, total = 100 } })
local order = {}
for i, r in ipairs(panel.rows) do order[i] = r.inv end
T.eq("order", table.concat(order, ","), "1,2,3,15,5,9,10,6,7,8,11,12,13,14,16,17,18")
T.eq("labels", panel.rows[11].label .. "/" .. panel.rows[12].label, "Ring 1/Ring 2")
T.eq("badge kept", panel.badge, "SimGear live")

-- A slot: % of BiS from the points worn, the gain as a share of the whole readiness total.
local bis = { [1] = b(100, "Helm of Bis", 40, { { type = "boss", name = "Rend", zone = "Blackrock Spire" } }) }
local worn = { [1] = { id = 7, name = "Old Helm", points = 30 } }
local rows = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)
local head = rows[1]
T.near("head pct", head.pct, 0.75)
T.eq("head pct text", head.pctText, "75%")
T.near("head gain", head.gain, 10 / 200)
T.eq("head gain text", head.gainText, "+5%")
T.eq("head not bis", head.isBis, false)
T.eq("head bis name", head.bisName, "Helm of Bis")
T.eq("head source", head.source, "Boss: Rend (Blackrock Spire)")
T.eq("head worn name", head.wornName, "Old Helm")

-- Wearing the BiS: a star (colour never carries it alone), 100%, no gain line.
worn[1] = { id = 100, name = "Helm of Bis", points = 40 }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
T.eq("bis star", head.isBis, true)
T.eq("bis name starred", head.bisText, "★ Helm of Bis")
T.eq("bis pct", head.pctText, "100%")
T.eq("bis no gain", head.gainText, "")
-- A worn item better than BiS (it can't be a target, say) caps at 100%, never a negative gain.
worn[1] = { id = 8, name = "Raid Helm", points = 55 }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
T.eq("capped pct", head.pctText, "100%")
T.eq("capped gain", head.gainText, "")
-- A tiny gain still shows as a gain.
worn[1] = { id = 9, name = "Close Helm", points = 39.5 }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
T.eq("tiny gain", head.gainText, "+<1%")

-- An item Prepped can't read: no number, ever.
worn[1] = { id = 9, unread = true }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
T.eq("unread pct", head.pct, nil)
T.eq("unread text", head.pctText, "Not scored by Prepped")
T.eq("unread gain", head.gainText, "")
-- Empty slot: 0% and the whole BiS as the gain.
worn[1] = nil
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
T.eq("empty pct", head.pctText, "0%")
T.eq("empty gain", head.gainText, "+20%")
T.eq("empty worn", head.wornName, nil)
-- A slot with no target.
rows = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = {}, total = 200 } }).rows)
T.eq("no target text", rows[2].pctText, "No target")
T.eq("no target bis", rows[2].bisText, "No target for this slot")

-- A target worth nothing to the spec (an idol for the wrong form): no % to claim.
rows = byInv(SP.build({ state = {}, slotData = { bis = { [18] = b(400, "Idol", 0) }, worn = {}, total = 200 } }).rows)
T.eq("zero target pct", rows[18].pctText, "")
T.eq("zero target gain", rows[18].gainText, "")

-- Rings: a worn BiS ring counts in whichever slot it sits; the other BiS goes to the other slot.
bis = { [11] = b(201, "Ring A", 20), [12] = b(202, "Ring B", 10) }
worn = { [11] = { id = 50, name = "Ring X", points = 5 }, [12] = { id = 201, name = "Ring A", points = 20 } }
rows = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 100 } }).rows)
T.eq("ring 2 holds A", rows[12].bisName, "Ring A")
T.eq("ring 2 is bis", rows[12].isBis, true)
T.eq("ring 1 gets B", rows[11].bisName, "Ring B")
T.eq("ring 1 pct", rows[11].pctText, "50%")
T.eq("ring 1 gain", rows[11].gainText, "+5%")
-- Prepped's own BiS for a ring or trinket (the pick menu's "Prepped's BiS", a pin's "Prepped's BiS:" line) pairs the
-- same way, so it names the item the row does. The sim puts A in ring 1; you wear A in ring 2.
local auto = { [11] = bis[11], [12] = bis[12] }
T.eq("paired: ring 2 is A, where you wear it", SP.pairedFor(auto, worn, 12).id, 201)
T.eq("paired: ring 1 is B", SP.pairedFor(auto, worn, 11).id, 202)
T.eq("paired: nothing worn keeps the list's order", SP.pairedFor(auto, {}, 11).id, 201)
T.eq("paired: other slots as listed", SP.pairedFor({ [1] = bis[11] }, worn, 1).id, 201)
-- Pinned trinket 2: the "Prepped's BiS:" line names the BiS the row would show, not the list's slot 14 item.
local tBis = { [13] = b(301, "Hand", 20), [14] = b(302, "Breadth", 18) }
local tWorn = { [13] = { id = 302, name = "Breadth", points = 18 }, [14] = { id = 303, name = "Heart", points = 15 } }
local tPick = b(304, "Pick", 16)
tPick.locked = true
local tRows = byInv(SP.build({ state = {}, slotData = { bis = { [13] = tBis[14], [14] = tPick },
  auto = tBis, worn = tWorn, total = 100 } }).rows)
T.eq("pinned trinket 2: Prepped's BiS is the pair's other item", tRows[14].autoName, "Hand")

-- A two-hander as BiS: the main hand row weighs both hands' worn points, the off hand row says why it's empty.
bis = { [16] = b(300, "Big Staff", 50, nil, "INVTYPE_2HWEAPON") }
worn = { [16] = { id = 60, name = "Mace", points = 20 }, [17] = { id = 61, name = "Lamp", points = 5 } }
rows = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 100 } }).rows)
T.eq("2h main pct", rows[16].pctText, "50%")
T.eq("2h main gain", rows[16].gainText, "+25%")
T.eq("2h off text", rows[17].bisText, "Two-hander: see main hand")
T.eq("2h off no pct", rows[17].pctText, "")
T.eq("2h off no gain", rows[17].gainText, "")

-- Sources: SimGear's records and Prepped's own { text } ones; the first two, then "+n more".
T.eq("quest src", SP.sourceText({ type = "quest", name = "Foo", zone = "Bar", level = 58 }), "Quest: Foo (Bar, Lv58)")
T.eq("drop chance", SP.sourceText({ type = "drop", name = "Mob", zone = "Strat", chance = 0.05 }), "Drop: Mob (Strat) 5.0%")
T.eq("crafted", SP.sourceText({ type = "crafted", name = "Leatherworking" }), "Crafted: Leatherworking")
-- A craft names the skill it takes; one that can be traded can also be bought.
local cloak = { type = "crafted", name = "Tailoring", skill = 280 }
T.eq("crafted with skill", SP.sourceText(cloak), "Crafted: Tailoring 280")
T.eq("tradable craft", SP.sourceText(cloak, true), "Crafted: Tailoring 280 · or Auction House")
T.eq("tradable only for crafts", SP.sourceText({ type = "quest", name = "Foo" }, true), "Quest: Foo")
T.eq("sources text passes it on", SP.sourcesText({ sources = { cloak } }, true), "Crafted: Tailoring 280 · or Auction House")
-- The slot panel: a craft not bound on pickup (view.slotData.bop) says Auction House; a bound one doesn't.
local craftBis = { [15] = b(18413, "Cloak of Warding", 10, { cloak }) }
T.eq("panel: tradable craft", byInv(SP.build({ state = {}, slotData = { bis = craftBis, worn = {}, total = 100, bop = {} } }).rows)[15].source,
  "Crafted: Tailoring 280 · or Auction House")
T.eq("panel: bind-on-pickup craft", byInv(SP.build({ state = {}, slotData = { bis = craftBis, worn = {}, total = 100, bop = { [18413] = true } } }).rows)[15].source,
  "Crafted: Tailoring 280")
T.eq("world", SP.sourceText({ type = "world", note = "World drop from level 50-60 NPCs" }), "World drop from level 50-60 NPCs")
T.eq("prepped text", SP.sourceText({ kind = "vendor", text = "Pix, Booty Bay · 100 Reals" }), "Pix, Booty Bay · 100 Reals")
T.eq("many", SP.sourcesText({ sources = { { text = "A" }, { text = "B" }, { text = "C" } } }), "A; B; +1 more")
T.eq("none", SP.sourcesText({ sources = {} }), "Source unknown")
-- A PvP rank item (#72) names the rank it needs, after its sources.
local captain = { type = "vendor", name = "Captain O'Neal", zone = "Alliance PVP Barracks" }
T.eq("pvp rank", SP.sourcesText({ pvpRank = 14, sources = { captain } }), "Vendor: Captain O'Neal (Alliance PVP Barracks) · needs PvP Rank 14")
T.eq("pvp rank, no source", SP.sourcesText({ pvpRank = 8, sources = {} }), "Source unknown · needs PvP Rank 8")
T.eq("pvp rank after more", SP.sourcesText({ pvpRank = 12, sources = { { text = "A" }, { text = "B" }, { text = "C" } } }), "A; B; +1 more · needs PvP Rank 12")
T.eq("pvp without a rank: as before", SP.sourcesText({ pvp = true, sources = { captain } }), "Vendor: Captain O'Neal (Alliance PVP Barracks)")
-- A record with neither text nor type (a Forever item with no source note) never prints "nil: ...".
T.eq("empty record", SP.sourceText({ kind = "forever" }), "Source unknown")
T.eq("only empty records", SP.sourcesText({ sources = { { kind = "forever" } } }), "Source unknown")
T.eq("empty record skipped", SP.sourcesText({ sources = { { kind = "forever" }, { text = "A" } } }), "A")

-- No data at all: the badge says why and there are no rows to draw.
local note = { backupTitle = "Prepped Backup - Druid" }
panel = SP.build({ state = { badge = "No gear data", dataNote = note } })
T.eq("no data rows", #panel.rows, 0)
T.eq("no data badge", panel.badge, "No gear data")
T.eq("data note passed on, for the badge's hover", panel.dataNote, note)

-- The selected slot's detail lines: worn, BiS, gain, source.
bis = { [1] = b(100, "Helm of Bis", 40, { { kind = "reputation", text = "Argent Dawn, Revered" } }) }
worn = { [1] = { id = 7, name = "Old Helm", points = 30 } }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
local d = SP.detail(head)
local texts = {}
for i, l in ipairs(d) do texts[i] = l.text end
T.eq("detail", table.concat(texts, " | "),
  "Head | Worn: Old Helm (75% of BiS) | BiS: Helm of Bis | Upgrade: +5% readiness | Source: Argent Dawn, Revered")
worn[1] = { id = 100, name = "Helm of Bis", points = 40 }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
texts = {}
for i, l in ipairs(SP.detail(head)) do texts[i] = l.text end
T.eq("detail bis", table.concat(texts, " | "), "Head | Worn: ★ Helm of Bis (BiS) | Source: Argent Dawn, Revered")
worn[1] = { id = 9, unread = true }
head = byInv(SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 200 } }).rows)[1]
texts = {}
for i, l in ipairs(SP.detail(head)) do texts[i] = l.text end
T.eq("detail unread", texts[2], "Worn: item 9 (Not scored by Prepped)")

-- Below 60 (#73): the same rows, a status cell (where you have it, else when you can use it) in place of % of BiS
-- and gain, and no gain or % anywhere in the detail.
do
  local quest = { { type = "quest", level = 60, zone = "Ironforge", name = "Saving the Best for Last" } }
  local lbis = {
    [1] = { id = 201, item = { name = "Feralheart Cap", req = 0, sources = quest }, points = 50 },
    [2] = { id = 202, item = { name = "Amulet", req = 60, sources = {} }, points = 30 },
    [8] = { id = 208, item = { name = "Swiftwalker Boots", req = 54, sources = {} }, points = 30 },
    [15] = { id = 215, item = { name = "Cape of the Black Baron", req = 58, sources = {} }, points = 30 },
    [18] = { id = 218, item = { name = "Idol of Ferocity", req = 0, sources = {} }, points = 10 },
    [5] = { id = 205, item = { name = "Tunic", req = 56, sources = {} }, points = 40 },
    [7] = { id = 207, item = { name = "Woolies", req = 52, sources = {} }, points = 40 },
  }
  local lworn = { [5] = { id = 205, points = 40 }, [8] = { id = 9, points = 5 } }
  for _, level in ipairs({ 30, 55, 59 }) do
    local lp = SP.build({ state = { level = level, badge = "SimGear live" },
      slotData = { bis = lbis, worn = lworn, total = 300, places = { [205] = "worn", [208] = "bags", [207] = "bank" }, level = level } })
    local rows = byInv(lp.rows)
    T.eq("lv" .. level .. " rows", #lp.rows, 17)
    T.eq("lv" .. level .. " legend", lp.legend, "★ BiS · ⚑ your pick · status")
    T.eq("lv" .. level .. " provenance", lp.provenance, "Rankings: estimated from weights · Pre-raid targets (Lv " .. level .. ")")
    T.eq("lv" .. level .. " worn", rows[5].pctText, "✓ worn")
    T.eq("lv" .. level .. " bags", rows[8].pctText, "✓ bags")
    T.eq("lv" .. level .. " bank", rows[7].pctText, "✓ bank")
    T.eq("lv" .. level .. " quest", rows[1].pctText, "quest Lv60")
    T.eq("lv" .. level .. " neck", rows[2].pctText, "Lv60")
    T.eq("lv" .. level .. " idol", rows[18].pctText, "now")
    T.eq("lv" .. level .. " back", rows[15].pctText, level >= 58 and "now" or "Lv58")
    T.eq("lv" .. level .. " no gain", rows[8].gainText, "")
    T.eq("lv" .. level .. " no pct", rows[8].pct, nil)
    T.eq("lv" .. level .. " source kept", rows[1].source, "Quest: Saving the Best for Last (Ironforge, Lv60)")
    T.eq("lv" .. level .. " no target", rows[3].pctText, "No target")
    T.eq("lv" .. level .. " is BiS", rows[5].isBis, true)
    local detail = {}
    for i, l in ipairs(SP.detail(rows[8])) do detail[i] = l.text end
    T.eq("lv" .. level .. " detail no %", table.concat(detail, " | "), "Feet | Worn: item 9 | BiS: Swiftwalker Boots | Source: Source unknown")
    T.eq("lv" .. level .. " preraid flag", lp.preraid, true)
  end
  -- At 60 the panel is the readiness one again.
  local at60 = SP.build({ state = { level = 60, badge = "SimGear live" }, slotData = { bis = lbis, worn = lworn, total = 300, level = 60 } })
  T.eq("lv60 pct back", byInv(at60.rows)[8].pctText, "17%")
  T.eq("lv60 not preraid", at60.preraid, nil)
end
panel = SP.build({ state = { level = 60, badge = "No gear data", dataNote = { backupTitle = "Prepped Backup - Druid" } } })
T.eq("no data note", panel.note, 'No gear data. Install SimGear Forever from CurseForge, or turn on "Prepped Backup - Druid" in the AddOns list.')

-- The slot shown before any hover: the one with the biggest gain, else the first.
bis = { [1] = b(100, "Helm", 40), [5] = b(101, "Chest", 60) }
worn = { [1] = { id = 7, points = 30 }, [5] = { id = 8, points = 20 } }
panel = SP.build({ state = {}, slotData = { bis = bis, worn = worn, total = 100 } })
T.eq("default biggest gain", SP.defaultSlot(panel.rows), 5)
T.eq("default first when none", SP.defaultSlot(SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1 } }).rows), 1)
T.eq("default none without rows", SP.defaultSlot({}), nil)

-- Badge help: what each status means, for the hover (the tracker header's and the slot panel badge's). note: Core's
-- state.dataNote: whether SimGear is installed, the snapshot's SimGear version and date, the class's backup title.
local EST = "SimGear's weights for this spec are placeholders, not sims: treat the score as rough."
local snap = { notInstalled = true, simgear = "0.19.2-rc1", date = "6 Dec", backupTitle = "Prepped Backup - Warrior" }
T.eq("help live", SP.badgeHelp("SimGear live"), "Scores use SimGear Forever's data, read live.")
T.eq("help estimated", SP.badgeHelp("Est. weights"), EST)
T.eq("help snapshot, not installed", SP.badgeHelp("Snapshot", snap),
  "SimGear Forever isn't installed, so Prepped is using the copy of its data it ships with (SimGear 0.19.2-rc1, 6 Dec). "
  .. "Install SimGear Forever from CurseForge to keep scores up to date.")
local unread = { notInstalled = false, simgear = "0.19.2-rc1", date = "6 Dec" }
T.eq("help snapshot, unreadable", SP.badgeHelp("Snapshot", unread),
  "Prepped couldn't read SimGear Forever's data, so it's using the copy it ships with (SimGear 0.19.2-rc1, 6 Dec). "
  .. "Updating Prepped or SimGear Forever may fix this.")
T.eq("help snapshot + estimated: both", SP.badgeHelp("Snapshot · Est. weights", unread),
  "Prepped couldn't read SimGear Forever's data, so it's using the copy it ships with (SimGear 0.19.2-rc1, 6 Dec). "
  .. "Updating Prepped or SimGear Forever may fix this.\n" .. EST)
T.eq("help snapshot without a stamp", SP.badgeHelp("Snapshot", { notInstalled = false }),
  "Prepped couldn't read SimGear Forever's data, so it's using the copy it ships with. Updating Prepped or SimGear Forever may fix this.")
T.eq("help snapshot, version only", SP.badgeHelp("Snapshot", { notInstalled = true, simgear = "0.19.2-rc1" }),
  "SimGear Forever isn't installed, so Prepped is using the copy of its data it ships with (SimGear 0.19.2-rc1). "
  .. "Install SimGear Forever from CurseForge to keep scores up to date.")
T.eq("help no data", SP.badgeHelp("No gear data", snap),
  'No gear data. Install SimGear Forever from CurseForge, or turn on "Prepped Backup - Warrior" in the AddOns list.')
T.eq("help no weights", SP.badgeHelp("No weights for this spec"),
  "SimGear Forever has no stat weights for this spec, so Prepped can't score it. Choose Custom stat weights for it in /prep options.")
T.eq("help error", SP.badgeHelp("Error: /prep debug"),
  "Something went wrong. Type /prep debug and include what it shows in a bug report.")
T.eq("help: the raw load reason never shows", SP.badgeHelp("Snapshot", { notInstalled = true, problem = "SimGearForever_Warrior: MISSING" }):find("MISSING"), nil)

-- Your pick: the row marks it (⚑, never colour alone) and the detail names Prepped's own BiS
-- (slotData.auto: Bis.pick without your picks) so you can see what the pick gives up.
local pick = b(15062, "Devilsaur Leggings", 30)
pick.locked = true
local auto = { [7] = b(500, "Stormshroud Pants", 40) }
local legs = byInv(SP.build({ state = {}, slotData = { bis = { [7] = pick }, auto = auto, worn = { [7] = { id = 8, name = "Old Pants", points = 15 } }, total = 200 } }).rows)[7]
T.eq("pick marked", legs.pinned, true)
T.eq("pick text", legs.bisText, "⚑ Devilsaur Leggings")
T.eq("pct against your pick", legs.pctText, "50%")
T.eq("Prepped's BiS kept", legs.autoName, "Stormshroud Pants")
texts = {}
for i, l in ipairs(SP.detail(legs)) do texts[i] = l.text end
T.eq("detail pick", table.concat(texts, " | "),
  "Legs | Worn: Old Pants (50% of your pick) | Your pick: Devilsaur Leggings | Prepped's BiS: Stormshroud Pants | Upgrade: +8% readiness | Source: Source unknown")
-- Wearing your pick: a star and the pick mark both.
legs = byInv(SP.build({ state = {}, slotData = { bis = { [7] = pick }, auto = auto, worn = { [7] = { id = 15062, name = "Devilsaur Leggings", points = 30 } }, total = 200 } }).rows)[7]
T.eq("wearing your pick", legs.bisText, "★ ⚑ Devilsaur Leggings")
texts = {}
for i, l in ipairs(SP.detail(legs)) do texts[i] = l.text end
T.eq("detail wearing pick", texts[2], "Worn: ★ Devilsaur Leggings (your pick)")
T.eq("detail wearing pick, BiS line", texts[3], "Prepped's BiS: Stormshroud Pants")
-- A pick that is also Prepped's BiS: no second line.
legs = byInv(SP.build({ state = {}, slotData = { bis = { [7] = pick }, auto = { [7] = pick }, worn = {}, total = 200 } }).rows)[7]
T.eq("pick = auto: no BiS name", legs.autoName, nil)

-- Sim rankings (slotData.sim = { run, perPoint }): each row shows the worn item's share of the slot's BiS, as the
-- tooltip does (owner 2026-12-09): (ref + diff) / ref, ref the BiS's points at perPoint DPS each (Sim.slotRef; the
-- head's 40 points: 60 DPS). "≈ BiS" for a tie, "~N%" estimated from weights for an item the sim didn't rank; the DPS
-- difference in the detail. The readiness gain stays in weight points.
assert(loadfile("test/fixtures/FERAL_CAT.lua"))("Prepped", ns)
local sim = { run = ns.Sim.run(ns.SimRankings, "FERAL_CAT"), perPoint = 1.5 }
local function simRow(inv, bisTable, wornTable)
  return byInv(SP.build({ state = {}, slotData = { bis = bisTable, worn = wornTable, total = 200, sim = sim } }).rows)[inv]
end
local function detailText(r)
  local out = {}
  for i, l in ipairs(SP.detail(r)) do out[i] = l.text end
  return table.concat(out, " | ")
end
local simBis = { [1] = b(101, "Helm of Bis", 40) }
local h = simRow(1, simBis, { [1] = { id = 104, name = "Old Helm", points = 30 } })
T.eq("sim: % of the slot's BiS", h.pctText, "80%")
T.eq("sim: diff kept", h.simDiff, -12)
T.eq("sim: readiness gain stays in points", h.gainText, "+5%")
T.eq("sim: detail adds the DPS", detailText(h), "Head | Worn: Old Helm (80% of BiS, -12 DPS vs BiS) | BiS: Helm of Bis | Upgrade: +5% readiness | Source: Source unknown")
h = simRow(1, simBis, { [1] = { id = 103, name = "Near Helm", points = 39 } })
T.eq("sim: tie", h.pctText, "≈ BiS")
T.eq("sim: tie detail", detailText(h):match("Worn: [^|]*"), "Worn: Near Helm (≈ BiS, -0.6 DPS) ")
h = simRow(1, simBis, { [1] = { id = 999, name = "Odd Helm", points = 30 } })
T.eq("sim: estimated", h.pctText, "~75%")
T.eq("sim: estimated detail", detailText(h):match("Worn: [^|]*"), "Worn: Odd Helm (~75% of BiS, estimated from weights) ")
h = simRow(1, simBis, { [1] = { id = 101, name = "Helm of Bis", points = 40 } })
T.eq("sim: wearing BiS", h.pctText, "BiS")
T.eq("sim: wearing BiS detail", detailText(h):match("Worn: [^|]*"), "Worn: ★ Helm of Bis (BiS) ")
h = simRow(1, simBis, {})
T.eq("sim: empty slot estimated", h.pctText, "~0%")
local ringRow = simRow(12, { [11] = b(301, "Ring A", 20), [12] = b(302, "Ring B", 20) }, { [12] = { id = 304, name = "Ring X", points = 14 } })
T.eq("sim: ring 2 reads the ring list", ringRow.pctText, "70%")
local mainRow = simRow(16, { [16] = b(501, "Best Sword", 50, nil, "INVTYPE_WEAPON") }, { [16] = { id = 502, name = "Old Sword", points = 30 } })
T.eq("sim: main hand", mainRow.pctText, "60%")
-- A tie that rounds to 0 DPS: the detail says ≈ BiS without ", 0 DPS".
do
  local saved = sim
  sim = { run = { dps = 600, slots = { [1] = { { 101, 0 }, { 105, -0.02, true } } } }, perPoint = 1.5 }
  h = simRow(1, simBis, { [1] = { id = 105, name = "Twin Helm", points = 40 } })
  T.eq("sim: tie at 0 DPS", h.pctText, "≈ BiS")
  T.eq("sim: tie at 0 DPS detail", detailText(h):match("Worn: [^|]*"), "Worn: Twin Helm (≈ BiS) ")
  sim = saved
end
-- A near tie in force (slotData.sim.near: the worn head 104 swapped into BiS for the best set's 101, -1.8 DPS as
-- a set): the worn BiS reads ≈ BiS with the alternative's DPS, not plain BiS.
do
  local saved = sim
  sim = { run = saved.run, perPoint = 1.5, best = { [1] = 101 }, near = { diff = -1.8, swap = { [1] = 104 } } }
  h = simRow(1, { [1] = b(104, "Near Helm Set", 30) }, { [1] = { id = 104, name = "Near Helm Set", points = 30 } })
  T.eq("sim near: worn swapped-in BiS", h.pctText, "≈ BiS")
  T.eq("sim near: detail", detailText(h):match("Worn: [^|]*"), "Worn: ★ Near Helm Set (≈ BiS, -1.8 DPS) ")
  sim = saved
end
-- A BiS worth nothing in weights (Wolfshead Helm's effect) still has its sim difference.
h = simRow(1, { [1] = b(101, "Wolfshead", 0) }, { [1] = { id = 104, name = "Old Helm", points = 30 } })
T.eq("sim: zero-point BiS still compared", h.pctText, "below BiS")
T.eq("sim: zero-point BiS detail", h.simHow, "below BiS, -12 DPS vs BiS")
-- Against your pick: the detail says so.
do
  local pinned = b(101, "Helm of Bis", 40)
  pinned.locked = true
  h = simRow(1, { [1] = pinned }, { [1] = { id = 104, name = "Old Helm", points = 30 } })
  T.eq("sim: against your pick", h.simHow, "80% of your pick, -12 DPS vs your pick")
end

-- Row colours (SlotPanel.tier) on the one scale: gold BiS, purple from 85% of BiS (or ≈ BiS), blue from 50%, grey
-- under it, under the threat floor, or unscored.
T.eq("tier: BiS", SP.tier({ isBis = true }), "gold")
T.eq("tier: tie", SP.tier({ simTie = true, simShare = 0.2 }), "purple")
T.eq("tier: sim 90%", SP.tier({ simShare = 0.9 }), "purple")
T.eq("tier: sim 80%", SP.tier({ simShare = 0.8 }), "blue")
T.eq("tier: sim 40%", SP.tier({ simShare = 0.4 }), "grey")
T.eq("tier: weights 87%", SP.tier({ pct = 0.87 }), "purple")
T.eq("tier: weights 60%", SP.tier({ pct = 0.6 }), "blue")
T.eq("tier: low threat", SP.tier({ simBelowFloor = true, pct = 0.9 }), "grey")
T.eq("tier: no figure", SP.tier({}), "grey")
T.eq("tier: a sim row's share wins over its points", SP.tier({ pct = 0.95, simShare = 0.4 }), "grey")
T.eq("sim row share", simRow(1, simBis, { [1] = { id = 104, name = "Old Helm", points = 30 } }).simShare, 0.8)

-- The legend says what the numbers are: % of BiS by weights, or the sim's DPS difference, ties and estimates.
T.eq("legend: weights", SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1 } }).legend,
  "★ BiS · ⚑ your pick · % of BiS · gain")
local simPanel = SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1, sim = sim } })
T.eq("legend: sim", simPanel.legend, "★ BiS · ⚑ your pick · % of BiS · gain")
-- Its hover explains the sim's marks: the unit, ≈ and the estimated ~.
T.eq("legend help: sim", simPanel.legendHelp,
  "% of BiS: how much of the slot's BiS the worn item is worth, in DPS from the sim with the rest of the best set "
  .. "equipped, where the BiS counts as its weight points at the sim's DPS per point; the slot's details give the DPS "
  .. "difference. ≈ BiS: within the sim's noise of the best item. ~N%: an item the sim didn't rank, estimated from "
  .. "SimGear's weights. Readiness gain (green) is in weight points, as Prep % is.")
T.eq("provenance: sim, short in the header", simPanel.provenance, "wowsims v1.0.25 · 2026-12-06 · Pre-raid")
T.eq("provenance: sim, full in the legend hover", simPanel.provenanceFull, "Rankings: wowsims/forever v1.0.25, run 2026-12-06, Pre-raid, single target")
T.eq("provenance: weights", SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1 } }).provenance, "Rankings: estimated from weights")
T.eq("provenance: sim set aside", SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1, simSetAside = "Custom" } }).provenance,
  "Rankings: estimated from Custom weights (sim set aside)")
T.eq("provenance: no aoe sim", SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1, simMissing = "aoe" } }).provenance,
  "Rankings: estimated from weights (no AoE sim yet)")
T.eq("legend help: weights", SP.build({ state = {}, slotData = { bis = {}, worn = {}, total = 1 } }).legendHelp, nil)

T.done()
