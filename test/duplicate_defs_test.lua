-- Issue #76: SimGear.lua once defined six functions twice (a merge artifact). Lua keeps the last definition without
-- a warning, so the copy a reader trusts may not be the one that runs. Fails on any top-level function or field
-- defined twice in one of Prepped's files.
local T = dofile("test/lib.lua")

local files = {}
local p = assert(io.popen("ls Prepped/*.lua"))
for f in p:lines() do files[#files + 1] = f end
p:close()
T.eq("found Prepped's files", #files > 10, true)

local defs = 0
for _, f in ipairs(files) do
  local seen = {}
  local n = 0
  for line in io.lines(f) do
    n = n + 1
    local name = line:match("^local function ([%w_]+)") or line:match("^function ([%w_.:]+)")
      or line:match("^([%a_][%w_]*%.[%w_.]+) = ")
    if name then
      defs = defs + 1
      T.eq(f .. ": " .. name .. " defined once (again at line " .. n .. ")", seen[name], nil)
      seen[name] = seen[name] or n
    end
  end
end
T.eq("the scan sees definitions", defs > 100, true)

T.done()
