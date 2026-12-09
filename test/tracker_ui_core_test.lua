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

-- Below 60 there is no list to open: no [+].
ns.Core.view.state.level = 52
ns.UI.refreshTracker(ns.Core.view)
T.eq("below 60: no toggle", tracker.toggle.shown, false)
T.eq("below 60: title at the edge", tracker.title.point[2], 0)

arg = { [0] = testName }
T.done()
