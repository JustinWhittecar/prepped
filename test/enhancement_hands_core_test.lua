-- Enhancement is two-handed whether or not the Shaman knows Dual Wield (owner 2026-12-22: wowsims/forever, its only sim,
-- has no dual-wield build). Through tools/smoke.lua's stubs: a Shaman who knows it, holding a weapon in each hand and with an
-- off-hand weapon saved as a pick from before, sees what one who doesn't would.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Shaman", "-", "-", "ENHANCEMENT" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
arg = { [0] = testName }
local ns = _G.PREPPED_NS
local Core, SPEC = ns.Core, "ENHANCEMENT"

-- The best one-hander in the class's data with an off-hand place, by its DPS.
local axe, best
for id, item in pairs(Core.data().items) do
  local dps = item.stats.MainHandDps or 0
  if item.slot == "INVTYPE_WEAPON" and not item.raid and (not best or dps > best or (dps == best and id < axe)) then axe, best = id, dps end
end
assert(axe, "no one-hander in the Shaman data")
local worn = {}
_G.GetInventoryItemID = function(_, inv) return worn[inv] end
_G.GetInventoryItemLink = function(_, inv) return worn[inv] and ("|Hitem:" .. worn[inv] .. "|h[x]|h") end

local function seen(knowsDW, gear, pick)
  _G.IsPlayerSpell = function(s) return knowsDW and s == 674 end
  worn = gear
  ns.cdb.picks = { [SPEC] = pick }
  Core.changed(true)
  assert(not Core.lastError, Core.lastError)
  local out, set = {}, Core.weightSetFor(SPEC)
  local function add(...) out[#out + 1] = table.concat({ ... }, " ") end
  for stat, w in pairs(set.ws.weights) do add("weight", stat, w) end
  for id, v in pairs(set.ws.effects or {}) do add("effect", id, type(v) == "table" and (v.v or 0) or v) end
  for inv, b in pairs(Core.bisReport(SPEC).slots) do add("bis", inv, b.id, b.points) end
  local m = Core.measure(SPEC)
  for _, e in ipairs(m.enchants) do add("enchant", e.key, tostring(e.best and e.best.enchant)) end
  for _, s in ipairs(m.readiness.steps) do add("step", s.kind, tostring(s.inv), tostring(s.label), tostring(s.gain)) end
  add("ready", tostring(m.readiness.pct))
  for _, inv in ipairs({ 16, 17 }) do
    for _, c in ipairs(Core.pickChoices(SPEC, inv, 20) or {}) do add("choice", inv, c.id) end
  end
  table.sort(out)
  return out
end
local function differs(a, b)
  local has, out = {}, {}
  for _, l in ipairs(a) do has[l] = true end
  for _, l in ipairs(b) do if not has[l] then out[#out + 1] = l end end
  return table.concat(out, "\n", 1, math.min(#out, 12))
end
for name, gear in pairs({ naked = {}, ["two weapons"] = { [16] = axe, [17] = axe } }) do
  local plain = seen(false, gear)
  T.eq(name .. ": it looked at something", #plain > 60, true)
  T.eq(name .. ": the same with Dual Wield known", differs(plain, seen(true, gear)), "")
end
-- A saved off-hand weapon pick no longer fits, so it goes the way of any pick that doesn't.
seen(true, {}, { [17] = axe })
T.eq("an old off-hand weapon pick isn't the target", (Core.bisReport(SPEC).slots[17] or {}).id ~= axe, true)
T.done()
