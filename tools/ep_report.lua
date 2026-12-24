-- What wowsims' stat weights (EP) change for players, spec by spec (prepped#271 Phase 2): BiS picks and "% of BiS" before
-- (SimGear's weights) and after (the EP), for the owner's approval.
--   luajit tools/ep_report.lua                     the EP in Prepped/data/sim (after the weekly run lands)
--   luajit tools/ep_report.lua --ep <file or dir>  that EP instead, in data/sim's shape (repeatable); read as PROVISIONAL
--   --class Druid     one class        --out <file.tsv>  every BiS pick and pick-menu line that changes
--   --partial         go on when a spec that should have EP has none
--   --kept            report the specs EP.KEEP holds back too
-- Four views a spec, each also with the enchants and consumables a bare character is told to get: default filters, every filter on, every raid ticked, and an AoE setup (weights only: no AoE sims).
-- PREPPED_TEST_DATA=backup reads Prepped's snapshot, as CI does. Fails on missing, unreadable or half-read EP.
local L = dofile("tools/ep_lib.lua")

local opt, a = { ep = {} }, 1
while arg[a] do
  if arg[a] == "--ep" then a = a + 1; opt.ep[#opt.ep + 1] = assert(arg[a], "--ep needs a path")
  elseif arg[a] == "--class" then a = a + 1; opt.class = assert(arg[a], "--class needs a name")
  elseif arg[a] == "--out" then a = a + 1; opt.out = assert(arg[a], "--out needs a path")
  elseif arg[a] == "--partial" then opt.partial = true
  elseif arg[a] == "--kept" then opt.kept = true
  elseif arg[a] == "--child" then opt.child = true
  else error("unknown option " .. arg[a], 0) end
  a = a + 1
end

if not opt.child then
  local classes = opt.class and { opt.class }
    or { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }
  local files = {}
  for _, p in ipairs(opt.ep) do
    local n = 0
    local h = assert(io.popen("ls -d '" .. p .. "'/*.lua 2>/dev/null || ls '" .. p .. "'"))
    for f in h:lines() do files[#files + 1], n = f, n + 1 end
    h:close()
    if n == 0 then error("no EP files at " .. p, 0) end
  end
  print("EP report. EP: " .. (#files > 0 and ("PROVISIONAL, " .. #files .. " files from " .. table.concat(opt.ep, ", "))
    or "Prepped/data/sim"))
  local out = opt.out and assert(io.open(opt.out, "w"))
  if out then out:write("class\tspec\tview\tslot\twhat\titem\tname\tbefore\tafter\n") end
  local KNOWN, failed = { Rogue = "674,1329", Warrior = "674", Hunter = "674" }, false
  for _, class in ipairs(classes) do
    local cmd = { "PREPPED_KNOWN=" .. (KNOWN[class] or "0"), "luajit tools/ep_report.lua --child --class", class }
    for _, f in ipairs(files) do cmd[#cmd + 1] = "--ep '" .. f .. "'" end
    if opt.partial then cmd[#cmd + 1] = "--partial" end
    if opt.kept then cmd[#cmd + 1] = "--kept" end
    local p, done = assert(io.popen(table.concat(cmd, " "))), false
    for line in p:lines() do
      if line == "DONE" then done = true
      elseif line:sub(1, 2) == "@\t" then if out then out:write(line:sub(3), "\n") end
      else print(line) end
    end
    p:close()
    if not done then failed = true; print("FAILED: " .. class) end
  end
  if out then out:close(); print("\nEvery change: " .. opt.out) end
  os.exit(failed and 1 or 0)
end

-- Child: one class.
local class, token = opt.class, opt.class:upper()
local say = print
print = function() end
arg = { [0] = "tools/smoke.lua", class, "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = say
if not ok then error(err, 0) end
local ns = _G.PREPPED_NS
local Core, cdb = ns.Core, ns.cdb
local all = L.fields(ns.SimRankings)
if #opt.ep > 0 then
  all = {}
  for _, f in ipairs(opt.ep) do for k, v in pairs(L.read(f)) do all[k] = v end end
end

local SLOT, SLOTS = Core.SLOT_NAME, { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local HIDE, RAIDS = { "reputation", "profession", "darkmoon", "pvp", "nexus" }, ns.Sim.RAIDS
local function filters(...)
  local f = ns.SavedVars.defaultFilters()
  for _, list in ipairs({ ... }) do for _, k in ipairs(list) do f[k] = true end end
  return f
end
local VIEWS = { { "default", filters() }, { "all filters", filters(HIDE) }, { "raids ticked", filters(RAIDS) },
  { "AoE setup", filters(), aoe = true } }
cdb.weights, cdb.picks, cdb.customWeights = {}, {}, {}
local name = function(id) local i = id and Core.data().items[id]; return i and i.name or (id and "item " .. id) or "empty" end

-- One spec in one view, as it stands: { bis = { [inv] = id }, menu = { [inv] = { { id, text } } }, set }.
local function see(spec, view)
  for k in pairs(cdb.filters) do cdb.filters[k] = nil end
  for k, v in pairs(view[2]) do cdb.filters[k] = v end
  cdb.setups = view.aoe and { { id = 1, name = "aoe", spec = spec, weights = "simgear", aoe = true } } or {}
  Core.changed(true)
  local key = view.aoe and "setup:1" or nil
  local ctx = Core.specContext(spec, "simgear", key or Core.pickKey(spec))
  if not ctx then return nil end
  local out = { bis = {}, menu = {}, set = Core.weightSetFor(spec, "simgear", key or Core.pickKey(spec)) }
  for inv = 1, 18 do out.bis[inv] = ctx.bisIDs[inv] end
  if not view.aoe then
    for _, inv in ipairs(SLOTS) do
      local list = Core.pickChoices(spec, inv, 1000)
      out.menu[inv] = {}
      for i, c in ipairs(list or {}) do
        out.menu[inv][i] = { id = c.id, text = c.simText or (c.share and math.floor(c.share * 100 + 0.5) .. "%") or "-" }
      end
    end
  end
  -- The to-do list as a bare character has it: the enchant for every row and the consumables.
  if not view.aoe then
    out.plan = {}
    Core.setSpec(spec)
    Core.changed(true)
    local v = Core.compute()
    local enchants = 0
    for _, step in ipairs(v.state.todos) do
      if step.kind == "enchant" then out.plan[#out.plan + 1], enchants = step.label, enchants + 1 end
    end
    assert(enchants > 0, spec .. ": no enchant to-dos read")
    for _, r in ipairs(v.consumableRows or {}) do out.plan[#out.plan + 1] = r.item.name end
  end
  out.sim = not view.aoe and Core.simFor(spec, out.set) or nil
  out.weigh = Core.weigher(spec, out.set)
  return out
end

-- Weights in attack (or spell) power units: "Agility 2.87 -> 2.66".
local function weightsText(before, after)
  local b, w, keys, out = ns.Weights.inAP(before), ns.Weights.inAP(after), {}, {}
  for k in pairs(b) do keys[k] = true end
  for k in pairs(w) do keys[k] = true end
  local list = {}
  for k in pairs(keys) do list[#list + 1] = k end
  table.sort(list)
  for _, k in ipairs(list) do
    local x, y = b[k] or 0, w[k] or 0
    if math.max(x, y) >= 0.01 then out[#out + 1] = ("%s %.3g -> %.3g"):format(k, x, y) end
  end
  return table.concat(out, ", ")
end

local function number(text) return tonumber((text:gsub("[~%%]", ""))) or (text == "BiS" or text:find("≈")) and 100 or nil end

local shown = 0
for _, spec in ipairs(ns.Spec.specsOf(token)) do
  local key = ns.SimRankings[token .. "_" .. spec] and (token .. "_" .. spec) or spec
  local run = ns.Sim.run(ns.SimRankings, spec, "preraid", ns.Sim.encounter(ns.SimRankings, spec, token, nil), token)
  say(("\n== %s %s"):format(class, spec))
  if not run then say("  no sim run: SimGear's weights, as before")
  elseif run.role == "healer" then say("  healer, no EP: SimGear's weights, as before")
  elseif not all[key] then
    say("  NO EP: SimGear's weights, as before")
    if not opt.partial then error(class .. " " .. spec .. " has no EP (--partial to go on)", 0) end
  elseif ns.EP.KEEP[spec] and not opt.kept then say("  held back (EP.KEEP): SimGear's weights, as before; --kept to see its EP")
  else
    ns.EP.KEEP[spec] = nil
    shown = shown + 1
    for v, view in ipairs(VIEWS) do
      L.apply(ns.SimRankings, nil)
      local before = see(spec, view)
      L.apply(ns.SimRankings, { [key] = all[key] })
      local after = see(spec, view)
      if not (before and after) then error(spec .. ": no weights", 0) end
      if not after.set.ep then error(spec .. ": the EP can't be read or put on SimGear's points", 0) end
      if v == 1 then
        local e = ns.Sim.ep(ns.Sim.run(ns.SimRankings, spec, "preraid", "single", token))
        local drift = {}
        for k, d in pairs(e.drift) do drift[#drift + 1] = ("%s %+.0f%%"):format(k, d.pct) end
        table.sort(drift)
        say(("  EP %s, %s; hit weight: %s; drift: %s"):format(e.upstream, e.metric, after.set.ep.hit == "ep" and "the EP's"
          or "SimGear's (the EP's was measured past the cap)", #drift > 0 and table.concat(drift, ", ") or "none recorded"))
        say("  weights (AP or spell power = 1): " .. weightsText(before.set.base, after.set.base))
        if before.sim then
          -- Only rows whose worth is their stats: no simmed or hand-set effect and no set, which the weights don't price.
          local items, fx = Core.data().items, before.set.ws.effects
          local inSet = {}
          for _, s in pairs(Core.data().sets or {}) do for _, id in ipairs(s.items or {}) do inSet[id] = true end end
          local function plain(id) return not fx[id] and not inSet[id] and not (items[id] and items[id].setID) end
          local x, n = L.agree(before.sim.run, before.weigh, plain)
          local y = L.agree(after.sim.run, after.weigh, plain)
          if x then say(("  same order as the sim, %d pairs of its plain armor and ring rows: %.0f%% -> %.0f%%"):format(n, x * 100, y * 100)) end
        end
      end
      local swaps = {}
      for _, inv in ipairs(SLOTS) do
        local x, y = before.bis[inv], after.bis[inv]
        if x ~= y then
          swaps[#swaps + 1] = ("%s: %s -> %s"):format(SLOT[inv] or inv, name(x), name(y))
          say(table.concat({ "@", class, spec, view[1], SLOT[inv] or inv, "BiS", y or 0, "", name(x), name(y) }, "\t"))
        end
      end
      local moved, total, sum, big = 0, 0, 0, {}
      for _, inv in ipairs(SLOTS) do
        local was = {}
        for i, c in ipairs(before.menu[inv] or {}) do was[c.id] = c.text end
        for i, c in ipairs(after.menu[inv] or {}) do
          local x, y = was[c.id] and number(was[c.id]), number(c.text)
          total = total + 1
          if was[c.id] ~= c.text then
            moved = moved + 1
            say(table.concat({ "@", class, spec, view[1], SLOT[inv] or inv, "% of BiS", c.id, name(c.id), was[c.id] or "-", c.text }, "\t"))
          end
          -- The top 15, what the menu shows.
          if x and y and i <= 15 then
            sum = sum + 1
            if math.abs(x - y) >= 5 then big[#big + 1] = { d = math.abs(x - y), s = ("%s %s %s -> %s"):format(SLOT[inv] or inv, name(c.id), was[c.id], c.text) } end
          end
        end
      end
      say(("  [%s] BiS: %s"):format(view[1], #swaps == 0 and "same" or table.concat(swaps, "; ")))
      if before.plan then
        local function only(x, y)
          local has, t = {}, {}
          for _, n in ipairs(y) do has[n] = true end
          for _, n in ipairs(x) do if not has[n] then t[#t + 1] = n end end
          return t
        end
        local gone, new = only(before.plan, after.plan), only(after.plan, before.plan)
        if #gone + #new > 0 then
          say(("    enchants and consumables: %s -> %s"):format(#gone > 0 and table.concat(gone, ", ") or "none",
            #new > 0 and table.concat(new, ", ") or "none"))
          for _, n in ipairs(gone) do say(table.concat({ "@", class, spec, view[1], "", "to-do", "", n, "yes", "no" }, "\t")) end
          for _, n in ipairs(new) do say(table.concat({ "@", class, spec, view[1], "", "to-do", "", n, "no", "yes" }, "\t")) end
        end
      end
      if total > 0 then
        table.sort(big, function(p, q) if p.d ~= q.d then return p.d > q.d end return p.s < q.s end)
        local top = {}
        for i = 1, math.min(3, #big) do top[i] = big[i].s end
        say(("    %% of BiS: %d of %d items change; in the menus' top 15, %d of %d by 5 points or more%s"):format(moved, total,
          #big, sum, #top > 0 and (": " .. table.concat(top, "; ")) or ""))
      end
    end
  end
end
say("DONE")
