-- /prep debug's lines (Report.lines): what a bug report needs first, from the info UI.debugInfo gathers.
local T = dofile("test/lib.lua")
local ns = T.load({}, "Report.lua")
local R = ns.Report

local base = {
  prepped = "0.14.0-beta", items = "v1.0.111", weightsVersion = "0.24.0",
  client = { version = "1.60.1", build = "71037", interface = 16001, locale = "enUS" },
  class = "Druid", classToken = "DRUID", faction = "Alliance", level = 60,
  data = { loaded = true, generated = "2026-12-03" },
  spec = "FERAL_CAT", specWhy = "chosen", weights = "mythicsim", group = 1, setup = "MEOW", instance = "none",
  readiness = { pct = 0.812, gear = 0.9, enchants = 0.5 },
  rows = { { slot = "Head", name = "Wolfshead Helm", id = 8345, pct = 1 }, { slot = "Neck", name = "Mark of Fordring", id = 15411, pct = 0.42 } },
  errors = { count = 0 },
}
local function copy(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end

do
  local l = R.lines(base)
  T.eq("versions first", l[1], "Prepped 0.14.0-beta · items wowsims/forever v1.0.111 · weights SimGear 0.24.0")
  T.eq("client", l[2], "client 1.60.1 build 71037 · Interface 16001 · enUS")
  T.eq("character", l[3], "Druid (DRUID) · Alliance · level 60")
  T.eq("data loaded", l[4], "data: loaded, weights generated 2026-12-03")
  T.eq("spec", l[5], "spec FERAL_CAT (chosen) · weights mythicsim · talent group 1 · setup MEOW · instance none")
  T.eq("readiness", l[6], "readiness 81.2% (gear 90%, enchants 50%, consumables -)")
  T.eq("slot rows in order", l[7], "  Head: BiS Wolfshead Helm (8345), you 100%")
  T.eq("second slot", l[8], "  Neck: BiS Mark of Fordring (15411), you 42%")
  T.eq("no errors", l[9], "errors: none")
  T.eq("line count", #l, 9)
end

-- Nothing loaded, nothing scored.
do
  local info = copy(base)
  info.items, info.weightsVersion, info.data, info.readiness, info.rows = nil, nil, { loaded = false, problem = "PreppedData_Druid: DISABLED" }, nil, nil
  local l = R.lines(info)
  T.eq("no data: versions", l[1], "Prepped 0.14.0-beta · items wowsims/forever ? · weights SimGear ?")
  T.eq("no data", l[4], "data: none (PreppedData_Druid: DISABLED)")
end

-- Errors: the first with its stack (AddOns paths shortened, at most 8 lines), then the last when it differs.
do
  local info = copy(base)
  local stack = "stack traceback:\n\t[string \"@Interface/AddOns/Prepped/Core.lua\"]:620: in function <Interface/AddOns/Prepped/Core.lua:600>\n"
  for i = 1, 12 do stack = stack .. "\tInterface\\AddOns\\Prepped\\Core.lua:" .. i .. ": in function 'f" .. i .. "'\n" end
  info.errors = { count = 3, first = { msg = "Prepped/Core.lua:620: attempt to index local 'picks' (a number value)", stack = stack },
    last = "Prepped/Watch.lua:20: boom" }
  local l = R.lines(info)
  T.eq("first error", l[9], "errors: 3 since login; first: Prepped/Core.lua:620: attempt to index local 'picks' (a number value)")
  T.eq("stack line, path shortened", l[10], "    [string \"@Prepped/Core.lua\"]:620: in function <Prepped/Core.lua:600>")
  T.eq("backslash path shortened", l[11], "    Prepped\\Core.lua:1: in function 'f1'")
  T.eq("stack capped", l[18], "    ...")
  T.eq("last error", l[19], "last error: Prepped/Watch.lua:20: boom")
  T.eq("line count", #l, 19)
  info.errors.last = info.errors.first.msg
  T.eq("last same as first: not repeated", #R.lines(info), 18)
end

T.eq("stackLines of nil", #R.stackLines(nil), 0)

T.done()
