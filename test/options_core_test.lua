-- The options window in the addon (UI.lua on Options.lua's rules), built through tools/smoke.lua's stubs and real
-- SimGear Druid data (feral cat, no equipment sets): which controls live on which tab, the last tab remembered,
-- the Jujus box's meaning, Restore defaults, the consumable picks group and the Custom weights panel's row.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
-- The game's Settings, to see whether Prepped registers its stub page there (it mustn't until a taint test passes).
local registered = {}
_G.Settings = {
  RegisterCanvasLayoutCategory = function(frame, name) return { frame = frame, name = name } end,
  RegisterAddOnCategory = function(cat) registered[#registered + 1] = cat end,
}
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local UI, Core = ns.UI, ns.Core
local O = PreppedOptions
-- Core.changed recomputes at once from here: first run what smoke's timer stub still holds (smoke.lua's `timers`).
local _, queued = debug.getupvalue(_G.C_Timer.After, 1)
while #queued > 0 do table.remove(queued, 1)() end
_G.C_Timer.After = function(_, fn) fn() end

-- Saved: the last tab and the picks group's state are account-wide, and a value that isn't one goes.
do
  local db = ns.SavedVars.load({ optionsTab = "about", optionsOpen = { picks = "yes", other = true } }, {})
  T.eq("saved: unknown tab dropped", db.optionsTab, nil)
  T.eq("saved: broken open flag dropped", db.optionsOpen.picks, nil)
  db = ns.SavedVars.load({ optionsTab = "display", optionsOpen = { picks = true } }, {})
  T.eq("saved: tab kept", db.optionsTab, "display")
  T.eq("saved: picks open kept", db.optionsOpen.picks, true)
end

-- Which controls live on which tab.
local where = {
  gear = { "setups", "Reputation items", "Profession BoP items", "PvP rank items", "Darkmoon Faire items",
    "Nexus Crystal enchants", "Raid loot", "Onyxia's Lair", "Hyjal Summit", "Barrow Deeps" },
  consumables = { "Count consumables", "Raid night", "Include Winterspring Jujus", "picks" },
  display = { "Show tracker", "Lock position", "Size", "Reset positions", "Buff bar", "Prepped lines on item tooltips",
    "Other specs and setups only while Shift is held", "Chat alert when a BiS item drops", "Restore defaults" },
}
for tab, names in pairs(where) do
  T.eq("page " .. tab, O.pages[tab] ~= nil, true)
  for _, name in ipairs(names) do
    T.eq(tab .. " has " .. name, O.pages[tab] and O.pages[tab].controls[name] ~= nil, true)
    for other in pairs(where) do
      if other ~= tab then T.eq(other .. " lacks " .. name, O.pages[other].controls[name], nil) end
    end
  end
end

-- Raid loot (owner 2026-12-10): a box of its own under the filters, one tick per raid, off by default. Unlike the
-- filters above it, a tick counts the raid's drops (filters.<raid> = true).
do
  local gear = O.pages.gear.controls
  for _, r in ipairs({ { "Onyxia's Lair", "onyxia" }, { "Hyjal Summit", "hyjal" }, { "Barrow Deeps", "barrow" } }) do
    local c = gear[r[1]]
    T.eq(r[1] .. ": unticked by default", c.get(), false)
    c.set(true)
    T.eq(r[1] .. ": ticked counts it", ns.cdb.filters[r[2]], true)
    c.set(false)
    T.eq(r[1] .. ": unticked again", ns.cdb.filters[r[2]], false)
  end
  local lines = {}
  local add, setText = GameTooltip.AddLine, GameTooltip.SetText
  GameTooltip.SetText = function(_, s) lines[#lines + 1] = s end
  GameTooltip.AddLine = function(_, s) lines[#lines + 1] = s end
  gear["Raid loot"].scripts.OnEnter(gear["Raid loot"])
  GameTooltip.AddLine, GameTooltip.SetText = add, setText
  T.eq("Raid loot help: title", lines[1], "Raid loot")
  T.eq("Raid loot help", lines[2], "Ticked raids' loot counts toward BiS.")
  -- The page is tall enough for it: the setups table, the filters (three rows) and the raid box (two rows).
  O.refresh()
  T.eq("gear page holds the Raid loot box", O.pages.gear.need, -(O.setups.bottom - 10) + (22 + 3 * 24 + 8) + (22 + 2 * 24 + 8))
end

-- First open: Gear, nothing saved until a tab is chosen.
T.eq("first open: gear", O.tab, "gear")
T.eq("first open: gear page shown", O.pages.gear.shown, true)
T.eq("first open: display hidden", O.pages.display.shown, false)
UI.selectTab("display")
T.eq("chosen tab saved", ns.db.optionsTab, "display")
T.eq("display shown", O.pages.display.shown, true)
T.eq("gear hidden", O.pages.gear.shown, false)
-- Closed and opened again: the last tab.
UI.toggleOptions()
T.eq("closed", O.shown, false)
UI.selectTab("gear") -- while closed, as another character might have left it
ns.db.optionsTab = "consumables"
UI.toggleOptions()
O.scripts.OnShow(O)
T.eq("reopens on the saved tab", O.tab, "consumables")
T.eq("consumables page shown", O.pages.consumables.shown, true)

-- Jujus: "Include", so ticked means counted; the saved filter keeps its meaning (true = left out).
local juju = O.pages.consumables.controls["Include Winterspring Jujus"]
T.eq("Jujus left out by default: unticked", juju.get(), false)
juju.set(true)
T.eq("ticked: filter off", ns.cdb.filters.juju, false)
juju.set(false)
T.eq("unticked: filter on", ns.cdb.filters.juju, true)

-- Restore defaults: tooltipShift too; the window's own state (tab, picks open) stays.
ns.db.tooltipShift = true
ns.db.optionsOpen = { picks = true }
ns.cdb.filters.juju = false
Core.restoreDefaults()
T.eq("restore: Shift-only off", ns.db.tooltipShift, nil)
T.eq("restore: Jujus left out again", ns.cdb.filters.juju, true)
T.eq("restore: tab kept", ns.db.optionsTab, "consumables")
T.eq("restore: picks open kept", ns.db.optionsOpen.picks, true)
T.eq("restore popup names the scope", StaticPopupDialogs.PREPPED_RESTORE_DEFAULTS.text,
  "Restore Prepped's options to their defaults?\n\nThis resets display settings for all characters and this "
  .. "character's spec, weights, filters and consumables. Slot picks and Custom weight values are kept.")

-- Consumable picks: named for whose they are, closed by default with a summary, the state remembered.
ns.db.optionsOpen = {}
ns.cdb.groupSpec[ns.Core.talentGroup()] = "FERAL_CAT" -- Restore defaults cleared the chosen spec
Core.changed(true)
O.refresh()
local picks = O.pages.consumables.controls.picks
T.eq("picks title", picks.title.text, "Picks for Feral (Cat)")
T.eq("picks closed by default", picks.rowsShown, false)
T.eq("closed summary", (picks.summary.text or ""):match("^%d+ stats? · all Best for you$") ~= nil, true)
picks.toggle()
T.eq("opened: saved", ns.db.optionsOpen.picks, true)
T.eq("opened: rows shown", picks.rowsShown, true)
T.eq("opened: first row shown", picks.rows[1].label.shown and type(picks.rows[1].label.text), "string")
T.eq("opened: best label", (picks.rows[1].d.bestLabel or ""):match("^Best") ~= nil, true)
picks.toggle()
T.eq("closed again", ns.db.optionsOpen.picks, false)
-- The Flask choice is always there, even for a spec no flask scores for (cat: the sims give Stamina nothing), so a
-- flask can still be picked on purpose; a picked flask worth 0 points is planned and shown.
T.eq("flask choice: first row", picks.rows[1].label.text, "Flask")
do -- under smoke's stubs the dropdown is the cycling button (no SetupMenu), which keeps its choice's ranked list
  local names = {}
  for _, e in ipairs(picks.rows[1].d.ranked or {}) do names[#names + 1] = e.name end
  -- Every flask open to a cat, best first: the Natural flasks (owner 2026-12-14) and Titans.
  T.eq("flask choice: Titans offered", table.concat(names, "|"):find("Flask of the Titans", 1, true) ~= nil, true)
  T.eq("flask choice: Natural flasks offered", #names, 5)
end
local function titansRow()
  for _, r in ipairs(Core.view.state.consumables or {}) do if r.item and r.item.id == 13510 then return r end end
end
T.eq("flask: none planned for cat by default", titansRow(), nil)
local pkey = Core.pickKey("FERAL_CAT")
ns.cdb.consumables[pkey] = ns.cdb.consumables[pkey] or {}
ns.cdb.consumables[pkey].flask = 13510
Core.changed(true)
local titans = titansRow()
T.eq("flask: picked Titans shown", titans and titans.slot, "flask")
T.eq("flask: picked Titans worth 0", titans and titans.max, 0)
ns.cdb.consumables[pkey].flask = nil
Core.changed(true)
-- Counting off: the rest of the tab hides.
ns.cdb.trackConsumables = false
O.refresh()
T.eq("counting off: body hidden", O.pages.consumables.controls["Raid night"].container.shown, false)
ns.cdb.trackConsumables = true
O.refresh()
T.eq("counting on: body shown", O.pages.consumables.controls["Raid night"].container.shown, true)

-- Custom weights panel: follows the row set to Custom, not only the scored one, and shows on Gear only.
UI.selectTab("gear")
Core.addSetup("Bear", "FERAL_BEAR")
O.refresh()
local panel = PreppedWeights
T.eq("panel hidden: nothing on Custom", panel.shown, false)
local bear = O.setups.rows[1]
T.eq("row 1 is the Bear setup", bear.name.text, "Bear |cff999999(no set)|r")
-- The AoE box's hover says ticking it leaves the sim (P9, #88), in orange.
do
  local lines = {}
  local add = GameTooltip.AddLine
  GameTooltip.AddLine = function(_, line, r, g, b) lines[#lines + 1] = { line, r, g, b } end
  bear.aoe.scripts.OnEnter(bear.aoe)
  GameTooltip.AddLine = add
  local last = lines[#lines] or {}
  T.eq("AoE hover: no sim yet", last[1], "There's no AoE sim yet, so a setup with this ticked ranks its gear by stat weights instead of the sim.")
  T.eq("AoE hover: orange", last[2] == 1 and last[3] == 0.5 and last[4] == 0.25, true)
end
bear.weights.onPick("custom")
Core.changed(true)
O.refresh()
T.eq("panel shown for a setup that isn't worn", panel.shown, true)
T.eq("panel title", panel.title.text, "Custom weights · Bear")
local key = ns.Setups.key(ns.cdb.setups[1])
local box = panel.rows[1].box
box:SetText("3")
box.scripts.OnEditFocusLost(box)
T.eq("edit saves to the Bear setup", ns.cdb.customWeights[key] and ns.cdb.customWeights[key][box.stat], 3)
T.eq("the scored spec's Custom weights untouched", ns.cdb.customWeights.FERAL_CAT, nil)
UI.selectTab("display")
T.eq("panel hidden off Gear", panel.shown, false)
UI.selectTab("gear")
T.eq("panel back on Gear", panel.shown, true)
-- The other gear row (the scored spec) set to Custom too: the panel moves to it.
local other = O.setups.rows[2]
other.weights.onPick("custom")
Core.changed(true)
O.refresh()
T.eq("panel follows the last row set", panel.title.text, "Custom weights · Feral (Cat)")

-- The slot panel badge opens straight to Gear (UI.showOptions with a tab), shown or not.
UI.selectTab("display")
UI.showOptions("gear")
T.eq("showOptions(tab): that tab", O.tab, "gear")
T.eq("showOptions(tab): saved", ns.db.optionsTab, "gear")

-- Settings stub (Esc > Options > AddOns): built, but not registered on load.
T.eq("stub off: nothing registered on load", #registered, 0)
local hidden
_G.SettingsPanel = { IsShown = function() return true end }
_G.HideUIPanel = function(f) hidden = f end
local cat = UI.settingsStub()
T.eq("stub registers one page when asked", #registered == 1 and cat.name, "Prepped")
UI.toggleOptions() -- closed
cat.frame.open.scripts.OnClick(cat.frame.open)
T.eq("stub button closes Settings", hidden, _G.SettingsPanel)
T.eq("stub button opens the window", O.shown, true)

if Core.lastError then print("ERROR: " .. tostring(Core.lastError)) end
T.eq("no Lua error", Core.lastError, nil)
arg = { [0] = testName }
T.done()
