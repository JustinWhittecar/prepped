-- ItemTooltip: hooks the game's item tooltips and adds Prepped's one line (Tooltip.lua works it out).
-- The active spec always; beside it your other setups (Setups.lua), or with none the other talent
-- group's spec, then a line for each of the class's other specs. Those show always, or only while Shift
-- is held with the "Shift only" option (ns.db.tooltipShift). A line is scored for a profile (Core.profile): a spec, a weight choice and the key
-- its picks are stored under (nil choice and key: the spec's profile now).
local _, ns = ...
local Core, TT = ns.Core, ns.Tooltip
local IT = {}
ns.ItemTooltip = IT

local UNSCORED, SKIP = "unscored", "skip"

-- Per spec and weight choice: its context, and each item's result. Every recompute (gear, bags,
-- talents, settings, Core.changed(true)) starts both again, since worn gear moves the gain. setName: a
-- setup's equipment set, scored as its worn gear (Core.specContext); nil for what you wear now.
local contexts, results = {}, {}
function IT.reset() contexts, results = {}, {} end
table.insert(Core.listeners, IT.reset)

local function keyOf(spec, choice, pkey, setName)
  if not (choice and pkey) then
    local p = Core.profileFor(spec)
    choice, pkey = choice or p.choice, pkey or p.key
  end
  return spec .. ":" .. choice .. ":" .. pkey .. ":" .. (setName or "")
end

local function context(spec, choice, pkey, setName)
  local k = keyOf(spec, choice, pkey, setName)
  if contexts[k] == nil then contexts[k] = Core.specContext(spec, choice, pkey, setName) or false end
  return contexts[k] or nil
end

-- Set bonus points gained or lost by putting item `id` in `inv` (both hands for a two-hander),
-- counted as gearPart counts them: only BiS's sets, each capped at BiS's bonus.
local function setGain(ctx, id, inv, twoHand)
  -- The worn slots it empties: its own, the off hand for a two-hander, the two-hander for an off hand.
  local out = { inv }
  if twoHand then out[2] = 17 elseif inv == 17 and ctx.wornTwoHand then out[2] = 16 end
  local gain = 0
  for setID, s in pairs(ctx.bisSets) do
    local set = ctx.sets[setID]
    if set then
      local n = 0
      for slot = 1, 18 do if ctx.wornIDs[slot] and set.items[ctx.wornIDs[slot]] then n = n + 1 end end
      local after = n
      for _, slot in ipairs(out) do if ctx.wornIDs[slot] and set.items[ctx.wornIDs[slot]] then after = after - 1 end end
      if set.items[id] then after = after + 1 end
      gain = gain + math.min(ctx.setBonusAt(set, after), s.points) - math.min(ctx.setBonusAt(set, n), s.points)
    end
  end
  return gain
end

-- An item's result for a spec: Tooltip.evaluate's table, UNSCORED, or SKIP (not gear for this spec).
-- lines: the tooltip's left texts, for its class restriction.
function IT.evaluate(spec, id, link, lines, choice, pkey, setName)
  local ctx = context(spec, choice, pkey, setName)
  if not ctx then return UNSCORED end
  local _, _, _, loc, _, classID, subclassID = C_Item.GetItemInfoInstant(link or id)
  local places = TT.placesFor(loc, ctx.dualWield)
  if not places then return SKIP end
  if ns.Classes.barredType(ctx.token, { classID = classID, subclassID = subclassID, equipLoc = loc }) then return SKIP end
  if ctx.excluded and ctx.excluded[loc] then return SKIP end
  if Core.otherClass(id, ctx.token, lines) then return SKIP end
  local item = ctx.item(id, link)
  if not item then return UNSCORED end
  -- The spec's main attack needs a dagger and this isn't one: the off hand is its only place, if any.
  local barredMain, barredOff = ctx.barredMain(id, item, subclassID), ctx.barredOff(id, item, subclassID)
  if barredMain or barredOff then
    places = TT.placesFor(loc, ctx.dualWield, barredMain, barredOff)
    if not places then return SKIP end
  end
  local worn = false
  for _, pl in ipairs(places) do if ctx.wornIDs[pl.inv] == id then worn = true end end
  for _, pl in ipairs(places) do
    pl.points = ctx.points(id, item, pl.offHand)
    pl.bisHit, pl.wornHit = ctx.hit(pl.inv, item) -- hit caps (prepped-sim#48)
    if ctx.weigh then pl.simPoints = ctx.weigh(id, item, pl.offHand) end
    pl.worn = worn
    pl.setGain = setGain(ctx, id, pl.inv, pl.twoHand)
  end
  return TT.evaluate({ id = id, bisIDs = ctx.bisIDs, places = places, bis = ctx.bis, worn = ctx.worn, wornTwoHand = ctx.wornTwoHand, total = ctx.total,
    sim = ctx.sim, wornIDs = ctx.wornIDs, bisHit = ctx.bisHit, simBis = ctx.simBis, simWorn = ctx.simWorn }) or SKIP
end

-- An item's result for a spec, kept until the next recompute. Bag icons ask without the tooltip's
-- lines (Core.otherClass asks the game for them), so their results are kept apart.
local function result(spec, id, link, lines, choice, pkey, setName)
  local k = keyOf(spec, choice, pkey, setName)
  local bySpec = results[k] or {}
  results[k] = bySpec
  local key = (link and ns.Stats.linkSuffix(link)) and link or id
  if not lines then key = "bag:" .. key end
  if bySpec[key] == nil then
    local ok, r = Core.try(IT.evaluate, spec, id, link, lines, choice, pkey, setName)
    if not ok then r = SKIP end
    bySpec[key] = r
  end
  return bySpec[key]
end

-- The green upgrade arrow: the game's bag-upgrade atlas, or the pet battle "strong" badge where a
-- client lacks it. Size in pixels.
function IT.arrow(size)
  size = size or 14
  if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("bags-greenarrow") then
    return "|A:bags-greenarrow:" .. size .. ":" .. size .. "|a"
  end
  return "|TInterface\\PetBattles\\BattleBar-AbilityBadge-Strong:" .. size .. ":" .. size .. "|t"
end

-- The line for a spec, or nil for none (an upgrade's line starts with the arrow). label: nil for the active spec.
-- Also whether it's unscored. opts: setName (a setup's equipment set, its gear counted as worn), noGain (a spec
-- with no set of its own: against BiS only, since what you wear is another spec's gear).
function IT.lineFor(spec, id, link, label, lines, choice, pkey, opts)
  opts = opts or {}
  local r = result(spec, id, link, lines or {}, choice, pkey, opts.setName)
  if r == SKIP then return nil end
  if r ~= UNSCORED and opts.noGain then
    local copy = {}
    for k, v in pairs(r) do copy[k] = v end
    copy.gain = nil
    r = copy
  end
  return TT.line(label, r ~= UNSCORED and r or nil, IT.arrow() .. " ", opts.setName and "in set" or nil), r == UNSCORED
end

-- Whether an item (by link) is an upgrade on what you wear for the spec Prepped is scoring.
function IT.isUpgrade(link)
  local spec = Core.view and Core.view.spec
  if not (spec and link) then return false end
  -- Below 60 SimGear's arrows say what's better for your level; Prepped's would mean something else (#73).
  if IT.belowMax() then return false end
  local id = C_Item.GetItemInfoInstant(link)
  if not id then return false end
  return TT.isUpgrade(result(spec, id, link, nil))
end

-- Below 60 (#73): only targets and hand-ins get a line, with no % or gain.
function IT.belowMax()
  local level = Core.view and Core.view.state and Core.view.state.level
  return level ~= nil and level < ns.Leveling.MAX
end

-- A profile's line below 60 when the item is one of its targets: "Prepped (Cat): pre-raid BiS · usable at 58". nil otherwise.
function IT.preraidLine(spec, id, label, choice, pkey)
  local ctx = context(spec, choice, pkey)
  if not ctx then return nil end
  local target = false
  for _, bisID in pairs(ctx.bisIDs) do if bisID == id then target = true end end
  local d = target and Core.data()
  local item = d and d.items[id]
  if not item then return nil end
  return ns.Leveling.tooltipLine(label, item, Core.view.state.level, Core.view.state.faction)
end

-- The other talent group's spec, when the player has set one and it differs.
function IT.otherSpec(active)
  local other = ns.cdb and ns.cdb.groupSpec and ns.cdb.groupSpec[Core.talentGroup() == 1 and 2 or 1]
  if other and other ~= active then return other end
end

-- What Shift adds beside the active line: profiles (Core.setupProfile: spec, choice, key, label), and
-- the active line's label. With setups: every setup but the worn one (each has its own picks, so even
-- one scoring the same spec and weights can differ). Without: the other talent group's spec.
function IT.others(active)
  local setups = ns.cdb and ns.cdb.setups
  if setups and #setups > 0 then
    local current = Core.activeSetup()
    local out = {}
    for _, s in ipairs(ns.Setups.others(setups, current)) do out[#out + 1] = Core.setupProfile(s) end
    return out, current and current.name
  end
  local other = IT.otherSpec(active)
  return other and { { spec = other, label = ns.Spec.SHORT[other] or other } } or {}, nil
end

-- On a tier 0.5 hand-in (a Wildheart Kilt...): the quest that takes it and the BiS pieces it leads to,
-- for this spec and the other talent group's. nil when it isn't one, or its quest is done.
function IT.handInLine(id)
  local spec = Core.view and Core.view.spec
  if not spec then return nil end
  local profiles = { { spec = spec } }
  for _, o in ipairs((IT.others(spec))) do profiles[#profiles + 1] = o end
  local q, targets = Core.handIn(id, profiles, function(p)
    local ctx = context(p.spec, p.choice, p.key)
    return ctx and ctx.bisIDs
  end)
  return q and ns.TradeIns.tooltipLine(q, targets) or nil
end

-- Where to get an item: one of your BiS targets (this spec's), or one whose source Prepped supplies
-- (Pix Xizzix's Undermine stock, tier 0.5 quests, reputation vendors), which no other tooltip names.
-- nil for the rest. An item you have says where it is instead (nothing when worn: the Prepped line says so).
function IT.sourceLine(id)
  local d = Core.data()
  local item = d and d.items[id]
  if not item then return nil end
  local target = item.addedSource
  local spec = Core.view and Core.view.spec
  local ctx = not target and spec and context(spec)
  for _, bisID in pairs(ctx and ctx.bisIDs or {}) do if bisID == id then target = true end end
  if not target then return nil end
  local place = Core.itemPlace(id)
  if place then return TT.ownedLine(place) end
  return "Source: " .. ns.SlotPanel.sourcesText(item, d.profTagged ~= nil and not d.profTagged[id])
end

local function secret(v) return issecretvalue and issecretvalue(v) end

local function addLines(tooltip, data)
  if not (ns.db and ns.db.tooltip) then return end
  local spec = Core.view and Core.view.spec
  local id = data and data.id
  if not spec or not id or secret(id) then return end
  local link = tooltip.GetItem and select(2, tooltip:GetItem())
  if secret(link) then link = nil end
  local function add(text, unscored)
    if not text then return end
    if unscored then tooltip:AddLine(text, 0.6, 0.6, 0.6) else tooltip:AddLine(text, 0.2, 0.8, 1) end
  end
  local lines = {}
  for _, l in ipairs(type(data.lines) == "table" and data.lines or {}) do
    if type(l.leftText) == "string" and not secret(l.leftText) then lines[#lines + 1] = l.leftText end
  end
  local others, activeName = IT.others(spec)
  -- The class's specs no line covers yet: plain spec lines, left out where unscored.
  local extra = ns.Setups.uncoveredSpecs(ns.Spec.specsOf(select(2, UnitClass("player"))), spec, others)
  local shown = not ns.db.tooltipShift or (IsShiftKeyDown and IsShiftKeyDown())
  if IT.belowMax() then
    -- Below 60: each line names whose target it is; the others follow the same rule (Shift, as at 60).
    add(IT.preraidLine(spec, id, activeName or ns.Spec.SHORT[spec] or spec))
    if shown then
      for _, o in ipairs(others) do add(IT.preraidLine(o.spec, id, o.label, o.choice, o.key)) end
      for _, s in ipairs(extra) do add(IT.preraidLine(s, id, ns.Spec.SHORT[s] or s)) end
    end
    add(IT.handInLine(id))
    local src = IT.sourceLine(id)
    if src then tooltip:AddLine(src, 0.8, 0.8, 0.8, true) end
    return
  end
  -- With the others shown every line carries its setup's (or spec's) name, so they can't be mixed up.
  local labelled = shown and (#others > 0 or #extra > 0)
  local text, unscored = IT.lineFor(spec, id, link, labelled and (activeName or ns.Spec.SHORT[spec] or spec) or nil, lines)
  add(text, unscored)
  if labelled then
    -- A setup's line: against its own equipment set. Without setups, the other talent group's spec: no set.
    for _, o in ipairs(others) do
      add(IT.lineFor(o.spec, id, link, o.label, lines, o.choice, o.key, o.setup and { setName = o.setup.name } or { noGain = true }))
    end
    for _, s in ipairs(extra) do
      local t, u = IT.lineFor(s, id, link, ns.Spec.SHORT[s] or s, lines, nil, nil, { noGain = true })
      if not u then add(t) end
    end
  end
  add(IT.handInLine(id))
  local src = IT.sourceLine(id)
  if src then tooltip:AddLine(src, 0.8, 0.8, 0.8, true) end
end
IT.addLines = addLines

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    Core.try(addLines, tooltip, data)
  end)
end

-- Shift pressed or let go over an item (Shift only option): redraw the tooltip so the other lines come and go.
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "MODIFIER_STATE_CHANGED")
ev:SetScript("OnEvent", function(_, _, key)
  if not (key == "LSHIFT" or key == "RSHIFT") or not (ns.db and ns.db.tooltip and ns.db.tooltipShift) then return end
  local tip = GameTooltip
  if tip and tip:IsShown() and tip.GetItem and tip:GetItem() and tip.RefreshData then pcall(tip.RefreshData, tip) end
end)
