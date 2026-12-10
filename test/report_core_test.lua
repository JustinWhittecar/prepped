-- /prep debug in the addon (issue #93), through tools/smoke.lua's stubs and real SimGear Druid data: the
-- versions, client and character lead, and a compute error is kept with its stack, not overwritten by
-- a later listener error.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core = ns.Core

-- The game's answers.
local META = { Prepped = { Version = "0.14.0-beta" }, SimGearForever = { Version = "0.19.3" } }
C_AddOns.GetAddOnMetadata = function(addon, field)
  if not META[addon] then error("Invalid AddOn name") end -- what the client does for one not installed
  return META[addon][field]
end
_G.GetBuildInfo = function() return "1.60.1", "71037", "Dec 1 2026", 16001 end
_G.GetLocale = function() return "enUS" end

-- /prep debug opens the report window (#93): its read-only box holds the report, one line per line; chat says only
-- how to copy it. Returns the box's lines and what chat got.
local function debugLines()
  local chat = {}
  print = function(s) chat[#chat + 1] = (s:gsub("^|cff33ccffPrepped:|r ", "")) end
  SlashCmdList.PREPPED("debug")
  print = realPrint
  local out = {}
  for line in (PreppedDebugText.text or ""):gmatch("[^\n]+") do out[#out + 1] = line end
  return out, chat
end

local l, chat = debugLines()
T.eq("chat: one line", #chat, 1)
T.eq("chat: how to copy", chat[1], "debug report opened: press Ctrl+C to copy it.")
T.eq("window shown", PreppedDebug.shown, true)
T.eq("box is the report", PreppedDebugText.text, table.concat(ns.Report.lines(ns.UI.debugInfo()), "\n"))
local escapes = false
for _, name in ipairs(UISpecialFrames) do if name == "PreppedDebug" then escapes = true end end
T.eq("Escape closes it", escapes, true)
-- Read-only: typing in the box puts the report back.
PreppedDebugText.text = "typed over"
PreppedDebugText.scripts.OnTextChanged(PreppedDebugText, true)
T.eq("read-only", PreppedDebugText.text, table.concat(l, "\n"))
-- Escape in the box closes the window.
PreppedDebugText.scripts.OnEscapePressed(PreppedDebugText)
T.eq("Escape in the box closes", PreppedDebug.shown, false)
T.eq("versions", l[1], "Prepped 0.14.0-beta · " .. (Core.data().snapshot
  and ("SimGear backup " .. Core.data().snapshot.simgearVersion .. " (installed 0.19.3)") or "SimGear 0.19.3")
  .. " · tested with " .. ns.SIMGEAR_PIN)
T.eq("client", l[2], "client 1.60.1 build 71037 · Interface 16001 · enUS")
T.eq("character", l[3], "Druid (DRUID) · Alliance · level 60")
T.eq("data source", l[4]:match("^data: ") ~= nil, true)
T.eq("spec line", l[5]:match("^spec %u[%u_]+ %(") ~= nil, true)
local errLine
for _, s in ipairs(l) do if s:match("^errors: ") then errLine = s end end
T.eq("no errors yet", errLine, "errors: none")

-- Report a bug (#149): the button swaps the box to a GitHub link that pre-fills the Bug report form, still
-- read-only and selected; the same button goes back to the report; reopening starts on the report.
do
  local f = PreppedDebug
  local report = PreppedDebugText.text
  T.eq("button label", f.linkButton.text, "Report a bug")
  T.eq("intro: report", f.intro.text, "Paste this into your bug report.")
  f.linkButton.scripts.OnClick(f.linkButton)
  local url = PreppedDebugText.text
  T.eq("box is the link", url, ns.Report.issueURL(ns.UI.debugInfo(),
    "Trimmed to fit the link: the full report is in the /prep debug window."))
  T.eq("link to the form", url:find("https://github.com/JustinWhittecar/prepped/issues/new?template=bug_report.yml&", 1, true), 1)
  T.eq("link under 7000", #url <= 7000, true)
  T.eq("intro: link", f.intro.text, "Copy this link into your browser: it opens a GitHub bug report with this filled in.")
  T.eq("button: back", f.linkButton.text, "Back to report")
  PreppedDebugText.text = "typed over"
  PreppedDebugText.scripts.OnTextChanged(PreppedDebugText, true)
  T.eq("link read-only", PreppedDebugText.text, url)
  f.linkButton.scripts.OnClick(f.linkButton)
  T.eq("back: report", PreppedDebugText.text, report)
  T.eq("back: intro", f.intro.text, "Paste this into your bug report.")
  T.eq("back: label", f.linkButton.text, "Report a bug")
  f.linkButton.scripts.OnClick(f.linkButton)
  debugLines()
  T.eq("reopen: report again", PreppedDebugText.text, report)
  T.eq("reopen: label", f.linkButton.text, "Report a bug")
end

-- SimGear not installed: says so, no Lua error.
META.SimGearForever = nil
l = debugLines()
T.eq("SimGear not installed", l[1]:find("not installed", 1, true) ~= nil or l[1]:find("none installed", 1, true) ~= nil, true)
META.SimGearForever = { Version = "0.19.3" }

-- A compute error, then a listener error: the first is kept with a stack naming where it was raised.
local compute = Core.compute
local function brokenMeasure() local picks = 5; return picks.FERAL_CAT end
Core.compute = function() return brokenMeasure() end
local listener = function() error("listener boom") end
table.insert(Core.listeners, listener)
Core.changed(true)
PREPPED_RUN_TIMERS()
Core.compute = compute
table.remove(Core.listeners)
T.eq("badge says /prep debug", Core.view.state.badge, "Error: /prep debug")
T.eq("first error kept", Core.errors.first and Core.errors.first.msg:match("attempt to index local 'picks'") ~= nil, true)
T.eq("last error is the listener's", Core.lastError and Core.lastError:match("listener boom") ~= nil, true)
l = debugLines()
local at
for i, s in ipairs(l) do if s:match("^errors: ") then at = i end end
T.eq("errors line", l[at] and l[at]:match("^errors: %d+ since login; first: .*attempt to index local 'picks'") ~= nil, true)
T.eq("stack follows", l[at + 1] and l[at + 1]:match("^    ") ~= nil, true)
local stack = table.concat(l, "\n", at + 1)
T.eq("stack names the failing function's file", stack:find("report_core_test.lua", 1, true) ~= nil, true)
T.eq("last error line", l[#l]:match("^last error: .*listener boom") ~= nil, true)

arg = { [0] = testName }
T.done()
