-- Report a bug (#149): a GitHub new-issue link that pre-fills the Bug report form
-- (.github/ISSUE_TEMPLATE/bug_report.yml) through query parameters, one per field id. Pure.
local T = dofile("test/lib.lua")
local ns = T.load({}, "SimGearPin.lua", "Report.lua")
local R = ns.Report

local NOTE = "Trimmed to fit the link: the full report is in the /prep debug window."

-- Whole UTF-8 characters only (a cut must not split one).
local function validUTF8(s)
  local i = 1
  while i <= #s do
    local c = s:byte(i)
    local n = c < 0x80 and 0 or c >= 0xF0 and 3 or c >= 0xE0 and 2 or c >= 0xC0 and 1 or -1
    if n < 0 then return false end
    for j = 1, n do local b = s:byte(i + j); if not b or b < 0x80 or b >= 0xC0 then return false end end
    i = i + n + 1
  end
  return true
end

-- URL decoding, to read the link back.
local function decode(s)
  return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
local function params(url)
  local base, q = url:match("^([^?]+)%?(.*)$")
  local p, order = {}, {}
  for pair in q:gmatch("[^&]+") do
    local k, v = pair:match("^([^=]+)=(.*)$")
    p[k] = decode(v)
    order[#order + 1] = k
  end
  return base, p, order
end

-- urlEncode ------------------------------------------------------------------------------------------
T.eq("unreserved kept", R.urlEncode("AZaz09-_.~"), "AZaz09-_.~")
T.eq("space is %20, not +", R.urlEncode("a b"), "a%20b")
T.eq("reserved encoded", R.urlEncode("&=?#/+%:"), "%26%3D%3F%23%2F%2B%25%3A")
T.eq("newline", R.urlEncode("a\nb"), "a%0Ab")
T.eq("UTF-8 bytes", R.urlEncode("·"), "%C2%B7")
T.eq("quotes and brackets", R.urlEncode("[\"x\"]"), "%5B%22x%22%5D")
T.eq("empty", R.urlEncode(""), "")
T.eq("nil", R.urlEncode(nil), "")
T.eq("number", R.urlEncode(16001), "16001")
do
  local all = {}
  for i = 0, 255 do all[#all + 1] = string.char(i) end
  all = table.concat(all)
  local enc = R.urlEncode(all)
  T.eq("every byte round-trips", decode(enc), all)
  T.eq("only safe characters out", enc:match("^[%w%-_%.~%%]*$") ~= nil, true)
end

-- issueURL -------------------------------------------------------------------------------------------
local base = {
  prepped = "0.14.0-beta", simgear = "0.19.3", pin = "0.19.2-rc1",
  client = { version = "1.60.1", build = "71037", interface = 16001, locale = "deDE" },
  class = "Druid", classToken = "DRUID", faction = "Alliance", level = 60,
  data = { loaded = true, generated = "2026-12-03" },
  spec = "FERAL_CAT", specWhy = "chosen", weights = "mythicsim", group = 1, setup = "MEOW", instance = "none",
  readiness = { pct = 0.812, gear = 0.9, enchants = 0.5 },
  rows = { { slot = "Head", name = "Wolfshead Helm", id = 8345, pct = 1 } },
  errors = { count = 0 },
  -- Never in the link, whatever the caller passes.
  name = "Aliairasecret", realm = "Realmsecret",
}
local function copy(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end

do
  local url = R.issueURL(base, NOTE)
  local b, p, order = params(url)
  T.eq("new-issue page", b, "https://github.com/JustinWhittecar/prepped/issues/new")
  T.eq("template first", order[1], "template")
  T.eq("template", p.template, "bug_report.yml")
  T.eq("prepped field", p.prepped, "0.14.0-beta")
  T.eq("simgear field", p.simgear, "0.19.3")
  T.eq("who field", p.who, "Druid, FERAL_CAT, Alliance, level 60")
  T.eq("locale field", p.locale, "deDE")
  T.eq("no title without an error", p.title, nil)
  T.eq("what is left to the player", p.what, nil)
  T.eq("no error field without an error", p.error, nil)
  local l = R.lines(base)
  T.eq("debug field: versions, client, data, spec, readiness, errors, then the note", p.debug,
    table.concat({ l[1], l[2], l[4], l[5], l[6], "errors: none", "", NOTE }, "\n"))
  T.eq("slot rows left out", p.debug:find("Wolfshead", 1, true), nil)
  T.eq("no name", url:find("secret", 1, true), nil)
  T.eq("URL is all safe characters", url:match("^[%w%-_%.~%%:/?&=]*$") ~= nil, true)
end

-- SimGear missing: the form's own words.
do
  local info = copy(base)
  info.simgear = nil
  local _, p = params(R.issueURL(info, NOTE))
  T.eq("simgear not installed", p.simgear, "not installed")
  info.spec = nil
  _, p = params(R.issueURL(info, NOTE))
  T.eq("who without a spec", p.who, "Druid, Alliance, level 60")
end

-- An error: title from it, the error field holds it with its stack.
local function withError(msg, stackLines, lineLen)
  local info = copy(base)
  local stack = "stack traceback:\n"
  for i = 1, stackLines do
    stack = stack .. "\tInterface/AddOns/Prepped/Core.lua:" .. i .. ": in function 'f" .. i .. "'" .. ("x"):rep(lineLen or 0) .. "\n"
  end
  info.errors = { count = 2, first = { msg = msg, stack = stack }, last = "Prepped/Watch.lua:20: boom" }
  return info
end
do
  local info = withError("Prepped/Core.lua:620: attempt to index local 'picks' (a number value)", 3)
  local url = R.issueURL(info, NOTE)
  local _, p = params(url)
  T.eq("title is the error", p.title, "Prepped/Core.lua:620: attempt to index local 'picks' (a number value)")
  T.eq("error field: message then stack", p.error, table.concat({
    "Prepped/Core.lua:620: attempt to index local 'picks' (a number value)",
    "Prepped/Core.lua:1: in function 'f1'", "Prepped/Core.lua:2: in function 'f2'", "Prepped/Core.lua:3: in function 'f3'",
    "last error: Prepped/Watch.lua:20: boom" }, "\n"))
  T.eq("debug keeps the errors line", p.debug:find("errors: 2 since login; first: Prepped/Core.lua:620", 1, true) ~= nil, true)
  T.eq("stack not in debug twice", p.debug:find("in function 'f1'", 1, true), nil)
end

-- A long title is cut.
do
  local _, p = params(R.issueURL(withError(("e"):rep(300), 1), NOTE))
  T.eq("title capped", #p.title <= 100, true)
  T.eq("title ends with an ellipsis", p.title:sub(-3), "...")
end

-- Under the limit, however big the error.
local LIMIT = 7000
do
  local url = R.issueURL(withError(("ü"):rep(5000), 8, 400), NOTE)
  T.eq("huge error: under the limit", #url <= LIMIT, true)
  local _, p = params(url)
  T.eq("huge error: versions still in", p.prepped, "0.14.0-beta")
  T.eq("huge error: debug still has versions", p.debug:find("Prepped 0.14.0-beta", 1, true) == 1, true)
  T.eq("huge error: note still there", p.debug:sub(-#NOTE), NOTE)
  T.eq("huge error: error field still starts with the message", p.error and p.error:sub(1, 2), "ü")
  T.eq("huge error: no character cut in half", validUTF8(p.error) and validUTF8(p.title) and validUTF8(p.debug), true)
end
do
  -- A long stack is cut line by line before the message is.
  local info = withError("short message", 8, 300)
  local url = R.issueURL(info, NOTE)
  T.eq("long stack: under the limit", #url <= LIMIT, true)
  local _, p = params(url)
  T.eq("long stack: message kept whole", p.error:sub(1, 13), "short message")
  T.eq("long stack: some stack kept", p.error:find("in function 'f1'", 1, true) ~= nil, true)
end
do
  -- Everything huge: still under, still a link to the form.
  local info = withError(("a"):rep(20000), 8, 2000)
  info.data = { loaded = false, problem = ("p"):rep(20000) }
  info.spec, info.specWhy = ("S"):rep(5000), ("w"):rep(5000)
  local url = R.issueURL(info, NOTE)
  T.eq("all huge: under the limit", #url <= LIMIT, true)
  local _, p = params(url)
  T.eq("all huge: template still there", p.template, "bug_report.yml")
  T.eq("all huge: versions still there", p.prepped, "0.14.0-beta")
end
T.eq("custom limit", #R.issueURL(withError(("a"):rep(5000), 8, 100), NOTE, 2000) <= 2000, true)

-- utf8 cut helper: never ends mid-character.
T.eq("cut ASCII", R.cut("abcdef", 4), "a...")
T.eq("cut short enough: unchanged", R.cut("abc", 4), "abc")
T.eq("cut: fits exactly, unchanged", R.cut("aaüü", 6), "aaüü")
T.eq("cut before a 2-byte char", R.cut("aaüüb", 6), "aa...")
T.eq("cut keeps whole chars", R.cut("üüüü", 7), "üü...")
T.eq("cut of nil", R.cut(nil, 5), "")

T.done()
