-- BiS audit: every class and spec's BiS with no filters on, and why any pick might be wrong from
-- its sources (tools/audit_lib.lua): rare drops, world or open-world drops, quests only in cMaNGOS,
-- community reports only, Prepped's own sources. Also names the filter that would already remove it.
--   luajit tools/bis_audit.lua            all classes, flagged items first
--   luajit tools/bis_audit.lua --all      also list the items with nothing flagged
--   luajit tools/bis_audit.lua --faction Horde      one side only (default: both)
-- Runs each class in its own process through tools/smoke.lua's stubs (one class's data at a time), as A.passes lists:
-- Dual Wield known where the class trains it. Fails if any of them does.
local A = dofile("tools/audit_lib.lua")

if arg[1] == "--class" then
  -- Child: load Prepped for one class silently, then print one tab-separated line per BiS pick.
  local realPrint = print
  print = function() end
  arg = { [0] = "tools/smoke.lua", arg[2], "-" }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print = realPrint
  if not ok then io.stderr:write(arg[1] .. ": " .. tostring(err) .. "\n") os.exit(1) end
  local ns = _G.PREPPED_NS
  local Core = ns.Core
  for k in pairs(ns.cdb.filters) do ns.cdb.filters[k] = false end
  ns.cdb.weights = {}
  Core.changed(true)
  local d = Core.data()
  local token = select(2, UnitClass("player"))
  local n = 0
  for _, spec in ipairs(ns.Spec.specsOf(token)) do
    local r = Core.bisReport(spec)
    for inv, b in pairs(r and r.slots or {}) do
      local item = d.items[b.id] or {}
      local tags = {}
      if d.repTagged and d.repTagged[b.id] then tags[#tags + 1] = "reputation" end
      if d.profTagged and d.profTagged[b.id] then tags[#tags + 1] = "profession BoP" end
      if item.pvp or item.pvpRank then tags[#tags + 1] = "PvP" end
      if ns.Lists.darkmoon and ns.Lists.darkmoon[b.id] then tags[#tags + 1] = "Darkmoon" end
      local srcs = {}
      for _, s in ipairs(type(item.sources) == "table" and item.sources or {}) do srcs[#srcs + 1] = A.sourceText(s) end
      n = n + 1
      realPrint(table.concat({ b.id, token, spec, Core.SLOT_NAME[inv] or inv, item.slot or "?", item.name or b.name or "?",
        table.concat(A.flags(item), "; "), table.concat(tags, ", "), table.concat(srcs, " | ") }, "\t"))
    end
  end
  realPrint("DONE\t" .. n .. "\t" .. "wowsims/forever " .. tostring(d and d.upstream))
  os.exit(0)
end

-- Parent: run each class, merge the picks by item.
local showAll, faction = false, nil
local a = 1
while arg[a] do
  if arg[a] == "--all" then showAll = true
  elseif arg[a] == "--faction" then
    a = a + 1
    faction = arg[a]
    assert(faction == "Alliance" or faction == "Horde", "--faction must be Alliance or Horde, got " .. tostring(faction))
  else error("unknown option " .. arg[a], 0) end
  a = a + 1
end
local passes, sides = A.passes(faction), faction and 1 or 2
local items, order, source = {}, {}, nil
for _, pass in ipairs(passes) do
  local p = assert(io.popen(string.format("PREPPED_FACTION=%s PREPPED_KNOWN=%s luajit tools/bis_audit.lua --class %s",
    pass.faction, pass.known, pass.class)))
  local got, done = 0, nil
  for line in p:lines() do
    local id, token, spec, slot, _, name, flags, tags, srcs =
      line:match("^(%d+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
    if id then
      got = got + 1
      if not pass.only or pass.only == spec then
        local it = items[id]
        if not it then
          it = { id = id, name = name, slot = slot, flags = flags, tags = tags, srcs = srcs, who = {} }
          items[id] = it
          order[#order + 1] = it
        end
        A.addPick(it.who, token, pass.label or spec, pass.faction)
      end
    else
      local n, data = line:match("^DONE\t(%d+)\t(.*)$")
      if n then done, source = tonumber(n), data end
    end
  end
  p:close()
  if not done or done == 0 or done ~= got then
    io.stderr:write(string.format("%s, %s: the run failed (%d picks read)\n", pass.class, pass.faction, got))
    os.exit(1)
  end
end
table.sort(order, function(a, b) if a.slot ~= b.slot then return a.slot < b.slot end return a.name < b.name end)

local function show(it)
  print(string.format("%s (%s) · %s · %s", it.name, it.id, it.slot, A.pickText(it.who, sides)))
  if it.flags ~= "" then print("    look: " .. it.flags) end
  if it.tags ~= "" then print("    a filter removes it: " .. it.tags) end
  print("    sources: " .. (it.srcs ~= "" and it.srcs or "none"))
end

local flagged, filtered, plain = {}, {}, {}
for _, it in ipairs(order) do
  if it.flags ~= "" and it.tags == "" then flagged[#flagged + 1] = it
  elseif it.tags ~= "" then filtered[#filtered + 1] = it
  else plain[#plain + 1] = it end
end
print(string.format("BiS audit, no filters, %s, %d runs, item data %s: %d items picked; %d to look at, %d a filter removes, %d ordinary",
  faction or "both sides", #passes, source, #order, #flagged, #filtered, #plain))
print("\n== To look at (flagged, no filter covers them)")
for _, it in ipairs(flagged) do show(it) end
print("\n== A filter removes these (flags shown if any)")
for _, it in ipairs(filtered) do show(it) end
if showAll then
  print("\n== Ordinary")
  for _, it in ipairs(plain) do show(it) end
end
