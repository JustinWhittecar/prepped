-- Setups: an equipment set tied to a spec and a weight choice, so one talent group can carry several
-- (a feral druid's cat set, bear survival set and bear threat set). The worn set picks the setup
-- Prepped scores; tooltips show the others with Shift. Pure: the game is read in Core.
-- A setup: { name = equipment set name, spec = SimGear spec, weights = choice id, or nil to follow the
-- spec's own weight choice }.
local _, ns = ...
local Setups = {}
ns.Setups = Setups

-- The active setup: the first in the list whose equipment set is worn (isWorn(name)), or nil.
function Setups.active(list, isWorn)
  for _, s in ipairs(list or {}) do
    if isWorn(s.name) then return s end
  end
  return nil
end

-- Every setup but `active` (matched by name), in list order.
function Setups.others(list, active)
  local out = {}
  for _, s in ipairs(list or {}) do
    if not (active and s.name == active.name) then out[#out + 1] = s end
  end
  return out
end

-- "<equipment set name> <spec> [weights]" -> { name, spec, weights } or nil, why. parseSpec(word)
-- gives a spec or nil; weightIds(spec) the choice ids it has. No weights named: weights = nil.
function Setups.parse(text, parseSpec, weightIds)
  local words = {}
  for w in (text or ""):gmatch("%S+") do words[#words + 1] = w end
  local weights
  local last = words[#words]
  local spec = last and parseSpec(last)
  if not spec and #words >= 3 then
    weights = last:lower()
    words[#words] = nil
    spec = parseSpec(words[#words])
  end
  if not spec then return nil, "no spec named (the spec comes after the equipment set's name)" end
  words[#words] = nil
  if #words == 0 then return nil, "no equipment set named" end
  if weights then
    if not weightIds(spec)[weights] then return nil, "no weights called " .. weights .. " for that spec" end
  end
  return { name = table.concat(words, " "), spec = spec, weights = weights }
end

local function find(list, name)
  for i, s in ipairs(list) do
    if s.name:lower() == name:lower() then return i end
  end
end

-- Adds a setup, replacing one of the same name (any case).
function Setups.upsert(list, setup)
  local i = find(list, setup.name)
  list[i or (#list + 1)] = setup
end

-- Removes the setup of that name (any case); whether one was there.
function Setups.remove(list, name)
  local i = find(list, name)
  if not i then return false end
  table.remove(list, i)
  return true
end

-- A cache key for what a setup scores: its spec and weight choice.
function Setups.key(s) return s.spec .. ":" .. (s.weights or "") end
