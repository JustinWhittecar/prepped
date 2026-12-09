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
