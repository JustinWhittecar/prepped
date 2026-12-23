-- Setups: an equipment set tied to a spec and a weight choice, so one talent group can carry several
-- (a feral druid's cat set, bear survival set and bear threat set). The worn set picks the setup
-- Prepped scores; tooltips show the others too. Pure: the game is read in Core.
-- A setup: { id (stable: its picks are stored under Setups.key), name = equipment set name,
-- spec = SimGear spec, weights = weight choice id, filters = its own gear filters (nil: the shared ones) }.
local _, ns = ...
local Setups = {}
ns.Setups = Setups

-- The setup to score. `chosen` is the equipment set last equipped from the equipment manager or
-- /equipset (any case): its setup wins while any of its pieces is worn. Without one, the gear decides:
-- a fully worn set, else the one with the most slots worn, ties in list order. match(name) gives
-- { worn = slots worn from that set, total = its slots } or nil (no such set). nil when nothing from
-- any set is worn. Returns the setup and why: "chosen", "worn" (fully) or "closest".
function Setups.current(list, match, chosen)
  chosen = chosen and chosen:lower()
  local best, bestRank, bestWhy
  for _, s in ipairs(list or {}) do
    local m = match(s.name)
    if m and m.total > 0 and m.worn > 0 then
      if chosen and s.name:lower() == chosen then return s, "chosen" end
      local full = m.worn >= m.total
      local rank = (full and 1e6 or 0) + m.worn
      if not bestRank or rank > bestRank then best, bestRank, bestWhy = s, rank, full and "worn" or "closest" end
    end
  end
  return best, bestWhy
end

-- Every setup but `active` (matched by name), in list order.
function Setups.others(list, active)
  local out = {}
  for _, s in ipairs(list or {}) do
    if not (active and s.name == active.name) then out[#out + 1] = s end
  end
  return out
end

-- The class's specs (in class order) that no tooltip line covers yet: not `active`, not one a profile in
-- `others` scores ({ spec }). The tooltip adds a plain line for each.
function Setups.uncoveredSpecs(specs, active, others)
  local covered = { [active or ""] = true }
  for _, o in ipairs(others or {}) do covered[o.spec] = true end
  local out = {}
  for _, s in ipairs(specs or {}) do if not covered[s] then out[#out + 1] = s end end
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

local function nextId(list)
  local top = list.lastId or 0
  for _, s in ipairs(list) do if (s.id or 0) > top then top = s.id end end
  return top + 1
end

-- Gives every setup an id and weights (choiceFor(spec): the spec's current choice). Setups saved
-- before ids existed get them in list order. Safe to run again.
function Setups.migrate(list, choiceFor)
  for _, s in ipairs(list) do
    if not s.id then s.id = nextId(list) end
    if not s.weights then s.weights = choiceFor(s.spec) end
    list.lastId = math.max(list.lastId or 0, s.id)
  end
end

-- Adds a setup ({ name, spec, weights }) with the next id, or updates the one of that name (any case),
-- keeping its id. Returns the setup in the list.
function Setups.add(list, setup)
  local i = find(list, setup.name)
  if i then
    local s = list[i]
    s.spec, s.weights = setup.spec, setup.weights
    return s
  end
  setup.id = nextId(list)
  list.lastId = setup.id -- ids are never reused, so a deleted setup's stored picks can't come back
  list[#list + 1] = setup
  return setup
end

-- Removes the setup of that name (any case) and returns it, or nil.
function Setups.remove(list, name)
  local i = find(list, name)
  if not i then return nil end
  return table.remove(list, i)
end

function Setups.byId(list, id)
  for _, s in ipairs(list or {}) do if s.id == id then return s end end
end

-- Where a setup's picks, consumable choices and Custom weights are stored.
function Setups.key(s) return "setup:" .. s.id end

-- The gear filters a setup scores by: its own, or (none, or no setup) the character's shared ones. Jujus are a
-- consumables choice (the Consumables tab), so they always come from the shared filters.
function Setups.filters(st, shared)
  if not (st and st.filters) then return shared end
  local out = {}
  for k, v in pairs(st.filters) do out[k] = v end
  out.juju = shared.juju
  return out
end

-- Gives a setup its own filters, starting as a copy of the shared ones (own = true; ones it has are kept), or puts it
-- back on the shared ones.
function Setups.ownFilters(st, shared, own)
  if not own then st.filters = nil; return end
  if st.filters then return end
  st.filters = {}
  for k, v in pairs(shared) do if k ~= "juju" then st.filters[k] = v end end
end

-- The equipment set names (the game's order) no setup uses yet, any case.
function Setups.unused(names, list)
  local out = {}
  for _, n in ipairs(names) do
    if not find(list or {}, n) then out[#out + 1] = n end
  end
  return out
end

local function deepCopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = deepCopy(x) end
  return t
end

-- stores: { name = { [key] = data } }. Copies each store's `from` entry to `to`.
function Setups.copyData(stores, from, to)
  for _, store in pairs(stores) do
    if store[from] ~= nil then store[to] = deepCopy(store[from]) end
  end
end

-- Drops each store's entry for `key`.
function Setups.dropData(stores, key)
  for _, store in pairs(stores) do store[key] = nil end
end
