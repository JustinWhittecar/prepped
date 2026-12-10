-- Below 60 (#73) through the glue, on tools/smoke.lua's stubs and real SimGear (or backup) data, at levels 30, 50, 55,
-- 59 and 60 for three classes: no readiness, gains, bag arrows, buff bar or Equip best below 60; the tracker's pre-raid
-- count from worn, bags and bank; tooltip lines only on targets, with the quest-level rule; the loot alert's keep
-- wording; the one level-60 chat line.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]
local realGetenv, realPrint = os.getenv, print

local function load(class, spec, level)
  _G.PreppedDB, _G.PreppedCharDB = nil, nil
  os.getenv = function(k)
    if k == "PREPPED_SMOKE_SETUP" then return "1" end
    if k == "PREPPED_LEVEL" then return tostring(level) end
    return realGetenv(k)
  end
  print = function() end
  arg = { [0] = "tools/smoke.lua", class, "-", "-", spec }
  local ok, err = pcall(dofile, "tools/smoke.lua")
  print, os.getenv = realPrint, realGetenv
  assert(ok, err)
  return _G.PREPPED_SMOKE
end

local function fire(H, event, ...)
  for _, f in ipairs(H.frames) do if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end end
end
local function settle() _G.PREPPED_RUN_TIMERS() end

-- Chat lines printed while fn runs.
local function said(fn)
  local out = {}
  print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end out[#out + 1] = table.concat(t, " ") end
  local ok, err = pcall(fn)
  print = realPrint
  assert(ok, err)
  return table.concat(out, "\n")
end

-- The lines Prepped adds to an item's tooltip.
local function tip(ns, id)
  local out = {}
  local t = { GetItem = function() return "x", "item:" .. id .. "::::::::60" end, AddLine = function(_, text) out[#out + 1] = text end }
  ns.ItemTooltip.addLines(t, { id = id, lines = { { leftText = "x" } } })
  return out
end

local CASES = { { "Druid", "FERAL_CAT", "Cat" }, { "Rogue", "COMBAT", "Combat" }, { "Mage", "FIRE", "Fire" } }
for _, case in ipairs(CASES) do
  local class, spec, short = case[1], case[2], case[3]
  local H = load(class, spec, 30)
  local ns, Core, L = H.ns, H.ns.Core, H.ns.Leveling
  local bank = {}
  C_Item.GetItemCount = function(id, withBank) return (H.bags[id] or 0) + (withBank and (bank[id] or 0) or 0) end
  ns.db.buffBar = "always"
  ns.db.lootAlert = true
  ns.cdb.collapsed = false
  local faction = UnitFactionGroup("player")
  local function at(level)
    H.level(level)
    Core.changed(true)
    settle()
    return Core.view
  end

  for _, level in ipairs({ 30, 50, 55, 59, 60 }) do
    local name = class .. " lv" .. level .. ": "
    local v = at(level)
    T.eq(name .. "level in the view", v.state.level, level)
    T.eq(name .. "spec", v.spec, spec)
    local t = ns.Tracker.lines(v.state)
    local bis = v.slotData and v.slotData.bis or {}
    local targets = {}
    for inv, b in pairs(bis) do if type(inv) == "number" and b then targets[#targets + 1] = b end end
    T.eq(name .. "BiS targets known at every level", #targets > 10, true)
    if level < 60 then
      T.eq(name .. "no readiness", v.readiness, nil)
      T.eq(name .. "no prep", v.state.prep, nil)
      T.eq(name .. "no to-dos", v.state.todos, nil)
      T.eq(name .. "no buff bar (set to always)", v.buffSlots, nil)
      for _, b in ipairs(targets) do
        T.eq(name .. "no bag arrow on " .. tostring(b.item.name), ns.ItemTooltip.isUpgrade("item:" .. b.id .. "::::::::60"), false)
      end
      local equipSaid = said(ns.Equip.best)
      T.eq(name .. "equip best says why", equipSaid:find(L.EQUIP_BEST, 1, true) ~= nil, true)
    end
    if level < 50 then
      T.eq(name .. "quiet header", t.header, "Prepped · pre-raid planning from level 50")
      T.eq(name .. "quiet: no lines", #t.lines, 0)
    elseif level < 60 then
      local p = v.state.preraid
      T.eq(name .. "pre-raid plan", p ~= nil, true)
      T.eq(name .. "naked: owns nothing", p and p.owned, 0)
      T.eq(name .. "total = targets", p and p.total, #targets)
      T.eq(name .. "header", t.header, "Pre-raid BiS 0/" .. #targets .. " · Lv " .. level .. " · " .. tostring(v.state.badge))
      local all = t.header
      for _, l in ipairs(t.lines) do all = all .. "\n" .. l.text end
      T.eq(name .. "no % in the tracker", all:find("%%") == nil, true)
      T.eq(name .. "no readiness in the tracker", all:find("readiness") == nil, true)
      -- Every listed target is usable now, by the quest-level rule.
      for _, n in ipairs(p and p.now or {}) do
        local item = Core.data().items[n.id]
        T.eq(name .. n.name .. " usable now", L.reach(item, faction) <= level, true)
      end
      T.eq(name .. "the rest counted", #(p and p.now or {}) + (p and p.later.count or 0), #targets)
    else
      T.eq(name .. "readiness back", v.readiness ~= nil and v.state.prep ~= nil, true)
      T.eq(name .. "header", t.header:find("^Prep %d+%%") ~= nil, true)
      local up = false
      for _, b in ipairs(targets) do up = up or ns.ItemTooltip.isUpgrade("item:" .. b.id .. "::::::::60") end
      T.eq(name .. "arrows back", up, true)
      T.eq(name .. "buff bar back", v.buffSlots ~= nil, true)
    end
    -- Tooltips: a target's line below 60 says whose and when, never a %; at 60 the % line.
    for _, b in ipairs(targets) do
      local lines = table.concat(tip(ns, b.id), "\n")
      if level < 60 then
        local want = "Prepped (" .. short .. "): pre-raid BiS · " .. L.usable(b.item, level, faction)
        T.eq(name .. "tooltip " .. tostring(b.item.name), lines:find(want, 1, true) ~= nil, true)
        T.eq(name .. "tooltip no % " .. tostring(b.item.name), lines:find("of BiS", 1, true) == nil and lines:find("readiness", 1, true) == nil, true)
        -- A quest reward (req 0) is never usable now before its quest's level.
        local q = L.questLevel(b.item, faction)
        if (b.item.req or 0) == 0 and q and q > level then
          T.eq(name .. "quest reward not usable now: " .. tostring(b.item.name), lines:find("usable now", 1, true) == nil, true)
          T.eq(name .. "quest reward wording: " .. tostring(b.item.name), lines:find("from a level-" .. q .. " quest", 1, true) ~= nil, true)
        end
      end
    end
  end

  -- A gear item that is no target gets no Prepped line below 60.
  at(55)
  local bisIDs = {}
  for inv, b in pairs(Core.view.slotData.bis) do if type(inv) == "number" then bisIDs[b.id] = true end end
  local other
  for id, item in pairs(Core.data().items) do
    if not other and not bisIDs[id] and item.slot == "INVTYPE_CHEST" and not item.tradeIn then
      local r = ns.ItemTooltip.evaluate(spec, id, "item:" .. id)
      if type(r) == "table" then other = id end
    end
  end
  T.eq(class .. ": found a scored non-target", other ~= nil, true)
  if other then
    local lines = table.concat(tip(ns, other), "\n")
    T.eq(class .. " lv55: no line on a non-target", lines:find("Prepped", 1, true) == nil, true)
  end

  -- Owned counts from worn, bags and bank; owned targets leave the list.
  local v = at(55)
  local invs = {}
  for inv, b in pairs(v.slotData.bis) do if type(inv) == "number" then invs[#invs + 1] = inv end end
  table.sort(invs)
  local wornB, bagB, bankB = v.slotData.bis[invs[1]], v.slotData.bis[invs[2]], v.slotData.bis[invs[3]]
  H.worn[invs[1]] = wornB.id
  H.bags[bagB.id] = 1
  bank[bankB.id] = 1
  fire(H, "PLAYER_EQUIPMENT_CHANGED")
  fire(H, "BAG_UPDATE_DELAYED")
  settle()
  v = Core.view
  T.eq(class .. " lv55: worn + bags + bank owned", v.state.preraid.owned, 3)
  local t = ns.Tracker.lines(v.state)
  T.eq(class .. " lv55: header counts them", t.header:find("^Pre%-raid BiS 3/") ~= nil, true)
  for _, l in ipairs(t.lines) do
    T.eq(class .. " lv55: owned not listed " .. l.text, l.itemID ~= wornB.id and l.itemID ~= bagB.id and l.itemID ~= bankB.id, true)
  end
  local sp = ns.SlotPanel.build(v)
  local status = {}
  for _, r in ipairs(sp.rows) do if r.bisID then status[r.bisID] = r.pctText end end
  T.eq(class .. " lv55: panel worn", status[wornB.id], "✓ worn")
  T.eq(class .. " lv55: panel bags", status[bagB.id], "✓ bags")
  T.eq(class .. " lv55: panel bank", status[bankB.id], "✓ bank")
  T.eq(class .. " lv55: panel legend", sp.legend, "★ BiS · ⚑ your pick · status")

  -- Loot alert below 60: keep wording, no %; owned: silent.
  local missing
  for _, inv in ipairs(invs) do
    local b = v.slotData.bis[inv]
    if not Core.itemPlace(b.id) then missing = missing or b end
  end
  local link = "|Hitem:" .. missing.id .. "|h[" .. missing.item.name .. "]|h"
  local msg = said(function() ns.Watch.alert(link) end)
  local usable = L.usable(missing.item, 55, faction)
  local want = "[" .. missing.item.name .. "]|h dropped: pre-raid BiS for " .. short
    .. (usable ~= "usable now" and (" (" .. usable .. ")") or "") .. ", keep it"
  T.eq(class .. " lv55: loot alert", msg:find(want, 1, true) ~= nil, true)
  T.eq(class .. " lv55: loot alert no %", msg:find("%%") == nil, true)
  local ownedLink = "|Hitem:" .. bagB.id .. "|h[x]|h"
  T.eq(class .. " lv55: owned drop silent", said(function() ns.Watch.alert(ownedLink, nil, true) end), "")

  -- Dinging 60: one chat line with the new readiness, once.
  at(59)
  local ding = said(function()
    H.level(60)
    fire(H, "PLAYER_LEVEL_UP", 60)
    settle()
  end)
  local prep = Core.view.state.prep
  T.eq(class .. ": ding line", ding:find("Prepped:|r level 60. Readiness scoring is on: Prep "
    .. math.floor(prep * 100 + 0.5) .. "%.", 1, true) ~= nil, true)
  local again = said(function() fire(H, "PLAYER_LEVEL_UP", 60); settle() end)
  T.eq(class .. ": ding line once", again:find("level 60", 1, true), nil)
  -- A character loaded at 60 never gets it.
  H = load(class, spec, 60)
  local quiet = said(function() fire(H, "PLAYER_ENTERING_WORLD"); settle() end)
  T.eq(class .. ": no ding line logging in at 60", quiet:find("level 60", 1, true), nil)
end

arg = { [0] = testName }
T.done()
