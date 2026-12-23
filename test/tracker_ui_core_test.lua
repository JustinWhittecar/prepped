-- The tracker as drawn (UI.refreshTracker) on tools/smoke.lua's stubs: the [+]/[-] at the header's left (#96),
-- a title that never wraps, and "Choose spec:" buttons on their own row (#87).
local T = dofile("test/lib.lua")
local testName = arg and arg[0]

_G.PreppedDB, _G.PreppedCharDB = nil, nil
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" } -- no talents: the spec can't be told, so four spec buttons
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
T.eq("loads without an error", ok, true)
if not ok then realPrint(err) end
local ns = _G.PREPPED_NS
local tracker = _G.PreppedTracker

T.eq("title never wraps", tracker.title.wordWrap, false)

-- [+] while collapsed, [-] while open; the title sits to its right.
ns.cdb.collapsed = true
ns.UI.refreshTracker(ns.Core.view)
T.eq("collapsed: plus", tracker.toggle.normal, "Interface\\Buttons\\UI-PlusButton-Up")
T.eq("toggle shown at 60", tracker.toggle.shown, true)
T.eq("title right of it", tracker.title.point[2], 18)
tracker.toggle.scripts.OnClick(tracker.toggle)
T.eq("click opens", ns.cdb.collapsed, false)
T.eq("open: minus", tracker.toggle.normal, "Interface\\Buttons\\UI-MinusButton-Up")
tracker.toggle.scripts.OnClick(tracker.toggle)
T.eq("click again closes", ns.cdb.collapsed, true)

-- "Choose spec:" then its buttons on the next row, from the left edge.
local choose
for _, l in ipairs(tracker.lines) do if l.shown and l.text == "Choose spec:" then choose = l end end
T.eq("choose spec line drawn", choose ~= nil, true)
local shown = {}
for _, b in ipairs(tracker.buttons) do if b.shown then shown[#shown + 1] = b end end
T.eq("four spec buttons", #shown, 4)
T.eq("first button at the left edge", shown[1].point[2], 8)
T.eq("buttons below the text", shown[1].point[3] < choose.point[3] - 10, true)
T.eq("buttons on one row", shown[4].point[3], shown[1].point[3])

-- An enchant's line (#215): hovers, and a right-click opens its pick menu; other text lines ignore the mouse.
do
  local view = { state = { level = 60, prep = 0.5, todos = { { label = "Crusader on two-hand", gain = 0.02, inv = 16, kind = "enchant" },
    { label = "Some Item", gain = 0.01, id = 5, inv = 10, kind = "gear" } } } }
  ns.cdb.collapsed = false
  ns.UI.refreshTracker(view)
  local hits = {}
  for _, l in ipairs(tracker.lines) do if l.shown then hits[l.text] = l.hit end end
  local opened
  local real = ns.SlotPanelUI.enchantMenu
  ns.SlotPanelUI.enchantMenu = function(_, inv) opened = inv end
  local ench, item = hits["Crusader on two-hand (+2%)"], hits["Some Item (+1%)"]
  ench.scripts.OnMouseUp(ench, "LeftButton")
  T.eq("left click: no menu", opened, nil)
  ench.scripts.OnMouseUp(ench, "RightButton")
  T.eq("right-click: the slot's enchant menu", opened, 16)
  T.eq("item line: no enchant to open", rawget(item, "enchantInv"), nil) -- the stub answers any unset field
  ns.SlotPanelUI.enchantMenu = real
  ns.cdb.collapsed = true
end

-- From 50 the tracker lists pre-raid targets (#73): the [+] stays. Below 50 there is no list to open: no [+].
ns.Core.view.state.level = 52
ns.UI.refreshTracker(ns.Core.view)
T.eq("level 52: toggle", tracker.toggle.shown, true)
T.eq("level 52: title right of it", tracker.title.point[2], 18)
ns.Core.view.state.level = 49
ns.UI.refreshTracker(ns.Core.view)
T.eq("level 49: no toggle", tracker.toggle.shown, false)
T.eq("level 49: title at the edge", tracker.title.point[2], 0)
T.eq("level 49: quiet header", tracker.title.text, "Prepped · pre-raid planning from level 50")

-- The header's hover, by band.
local said = {}
GameTooltip.AddLine = function(_, s) said[#said + 1] = s end
GameTooltip.AddDoubleLine = function(_, a) said[#said + 1] = a end
local function hover()
  said = {}
  tracker.toggle.scripts.OnEnter(tracker.toggle)
  return table.concat(said, "\n")
end
local h = hover()
T.eq("level 49 hover", h:find("Prepped scores raid readiness at 60. From level 50 it lists the pre-raid BiS you can already collect.", 1, true) ~= nil, true)
T.eq("level 49 hover: click hint", h:find("Click: expand or collapse · Drag: move", 1, true) ~= nil, true)
ns.Core.view.state.level = 55
ns.Core.view.spec = "FERAL_CAT"
h = hover()
T.eq("level 55 hover", h:find("Pre-raid BiS you own (worn, in your bags or in the bank) out of your targets for Feral (Cat). Your readiness % starts at level 60.", 1, true) ~= nil, true)
T.eq("level 55 hover: no readiness parts", h:find("Readiness ", 1, true), nil)

arg = { [0] = testName }
T.done()
