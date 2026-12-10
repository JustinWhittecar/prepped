-- Player matrix child (#101): one player, one fresh process, on tools/smoke.lua's stubs. tools/matrix.sh plans the
-- combinations and runs this once per line. Who plays is smoke.lua's PREPPED_* knobs (faction, level, known spells,
-- talent group and talents, instance, PREPPED_BACKUP data modes); what happens to them is this file's M_* knobs:
--   M_CLASS (Druid...)  M_SPEC (auto | talents | <SPEC>: chosen for the active group)
--   M_GEAR (naked | partial: every other BiS slot | bis | bisfull: BiS, BiS enchants and the planned consumables)
--   M_FILTERS (none | all: every "Obtainable" filter on)  M_WEIGHTS (<preset> | custom | custom-anchor0)
--   M_SCRIPT (levelup: ding one level | swapgroup: swap talent group mid-session)
-- Prints "RESULT\t<combo>\t<k=v ...>" (always with ran=1 when it got through) and one "ISSUE\t<combo>\t<kind>\t<detail>"
-- per problem found. Run from the repo root.
local t0 = os.clock()
local E = function(k, d) local v = os.getenv(k); if v == nil or v == "" then return d end return v end
local class = E("M_CLASS", "Druid")
local token = class:upper()
local specMode = E("M_SPEC", "auto")
local gearMode = E("M_GEAR", "naked")
local filterMode = E("M_FILTERS", "none")
local faction = E("PREPPED_FACTION", "Alliance")
local level = tonumber(E("PREPPED_LEVEL", "60"))
local group = tonumber(E("PREPPED_GROUP", "1"))
local raidMode = E("M_RAID", "0") == "1"
local dataMode = E("PREPPED_BACKUP", "live")
local tree = E("PREPPED_TALENTS", nil)
local forced = (specMode ~= "auto" and specMode ~= "talents") and specMode or nil
local combo = table.concat({ class, faction, "L" .. level, "dw-" .. (E("PREPPED_KNOWN", ""):find("674") and "1" or "0"),
  gearMode, raidMode and "raid" or E("PREPPED_INSTANCE", "world"), dataMode,
  specMode .. (tree and (":" .. tree) or ""), "g" .. group, "f-" .. filterMode, "w-" .. E("M_WEIGHTS", "default"),
  "s-" .. E("M_SCRIPT", "none") }, "/")

local issues = {}
local function issue(kind, detail) issues[#issues + 1] = kind .. "\t" .. tostring(detail) end
local realPrint = print
local printed = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end printed[#printed + 1] = table.concat(t, " ") end
local function finish(fields)
  print = realPrint
  fields.ms = string.format("%.0f", (os.clock() - t0) * 1000)
  local kv = {}
  for k, v in pairs(fields) do kv[#kv + 1] = k .. "=" .. tostring(v) end
  table.sort(kv)
  realPrint("RESULT\t" .. combo .. "\t" .. table.concat(kv, " "))
  for _, i in ipairs(issues) do realPrint("ISSUE\t" .. combo .. "\t" .. i) end
  if os.getenv("M_VERBOSE") then for _, l in ipairs(printed) do realPrint("  | " .. l) end end
end

-- Load and enter the world on smoke.lua's stubs, stopping there (PREPPED_SMOKE_SETUP).
arg = { [0] = "tools/smoke.lua", class, "-", raidMode and "raid" or "-", forced }
local loadOk, loadErr = pcall(dofile, "tools/smoke.lua")
local H = _G.PREPPED_SMOKE
if not loadOk or not H then issue("lua-error", "load: " .. tostring(loadErr or "no harness (PREPPED_SMOKE_SETUP unset?)")); finish({ ran = 0 }); os.exit(1) end
local ns, frames, timers, worn, enchants, bags = H.ns, H.frames, H.timers, H.worn, H.enchants, H.bags
local tooltipHook = H.tooltipHook
_G.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid", HUNTER = "Hunter", MAGE = "Mage", PALADIN = "Paladin", PRIEST = "Priest",
  ROGUE = "Rogue", SHAMAN = "Shaman", WARLOCK = "Warlock", WARRIOR = "Warrior" }
local function fire(event, ...)
  for _, f in ipairs(frames) do if f.scripts.OnEvent then
    local okE, e = pcall(f.scripts.OnEvent, f, event, ...)
    if not okE then issue("lua-error", event .. ": " .. tostring(e)) end
  end end
end
local function runTimers()
  local n = 0
  while #timers > 0 and n < 500 do n = n + 1; local fn = table.remove(timers, 1); local okT, e = pcall(fn); if not okT then issue("lua-error", "timer: " .. tostring(e)) end end
end
if filterMode == "all" then for _, k in ipairs({ "reputation", "profession", "pvp", "darkmoon", "juju", "nexus" }) do ns.cdb.filters[k] = true end end
if filterMode == "all" then ns.Core.settingsChanged() runTimers() end
-- M_WEIGHTS: <preset id> | custom (SimGear's in AP) | custom-zero (every stat typed 0) | custom-anchor0 (anchor stat 0)
local wmode = E("M_WEIGHTS", "")
if wmode ~= "" and forced then
  ns.cdb.weights[forced] = wmode:match("^custom") and "custom" or wmode
  if wmode == "custom-zero" or wmode == "custom-anchor0" then
    local dd = ns.Core.data(); local raw = dd and dd.specs[forced] and ns.Score.pickSet(dd.specs[forced], 60)
    local cw = {}
    for stat, w in pairs(raw and raw.weights or {}) do cw[stat] = wmode == "custom-zero" and 0 or w end
    for _, a in ipairs({ "AttackPower", "SpellPower", "HealingPower" }) do if cw[a] and wmode == "custom-anchor0" then cw[a] = 0 end end
    ns.cdb.customWeights[forced] = cw
  end
  ns.Core.settingsChanged()
  runTimers()
end

local Core = ns.Core
-- M_SCRIPT=levelup: start one level below, then ding (PLAYER_LEVEL_UP); swapgroup: start on the other talent group, then swap.
local script = E("M_SCRIPT", "")
if script == "levelup" then
  local before = Core.view and Core.view.state and Core.view.state.prep
  level = level + 1
  H.level(level)
  fire("PLAYER_LEVEL_UP", level)
  runTimers()
  if os.getenv("M_VERBOSE") then realPrint("levelup: prep before " .. tostring(before) .. " after " .. tostring(Core.view.state.prep)) end
elseif script == "swapgroup" then
  local before = Core.view and Core.view.spec
  group = group == 1 and 2 or 1
  H.group(group)
  fire("ACTIVE_TALENT_GROUP_CHANGED", group, group == 1 and 2 or 1)
  runTimers()
  if os.getenv("M_VERBOSE") then realPrint("swapgroup: spec before " .. tostring(before) .. " after " .. tostring(Core.view.spec)) end
end
local function check(stage)
  local v = Core.view
  if Core.lastError then issue("lua-error", stage .. ": " .. tostring(Core.lastError)); Core.lastError = nil end
  if not v then issue("no-view", stage) return nil end
  local okT, t = pcall(ns.Tracker.lines, v.state)
  if not okT then issue("lua-error", stage .. " Tracker.lines: " .. tostring(t)) return v, nil end
  -- A gear to-do per BiS listing: the same non-unique item in both hands is two copies to get (#102), so it may
  -- have two to-dos; more to-dos than listings is a duplicate.
  local seenIDs, listings = {}, {}
  for inv, b in pairs(v.slotData and v.slotData.bis or {}) do
    if type(inv) == "number" and b then listings[b.id] = (listings[b.id] or 0) + 1 end
  end
  if os.getenv("M_VERBOSE") then realPrint("TRACKER " .. stage .. ": " .. t.header) for _, l in ipairs(t.lines) do realPrint("  [" .. tostring(l.kind) .. "] " .. tostring(l.text)) end end
  for _, l in ipairs(t.lines) do
    local txt = l.text
    if type(txt) ~= "string" then issue("nil-text", stage .. " " .. tostring(l.kind))
    else
      if txt:find("nil") then issue("nil-text", stage .. " " .. txt) end
      if txt:find("item %d+") then issue("raw-item-name", stage .. " " .. txt) end
      if txt:find("%f[%a]nan%f[%A]") or txt:find("%f[%a]inf%f[%A]") or txt:find("%f[%a]NaN") or txt:find("%-%d+%%") then issue("bad-number", stage .. " " .. txt) end
    end
    if l.itemID and l.kind == "gear" then
      seenIDs[l.itemID] = (seenIDs[l.itemID] or 0) + 1
      if seenIDs[l.itemID] > math.max(listings[l.itemID] or 0, 1) then issue("duplicate-todo", stage .. " " .. txt) end
    end
  end
  if t.header:find("%f[%a]nan%f[%A]") or t.header:find("%f[%a]inf%f[%A]") then issue("bad-number", stage .. " header " .. t.header) end
  return v, t
end

local function pct(x) return x and string.format("%.1f", x * 100) or "-" end
local function badNum(x) return x ~= nil and (x ~= x or x == math.huge or x == -math.huge or x < -1e-9 or x > 1 + 1e-9) end

local v, t = check("first")
-- Which data it ran on (test/lib.lua's PREPPED_TEST_DATA, smoke.lua's PREPPED_BACKUP) and how much of it: a run on
-- nothing must not pass as a clean one.
local nItems = 0
for _ in pairs(ns.Core.data() and ns.Core.data().items or {}) do nItems = nItems + 1 end
local fields = { ran = 1, spec = v and tostring(v.spec), badge = v and tostring(v.state.badge),
  data = E("PREPPED_TEST_DATA", "simgear") .. "/" .. dataMode, items = nItems }
if dataMode ~= "none" and nItems < 1000 then issue("no-data", "only " .. nItems .. " items loaded") end
if not v then finish(fields) os.exit(1) end
fields.header = t and ("'" .. t.header .. "'") or "?"
fields.lines = t and #t.lines or -1
local r = v.readiness
if level >= 60 and not v.spec then issue("no-spec", "no spec detected and none chosen, choices=" .. tostring(v.state.specChoices and #v.state.specChoices)) end
if forced and script ~= "swapgroup" and v.spec ~= forced then issue("spec-mismatch", "forced " .. forced .. " for group " .. group .. " but scored " .. tostring(v.spec)) end

-- BiS items: names, faction, level, duplicates.
local d = Core.data()
local PVP_A = { "Private's", "Corporal's", "Knight's", "Knight%-Lieutenant's", "Knight%-Captain's", "Knight%-Champion's",
  "Lieutenant Commander's", "^Commander's", "^Marshal's", "Field Marshal's", "Grand Marshal's", "Stormpike", "Silverwing", "Arathor", "Highlander's", "Ironforge", "Darnassus" }
local PVP_H = { "Scout's", "Grunt's", "Senior Sergeant's", "First Sergeant's", "Stone Guard's", "Blood Guard's", "Legionnaire's",
  "Centurion's", "Lieutenant General's", "^General's", "Warlord's", "High Warlord's", "Frostwolf", "Warsong", "Defiler's", "Orgrimmar", "Undercity", "Thunder Bluff", "Sen'jin" }
local function sideOf(name)
  for _, p in ipairs(PVP_A) do if name:find(p) then return "Alliance" end end
  for _, p in ipairs(PVP_H) do if name:find(p) then return "Horde" end end
end
local REPSIDE = { [509] = "Alliance", [510] = "Horde", [729] = "Horde", [730] = "Alliance", [47] = "Alliance", [54] = "Alliance",
  [69] = "Alliance", [72] = "Alliance", [890] = "Alliance", [68] = "Horde", [76] = "Horde", [81] = "Horde", [530] = "Horde", [911] = "Horde" }
local function wrongSide(id, item)
  local name = item and item.name or ""
  local s = sideOf(name)
  if s and s ~= faction then return "name:" .. s end
  local f = ns.Lists.reputation and ns.Lists.reputation[id]
  -- The list tags each item with one faction; Alterac Valley rewards both quartermasters sell are the player's
  -- side's too (#80): Stormpike 13216/13217, Frostwolf 13218/13219.
  local OWN_QM = faction == "Horde" and { [13218] = true, [13219] = true } or { [13216] = true, [13217] = true }
  local ownVendor = false
  for _, src in ipairs(type(item and item.sources) == "table" and item.sources or {}) do
    if src.type == "vendor" and OWN_QM[src.id] then ownVendor = true end
  end
  if f and REPSIDE[f] and REPSIDE[f] ~= faction and not ownVendor then return "replist:" .. f end
  local rep = d and d.reps and d.reps[id]
  local fac = rep and d.factions and d.factions[rep[1]]
  if fac and fac.side and fac.side ~= faction then return "simgear-rep:" .. tostring(fac.name) end
  for _, src in ipairs(type(item and item.sources) == "table" and item.sources or {}) do
    local z = type(src.zone) == "string" and src.zone:match("^(%a+) PVP Barracks$")
    if z and z ~= faction then return "barracks:" .. z end
  end
end
local nBis = 0
local function scanBis(stage, bmap)
  local seen = {}
  for inv, b in pairs(bmap or {}) do
    local row = { pct = 0 }
    if type(inv) == "number" and b then
      nBis = nBis + 1
      local item = b.item or {}
      local name = item.name
      if not name or name:match("^item %d+$") then issue("raw-item-name", stage .. " BiS inv " .. inv .. " id " .. tostring(b.id)) end
      local ws = wrongSide(b.id, item)
      if ws then issue("wrong-faction", stage .. " BiS inv " .. inv .. " " .. tostring(name) .. " (" .. b.id .. ") " .. ws) end
      if item.req and item.req > 60 then issue("unobtainable", stage .. " BiS req " .. item.req .. " " .. tostring(name)) end
      if seen[b.id] and (ns.UniqueEquipped and ns.UniqueEquipped[b.id] or item.unique) then
        issue("duplicate-unique", stage .. " " .. tostring(name) .. " in inv " .. seen[b.id] .. " and " .. inv)
      end
      -- The same item in two slots is fine unless it's unique (above): two copies of a PvP dagger can be bought (#102).
      local rec = ns.ForeverItemData and ns.ForeverItemData[b.id]
      if rec and rec.classes and not rec.classes[token] then issue("wrong-class", stage .. " " .. tostring(name) .. " classes exclude " .. token) end
      if type(item.sources) ~= "table" or #item.sources == 0 then issue("no-source", stage .. " BiS " .. tostring(name) .. " (" .. b.id .. ")")
      else
        local okS, txt = pcall(ns.SlotPanel.sourcesText, item, true)
        if not okS or txt:find("nil") then issue("nil-text", stage .. " source of " .. tostring(name) .. " (" .. b.id .. "): " .. tostring(txt)) end
      end
      seen[b.id] = inv
      if badNum(row.pct) then issue("bad-number", stage .. " row pct " .. tostring(row.pct) .. " inv " .. inv) end
    end
  end
end
local function scanTodos(stage, rr)
  for _, s in ipairs(rr and rr.steps or {}) do
    if not s.label or s.label:find("nil") then issue("nil-text", stage .. " step " .. tostring(s.label)) end
    if s.gain and (s.gain ~= s.gain or s.gain < 0) then issue("bad-number", stage .. " step gain " .. tostring(s.gain) .. " " .. tostring(s.label)) end
    if s.id and d then
      local item = d.items[s.id]
      local ws = wrongSide(s.id, item or {})
      if ws then issue("wrong-faction", stage .. " to-do " .. tostring(s.label) .. " (" .. s.id .. ") " .. ws) end
    end
  end
end

if r then
  fields.pct, fields.gear, fields.ench, fields.cons = pct(r.pct), pct(r.gear), pct(r.enchants), pct(r.consumables)
  for _, k in ipairs({ "pct", "gear", "enchants", "consumables" }) do if badNum(r[k]) then issue("bad-number", "first " .. k .. "=" .. tostring(r[k])) end end
  scanBis("first", v.slotData and v.slotData.bis)
  scanTodos("first", r)
  -- A dual-wielder (Dual Wield known, a one-hander in the main hand) holds a weapon in the off hand; without Dual
  -- Wield it can't. Rogues, Fury and Enhancement are the specs built around it.
  local bis = v.slotData and v.slotData.bis or {}
  local main, off = bis[16] and bis[16].item, bis[17] and bis[17].item
  local offSlot = off and off.slot
  local offWeapon = offSlot == "INVTYPE_WEAPON" or offSlot == "INVTYPE_WEAPONOFFHAND"
  local DW_SPECS = { ASSASSINATION = true, COMBAT = true, SUBTLETY = true, FURY = true, ENHANCEMENT = true }
  local knowsDW = E("PREPPED_KNOWN", ""):find("674") ~= nil
  fields.offhand = offSlot or "none"
  if level >= 60 and v.spec and DW_SPECS[v.spec] and main and main.slot ~= "INVTYPE_2HWEAPON" then
    if knowsDW and not offWeapon then issue("dw-no-offhand", v.spec .. " knows Dual Wield, off hand BiS " .. tostring(off and off.name) .. " (" .. tostring(offSlot) .. ")") end
  end
  if not knowsDW and offWeapon then issue("offhand-without-dw", tostring(off.name) .. " (" .. offSlot .. ") in the off hand without Dual Wield") end
elseif level >= 60 and dataMode ~= "none" then
  issue("not-scored", "badge=" .. tostring(v.state.badge) .. " problem=" .. tostring(v.problem))
end
if level >= 60 and t and #t.lines == 0 and not (r and r.pct and r.pct >= 0.999) and not (t.header:find("Error") == nil and v.state.inRaid) then
  issue("empty-tracker", "header '" .. t.header .. "' with no lines")
end

-- Below 60 (#73): no readiness, gains, bag arrows, buff bar or Equip best; the tracker's band; tooltip lines only on
-- targets, worded by the quest-level rule; the slot panel's status column.
local L = ns.Leveling
local function belowMax(stage, vv, tt)
  if not (vv and tt) then return end
  local band = L.band(level)
  if vv.readiness or vv.state.prep then issue("below60-readiness", stage .. " readiness scored at level " .. level) end
  if vv.buffSlots then issue("below60-buffbar", stage .. " buff bar at level " .. level) end
  local all = tt.header
  for _, l in ipairs(tt.lines) do all = all .. " | " .. tostring(l.text) end
  if all:find("%%") or all:find("readiness") then issue("below60-tracker", stage .. " " .. all) end
  if band == "quiet" then
    if tt.header ~= "Prepped · pre-raid planning from level 50" or #tt.lines > 0 then issue("below60-tracker", stage .. " quiet band: " .. all) end
  else
    local p = vv.state.preraid
    if not tt.header:find("^Pre%-raid BiS %d+/%d+ · Lv " .. level) then issue("below60-tracker", stage .. " header " .. tt.header) end
    if p then
      for _, n in ipairs(p.now) do
        local item = d and d.items[n.id]
        if item and L.reach(item, faction) > level then issue("below60-reach", stage .. " " .. n.name .. " listed as usable at " .. level) end
      end
      if (gearMode == "bis" or gearMode == "bisfull") and stage == "geared" and p.owned ~= p.total then
        issue("below60-owned", stage .. " wearing every target but " .. p.owned .. "/" .. p.total)
      end
    elseif dataMode ~= "none" then issue("below60-tracker", stage .. " no pre-raid plan at " .. level) end
  end
  for inv, b in pairs(vv.slotData and vv.slotData.bis or {}) do
    if type(inv) == "number" and b then
      local link = "item:" .. b.id .. "::::::::60"
      if ns.ItemTooltip.isUpgrade(link) then issue("below60-arrow", stage .. " " .. tostring(b.item.name)) end
      if tooltipHook then
        local out = {}
        local tip = { GetItem = function() return "x", link end, AddLine = function(_, text) out[#out + 1] = text end }
        pcall(tooltipHook, tip, { id = b.id, lines = { { leftText = "x" } } })
        local text = table.concat(out, " | ")
        local want = ": pre-raid BiS · " .. L.usable(b.item, level, faction)
        if not text:find(want, 1, true) then issue("below60-tooltip", stage .. " " .. tostring(b.item.name) .. ": " .. text) end
        if text:find("of BiS", 1, true) or text:find("readiness", 1, true) then issue("below60-tooltip", stage .. " % on " .. text) end
        local q = L.questLevel(b.item, faction)
        if (b.item.req or 0) == 0 and q and q > level and text:find("usable now", 1, true) then
          issue("below60-reach", stage .. " quest reward " .. tostring(b.item.name) .. " usable now at " .. level)
        end
      end
    end
  end
  local okP, sp = pcall(ns.SlotPanel.build, vv)
  if okP and vv.slotData then
    if not sp.preraid then issue("below60-panel", stage .. " slot panel not in pre-raid mode") end
    for _, row in ipairs(sp.rows or {}) do
      local st = row.pctText or ""
      if row.bisID and not (st:find("^✓ ") or st == "now" or st:find("^Lv%d+$") or st:find("^quest Lv%d+$")) then
        issue("below60-panel", stage .. " status '" .. st .. "' for " .. tostring(row.bisName))
      end
      if row.gainText ~= "" then issue("below60-panel", stage .. " gain " .. row.gainText) end
    end
  end
  local n = #printed
  pcall(SlashCmdList.PREPPED, "equip")
  if not (printed[n + 1] or ""):find(L.EQUIP_BEST, 1, true) then issue("below60-equip", stage .. " /prep equip said: " .. tostring(printed[n + 1])) end
end
if level < 60 then belowMax("first", v, t) end
if level < 60 and v.slotData then scanBis("first", v.slotData.bis) end
-- Dinged 60: the one chat line, once.
if script == "levelup" and level >= 60 then
  local dings = 0
  for _, l in ipairs(printed) do if l:find("level 60. Readiness scoring is on", 1, true) then dings = dings + 1 end end
  if dings ~= 1 then issue("ding-line", dings .. " level-60 lines") end
end

-- Slot panel, tooltips for each BiS item, /prep debug.
local okSP, sp = pcall(ns.SlotPanel.build, v)
if not okSP then issue("lua-error", "SlotPanel.build: " .. tostring(sp))
else
  for _, row in ipairs(sp.rows or {}) do
    for _, k in ipairs({ "bisText", "pctText", "gainText" }) do
      local s = row[k]
      if s ~= nil and type(s) ~= "string" then issue("nil-text", "slotpanel " .. k .. " " .. tostring(s))
      elseif s and (s:find("%f[%a]nan%f[%A]") or s:find("%f[%a]inf%f[%A]") or s:find("item %d+")) then issue("bad-number", "slotpanel " .. k .. " " .. s) end
    end
  end
end
if tooltipHook and v.slotData then
  for inv, b in pairs(v.slotData.bis) do
    if type(inv) == "number" then
      local id = b.id
      local out = {}
      local tip = { GetItem = function() return "x", "item:" .. id .. "::::::::60" end, AddLine = function(_, text) out[#out + 1] = text end }
      local okH, e = pcall(tooltipHook, tip, { id = id, lines = { { leftText = "x" } } })
      if not okH then issue("lua-error", "tooltip " .. id .. ": " .. tostring(e)) end
      for _, l in ipairs(out) do if type(l) ~= "string" or l:find("nil") or l:find("%f[%a]nan%f[%A]") then issue("nil-text", "tooltip " .. id .. " " .. tostring(l)) end end
    end
  end
end
if v.buffSlots then
  local okB, list = pcall(ns.Buffs.missing, { instance = v.instance, slots = v.buffSlots, stock = bags })
  if not okB then issue("lua-error", "Buffs.missing: " .. tostring(list))
  else for _, m in ipairs(list) do if not (m.item and m.item.name) then issue("nil-text", "buff missing with no item name") end; if os.getenv("M_VERBOSE") then realPrint("buff missing: " .. tostring(m.item and m.item.name) .. " bags " .. tostring(m.bags)) end end; fields.buffsMissing = #list end
end
pcall(SlashCmdList.PREPPED, "debug")
if Core.lastError then issue("lua-error", "debug: " .. tostring(Core.lastError)); Core.lastError = nil end
local okO, eO = pcall(function() ns.UI.toggleOptions(); PreppedOptions.scripts.OnShow(PreppedOptions) end)
if not okO then issue("lua-error", "options: " .. tostring(eO)) end

-- Gear the character: partial (every other BiS slot), bis (all BiS), bisfull (BiS + enchants + consumables).
if gearMode ~= "naked" and v.slotData then
  local n = 0
  for inv, b in pairs(v.slotData.bis) do
    if type(inv) == "number" and (gearMode ~= "partial" or inv % 2 == 1) then worn[inv] = b.id; n = n + 1 end
  end
  fields.worn = n
  if gearMode == "bisfull" then
    for _, s in ipairs(r and r.steps or {}) do
      if s.kind == "enchant" and s.spell then
        for _, row in ipairs(ns.EnchantData.rows) do if row.spell == s.spell then enchants[s.inv] = row.enchant break end end
      end
    end
    for _, c in ipairs(v.consumableRows or {}) do
      local id = c.item and c.item.id
      -- Rows add up: one stone for each hand is two rows of the same item (#85).
      if id then bags[id] = (bags[id] or 0) + (c.need or 0) end
    end
  end
  fire("PLAYER_EQUIPMENT_CHANGED")
  fire("BAG_UPDATE_DELAYED")
  runTimers()
  local v2, t2 = check("geared")
  if level < 60 then belowMax("geared", v2, t2) end
  local r2 = v2 and v2.readiness
  if r2 then
    fields.pct2, fields.gear2, fields.ench2, fields.cons2 = pct(r2.pct), pct(r2.gear), pct(r2.enchants), pct(r2.consumables)
    for _, k in ipairs({ "pct", "gear", "enchants", "consumables" }) do if badNum(r2[k]) then issue("bad-number", "geared " .. k .. "=" .. tostring(r2[k])) end end
    scanTodos("geared", r2)
    if (gearMode == "bis" or gearMode == "bisfull") and (r2.gear or 0) < 0.999 then
      local left = {}
      for _, s in ipairs(r2.steps or {}) do if s.kind == "gear" then left[#left + 1] = s.label end end
      issue("bis-not-100", "gear " .. pct(r2.gear) .. "% wearing every BiS; gear to-dos left: " .. table.concat(left, ", "))
    end
    if gearMode == "bisfull" and (r2.pct or 0) < 0.999 then
      local left = {}
      for _, s in ipairs(r2.steps or {}) do left[#left + 1] = s.kind .. ":" .. tostring(s.label) end
      issue("bisfull-not-100", "readiness " .. pct(r2.pct) .. " ench " .. pct(r2.enchants) .. " cons " .. pct(r2.consumables) .. "; left: " .. table.concat(left, ", "))
    end
    if gearMode == "partial" and r and r2.gear < r.gear then issue("regress", "gear went down after equipping BiS") end
    if v2.slotData then for inv, b in pairs(v2.slotData.bis) do if type(inv) == "number" and worn[inv] and b.id ~= worn[inv] and gearMode ~= "partial" then
      issue("bis-moved", "inv " .. inv .. " BiS changed from worn " .. worn[inv] .. " to " .. b.id .. " after equipping") end end end
  end
end
fields.bisrows = nBis
if dataMode ~= "none" and nBis == 0 then issue("no-bis", "0 BiS rows") end
finish(fields)
