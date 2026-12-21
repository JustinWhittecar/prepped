-- Writes a Lua table back out as Lua, for tools/freeze_weights.lua.
local L = {}

-- Lua source ------------------------------------------------------------------------------------------
local KEYWORDS = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while"):gmatch("%a+") do
  KEYWORDS[w] = true
end

local function number(n)
  if n ~= n or n == math.huge or n == -math.huge then error("can't write " .. tostring(n)) end
  if n == math.floor(n) and math.abs(n) < 2 ^ 53 then return string.format("%d", n) end
  for digits = 14, 17 do
    local s = string.format("%." .. digits .. "g", n)
    if tonumber(s) == n then return s end
  end
end

local function sortedKeys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end -- numbers before strings
    return a < b
  end)
  return keys
end

-- v as a Lua expression. Tables nested less than `breaks` deep put one entry per line (so a file
-- of items has one item per line); deeper ones stay on one line. Keys in a fixed order, so the same
-- data always writes the same text. Tables SimGear shares are written out at each use.
function L.serialize(v, breaks, depth, seen)
  local tv = type(v)
  if tv == "number" then return number(v) end
  if tv == "string" then return (string.format("%q", v):gsub("\\\n", "\\n")) end
  if tv == "boolean" then return tostring(v) end
  if tv ~= "table" then error("can't write a " .. tv) end
  breaks, depth, seen = breaks or 0, depth or 0, seen or {}
  if seen[v] then error("cycle in table") end
  seen[v] = true
  local n = 0 -- the list part: 1..n with no holes (# is undefined with holes)
  while v[n + 1] ~= nil do n = n + 1 end
  local parts = {}
  for i = 1, n do parts[i] = L.serialize(v[i], breaks, depth + 1, seen) end
  for _, k in ipairs(sortedKeys(v)) do
    if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then
      local key
      if type(k) == "string" and k:match("^[%a_][%w_]*$") and not KEYWORDS[k] then key = k
      else key = "[" .. L.serialize(k) .. "]" end
      parts[#parts + 1] = key .. " = " .. L.serialize(v[k], breaks, depth + 1, seen)
    end
  end
  seen[v] = nil
  if #parts == 0 then return "{}" end
  if depth < breaks then
    local pad = string.rep("\t", depth + 1)
    return "{\n" .. pad .. table.concat(parts, ",\n" .. pad) .. ",\n" .. string.rep("\t", depth) .. "}"
  end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

return L
