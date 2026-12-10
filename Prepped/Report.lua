-- Bug report: the lines /prep debug prints, from what Core and the game say (UI gathers it). What a
-- maintainer asks first leads: Prepped's and SimGear's versions, the client, the character, where the
-- class data came from, then the spec and the first error with its stack. Pure.
local _, ns = ...
local Report = {}
ns.Report = Report

local STACK_LINES = 8

-- A stack from debugstack or debug.traceback as at most `max` short lines: AddOns paths and the
-- traceback header dropped, blank lines out.
function Report.stackLines(stack, max)
  local out = {}
  for line in tostring(stack or ""):gmatch("[^\n]+") do
    line = line:gsub("^%s+", ""):gsub("%s+$", "")
    line = line:gsub("Interface[/\\]AddOns[/\\]", "")
    if line ~= "" and line ~= "stack traceback:" then
      if #out >= (max or STACK_LINES) then out[#out + 1] = "..."; break end
      out[#out + 1] = line
    end
  end
  return out
end

local function pct(x) return x and string.format("%.0f%%", x * 100) or "-" end

-- info: {
--   prepped, simgear (the installed SimGearForever's version, nil if none), pin (tested with),
--   client = { version, build, interface, locale }, class, classToken, faction, level,
--   data = { loaded, problem, generated, snapshot = { simgearVersion, built }, liveProblem },
--   spec, specWhy, weights, group, setup, instance,
--   readiness = { pct, gear, enchants, consumables }, rows = { { slot, name, id, pct } } in slot order,
--   errors = { count, first = { msg, stack }, last },
-- }. Returns the lines, in order.
function Report.lines(info)
  local out = {}
  local function add(s) out[#out + 1] = s end
  local d = info.data or {}
  local sg
  if d.snapshot then
    sg = "SimGear backup " .. tostring(d.snapshot.simgearVersion or "?")
      .. (info.simgear and (" (installed " .. info.simgear .. ")") or " (none installed)")
  else
    sg = "SimGear " .. (info.simgear or "not installed")
  end
  add(("Prepped %s · %s · tested with %s"):format(info.prepped or "?", sg, info.pin or "?"))
  local c = info.client or {}
  add(("client %s build %s · Interface %s · %s"):format(tostring(c.version or "?"), tostring(c.build or "?"),
    tostring(c.interface or "?"), tostring(c.locale or "?")))
  add(("%s (%s) · %s · level %s"):format(tostring(info.class or "?"), tostring(info.classToken or "?"),
    tostring(info.faction or "?"), tostring(info.level or "?")))
  if not d.loaded then
    add("data: none (" .. tostring(d.problem) .. ")")
  elseif d.snapshot then
    add(("data: backup copy, SimGear %s built %s; live read failed: %s"):format(tostring(d.snapshot.simgearVersion),
      tostring(d.snapshot.built), tostring(d.liveProblem)))
  else
    add("data: SimGear live" .. (d.generated and (", weights generated " .. tostring(d.generated)) or ""))
  end
  if info.spec ~= nil or info.specWhy ~= nil then
    add(("spec %s (%s) · weights %s · talent group %s · setup %s · instance %s"):format(tostring(info.spec),
      tostring(info.specWhy or "?"), tostring(info.weights or "simgear"), tostring(info.group or "?"),
      tostring(info.setup or "none"), tostring(info.instance or "none")))
  end
  local r = info.readiness
  if r and r.pct then
    add(("readiness %.1f%% (gear %s, enchants %s, consumables %s)"):format(r.pct * 100, pct(r.gear),
      pct(r.enchants), pct(r.consumables)))
  end
  for _, row in ipairs(info.rows or {}) do
    add(("  %s: BiS %s (%s), you %s"):format(row.slot, tostring(row.name), tostring(row.id), pct(row.pct)))
  end
  local e = info.errors
  if not (e and e.first) then
    add("errors: none")
  else
    add(("errors: %d since login; first: %s"):format(e.count or 1, tostring(e.first.msg)))
    for _, l in ipairs(Report.stackLines(e.first.stack)) do add("    " .. l) end
    if e.last and e.last ~= e.first.msg then add("last error: " .. tostring(e.last)) end
  end
  return out
end

-- Report a bug (#149) -------------------------------------------------------------------------------
-- The game can't open a browser, so the player copies a link to GitHub's Bug report form
-- (.github/ISSUE_TEMPLATE/bug_report.yml) with its fields pre-filled: GitHub reads one query
-- parameter per field id. Only what /prep debug already shows goes in, never a character name or realm.

local ISSUE_URL = "https://github.com/JustinWhittecar/prepped/issues/new"
local URL_LIMIT = 7000 -- GitHub answers 414 somewhere above 8k; this leaves room
local TITLE_MAX = 100

-- Percent-encodes every byte but A-Z a-z 0-9 - _ . ~ (RFC 3986 unreserved); a space is %20.
function Report.urlEncode(s)
  if s == nil then return "" end
  return (tostring(s):gsub("[^%w%-_%.~]", function(c) return ("%%%02X"):format(c:byte()) end))
end

-- s in at most max bytes: cut with "..." at a character boundary (UTF-8), or s itself when it fits.
function Report.cut(s, max)
  s = s == nil and "" or tostring(s)
  if #s <= max then return s end
  local n = math.max(max - 3, 0)
  while n > 0 and s:byte(n + 1) and s:byte(n + 1) >= 0x80 and s:byte(n + 1) < 0xC0 do n = n - 1 end
  return s:sub(1, n) .. "..."
end

-- The new-issue link for `info` (Report.lines' table) at most `limit` bytes long (default 7000).
-- `note` (localized by the caller) ends the /prep debug field: the full report stays in the window.
-- Fields: prepped, simgear, who, locale; debug = the report's versions, client, data, spec, readiness
-- and errors lines (slot rows left out); error = the first error, its stack and the last error; the
-- title is the first error. "what" is left to the player. Over the limit, the stack loses lines
-- first, then long lines are cut shorter, then the error and debug fields go.
function Report.issueURL(info, note, limit)
  limit = limit or URL_LIMIT
  local lines = Report.lines(info)
  local keep = {}
  for _, l in ipairs(lines) do
    if l:match("^Prepped ") or l:match("^client ") or l:match("^data: ") or l:match("^spec ")
        or l:match("^readiness ") or l:match("^errors: ") then
      keep[#keep + 1] = l
    end
  end
  local e = info.errors
  local first = e and e.first
  local stack = first and Report.stackLines(first.stack) or {}
  if stack[#stack] == "..." then stack[#stack] = nil end
  local c = info.client or {}
  local who = { tostring(info.class or "?") }
  if info.spec ~= nil then who[#who + 1] = tostring(info.spec) end
  who[#who + 1] = tostring(info.faction or "?")
  who[#who + 1] = "level " .. tostring(info.level or "?")

  local function build(stackN, lineMax, withFields)
    local q = {
      { "template", "bug_report.yml" },
      first and { "title", Report.cut(first.msg, TITLE_MAX) } or false,
      { "prepped", Report.cut(info.prepped or "?", 40) },
      { "simgear", Report.cut(info.simgear or "not installed", 40) },
      { "who", Report.cut(table.concat(who, ", "), TITLE_MAX) },
      { "locale", Report.cut(c.locale or "?", 20) },
    }
    local dbg = {}
    if withFields then
      for _, l in ipairs(keep) do dbg[#dbg + 1] = Report.cut(l, lineMax) end
      dbg[#dbg + 1] = ""
    end
    dbg[#dbg + 1] = note
    q[#q + 1] = { "debug", table.concat(dbg, "\n") }
    if first and withFields then
      local err = { Report.cut(first.msg, lineMax) }
      for i = 1, stackN do err[#err + 1] = Report.cut(stack[i], lineMax) end
      if e.last and e.last ~= first.msg then err[#err + 1] = Report.cut("last error: " .. tostring(e.last), lineMax) end
      q[#q + 1] = { "error", table.concat(err, "\n") }
    end
    local parts = {}
    for _, p in ipairs(q) do
      if p then parts[#parts + 1] = p[1] .. "=" .. Report.urlEncode(p[2]) end
    end
    return ISSUE_URL .. "?" .. table.concat(parts, "&")
  end

  local url
  for _, lineMax in ipairs({ 1000, 300, 120 }) do
    for n = #stack, 0, -1 do
      url = build(n, lineMax, true)
      if #url <= limit then return url end
    end
  end
  return build(0, 0, false)
end
