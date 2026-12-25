-- Core: reads the game (gear, bags, talents, quests, buffs), feeds the tested modules
-- (SimGear, Bis, Consumables, Readiness, Attune, Tracker, Buffs) and hands the UI one view.
-- Everything here touches WoW's API; the logic it calls is pure and tested.
local ADDON, ns = ...
local Core = {}
ns.Core = Core
_G.Prepped = ns -- for /dump while testing

local LEVEL = 60
local P = "|cff33ccffPrepped:|r "
function Core.print(msg) print(P .. msg) end

-- Saved settings (SavedVars.lua: schema, migrations, defaults) ----------------------------------------
local DB_DEFAULTS, CHAR_DEFAULTS = ns.SavedVars.DB_DEFAULTS, ns.SavedVars.CHAR_DEFAULTS

local function defaults(t, d)
  for k, v in pairs(d) do if t[k] == nil then t[k] = v end end
end

-- Every options-window setting back to its default (the Restore defaults button): display options,
-- filters, consumables, raid night length, weights choice and spec choice. Slot picks, Custom weight
-- values, positions, Forever harvests and the options window's own state (last tab, picks open) are kept.
function Core.restoreDefaults()
  for _, k in ipairs({ "showTracker", "scale", "buffBar", "tooltip", "tooltipShift", "lootAlert", "locked" }) do ns.db[k] = nil end
  for _, k in ipairs({ "raidHours", "trackConsumables" }) do ns.cdb[k] = nil end
  ns.cdb.filters, ns.cdb.consumables, ns.cdb.weights, ns.cdb.groupSpec = ns.SavedVars.defaultFilters(), {}, {}, {}
  for _, st in ipairs(ns.cdb.setups) do st.filters = nil end -- back on the shared filters
  defaults(ns.db, DB_DEFAULTS)
  defaults(ns.cdb, CHAR_DEFAULTS)
  Core.settingsChanged()
  Core.print("options restored to their defaults")
end

-- The saved globals, upgraded and checked: a value that can't be read goes back to its default, said in chat.
local function initDB()
  local notes
  PreppedDB, PreppedCharDB, notes = ns.SavedVars.load(PreppedDB, PreppedCharDB)
  ns.db, ns.cdb = PreppedDB, PreppedCharDB
  local text = ns.SavedVars.noteText(notes)
  if text then Core.print(text) end
  local welcome = ns.SavedVars.welcome(ns.db)
  if welcome then Core.print(welcome) end
end

-- Class data --------------------------------------------------------------------------------------
local function classToken() return select(2, UnitClass("player")) end
local function classAddon(token) return "PreppedData_" .. token:sub(1, 1) .. token:sub(2):lower() end

-- Class restrictions ------------------------------------------------------------------------------------
local function secretText(v) return issecretvalue and issecretvalue(v) end

-- Localized class name -> token, for the tooltip's "Classes:" line.
local classTokens
function Core.classTokens()
  if classTokens then return classTokens end
  classTokens = {}
  for token, name in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do classTokens[name] = token end
  for token, name in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do classTokens[name] = token end
  return classTokens
end
function Core.resetClassTokens() classTokens = nil end -- tests: another client's names

-- An item's tooltip left texts, as the game gives them for its ID (no secret text).
function Core.tooltipLines(id)
  local lines = {}
  if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return lines end
  local ok, t = pcall(C_TooltipInfo.GetItemByID, id)
  if ok and type(t) == "table" and type(t.lines) == "table" then
    for _, l in ipairs(t.lines) do
      if type(l.leftText) == "string" and not secretText(l.leftText) then lines[#lines + 1] = l.leftText end
    end
  end
  return lines
end

-- Whether another class's item: Forever's records say so, or the tooltip's "Classes:" line does (read
-- with the client's own ITEM_CLASSES_ALLOWED, so any language). lines: the tooltip's left texts; nil
-- (a bag item, Equip best) asks the game for them. Such an item can have stats the game reads, but it
-- is never this character's gear.
-- An item's "Classes:" never changes, so a bag item's tooltip is read once (classesSeen, until a full Core.changed), not on
-- every refresh; a tooltip the game hasn't loaded yet (no lines) is read again next time.
local classesSeen = {}
function Core.otherClass(id, token, lines)
  local h = ns.db and ns.db.harvest and ns.db.harvest.records
  local r = (h and h[id]) or (ns.ForeverItemData and ns.ForeverItemData[id])
  local classes = r and r.classes
  if not classes and not lines and classesSeen[id] then classes = classesSeen[id] end
  if not classes then
    local read = lines or Core.tooltipLines(id)
    classes = ns.ForeverItems.classesFrom(read, Core.classTokens(), ITEM_CLASSES_ALLOWED)
    if not lines and #read > 0 then classesSeen[id] = classes or {} end
  end
  return classes ~= nil and next(classes) ~= nil and not classes[token]
end

local data, dataProblem
-- The class's items plus the Forever items they lack (ForeverItems.lua): those Prepped keeps in
-- data/ForeverItems.lua and those harvested on this account (/prep harvest), the harvest winning.
-- Where Forever names an item differently, Forever's name wins (ForeverItems.foreverNames).
-- A new table, so the data's own stays untouched.
function Core.withForeverItems(items, token)
  local records = {}
  for id, r in pairs(ns.ForeverItemData or {}) do records[id] = r end
  local h = ns.db and ns.db.harvest
  for id, r in pairs(h and h.records or {}) do records[id] = r end
  -- The class's tier 0.5 sets: which items belong and the bonus lines, for Bis.pick's set pass.
  Core.foreverSets = {}
  for id, r in pairs(records) do
    if r.set and r.classes and r.classes[token] then
      local set = Core.foreverSets[r.set.id] or { name = r.set.name, items = {}, lines = r.set.bonuses or {} }
      set.items[id] = true
      if #(r.set.bonuses or {}) > #set.lines then set.lines = r.set.bonuses end
      Core.foreverSets[r.set.id] = set
    end
  end
  local extra = ns.ForeverItems.forClass(records, token, items, function(raw, loc)
    return ns.Stats.addWeaponDps((ns.Stats.normalize(raw)), loc)
  end)
  local out = {}
  for id, item in pairs(items) do out[id] = item end
  for id, item in pairs(extra) do out[id] = item end
  -- Tier 0.5 pieces (every Forever set is one): db.json names the NPC that sells them once the quest is done, the server
  -- nothing, so the quest that gives each is its source, and the to-do says what it still takes.
  local side = UnitFactionGroup and UnitFactionGroup("player")
  Core.tradeInPieces = {}
  for id, r in pairs(records) do
    local item = r.set and r.classes and r.classes[token] and out[id]
    local q = item and ns.TradeIns.forSlot(ns.TradeInData, token, side, item.slot)
    if q then
      local copy = {}
      for k, v in pairs(item) do copy[k] = v end
      copy.sources, copy.tradeIn = { { kind = "forever", text = ns.TradeIns.sourceText(q) } }, q
      out[id] = copy
      local pieces = Core.tradeInPieces[q] or {}
      pieces[#pieces + 1] = id
      Core.tradeInPieces[q] = pieces
    end
  end
  Core.foreverCount = 0
  for _ in pairs(extra) do Core.foreverCount = Core.foreverCount + 1 end
  -- Sources the data lacks: captured vendor stock, then this account's captures, then the hand-kept list.
  local sources = {}
  for id, src in pairs(ns.VendorSources or {}) do sources[id] = src end
  for _, v in pairs(ns.db and ns.db.vendors or {}) do
    for id, cost in pairs(v.items or {}) do sources[id] = { kind = "vendor", text = v.name .. ", " .. (v.zone or "?") .. " · " .. cost } end
  end
  for id, src in pairs(ns.ExtraSources or {}) do sources[id] = src end
  -- Forever's names win where the data's differ: the harvest's, then the hand-kept list (data/Overrides.lua).
  out = ns.ForeverItems.foreverNames(out, records, ns.ForeverNames)
  return ns.ForeverItems.addSources(out, sources)
end

-- Loads a LoadOnDemand addon unless `global` already has the class. Returns the global, and why the
-- load failed if it did (DISABLED, MISSING...).
local function loadFor(addon, globalName, token)
  local why
  if not (type(_G[globalName]) == "table" and _G[globalName][token]) and C_AddOns and C_AddOns.LoadAddOn then
    local ok, loaded, reason = pcall(C_AddOns.LoadAddOn, addon)
    if ok and not loaded and reason then why = addon .. ": " .. tostring(reason) end
  end
  return _G[globalName], why
end

-- The class's data addon as the AddOns list names it ("Prepped Data - Warrior"), for the No gear data hover.
local function dataTitle()
  local addon = classAddon(classToken())
  local meta = C_AddOns and C_AddOns.GetAddOnMetadata
  local ok, title = pcall(function() return meta and meta(addon, "Title") end)
  return ok and type(title) == "string" and title ~= "" and title or addon
end

-- Prepped's data for the class (PreppedData_<Class>, from wowsims/forever's db.json), loading its LoadOnDemand addon if
-- nothing has yet. Returns data or nil, reason.
function Core.data()
  if data or dataProblem then return data, dataProblem end
  local token = classToken()
  local global, loadWhy = loadFor(classAddon(token), "PreppedItemData", token)
  local d, why = ns.Sources.load(global, token, ns.ItemFacts)
  if d then
    data, dataProblem = d, nil
    -- Raid loot the class can use (data/RaidLoot.lua), counted only while its raid's filter is ticked (Bis.hiddenBy).
    data.items = ns.RaidLoot.withLoot(Core.withForeverItems(d.items, token), ns.RaidLootData, token, ns.RaidReagents)
    -- The other side's items are never targets, and an item both sides have shows your side's sources.
    local side = UnitFactionGroup and UnitFactionGroup("player")
    data.wrongSide = ns.Sources.otherSide(data.items, side)
    data.items = ns.Sources.forSide(data.items, side)
    for _, spec in ipairs(ns.Spec.specsOf(token)) do
      for _, encounter in ipairs({ "single", "aoe", "tank", "group" }) do
        ns.Sim.dropUnknown(ns.Sim.run(ns.SimRankings, spec, "preraid", encounter, token), function(id) return data.items[id] ~= nil end)
      end
    end
    -- The filters' lists: cMaNGOS's, plus what the data's own sources say (Forever's own items).
    local tagged, prof = {}, {}
    for id, f in pairs(ns.Lists.reputation or {}) do tagged[id] = f end
    for id, f in pairs(ns.Sources.reputation(data.items)) do tagged[id] = f end
    for id in pairs(ns.Lists.profession or {}) do prof[id] = true end
    for id in pairs(ns.Sources.bopCrafts(data.items)) do prof[id] = true end
    data.repTagged, data.profTagged = tagged, prof
    Core.countTauntHit(token)
  else
    dataProblem = loadWhy or why
  end
  return data, dataProblem
end

-- Items Forever doesn't offer before raids, whatever the filters: raid loot, the generated raid-only list, crafts
-- from a raid reagent (data/Excluded.lua's RaidReagents) and the hand-kept exclusions. The raids' own drops
-- (data/RaidLoot.lua, Tier 1's crafted pieces among them) aren't raid-only here: their raid filters decide.
local unavailable
local function unavailableItems()
  if unavailable then return unavailable end
  unavailable = {}
  local raidLoot = ns.RaidLootData or {}
  for id in pairs(ns.Lists.raidOnly or {}) do if not raidLoot[id] then unavailable[id] = true end end
  for id in pairs(ns.Excluded or {}) do unavailable[id] = true end
  local d = Core.data()
  for id in pairs(d and d.wrongSide or {}) do unavailable[id] = true end
  for id in pairs(d and ns.Sources.dropsOnlyFrom(d.items, ns.WorldBosses or {}) or {}) do unavailable[id] = true end
  for id in pairs(d and ns.Sources.dropsOnlyFrom(d.items, ns.AbyssalCouncil or {}) or {}) do unavailable[id] = true end
  -- Classic tier 0.5 pieces (21994-22113): Forever gives its own (2268xx-2270xx) from its own quests (841xx).
  local classicTradeIns = ns.TradeIns.classicQuests(ns.TradeInData)
  for id in pairs(d and ns.Sources.questsOnly(d.items, classicTradeIns) or {}) do unavailable[id] = true end
  for id in pairs(d and ns.Sources.raidOnly(d.items) or {}) do if not raidLoot[id] then unavailable[id] = true end end
  for id in pairs(d and ns.Sources.needsReagent(d.items, ns.RaidReagents or {}) or {}) do
    if not raidLoot[id] then unavailable[id] = true end
  end
  return unavailable
end
Core.unavailableItems = unavailableItems

-- Enchant recipes whose formula only drops in a raid aren't targets, nor the hand-kept ExcludedEnchants
-- (data/Excluded.lua). Prepped's own copy of the enchant table is filtered once; the full list stays for
-- reading what you wear.
local enchantByID
local function prepareEnchants()
  if enchantByID then return end
  enchantByID = {}
  local all, keep = ns.EnchantData.rows, {}
  for _, r in ipairs(all) do
    enchantByID[r.enchant] = enchantByID[r.enchant] or r
    local excluded = (ns.ExcludedEnchants or {})[r.spell] or (r.formula and unavailableItems()[r.formula.item])
    if not excluded then keep[#keep + 1] = r end
  end
  ns.EnchantData.rows = keep
end

-- Spec ----------------------------------------------------------------------------------------------
function Core.talentGroup()
  local f = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
  local ok, n = pcall(function() return f and f() end)
  return ok and type(n) == "number" and n or 1
end

local function knows(spell) return IsPlayerSpell and IsPlayerSpell(spell) == true end

-- Talent points per tree, as SimGear reads them (C_Traits; Forever has no GetTalentTabInfo).
local function talentPoints()
  if not (C_ClassTalents and C_Traits) then return nil end
  local configID = C_ClassTalents.GetActiveConfigID()
  local config = configID and C_Traits.GetConfigInfo(configID)
  local treeID = config and config.treeIDs and config.treeIDs[1]
  if not treeID then return nil end
  local nodes = {}
  for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
    local info = C_Traits.GetNodeInfo(configID, nodeID)
    if info then nodes[#nodes + 1] = { posX = info.posX, ranks = info.ranksPurchased } end
  end
  return ns.Spec.pointsFromNodes(nodes, classToken())
end

-- The game's equipment sets: { name, worn } each, in the game's order.
function Core.equipmentSets()
  local out = {}
  if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) then return out end
  for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
    local name, _, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    if name then out[#out + 1] = { name = name, worn = isEquipped == true } end
  end
  return out
end

-- How much of the equipment set of that name (any case) is worn: { worn, total } slots, or nil when
-- the game has no such set. Ignored slots don't count; a set the game calls equipped is fully worn.
local function equipSetMatch(name)
  if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) then return nil end
  for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
    local setName, _, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    if setName and setName:lower() == name:lower() then
      local ids = C_EquipmentSet.GetItemIDs and C_EquipmentSet.GetItemIDs(id) or {}
      local ignored = C_EquipmentSet.GetIgnoredSlots and C_EquipmentSet.GetIgnoredSlots(id) or {}
      local worn, total = 0, 0
      for inv = 1, 19 do
        local want = ids[inv]
        if not ignored[inv] and type(want) == "number" and want > 1 then
          total = total + 1
          if GetInventoryItemID("player", inv) == want then worn = worn + 1 end
        end
      end
      if isEquipped then worn = total > 0 and total or 1; total = math.max(total, 1) end
      return { worn = worn, total = total }
    end
  end
  return nil
end

-- The setup to score (Setups.lua): the equipment set you last equipped from the equipment manager or
-- /equipset (ns.cdb.lastSetup, per character), while any of it is worn; else the gear decides. nil when
-- nothing from any set is worn. Second result: why ("chosen", "worn" or "closest").
-- Setups whose spec this version doesn't know (Core.knownSpec) are passed over.
function Core.activeSetup()
  local usable = {}
  for _, st in ipairs(ns.cdb.setups) do if Core.knownSpec(st.spec) then usable[#usable + 1] = st end end
  return ns.Setups.current(usable, equipSetMatch, ns.cdb.lastSetup)
end

-- Whether a saved spec key is one this class has now: in SimGear's spec list for the class and, once its
-- data has loaded, with a weight set there. A key SimGear renamed or merged since it was saved isn't.
-- Says so in chat, once a session per key.
local unknownSaid = {}
function Core.knownSpec(spec)
  local token = classToken()
  local listed = false
  for _, s in ipairs(ns.Spec.specsOf(token)) do if s == spec then listed = true break end end
  local d = listed and Core.data()
  local known = listed and (not d or d.specs[spec] ~= nil)
  if not known and spec and not unknownSaid[spec] then
    unknownSaid[spec] = true
    Core.print(("the saved spec %s isn't one Prepped knows now, so it goes by your talents (/prep spec to choose)."):format(tostring(spec)))
  end
  return known
end

-- The talent group's own spec (chosen, else detected), whatever setup is worn: spec, choices, reason.
-- A chosen spec Prepped no longer knows falls back to detection.
function Core.groupSpec()
  local chosen = ns.cdb.groupSpec[Core.talentGroup()]
  if chosen and Core.knownSpec(chosen) then return chosen, nil, "chosen" end
  return Core.detectedSpec()
end

-- A profile is what Prepped scores as one: { key (where its picks, consumable choices and Custom
-- weights are stored), spec, choice (weight choice id), setup (nil for a spec's own) }. A setup's
-- key is its own; a spec's own profile is keyed by the spec, as before setups existed.
function Core.setupProfile(st)
  return { key = ns.Setups.key(st), spec = st.spec, choice = st.weights or "simgear", setup = st, label = st.name,
    aoe = st.aoe == true }
end
local function specProfile(spec)
  return { key = spec, spec = spec, choice = ns.cdb.weights[spec] or "simgear" }
end

-- The profile scored now: the worn setup's, else the talent group's spec's own. nil with no spec.
function Core.profile()
  local st = Core.activeSetup()
  if st then return Core.setupProfile(st) end
  local spec = Core.groupSpec()
  return spec and specProfile(spec) or nil
end

-- The profile a spec is scored with: the one scored now when it's that spec's, else the spec's own.
function Core.profileFor(spec)
  local p = Core.profile()
  if p and p.spec == spec then return p end
  return specProfile(spec)
end

function Core.weightChoice(spec) return Core.profileFor(spec).choice end
function Core.pickKey(spec) return Core.profileFor(spec).key end

-- The gear filters a profile (by its key) scores by: a setup's own (Setups.filters), else the character's shared ones.
function Core.filtersFor(pkey)
  local id = type(pkey) == "string" and tonumber(pkey:match("^setup:(%d+)$"))
  return ns.Setups.filters(id and ns.Setups.byId(ns.cdb.setups, id), ns.cdb.filters)
end

-- Sets the weight choice of the profile Core.weightChoice reads.
function Core.setWeightChoice(spec, id)
  local p = Core.profileFor(spec)
  if p.setup then p.setup.weights = id else ns.cdb.weights[spec] = id ~= "simgear" and id or nil end
end

-- Setups (the options window and /prep setup) -----------------------------------------------------------
local function keyedStores() return { picks = ns.cdb.picks, enchants = ns.cdb.enchantPicks, consumables = ns.cdb.consumables, custom = ns.cdb.customWeights } end

-- Adds a setup for an equipment set, or updates the one of that name. A new one starts from a copy of
-- the spec's profile now (its weights, picks, consumable choices, Custom weights and own filters). Returns it.
function Core.addSetup(name, spec, weights)
  local before = #ns.cdb.setups
  local from = Core.profileFor(spec)
  local st = ns.Setups.add(ns.cdb.setups, { name = name, spec = spec, weights = weights or from.choice })
  if #ns.cdb.setups > before then
    ns.Setups.copyData(keyedStores(), from.key, ns.Setups.key(st))
    if from.setup and from.setup.filters then ns.Setups.ownFilters(st, from.setup.filters, true) end
  end
  Core.settingsChanged()
  return st
end

-- Removes a setup and what it stored. Returns it, or nil.
function Core.removeSetup(name)
  local st = ns.Setups.remove(ns.cdb.setups, name)
  if st then ns.Setups.dropData(keyedStores(), ns.Setups.key(st)) end
  Core.settingsChanged()
  return st
end

-- A setup's spec changed: its picks were for the old spec, so it starts again from the new spec's own.
function Core.setSetupSpec(st, spec)
  if st.spec == spec then return end
  local key = ns.Setups.key(st)
  ns.Setups.dropData(keyedStores(), key)
  local from = specProfile(spec)
  st.spec, st.weights = spec, from.choice
  ns.Setups.copyData(keyedStores(), from.key, key)
  Core.settingsChanged()
end

-- The spec scored now, and the choices to offer when talents don't settle it (nil when they do).
-- A worn setup's equipment set decides first. A tree with two roles (Feral: Cat and Bear) always asks
-- once per talent group.
function Core.spec()
  local setup = Core.activeSetup()
  if setup then return setup.spec, nil, "setup" end
  return Core.groupSpec()
end

-- The spec the talents point to, whatever is chosen: spec, choices (when talents can't tell, as for a
-- feral druid's cat or bear) and the reason.
function Core.detectedSpec()
  local token = classToken()
  local okPoints, points = pcall(talentPoints)
  local detected, reason = ns.Spec.infer(okPoints and points or nil, nil, token, { forms = { cat = knows(768) } })
  local c = ns.Classes.get(token)
  local tree = detected and ns.Spec.treeOf(detected, token)
  local rule = c and c.treeSpecs and tree and c.treeSpecs[tree]
  local options = {}
  if rule then
    options = { rule.with, rule.without }
  elseif not detected then
    for _, s in ipairs(ns.Spec.specsOf(token)) do if not (c.specTree and c.specTree[s]) then options[#options + 1] = s end end
  end
  local choices
  if #options > 0 then
    choices = {}
    for i, s in ipairs(options) do choices[i] = { label = ns.Spec.SHORT[s] or s, spec = s } end
  end
  return detected or (options[1]), choices, reason
end

function Core.setSpec(spec, group)
  ns.cdb.groupSpec[group or Core.talentGroup()] = spec
  Core.changed()
end

-- The level-60 weight set for a spec: wowsims' weights (EP.lua) or SimGear's, with SimGear's simmed item effects
-- layered on without writing into SimGear's tables (a proxy whose `effects` merges both). choice and pkey: the weight
-- choice and the profile key (Core.profile) to score for, by default the spec's profile now. The set
-- carries pkey, so BiS and consumables read that profile's picks.
local setCache = {}
local function weightSet(spec, choice, pkey)
  local d = Core.data()
  if not d then return nil end
  local token = classToken()
  local key = spec
  if not (choice and pkey) then
    local p = Core.profileFor(spec)
    choice, pkey = choice or p.choice, pkey or p.key
  end
  -- AoE: a setup's own switch (Setups.lua), so read from the setup the key names. A healer spec's switch is its
  -- healing-demand profile instead (Sim.encounter: tank or group, by default Holy group, Discipline tank).
  local sid = type(pkey) == "string" and tonumber(pkey:match("^setup:(%d+)$"))
  local st = sid and ns.Setups.byId(ns.cdb.setups, sid)
  local aoe = st and st.aoe == true or false
  local encounter = ns.Sim.encounter(ns.SimRankings, spec, token, st)
  local filters = Core.filtersFor(pkey)
  -- The ticked filters pick the sim's case, and with a raid ticked there may be none (Sim.case).
  local id = key .. ":" .. choice .. ":" .. pkey .. (aoe and ":aoe" or "") .. ":" .. encounter
    .. ":" .. ns.Sim.filterKey(filters)
  if setCache[id] ~= nil then return setCache[id] or nil end
  local raw = d.specs[key] and ns.Score.pickSet(d.specs[key], LEVEL)
  if not raw then setCache[id] = false; return nil end
  local effects, kinds = ns.SimGear.effectsFor(raw, d.itemEffects, key)
  local ws = setmetatable({ effectKinds = kinds }, { __index = raw })
  local run = ns.Sim.run(ns.SimRankings, spec, "preraid", encounter, token)
  -- The default weights: wowsims/forever's own (EP) from the spec's run, in SimGear's points (EP.lua); SimGear's set
  -- for a spec without them or in EP.KEEP. An AoE run without its own takes the single-target run's, as the hit cap does.
  local single = ns.Sim.run(ns.SimRankings, spec, "preraid", "single", token)
  local held = ns.EP.KEEP[spec]
  local ep = not held and (ns.Sim.ep(run) or ns.Sim.ep(single)) or nil
  local cap = ns.HitCaps.of(single)
  local epWeights, epInfo = ns.EP.points(ep, raw.weights, cap)
  if epWeights and ns.TauntHit.SPECS[spec] then ns.TauntHit.weigh(epWeights, single, epInfo.scale) end
  local base = epWeights or raw.weights or {}
  if epWeights then
    ws.weights = epWeights
    ws.source = { kind = "ep", name = "wowsims/forever " .. ep.upstream, maxLevel = raw.source.maxLevel, from = raw.source }
  end
  -- Weights the player typed (Custom, in AP units) replace the default ones, scaled to SimGear's
  -- points so its simmed trinkets and set bonuses keep their worth.
  local chosen = ns.Weights.resolve(choice, ns.cdb.customWeights[pkey], base)
  if chosen then
    ws.weights = ns.Weights.scaled(chosen.weights, raw.weights or {})
    ws.source = { kind = "chosen", name = chosen.name, maxLevel = raw.source.maxLevel, from = raw.source }
  end
  -- Prepped's overrides fill what SimGear doesn't value (data/Overrides.lua).
  -- Area damage counts on your target, or on a pack with AoE on.
  local area = ns.Effects.area(ns.AreaEffects, spec, aoe and ns.AREA_TARGETS or 1, ns.AREA_AP)
  local overrides = ns.Effects.withArea(ns.EffectOverrides, area)
  local function score(stats) return ns.Score.value(stats, ws) end
  -- Where the spec's run measured them, its own item effects, set bonuses and enchants come first (Worth.lua).
  -- Not for a spec in EP.KEEP: what makes its EP doubtful (the gear it was measured on) makes these so too. Nor in Worth.KEEP.
  local keep = held or ns.Worth.KEEP[spec]
  local own = not keep and ns.Worth.of(run, raw.weights, cap) or nil
  local measured = own or not keep and ns.Worth.of(single, raw.weights, cap) or nil
  if measured then
    -- A single-target run says nothing about what area damage does to a pack.
    ws.effects, ws.effectKinds = ns.Worth.effects(measured, { overrides = overrides, simgear = effects, kinds = kinds, spec = spec,
      ws = ws.weights, items = d.items, score = score, keep = aoe and not own and ns.AreaEffects or nil })
  else
    ws.effects = ns.Effects.merge(effects, overrides, spec, ws.weights, d.items, score)
  end
  -- Sim rankings (data/sim/<SPEC>.lua) rank the gear when the weights are the default; Custom
  -- sets them aside. An AoE setup reads the AoE run, a healer its profile's; a run naming another class, none.
  -- A raid ticked and a run with no raid case (Sim.case: none, data from before them) ranks by weights, as a spec with
  -- no run does.
  local noCase = run and not ns.Sim.case(run, filters)
  -- A case with its own rows (the raid case's, prepped-sim#51) is read through them (Sim.caseRun).
  local sim = choice == "simgear" and not noCase and ns.Sim.caseRun(run, filters) or nil
  local setAside = run and not sim and chosen and chosen.name or nil
  -- No AoE run yet (#88), or no raid case: the default weights choice falls back to weights, and the
  -- provenance says why.
  local missing = (not run and choice == "simgear" and encounter == "aoe") and "aoe"
    or (noCase and choice == "simgear") and "raid" or nil
  -- base: the default weights in points; ep: EP.points' info when they are wowsims', nil for SimGear's; measured: Worth.of's
  -- from measuredRun, nil when the spec's run has none.
  setCache[id] = { ws = ws, raw = raw, base = base, ep = epInfo, key = key, id = id, weights = chosen, pkey = pkey,
    sim = sim, simSetAside = setAside, simMissing = missing, measured = measured, measuredRun = own and run or single }
  return setCache[id]
end
Core.weightSetFor = weightSet

-- Gear ------------------------------------------------------------------------------------------------
local GetItemStatsFn = (C_Item and C_Item.GetItemStats) or GetItemStats
local function itemCount(id, bank) return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, bank)) or 0 end

-- A worn item as SimGear scores it: SimGear's own record by ID, or the game's stat reader for a
-- random-suffix roll or an item SimGear doesn't have. nil when there's nothing in the slot.
-- An item by its link, as the score reads it: SimGear's record, or the game's stats for a random-suffix
-- roll or an item SimGear lacks (unread when the game has none to give yet).
local function linkedItem(id, link, items)
  local item = items[id]
  if item and not ns.Stats.linkSuffix(link) then return { id = id, item = item, link = link } end
  local raw = GetItemStatsFn and GetItemStatsFn(link)
  local _, _, _, loc = C_Item.GetItemInfoInstant(link)
  if not raw then return { id = id, link = link, unread = true } end
  local stats = ns.Stats.addWeaponDps((ns.Stats.normalize(raw)), loc)
  return { id = id, link = link, item = { name = C_Item.GetItemNameByID(id), slot = loc, stats = stats } }
end

local function wornItem(inv, items)
  local link = GetInventoryItemLink("player", inv)
  if not link then return nil end
  return linkedItem(GetInventoryItemID("player", inv), link, items)
end

-- The link of the item an equipment set keeps in `inv`, wherever it is (worn, bags, bank), or nil.
local function setItemLink(setID, inv)
  local locs = C_EquipmentSet.GetItemLocations and C_EquipmentSet.GetItemLocations(setID)
  local loc = locs and locs[inv]
  if not (loc and EquipmentManager_UnpackLocation) then return nil end
  local player, bank, bags, _, slot, bag = EquipmentManager_UnpackLocation(loc)
  if (bags or bank) and bag and slot and C_Container and C_Container.GetContainerItemLink then
    return C_Container.GetContainerItemLink(bag, slot)
  end
  if player and slot then return GetInventoryItemLink("player", slot) end
end

-- What the equipment set of that name (any case) wears, slot by slot, read as worn items are: the
-- slots it ignores keep what you wear now, `live`. nil when the game has no such set. Enchants aren't
-- counted: an upgrade would take the same enchant.
local function setWorn(name, live, items)
  if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs and C_EquipmentSet.GetItemIDs) then return nil end
  for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
    local setName = C_EquipmentSet.GetEquipmentSetInfo(setID)
    if setName and setName:lower() == name:lower() then
      local ids = C_EquipmentSet.GetItemIDs(setID) or {}
      local ignored = C_EquipmentSet.GetIgnoredSlots and C_EquipmentSet.GetIgnoredSlots(setID) or {}
      local out = {}
      for inv = 1, 18 do
        local id = ids[inv]
        if ignored[inv] then out[inv] = live[inv]
        elseif type(id) == "number" and id > 1 then
          if live[inv] and live[inv].id == id then out[inv] = live[inv]
          elseif items[id] then out[inv] = { id = id, item = items[id] }
          else
            local ok, link = pcall(setItemLink, setID, inv)
            out[inv] = ok and link and linkedItem(id, link, items) or { id = id, unread = true }
          end
        end
      end
      return out
    end
  end
  return nil
end

-- An item's points as BiS counts them (Bis.points): stats, weapon speed from SimGear's extras, simmed effect.
local function points(id, item, ws)
  if not item then return 0 end
  return ns.Bis.points(id, item, ws, Core.data())
end

-- Why a non-dagger can't be the spec's main hand at 60 (SimGear's Spec.mainDagger: Assassination's Mutilate),
-- or nil. As SimGear's Gear.mainDagger previews level 60: below it, the simulated build; at 60, your spellbook.
local function mainDagger(spec)
  local c = ns.Classes.get(classToken())
  local rule = c and c.mainDagger and c.mainDagger[spec]
  if not rule then return nil end
  local known = false
  for _, spell in ipairs(rule.spells) do if knows(spell) then known = true break end end
  return ns.Spec.mainDagger(spec, classToken(), known, LEVEL, UnitLevel("player") or 0)
end
Core.mainDagger = mainDagger

-- The equip locations a spec never uses, or nil: its gear rule's (Prot's two-handers), and the hand slots SimGear
-- gives the class no enchant row for (Enchants.slotsFor: two-hand only for a class with a two-handed weapon type,
-- shield only with shields, held off-hand unless noHoldable). SimGear's class data filters weapons by type but
-- armor-class items by armor type, so Torch of Retribution (a two-hand quest torch, miscellaneous armor) is in
-- the Rogue data: without this a Rogue's main hand listed it.
local function excludedLocs(spec)
  local token = classToken()
  local out
  for loc in pairs(ns.Spec.gearRule(spec, token) or {}) do out = out or {}; out[loc] = true end
  local rows = {}
  for _, s in ipairs(ns.Enchants.slotsFor(token, spec)) do rows[s.key] = true end
  for _, key in ipairs({ "twohand", "shield", "offhand" }) do
    if not rows[key] then
      for loc in pairs(ns.Enchants.LOCS[key]) do out = out or {}; out[loc] = true end
    end
  end
  return out
end
Core.excludedLocs = excludedLocs

-- The items a spec can be given: its class data less the equip locations it never uses (excludedLocs).
local itemsCache = {}
local function itemsFor(spec)
  if itemsCache[spec] then return itemsCache[spec] end
  local d = Core.data()
  local excluded = excludedLocs(spec)
  local out = d.items
  local any = false
  for _, item in pairs(excluded and d.items or {}) do if excluded[item.slot] then any = true break end end
  -- A copy only when something goes: a copy's order breaks exact ties in Bis differently.
  if any then
    out = {}
    for id, item in pairs(d.items) do if not excluded[item.slot] then out[id] = item end end
  end
  itemsCache[spec] = out
  return out
end

local bisCache = {}

-- Hit's worth for taunts (TauntHit.lua), counted once in each of the class's tank runs it covers.
function Core.countTauntHit(token)
  local d, setOf = Core.data(), {}
  for setID, s in pairs((ns.Sim.itemSets(ns.ItemSets) or { sets = {} }).sets) do
    for _, id in ipairs(s.items) do setOf[id] = setID end
  end
  local tagged = Core.taggedItems()
  local function hidden(id, key)
    local f = {}
    for name in key:gmatch("[^+]+") do f[name] = true end
    return ns.Bis.hiddenBy(id, d.items[id], f, tagged) ~= nil
  end
  for spec in pairs(ns.TauntHit.SPECS) do
    for _, encounter in ipairs({ "single", "aoe" }) do
      ns.TauntHit.apply(ns.Sim.run(ns.SimRankings, spec, "preraid", encounter, token), { items = d.items, hidden = hidden,
        setOf = function(id) return setOf[id] or (d.items[id] and d.items[id].setID) end, unique = ns.UniqueEquipped })
    end
  end
end

-- After a harvest: rebuild the item list and every BiS from it.
function Core.resetItems()
  data, dataProblem, unavailable = nil, nil, nil
  for k in pairs(itemsCache) do itemsCache[k] = nil end
  for k in pairs(bisCache) do bisCache[k] = nil end
end
-- Upstream's item sets (data/wowsims/ItemSets.lua), read once.
local upstreamSets
local function itemSets()
  upstreamSets = upstreamSets or ns.Sim.itemSets(ns.ItemSets) or { sets = {} }
  return upstreamSets.sets
end

-- The item sets BiS and gear points count for a weight set: SimGear's (its stats and simmed
-- bonuses), then Forever's harvested ones (data/Overrides.lua borrows SimGear's sims for their procs). For a spec whose
-- run measured set bonuses, upstream's sets with those (Worth.sets), SimGear's behind them.
local function setsFor(set)
  local d = Core.data()
  local value = function(stats) return ns.Score.value(stats, set.ws) end
  local sims = d and ns.SimGear.setSims(d.setBonusSims, set.raw, set.key)
  if set.measured then
    return ns.Worth.sets(set.measured, { upstream = itemSets(), simgear = d.sets, forever = Core.foreverSets, sims = sims,
      sameAs = ns.SetBonusSameAs, overrides = ns.SetBonusOverrides, spec = set.key, ws = set.ws.weights, items = d.items,
      score = value, lineStats = ns.ForeverItems.bonusStats })
  end
  sims = ns.Effects.setSims(sims, ns.SetBonusOverrides, set.key, set.ws.weights)
  local out = ns.SimGear.setBonuses(d and d.sets, sims, value)
  for setID, s in pairs(ns.ForeverItems.setBonuses(Core.foreverSets, value, ns.SetBonusSameAs, sims)) do
    out[setID] = s
  end
  return out
end
Core.setsFor = setsFor

-- The spec's hit cap (prepped-sim#48, HitCaps.lua): from its single-target Pre-raid run, whatever the weights choice
-- (the cap is the spec's, not the sim's); nil without one (no run, or a run from before caps were exported).
-- The base is the reference profile's hit without gear (talents, race, raid buffs), not your own: BiS is a raid
-- night's target, and your hit out of a raid has no raid buffs.
local function hitCapFor(spec)
  return ns.HitCaps.of(ns.Sim.run(ns.SimRankings, spec, "preraid", "single", classToken()))
end
Core.hitCapFor = hitCapFor

-- The hit of a list of entries ({ [inv] = { item } }: BiS, what you wear) against the spec's cap (HitCaps.outfit), or
-- nil without one. Owner 2026-12-12: capped hit wherever Prepped scores gear by weights.
local function hitOutfit(spec, ws, list)
  local cap = hitCapFor(spec)
  if not cap then return nil end
  local slots = {}
  for inv = 1, 18 do slots[inv] = list[inv] and list[inv].item end
  return ns.HitCaps.outfit(cap, ws, slots)
end

-- The lists behind the filters (Bis.hiddenBy's tagged).
function Core.taggedItems()
  local d = Core.data()
  return { reputation = d.repTagged or ns.Lists.reputation, profession = d.profTagged or ns.Lists.profession,
    darkmoon = ns.Lists.darkmoon, unavailable = unavailableItems() }
end

local function bisOpts(spec, set)
  local f = Core.filtersFor(set.pkey)
  return {
    hitCap = hitCapFor(spec),
    items = itemsFor(spec), weightSet = set.ws, filters = f,
    tagged = Core.taggedItems(),
    dualWield = ns.Spec.canDualWield(spec, classToken(), knows(674), LEVEL, LEVEL),
    mainDagger = mainDagger(spec),
    sets = setsFor(set),
    unique = ns.UniqueEquipped,
  }
end

-- The inputs Prepped ranks a spec's gear from (tools/sim_export.lua hands them to prepped-sim), or nil.
function Core.bisOptions(spec)
  local set = Core.data() and weightSet(spec)
  return set and bisOpts(spec, set)
end

-- The item IDs you wear, { [inv] = id }.
local function wornIDs()
  local out = {}
  for inv = 1, 18 do out[inv] = GetInventoryItemID("player", inv) end
  return out
end

-- The near tie in force for a weight set's sim (Sim.near: the filter case's alternative whose swap you wear) and
-- that case; nil without sim rankings.
local function nearFor(set)
  if not set.sim then return nil end
  local f = Core.filtersFor(set.pkey)
  local case = ns.Sim.case(set.sim, f)
  if not case then return nil end
  -- In the raid case, an unticked raid's loot is hidden: a near tie that swaps one in doesn't apply.
  local items = Core.data().items
  local function hidden(id) local item = items[id]; return item ~= nil and item.raid ~= nil and not f[item.raid] end
  return ns.Sim.near(case, wornIDs(), set.sim, hidden), case
end

-- BiS with your picks (auto = true: Prepped's own, without them). With sim rankings, the filter case's
-- best set fills the slots (Sim.locked) and weights only fill what it leaves. A near tie you wear (Sim.near)
-- swaps its items into that best set first.
local function bisFor(spec, set, auto)
  local f = Core.filtersFor(set.pkey)
  local picks = not auto and ns.cdb.picks[set.pkey] or {}
  local near, case = nearFor(set)
  local key = set.id .. ":" .. ns.Sim.filterKey(f) -- the gear filters, raids included
    .. ":" .. tostring(mainDagger(spec)) -- learning Mutilate changes the main hand
  for inv = 1, 18 do if picks[inv] then key = key .. ":" .. inv .. "=" .. picks[inv] end end
  -- What you wear decides the near tie, so the one in force is part of the key.
  if near then
    for inv = 1, 18 do if near.swap[inv] then key = key .. ":near" .. inv .. "=" .. near.swap[inv] end end
  end
  if bisCache[key] then return bisCache[key] end
  local opts = bisOpts(spec, set)
  opts.locked = picks
  local fromSim
  if set.sim and case then
    local function hidden(id) local item = opts.items[id]; return item and ns.Bis.hiddenBy(id, item, f, opts.tagged) ~= nil end
    opts.locked, fromSim = ns.Sim.locked(ns.Sim.withNear(case.best, near, opts.items), picks, opts.items, hidden, opts.unique)
  end
  local bis = ns.Bis.pick(opts)
  for inv in pairs(fromSim or {}) do
    if bis[inv] and bis[inv].id == opts.locked[inv] then bis[inv].locked = nil end
  end
  bisCache[key] = bis
  return bis
end

-- Weight points for Sim.score, Sim.versus and Sim.perPoint: an item by ID (item nil: the spec's record), as an off hand
-- or not. With a hit cap (hitCapFor) the item's hit counts as it would in the filter case's best set, the set the sim's
-- rows race against: its hit on top of the rest of that set's (the slot's own item taken off), capped, so a plain-stat
-- item the sim didn't rank is estimated with its hit past the cap worth what the cap leaves it.
-- The filter case's best set and its hit, for the hit-capped weighers: { items, hit, key, best, total (the best set's
-- gear hit), pools (its cap's, for its own main hand) }; pools nil without a cap or a case.
local function hitBase(spec, set)
  local items = itemsFor(spec)
  local hit, case = hitCapFor(spec), set.sim and ns.Sim.case(set.sim, Core.filtersFor(set.pkey))
  local b = { items = items, hit = hit, key = ns.HitCaps.key(hit), total = 0, best = case and case.best }
  if b.key and b.best then
    local main = items[b.best[16]]
    b.pools = ns.HitCaps.pools(hit, set.ws, main ~= nil and main.slot == "INVTYPE_2HWEAPON")
    for _, id in pairs(b.best) do b.total = b.total + ns.HitCaps.hitOf(items[id], b.key, set.ws) end
  end
  return b
end

local function weigher(spec, set)
  local h = hitBase(spec, set)
  local items, key, pools, total, best = h.items, h.key, h.pools, h.total, h.best
  return function(id, item, offHand)
    item = item or items[id]
    if not item then return nil end
    local p = points(id, offHand and ns.Score.inOffHand(item) or item, set.ws)
    local inv = pools and (offHand and 17 or ns.Sim.slotOf(item))
    if inv then
      local rest = total - ns.HitCaps.hitOf(items[best[inv]], key, set.ws)
      p = p + ns.HitCaps.correction(pools, key, set.ws, rest + ns.HitCaps.hitOf(item, key, set.ws))
        - ns.HitCaps.correction(pools, key, set.ws, rest)
    end
    return p
  end
end
Core.weigher = weigher

-- Sim.perPoint's setupOf: a whole weapon setup's weight points (main hand plus off hand, offID nil for none), nil when
-- either is unknown. With a hit cap, as weigher counts one item's: the setup's hit on top of the rest of the case's
-- best set (both hands taken off), capped under the setup's own breaks (a two-hander's where it is one), less what
-- that rest's hit is worth under the best set's, so setups compare on one scale.
local function setupWeigher(spec, set)
  local h = hitBase(spec, set)
  local items, key, pools, best = h.items, h.key, h.pools, h.best
  return function(mainID, offID)
    local main, off = items[mainID], offID and items[offID]
    if not main or (offID and not off) then return nil end
    local p = points(mainID, main, set.ws) + (off and points(offID, ns.Score.inOffHand(off), set.ws) or 0)
    if pools then
      local hitOf = function(item) return ns.HitCaps.hitOf(item, key, set.ws) end
      local rest = h.total - hitOf(items[best[16]]) - hitOf(items[best[17]])
      local own = ns.HitCaps.pools(h.hit, set.ws, main.slot == "INVTYPE_2HWEAPON")
      p = p + ns.HitCaps.correction(own, key, set.ws, rest + hitOf(main) + hitOf(off))
        - ns.HitCaps.correction(pools, key, set.ws, rest)
    end
    return p
  end
end
Core.setupWeigher = setupWeigher

-- Whether an item is worth its stats alone to a weight set (Sim.estimates' plain): nothing simmed or hand-set for it, no
-- set it belongs to.
local function plainFor(set, items)
  local inSet, fx = {}, set.ws.effects or {}
  for _, s in pairs(Core.data().sets or {}) do for _, id in ipairs(s.items or {}) do inSet[id] = true end end
  if set.measured then for _, s in pairs(setsFor(set)) do for id in pairs(s.items) do inSet[id] = true end end end
  return function(id) return not fx[id] and not inSet[id] and not (items[id] and items[id].setID) end
end

-- The sim rankings a weight set reads, for the slot panel and tooltips: { run, perPoint (DPS per weight
-- point, for items the sim didn't rank) }, or nil without them. With a near tie in force (it is in BiS),
-- also near (Sim.near's alternative) and best (the filter case's best set), for Sim.versus.
local function simFor(spec, set)
  if not set.sim then return nil end
  if set.simInfo == nil then
    local items = itemsFor(spec)
    local weigh = weigher(spec, set)
    set.simInfo = { run = set.sim, perPoint = ns.Sim.perPoint(set.sim, function(inv, id)
      if not items[id] then return nil end
      return weigh(id, nil, inv == 17)
    end, setupWeigher(spec, set)) }
    local byID = function(id) return weigh(id) end
    set.simInfo.anchors = ns.Sim.anchors(set.sim, byID)
    set.simInfo.estimates = ns.Sim.estimates(set.sim, set.simInfo.perPoint, byID,
      function(id) return items[id] and items[id].stats end, plainFor(set, items))
  end
  local near, case = nearFor(set)
  if not near then return set.simInfo end
  return { run = set.simInfo.run, perPoint = set.simInfo.perPoint, anchors = set.simInfo.anchors, estimates = set.simInfo.estimates,
    near = near, best = case.best }
end
Core.simFor = simFor

-- Whether a spec has sim rankings for this class (any Pre-raid run), so its default weights choice is the sim.
function Core.simmed(spec) return ns.Sim.has(ns.SimRankings, spec, classToken()) end

-- The switch a setup row offers for a spec (Sim.switch): "tank" for a simmed healer ("none" if it has one profile), else
-- "aoe".
function Core.setupSwitch(spec) return ns.Sim.switch(ns.SimRankings, spec, classToken()) end

-- Bis.pick's opts.score from the sim for a weight set, and the filter case's best set; nil without sim rankings.
local function simScore(spec, set)
  local sim = simFor(spec, set)
  local case = sim and ns.Sim.case(sim.run, Core.filtersFor(set.pkey))
  if not case then return nil end
  local best = case.best
  return ns.Sim.score(sim, best, weigher(spec, set)), best
end

-- Your pick for a slot: an item ID, or nil for Prepped's BiS. Rings and trinkets are per slot (11/12,
-- 13/14). A two-hander in the main hand clears an off hand pick.
function Core.setPick(spec, inv, id)
  local pk = Core.pickKey(spec)
  ns.cdb.picks[pk] = ns.cdb.picks[pk] or {}
  local p = ns.cdb.picks[pk]
  p[inv] = id
  -- One item can't fill both rings or both trinkets.
  local partner = ({ [11] = 12, [12] = 11, [13] = 14, [14] = 13 })[inv]
  if partner and id and p[partner] == id then p[partner] = nil end
  if inv == 16 and id then
    local item = itemsFor(spec)[id]
    if item and item.slot == "INVTYPE_2HWEAPON" then p[17] = nil end
  end
  if not next(p) then ns.cdb.picks[pk] = nil end
  Core.changed()
end

function Core.pickFor(spec, inv)
  local p = ns.cdb.picks[Core.pickKey(spec)]
  return p and p[inv]
end

-- Your target enchant for a slot: an enchant ID, or nil for Prepped's. One that doesn't go on the slot's target item
-- (a two-hand enchant while the target is a one-hander) stays saved and counts again when it does.
function Core.setEnchantPick(spec, inv, id)
  local pk = Core.pickKey(spec)
  local p = ns.cdb.enchantPicks[pk] or {}
  p[inv] = id
  ns.cdb.enchantPicks[pk] = next(p) and p or nil
  Core.changed()
end

function Core.enchantPickFor(spec, inv)
  local p = ns.cdb.enchantPicks[Core.pickKey(spec)]
  return p and p[inv]
end

-- The pick menu for a slot: up to n of the best items, each { id, name, points, share = points /
-- Prepped's BiS points, filtered = the filter that keeps it out of BiS, if any }: a filtered item can
-- still be your pick. Also returns Prepped's BiS ID and its name in Prepped's data (for when the game hasn't loaded it).
-- Also says whether an item can be scored (/prep pick).
function Core.pickChoices(spec, inv, n)
  local d = Core.data()
  local set = d and spec and weightSet(spec)
  if not set then return nil end
  local auto = bisFor(spec, set, true)[inv]
  -- A ring or trinket: the one of the pair the slot panel's row names, paired with what you wear.
  local sd = Core.view and Core.view.spec == spec and Core.view.slotData
  if sd and sd.auto and ns.SlotPanel and ns.SlotPanel.pairedFor then auto = ns.SlotPanel.pairedFor(sd.auto, sd.worn, inv) or auto end
  local top = auto and auto.points or 0
  local out = {}
  local opts = bisOpts(spec, set)
  opts.showFiltered = true
  -- With sim rankings: ordered by the sim, each with its difference from Prepped's BiS as the slot panel words it.
  local sim, weigh = simFor(spec, set), weigher(spec, set)
  if sim then opts.score = simScore(spec, set) end
  -- Relics often all tie (the sim sees no difference): the BiS first among them (#251).
  if sim and auto and auto.item.slot == "INVTYPE_RELIC" then opts.prefer = { [auto.id] = true } end
  local cands = ns.Bis.candidates(opts, inv)
  -- Weights with a hit cap (prepped-sim#48): each item's hit on top of the rest of Prepped's BiS's, as the tooltip's
  -- "% of BiS" prices it, and ordered by that.
  local bisHit = not sim and hitOutfit(spec, set.ws, bisFor(spec, set, true))
  if bisHit then
    local capped = {}
    for i, c in ipairs(cands) do
      capped[i] = { id = c.id, item = c.item, filtered = c.filtered, tie = c.tie,
        points = c.points + ns.HitCaps.inSlot(bisHit, inv, c.item) }
    end
    table.sort(capped, ns.Bis.byPoints)
    cands = capped
    if auto then top = top + ns.HitCaps.inSlot(bisHit, inv, auto.item) end
  end
  for i, c in ipairs(cands) do
    if i > (n or 15) then break end
    out[i] = { id = c.id, name = c.item.name or ("item " .. c.id), points = c.points, share = top > 0 and c.points / top or nil,
      filtered = c.filtered }
    if sim and auto then
      local off = inv == 17
      local v = ns.Sim.versus(sim, inv, { id = c.id, points = weigh(c.id, c.item, off) }, { id = auto.id, points = weigh(auto.id, nil, off) })
      if v then
        out[i].simText = c.id == auto.id and "BiS" or ns.Sim.menuText(v.diff, v.tie, v.estimated, sim.run, v.belowFloor,
          ns.Sim.slotRef(sim, weigh(auto.id, nil, off)))
      end
    end
  end
  return out, auto and auto.id, auto and auto.item and auto.item.name
end

-- Whether an item is in the spec's scored data and fits the slot (for picks typed with /prep pick).
function Core.pickable(spec, inv, id)
  local item = itemsFor(spec)[id]
  if not item then return false, "Prepped has no data for that item for this spec" end
  local dualWield = ns.Spec.canDualWield(spec, classToken(), knows(674), LEVEL, LEVEL)
  if not ns.Bis.fits(item, inv, dualWield) then return false, "that item doesn't go in this slot" end
  local bars = ({ [16] = ns.Score.barredFromMainHand, [17] = ns.Score.barredFromOffHand })[inv]
  local why = bars and mainDagger(spec)
  if why and bars(ns.Bis.scored(id, item, Core.data()), { mainDagger = why }) then return false, why end
  return true
end

-- For /prep bis and comparisons: each slot's target with its points, and the points of any other
-- items asked about (nil when SimGear doesn't have the item), in the spec's own units.
function Core.bisReport(spec, ids)
  local d = Core.data()
  local set = d and weightSet(spec)
  if not set then return nil end
  local out = { slots = {}, items = {} }
  local bis = bisFor(spec, set)
  for inv, b in pairs(bis) do
    if type(inv) == "number" then out.slots[inv] = { id = b.id, name = b.item.name, points = b.points } end
  end
  out.sets = {}
  local sets = setsFor(set)
  for setID, s in pairs(bis.sets or {}) do
    out.sets[setID] = { name = sets[setID] and sets[setID].name, count = s.count, points = s.points }
  end
  for _, id in ipairs(ids or {}) do
    local item = d.items[id]
    out.items[id] = item and { name = item.name, slot = item.slot, points = points(id, item, set.ws) } or false
  end
  return out
end

-- Equip best ------------------------------------------------------------------------------------------
-- An item's key in the outfit: its ID, or ID and suffix for a random-suffix roll (two rolls differ).
local function outfitKey(id, link)
  local suffix = ns.Stats.linkSuffix(link)
  return suffix and (id .. ":" .. suffix) or id
end

-- A bag item as the outfit scores it: SimGear's record, or the game's stat reader for a random-suffix
-- roll of an item SimGear has. Only items in the spec's data count: that keeps out gear Prepped can't
-- score and most gear the class can't wear. Another class's set piece can be in the data (SimGear's
-- Warrior data has the Paladin's Lightforge Breastplate), so its "Classes:" line is read too.
local function bagItem(link, id, items, token)
  local item = items[id]
  if not item then return nil end
  if Core.otherClass(id, token) then return nil end
  if not ns.Stats.linkSuffix(link) then return item end
  local raw = GetItemStatsFn and GetItemStatsFn(link)
  if not raw then return nil end
  local _, _, _, loc = C_Item.GetItemInfoInstant(link)
  return { name = C_Item.GetItemNameByID(id), slot = loc, req = item.req,
    stats = ns.Stats.addWeaponDps((ns.Stats.normalize(raw)), loc) }
end

local BIND_ON_EQUIP = 2
local function wouldBind(bag, slot, link)
  local bindType = select(14, C_Item.GetItemInfo(link))
  if bindType ~= BIND_ON_EQUIP then return false end
  local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot)
  return not (loc and C_Item.IsBound and C_Item.IsBound(loc))
end

-- The best outfit from your bags and what you wear, for the spec: { moves = Outfit.plan's moves, each
-- with its link and name, skipped = names of better bind-on-equip items left in the bags (equipping
-- binds them) }. nil when the spec can't be scored. Worn items Prepped can't read stay where they are.
function Core.bestOwned(spec)
  local d = Core.data()
  local set = d and spec and weightSet(spec)
  if not set then return nil end
  local items, pool, wornKeys, prefer, locked, info = itemsFor(spec), {}, {}, {}, {}, {}
  local token = classToken()
  for inv = 1, 18 do
    local w = wornItem(inv, d.items)
    if w then
      local key = outfitKey(w.id, w.link)
      wornKeys[inv], prefer[key] = key, true
      info[key] = { link = w.link, name = C_Item.GetItemNameByID(w.id) }
      if w.unread then
        local _, _, _, loc = C_Item.GetItemInfoInstant(w.link)
        pool[key], locked[inv] = { slot = loc, stats = {} }, key
      else
        pool[key] = w.item
      end
    end
  end
  local boe = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local link = C_Container.GetContainerItemLink(bag, slot)
      local id = link and C_Container.GetContainerItemID(bag, slot)
      local item = id and bagItem(link, id, items, token)
      if item then
        local key = outfitKey(id, link)
        if not pool[key] then
          pool[key], info[key] = item, { link = link, name = item.name or C_Item.GetItemNameByID(id) }
          if wouldBind(bag, slot, link) then boe[key] = true end
        end
      end
    end
  end
  local opts = bisOpts(spec, set)
  opts.items, opts.owned, opts.prefer, opts.locked = pool, true, prefer, locked
  -- With sim rankings: scored by the sim, whose rows already count set bonuses.
  local score = simScore(spec, set)
  if score then opts.score, opts.sets = score, nil end
  -- A bind-on-equip item that would make the outfit stays in the bags (you may mean to sell it):
  -- pick again without it, and say so.
  local skipped, best = {}, nil
  for _ = 1, 20 do
    best = ns.Bis.pick(opts)
    local again = false
    for inv = 1, 18 do
      local b = best[inv]
      if b and boe[b.id] then
        skipped[#skipped + 1] = info[b.id].name or tostring(b.id)
        pool[b.id], boe[b.id], again = nil, nil, true
      end
    end
    if not again then break end
  end
  local moves = ns.Outfit.plan(best, wornKeys)
  for _, m in ipairs(moves) do m.link, m.name = info[m.key].link, info[m.key].name end
  return { moves = moves, skipped = skipped }
end

local SINGLE = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }
local PAIRS = { { 11, 12 }, { 13, 14 } }
Core.SLOT_NAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
  [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [15] = "Back",
  [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }

-- Gear points against BiS, slot group by slot group (a worn item counts up to its BiS's points),
-- and the to-dos: each BiS item you don't wear, with the points it would add.
-- Hit caps (prepped-sim#48): item points count hit linearly, so each outfit's hit past the cap comes off once, what you
-- wear its own (wornHit) and BiS its own (bisHit), and what you have never passes BiS. A to-do also gains the hit past
-- the cap it frees in what you wear (HitCaps.swapGain), so it is what Prep % gains by it. A row's share prices both
-- items' hit on top of the rest of BiS's (HitCaps.inSlot), as the tooltip's "% of BiS" does.
local function gearPart(spec, set)
  local d = Core.data()
  local ws, bis = set.ws, bisFor(spec, set)
  local worn = {}
  for inv = 1, 18 do worn[inv] = wornItem(inv, d.items) end
  local function wp(inv)
    local w = worn[inv]
    if not w then return 0 end
    if inv == 17 and w.item then return points(w.id, ns.Score.inOffHand(w.item), ws) end
    return points(w.id, w.item, ws)
  end
  local wornHit, bisHit = hitOutfit(spec, ws, worn), hitOutfit(spec, ws, bis)
  local function freed(inv, b) return ns.HitCaps.swapGain(wornHit, inv, b.item) end
  -- A worn BiS item is done where BiS lists it; a copy worn elsewhere (a ring on the other finger) covers one more
  -- listing of it. So the same weapon twice in BiS, one copy worn, keeps the other hand's to-do (#102).
  local spare = {}
  for inv = 1, 18 do
    local w = worn[inv]
    if w and not (bis[inv] and bis[inv].id == w.id) then spare[w.id] = (spare[w.id] or 0) + 1 end
  end
  local function covered(b, at)
    if worn[at] and worn[at].id == b.id then return true end
    if (spare[b.id] or 0) > 0 then spare[b.id] = spare[b.id] - 1; return true end
    return false
  end
  -- Each worn slot as the score sees it, for the slot panel (unread: no stats to score).
  local scored = {}
  for inv = 1, 18 do
    local w = worn[inv]
    if w then
      scored[inv] = { id = w.id, name = (w.item and w.item.name) or C_Item.GetItemNameByID(w.id), points = wp(inv), unread = w.unread,
        item = w.item }
    end
  end
  local have, max, todos, rows = 0, 0, {}, {}
  -- at: the slot BiS lists b in (the pairs file both rings' steps under the first ring slot).
  local function todo(b, gain, inv, at)
    if gain <= 0 or covered(b, at or inv) then return end
    local name = b.item.name or ("item " .. b.id)
    local owned = itemCount(b.id, true) > 0
    local label = (owned and "Equip " or "") .. name
    if not owned and b.item.tradeIn then label = ns.TradeIns.label(name, Core.tradeInStatus(b.item.tradeIn)) end
    local chain = not owned and b.item.tradeIn and ns.TradeIns.CHAIN[b.item.tradeIn.quest] or nil
    todos[#todos + 1] = { label = label, gain = gain, id = b.id, slot = Core.SLOT_NAME[inv], inv = inv, kind = "gear", chain = chain }
  end
  for _, inv in ipairs(SINGLE) do
    local b = bis[inv]
    if b then
      local h = math.min(wp(inv), b.points)
      have, max = have + h, max + b.points
      local w = worn[inv]
      local bp = b.points + ns.HitCaps.inSlot(bisHit, inv, b.item)
      local share = math.min(wp(inv) + ns.HitCaps.inSlot(bisHit, inv, w and w.item), bp)
      rows[inv] = { bis = b, pct = bp > 0 and math.max(share, 0) / bp or 1 }
      todo(b, b.points - h + freed(inv, b), inv)
    end
  end
  for _, pair in ipairs(PAIRS) do
    local a, c = bis[pair[1]], bis[pair[2]]
    local bp = (a and a.points or 0) + (c and c.points or 0)
    local h = math.min(wp(pair[1]) + wp(pair[2]), bp)
    have, max = have + h, max + bp
    local low = math.min(wp(pair[1]), wp(pair[2]))
    local lowInv = wp(pair[1]) <= wp(pair[2]) and pair[1] or pair[2] -- the one a BiS piece would replace
    for i, b in ipairs({ a, c }) do if b then todo(b, b.points - low + freed(lowInv, b), pair[1], pair[i]) end end
  end
  local b16, b17 = bis[16], bis[17]
  local bw = (b16 and b16.points or 0) + (b17 and b17.points or 0)
  local hw = math.min(wp(16) + wp(17), bw)
  have, max = have + hw, max + bw
  if b16 and not b17 then
    todo(b16, bw - hw + freed(16, b16), 16)
  else
    if b16 then todo(b16, b16.points - math.min(wp(16), b16.points) + freed(16, b16), 16) end
    if b17 then todo(b17, b17.points - math.min(wp(17), b17.points) + freed(17, b17), 17) end
  end
  -- Set bonuses: BiS's count toward the maximum, the pieces you wear toward what you have.
  local sets = setsFor(set)
  for setID, s in pairs(bis.sets or {}) do
    local n = 0
    for inv = 1, 18 do if worn[inv] and sets[setID].items[worn[inv].id] then n = n + 1 end end
    have = have + math.min(ns.Bis.setBonusAt(sets[setID], n), s.points)
    max = max + s.points
  end
  have, max = have + ns.HitCaps.loss(wornHit), max + ns.HitCaps.loss(bisHit)
  have = math.min(have, max)
  -- A slot panel row's hit (SlotPanel.build): its target's and the worn item's (both hands in a two-hander's row) on top
  -- of the rest of BiS's, and what equipping the target frees in what you wear. nil without a cap.
  local function hitRow(inv, target, twoHandRow)
    if not (wornHit and bisHit) then return nil end
    local w, o = worn[inv], twoHandRow and worn[17]
    return { target = ns.HitCaps.inSlot(bisHit, inv, target.item),
      worn = ns.HitCaps.inSlot(bisHit, inv, w and w.item) + (o and ns.HitCaps.inSlot(bisHit, 17, o.item) or 0),
      gain = ns.HitCaps.swapGain(wornHit, inv, target.item) }
  end
  return { have = have, bis = max }, todos, rows, worn, scored, hitRow -- scored: each worn slot's {id, name, points, unread, item} (slot panel, sheet sync)
end

-- Enchants ----------------------------------------------------------------------------------------------
-- A dual-wielder's off-hand weapon (#85): SimGear's slot rows have one-hand and two-hand on 16 and a shield or held
-- item on 17, none for a weapon on 17. Prepped adds its own row, as data/Arcanums.lua adds head and legs, with the
-- held item's label and icon. It takes the Enchant Weapon recipes; their weapon damage counts as off-hand DPS.
local OFF_WEAPON = { key = "offweapon", inv = 17, label = "Off hand", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand",
  locs = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true } }

-- Whether an enchant data row goes on a slot row: its own, and the Enchant Weapon rows on a two-hander or an
-- off-hand weapon too.
local function enchantFits(row, key)
  return row.slot == key or ((key == "twohand" or key == "offweapon") and row.slot == "weapon")
end
Core.enchantFits = enchantFits
local function enchantRow(id, key)
  for _, row in ipairs(ns.EnchantData.rows) do if row.enchant == id and enchantFits(row, key) then return row end end
end

-- The enchant slot rows for a class and spec: SimGear's (Enchants.slotsFor) and the off-hand weapon row after the
-- one-hand row. Like every weapon row, it counts only when BiS puts a weapon it takes there (enchantPart).
function Core.enchantSlots(token, spec)
  local out = {}
  for _, s in ipairs(ns.Enchants.slotsFor(token, spec)) do
    out[#out + 1] = s
    if s.key == "weapon" then out[#out + 1] = OFF_WEAPON end
  end
  return out
end

-- The off-hand row's ranking from the one-hand row's (Enchants.forSlot "weapon", without SimGear's enchant sims:
-- those are the main hand's): weapon damage moved from main-hand to off-hand DPS and re-scored. A proc stays
-- unscored, by name, until a sim values it on the off hand (prepped-sim's enchants for slot 17).
-- measured: { [enchant ID] = true } for those a run valued on the off hand itself; they keep that value.
local function offHandRanking(r, ws, measured)
  local list = {}
  for _, e in ipairs(r.list) do
    local c = {}
    for k, v in pairs(e) do c[k] = v end
    if e.stats.MainHandDps and not measured[e.row.enchant] then
      c.stats = {}
      for k, v in pairs(e.stats) do c.stats[k] = v end
      c.stats.OffHandDps, c.stats.MainHandDps = (c.stats.OffHandDps or 0) + e.stats.MainHandDps, nil
      c.value = ns.Score.value(c.stats, ws)
      c.worth = c.value
    end
    if c.value > 0 then list[#list + 1] = c end
  end
  table.sort(list, function(a, b)
    if math.abs(a.value - b.value) > 1e-9 then return a.value > b.value end
    return a.row.spell < b.row.spell
  end)
  local out = {}
  for k, v in pairs(r) do out[k] = v end
  out.list, out.best, out.nothing = list, list[1], list[1] == nil
  return out
end

-- The enchant sims for a slot row: the run's own where it measured them (Worth.enchantSims), else simgear's; and which are the
-- run's. A run races a slot's enchants on its best set's item: a two-hander's gains say nothing about a one-hander's, a
-- shield's nothing about an off-hand weapon's.
local function runEnchantSims(set, key, simgear)
  if not set.measured then return simgear, {} end
  local inv, locs = nil, ns.Enchants.LOCS[key]
  if key == "offweapon" then inv, locs = OFF_WEAPON.inv, OFF_WEAPON.locs end
  for _, s in ipairs(ns.Enchants.SLOTS) do if s.key == key then inv = s.inv end end
  local case = ns.Sim.case(set.measuredRun)
  local item = case and case.best and Core.data().items[case.best[inv]]
  if locs and not (item and locs[item.slot]) then return simgear, {} end
  local slotKey = key == "offweapon" and "weapon" or key
  local base = setmetatable({ weights = set.base }, { __index = set.ws })
  return ns.Worth.enchantSims(set.measured, { inv = inv, on = slotKey, simgear = simgear,
    rowOf = function(id) return enchantRow(id, key) end,
    shift = function(row)
      local stats = ns.Enchants.statsOf(row, slotKey)
      return ns.Score.value(stats, set.raw) - ns.Score.value(stats, base)
    end })
end

-- Prepped's ranking of the enchants for one Enchants slot row (Enchants.forSlot with the spec's enchant sims, weapon
-- damage re-valued in a form): the enchant to-dos read it, and tools/sim_export.lua hands it to prepped-sim.
-- set: a weight set (Core.weightSetFor), by default the spec's own.
-- speed: the ranged row's weapon speed (a scope's damage is per shot); by default the BiS ranged weapon's.
function Core.enchantRanking(spec, key, set, speed)
  prepareEnchants()
  set = set or weightSet(spec)
  local d, raw = Core.data(), set.raw
  local byLevel = raw.source.kind == "sim" and type(d.enchants) == "table" and d.enchants[raw.source.maxLevel]
  local sims = type(byLevel) == "table" and byLevel[raw.spec or set.key] or nil
  local ownSims, measured = runEnchantSims(set, key, key ~= "offweapon" and key ~= "ranged" and sims or nil)
  if key == "offweapon" then
    return offHandRanking(ns.Enchants.forSlot("weapon", set.ws, { sims = ownSims, raw = raw, n = 50 }), set.ws, measured)
  end
  if key == "ranged" then
    if not speed then
      local target = bisFor(spec, set)[18]
      speed = target and target.item and target.item.speed
    end
    return ns.ScopeRanking(ns.Enchants.forSlot(key, set.ws, { raw = raw, n = 50 }), speed,
      function(st) return ns.Score.value(st, set.ws) end)
  end
  return ns.Effects.formEnchants(ns.Enchants.forSlot(key, set.ws, { sims = ownSims, raw = raw, n = 50 }),
    spec, ns.FormWeaponDamage, set.ws.weights, function(st) return ns.Score.value(st, set.ws) end, measured)
end

-- A slot row's enchants for Sim.enchantOptions, in Prepped's order: its ranking's (with their weight points), then
-- every other recipe for the row that the ranking doesn't score, as tools/sim_export.lua lists them for prepped-sim.
-- One per enchant ID; nexus when every recipe for it needs Nexus Crystal.
local function enchantCands(r, key)
  local out, at = {}, {}
  local function add(row, value)
    local nexus = ns.Nexus.needs(row)
    local c = at[row.enchant]
    if not c then
      c = { id = row.enchant, name = ns.Enchants.shortName(row), value = value, nexus = nexus, row = row }
      at[row.enchant] = c
      out[#out + 1] = c
    else
      c.nexus = c.nexus and nexus
      if c.value == nil then c.value = value end
    end
  end
  for _, e in ipairs(r.list) do add(e.row, e.value) end
  for _, row in ipairs(ns.EnchantData.rows) do
    if enchantFits(row, key) then add(row, nil) end
  end
  -- Two enchants under one name (Forever's +9 and +5 "Enchant Bracer - Agility", a two-hander's row with the 1H
  -- "Agility") get their stat amount: "Agility +9". A name no other option shares stays as it is.
  local count = {}
  for _, c in ipairs(out) do count[c.name] = (count[c.name] or 0) + 1 end
  for _, c in ipairs(out) do
    local stat, amount = next(c.row.stats or {})
    if count[c.name] > 1 and stat and next(c.row.stats, stat) == nil then c.name = c.name .. " +" .. amount end
    c.row = nil
  end
  return out
end

-- Sim enchant values for a slot row: its options (Sim.enchantOptions) and the to-do's target, in weight points so
-- readiness keeps its unit (spec §10): the target's own points, else its gain at the sim's DPS per point. nil when
-- the run has no values for the slot or the target can't be put in points: weights decide, as without sim data.
-- The off-hand weapon row reads the run's slot 17. A run with no enchants there yet (prepped-sim doesn't export the
-- off-hand weapon enchants until it reads this release's enchant export) but with the main hand's reads the main
-- hand's: the same Enchant Weapon recipes, assumed to rank the same on either hand (Crusader over a stat enchant),
-- with the main hand's DPS gains and weight points (its ranking, mainFull: SimGear's proc sims) standing in for the
-- off hand's. Replaced as soon as the sim ranks slot 17.
local function simEnchants(sim, s, full, mainFull, filters)
  local inv = s.inv
  if s.key == "offweapon" and sim and mainFull and not ns.Sim.enchants(sim.run, 17) and ns.Sim.enchants(sim.run, 16) then
    inv, full = 16, mainFull
  end
  local options = sim and ns.Sim.enchantOptions(sim.run, inv, enchantCands(full, s.key), sim.perPoint)
  if not options then return nil end
  local target = ns.Sim.enchantTarget(options, filters.nexus)
  local points = target and ((target.value and target.value > 0 and target.value)
    or (sim.perPoint and target.gain > 0 and target.gain / sim.perPoint))
  return options, points and target or nil, points
end

-- The recipe of an enchant on a slot row (one enchant ID can serve several slots): its spell ID.
local function recipeFor(full, key, id)
  for _, e in ipairs(full.list) do if e.row.enchant == id then return e.row.spell end end
  for _, row in ipairs(ns.EnchantData.rows) do if row.enchant == id and enchantFits(row, key) then return row.spell end end
end

-- A slot row's enchants as its pick menu lists them, best first, each as Core.pickChoices words an item: { id, name,
-- simText (what the sim says it adds) or share (of best, Prepped's pick's points; nil when unscored), filtered }.
-- also: enchant IDs (the worn one, your pick) listed too when they go on the row but Prepped never suggests them.
local function enchantMenu(full, key, options, best, also, filters)
  local list, seen = {}, {}
  for _, o in ipairs(options or enchantCands(full, key)) do
    seen[o.id] = true
    list[#list + 1] = { id = o.id, name = o.name, simText = o.text,
      share = not options and best > 0 and o.value and o.value / best or nil,
      filtered = filters.nexus and o.nexus and "nexus" or nil }
  end
  for _, id in pairs(also) do
    local row = enchantByID[id]
    if row and not seen[id] and enchantFits(row, key) then
      seen[id] = true
      list[#list + 1] = { id = id, name = ns.Enchants.shortName(row) }
    end
  end
  return list
end

-- Also returns menus: { [inv] = function() -> { auto = Prepped's pick's name, current = your pick's ID or nil, list =
-- enchantMenu } }.
local function enchantPart(spec, set, worn)
  prepareEnchants()
  local token = classToken()
  local bis = bisFor(spec, set)
  local sim = simFor(spec, set)
  local filters = Core.filtersFor(set.pkey)
  local have, max, todos, slots, menus = 0, 0, {}, {}, {}
  for _, s in ipairs(Core.enchantSlots(token, spec)) do
    -- Weapon rows follow the BiS weapon: two-hand or one-hand on 16, a shield, held item or weapon on 17.
    local target = bis[s.inv]
    local loc = target and target.item.slot
    local locs = s.locs or ns.Enchants.LOCS[s.key]
    local fits = target and (not locs or locs[loc])
    if fits then
      -- A scope is valued at the speed of the ranged weapon it goes on: the one equipped when it fits the row.
      local speed
      local wr = s.key == "ranged" and worn[s.inv]
      if wr and wr.item and locs and locs[wr.item.slot] then speed = wr.item.speed end
      local full = Core.enchantRanking(spec, s.key, set, speed)
      local r = full
      -- Exclude Nexus Crystal enchants: the best without them is the target; one you wear still counts, up to it.
      if filters.nexus then r = ns.Nexus.skip(r) end
      local best = r.best and r.best.value or 0
      local bestName = r.best and ns.Enchants.shortName(r.best.row)
      local spell = r.best and r.best.row.spell -- the to-do's tie-break (Readiness.compute)
      local w = worn[s.inv]
      local id = w and ns.Enchants.enchantOfLink(w.link)
      local h, known = 0, true
      if id then
        known = false
        for _, e in ipairs(r.list) do if e.row.enchant == id then h, known = e.value, true end end
        if not known and enchantByID[id] then
          local row = enchantByID[id]
          h = ns.Effects.formDamageValue(row, spec, ns.FormWeaponDamage, set.ws.weights, function(st) return ns.Score.value(st, set.ws) end)
            or ns.Score.value(ns.Enchants.statsOf(row, s.key), set.ws)
          known = true
        end
      end
      -- Sim enchant values, when the run has them for the slot: the sim's best (Nexus Crystal skipped by the option)
      -- is the target, and a worn simmed enchant counts as its share of the target's gain.
      local options, simTarget, simPoints = simEnchants(sim, s, full,
        s.key == "offweapon" and Core.enchantRanking(spec, "weapon", set) or nil, filters)
      if simTarget then
        best, bestName = simPoints, simTarget.name
        spell = recipeFor(full, s.key, simTarget.id)
        local wornOpt
        for _, o in ipairs(options) do if id and o.id == id and not o.estimated then wornOpt = o end end
        local ties, tieNames = ns.Sim.enchantTies(options, simTarget, sim.run, filters.nexus,
          ns.Readiness.MIN_GAIN)
        if tieNames then bestName = ns.Sim.orList(tieNames) end
        if simTarget.tie or (ties and id and ties[id]) then
          h, known = best, true -- no gain the sim can tell from none, or one of the target's ties
        elseif wornOpt then
          h, known = best * math.max(0, math.min(1, wornOpt.gain / simTarget.gain)), true
        end
      end
      -- Your pick takes the target's place at the slot's worth, whatever it scores itself (a tank's threat enchant can
      -- score below no enchant): the slot is full with it on and empty with anything else.
      local picks = ns.cdb.enchantPicks[set.pkey]
      local pickID, auto, pick = picks and picks[s.inv], bestName, nil
      local function menu() return enchantMenu(full, s.key, options, best, { id, pickID }, filters) end
      if pickID then
        for _, c in ipairs(menu()) do if c.id == pickID then pick = c end end
      end
      if pick then
        bestName, spell = pick.name, recipeFor(full, s.key, pick.id)
        h, known = id == pick.id and best or 0, true
      end
      menus[s.inv] = function() return { auto = auto, current = pick and pick.id, list = menu() } end
      -- An enchant Prepped can't read is left out, not guessed at.
      if known and (best > 0 or pick) then
        h = math.min(h, best)
        have, max = have + h, max + best
        if best - h > 0 or (pick and id ~= pick.id) then
          todos[#todos + 1] = { label = bestName .. " on " .. s.label:lower(), gain = best - h, inv = s.inv, kind = "enchant",
            spell = spell, pick = pick ~= nil }
        end
        local shown
        if options then
          shown = {}
          for _, o in ipairs(options) do
            if not (filters.nexus and o.nexus) then
              shown[#shown + 1] = { id = o.id, name = o.name, gain = o.gain, tie = o.tie, estimated = o.estimated,
                nexus = o.nexus or nil, text = o.text }
            end
          end
        end
        slots[#slots + 1] = { key = s.key, pct = best > 0 and h / best or (id == pick.id and 1 or 0), enchanted = id ~= nil, link = w and w.link,
          text = id and enchantByID[id] and ns.Enchants.shortName(enchantByID[id]) or nil, options = shown }
      end
    end
  end
  return { have = have, bis = max }, todos, slots, menus
end

-- The enchant pick menu for a slot (enchantPart's menus), or nil and why there is none.
function Core.enchantChoices(spec, inv)
  if Core.level() < LEVEL then return nil, "enchants are scored from level 60" end
  local d = Core.data()
  local set = d and spec and weightSet(spec)
  if not set then return nil, "no weights for this spec" end
  local _, _, _, worn = gearPart(spec, set)
  local _, _, _, menus = enchantPart(spec, set, worn)
  if not menus[inv] then return nil, "no enchants for that slot" end
  return menus[inv]()
end

-- Consumables and buffs ----------------------------------------------------------------------------------
local function secret(v) return issecretvalue and issecretvalue(v) end

-- true = up, false = not up, "unknown" = can't tell.
local function auraUp(spellID)
  if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return "unknown" end
  local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
  if not ok or secret(a) then return "unknown" end
  return a ~= nil
end

-- Well Fed's spell IDs: every spell named "Well Fed" in Forever's client spell data (wowsims/forever
-- sim/core/spelldata/spells_auto_gen.go, generated from the client's DBC; read 2026-12-09). It holds
-- only the spells the sim touches, so Forever's own foods (1248422 is Smoked Desert Dumplings') but
-- not every Classic food: the localized name (wellFedName) covers the rest.
local WELL_FED_IDS = { 19705, 19710, 24799, 24870, 25941, 1225778, 1225779, 1225780, 1248406, 1248420, 1248421,
  1248422, 1248688, 1249519, 1249520, 1249521, 1249523, 1249907, 1249926, 1249927, 1294007, 1319310 }

-- Well Fed's name in the client's language, from its spell ID (19705): "Satt" on a German client. English
-- only where the client has no spell name API.
local function wellFedName()
  local name
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, 19705)
    if ok and type(n) == "string" and not secret(n) then name = n end
  end
  if not name and GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, 19705)
    if ok and type(n) == "string" and not secret(n) then name = n end
  end
  return name or "Well Fed"
end

-- Food: any Well Fed by spell ID, else by its localized name.
local function wellFed()
  local unknown = false
  for _, id in ipairs(WELL_FED_IDS) do
    local up = auraUp(id)
    if up == true then return true end
    if up == "unknown" then unknown = true end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", wellFedName(), "HELPFUL")
    if ok and not secret(a) then return a ~= nil end
  end
  return unknown and "unknown" or false
end

-- Whether a consumable's buff is up: food by the Well Fed buff, an oil or stone by the weapon's
-- temporary enchant, anything else by the buff the item's own spell gives.
local function buffStatus(entry)
  if entry.family == "food" then
    return wellFed()
  elseif entry.family == "weapon" or entry.family == "offweapon" then
    -- hasMainHandEnchant is the first value, hasOffHandEnchant the fifth.
    local ok, main, _, _, _, off = pcall(GetWeaponEnchantInfo)
    local has = entry.family == "weapon" and main or off
    if not ok or secret(has) then return "unknown" end
    return has == true
  end
  local _, sid = C_Item.GetItemSpell(entry.id)
  if not sid then return "unknown" end -- item not loaded yet: never nag on a guess
  return auraUp(sid)
end
Core.buffStatus = buffStatus -- tests

-- The worn main-hand weapon as Consumables.forSpec reads it: its edge (which stone fits) and whether it's
-- a two-hand. Empty when nothing readable is worn.
local function wornWeapon()
  local id = GetInventoryItemID and GetInventoryItemID("player", 16)
  if not id then return {} end
  local _, _, _, loc, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
  if classID ~= 2 then return {} end -- Enum.ItemClass.Weapon
  return { edge = ns.WeaponEdge[subclassID], twoHand = loc == "INVTYPE_2HWEAPON" }
end

-- Equip locations of a weapon that can be in the off hand.
local OFF_HAND_WEAPON = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true }

-- The off-hand weapon as Consumables.forSpec reads it (opts.offHand), or nil: the worn one when the off hand holds a
-- weapon, else BiS's when it puts a weapon there (as the enchant rows follow BiS), so a dual-wielder's plan has the
-- off hand's buff before the weapon is in hand. Its edge from the item's subclass, when the client says.
local function offHandWeapon(spec, set)
  local function info(id)
    local _, _, _, loc, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
    if not OFF_HAND_WEAPON[loc] then return nil end
    return { edge = classID == 2 and ns.WeaponEdge[subclassID] or nil }
  end
  local id = GetInventoryItemID and GetInventoryItemID("player", 17)
  local worn = id and info(id)
  if worn then return worn end
  set = set or weightSet(spec)
  local b = set and bisFor(spec, set)[17]
  return b and OFF_HAND_WEAPON[b.item.slot] and info(b.id) or nil
end

-- The spec's consumable role and the catalog entries open to it (Consumables.forSpec): its role's, the
-- role it also takes (cat: melee), stones matched to the worn weapon and valued for the spec's form, an
-- off-hand row for a dual-wielder (offHandWeapon), no weapon buff where the spec's own imbue takes the slot,
-- nothing unobtainable before raids, and the role's extra potions. set: the weight set whose BiS the off hand
-- follows (default the spec's own).
function Core.consumablesFor(spec, set)
  local role = ns.ConsumableRoles[spec] or "melee"
  local catalog = ns.Consumables.forSpec(ns.ConsumableCatalog, {
    role = role, also = ns.ConsumableRoleAlso[role], extra = ns.ConsumableExtraPotions[role],
    formAP = ns.FormWeaponDamage[spec], weapon = wornWeapon(), unavailable = ns.Excluded, class = classToken(),
    statAs = ns.ConsumableStatAs[spec], offHand = offHandWeapon(spec, set),
    noWeapon = ns.ConsumableNoWeapon[spec] ~= nil, spec = spec,
  })
  return catalog, role
end

-- Consumables switched off (options): no part of the score, no to-dos, no buff bar. Stock is still
-- counted for the sheet sync.
function Core.consumablesOn() return ns.cdb.trackConsumables ~= false end

-- A consumable's points for the spec (stats -> points): the weights, a buff's hit (Flask of Natural Accuracy) counted
-- on top of BiS's against the spec's cap (HitCaps.onTop). The plan and the options window's choices both use it.
function Core.consumableScore(spec, set)
  local hit = hitOutfit(spec, set.ws, bisFor(spec, set))
  return function(stats)
    local v = ns.Score.value(stats, set.ws)
    if hit and stats[hit.key] then v = v + ns.HitCaps.onTop(hit, stats[hit.key]) end
    return v
  end
end

local function consumablePlan(spec, set, inRaid)
  local catalog = Core.consumablesFor(spec, set)
  local score = Core.consumableScore(spec, set)
  local stock, auras = {}, nil
  for _, e in ipairs(catalog) do stock[e.id] = itemCount(e.id, true) end
  if not Core.consumablesOn() then return { have = 0, bis = 0, rows = {} }, {}, stock end
  if inRaid then
    auras = {}
    local fed -- one Well Fed answers for every food
    for _, e in ipairs(catalog) do
      if e.family == "food" then
        if fed == nil then fed = buffStatus(e) end
        auras[e.id] = fed
      elseif e.family ~= "potion" then
        auras[ns.Consumables.auraKey(e)] = buffStatus(e)
      end
    end
  end
  local plan = ns.Consumables.plan({
    catalog = catalog, stock = stock, raidHours = ns.cdb.raidHours,
    picks = ns.cdb.consumables[set.pkey], filters = Core.filtersFor(set.pkey), auras = auras,
    critStacks = ns.ConsumableRules.critStacks, classBuffs = ns.ClassBuffs,
    score = score,
  })
  -- A row worth nothing to the spec isn't shown (potions are kept: stock only; always-planned buffs too, and
  -- anything the player picked: a flask picked on purpose at 0 points).
  local picked = {}
  for _, v in pairs(ns.cdb.consumables[set.pkey] or {}) do picked[v] = true end
  local shown = {}
  for _, r in ipairs(plan.rows) do
    if r.max > 0 or r.slot == "potion" or r.unknown or (r.item and (r.item.always or picked[r.item.id])) then
      shown[#shown + 1] = r
    end
  end
  return plan, shown, stock
end

-- Item tooltips (ItemTooltip.lua) ----------------------------------------------------------------------
-- A spec's BiS and worn points per slot, its readiness total and a scorer for any item, built the way
-- Core.compute builds the score. nil when the spec has no weights. setName: an equipment set (a setup's)
-- whose gear counts as worn, in place of what you wear now.
function Core.specContext(spec, choice, pkey, setName)
  local d = Core.data()
  local set = d and spec and weightSet(spec, choice, pkey)
  if not set then return nil end
  local token = classToken()
  local gear, _, _, worn = gearPart(spec, set)
  local ench = enchantPart(spec, set, worn)
  local plan = consumablePlan(spec, set, false)
  local bis = bisFor(spec, set)
  if setName then worn = setWorn(setName, worn, d.items) or worn end
  local ctx = { spec = spec, token = token, total = gear.bis + ench.bis + plan.bis, bis = {}, bisIDs = {}, worn = {}, wornIDs = {},
    sets = setsFor(set), bisSets = bis.sets or {}, excluded = ns.Spec.gearRule(spec, token), sim = simFor(spec, set),
    dualWield = ns.Spec.canDualWield(spec, token, knows(674), LEVEL, LEVEL), mainDagger = mainDagger(spec) }
  ctx.excluded = excludedLocs(spec) -- the gear rule's and the hands the class can't fill
  -- Hit caps (prepped-sim#48): BiS's hit and what you wear (the setup's set), for an item's capped worth (ctx.hit); with
  -- sim rankings, the weight points the estimates read (Core.weigher: hit capped against the sim's best set).
  local bisHit, wornHit = hitOutfit(spec, set.ws, bis), hitOutfit(spec, set.ws, worn)
  local weigh = ctx.sim and weigher(spec, set) or nil
  ctx.bisHit, ctx.weigh = {}, weigh
  if weigh then ctx.simBis, ctx.simWorn = {}, {} end
  for inv = 1, 18 do
    if bis[inv] then
      ctx.bis[inv], ctx.bisIDs[inv] = bis[inv].points, bis[inv].id
      ctx.bisHit[inv] = ns.HitCaps.inSlot(bisHit, inv, bis[inv].item)
      if weigh then ctx.simBis[inv] = weigh(bis[inv].id, bis[inv].item, inv == 17) end
    end
    local w = worn[inv]
    if w then
      ctx.wornIDs[inv] = w.id
      ctx.worn[inv] = (inv == 17 and w.item) and points(w.id, ns.Score.inOffHand(w.item), set.ws) or points(w.id, w.item, set.ws)
      if weigh then ctx.simWorn[inv] = w.item and weigh(w.id, w.item, inv == 17) or 0 end
      if inv == 16 and w.item and w.item.slot == "INVTYPE_2HWEAPON" then ctx.wornTwoHand = true end
    end
  end
  -- An item's hit in a slot: on top of the rest of BiS's (bis, for "% of BiS"), and the hit past the cap putting it on
  -- frees in what you wear (worn, for the gain). Both 0 without a cap.
  function ctx.hit(inv, item)
    return ns.HitCaps.inSlot(bisHit, inv, item), ns.HitCaps.swapGain(wornHit, inv, item)
  end
  -- An item as the spec scores it: SimGear's record, or the game's stats for a random-suffix roll or an
  -- item SimGear lacks (as worn items are read). nil when there is nothing to read.
  function ctx.item(id, link)
    local item = d.items[id]
    if item and not (link and ns.Stats.linkSuffix(link)) then return item end
    local raw = link and GetItemStatsFn and GetItemStatsFn(link)
    if not (raw and next(raw)) then return nil end
    local _, _, _, loc = C_Item.GetItemInfoInstant(link)
    return { name = C_Item.GetItemNameByID(id), slot = loc, stats = ns.Stats.addWeaponDps((ns.Stats.normalize(raw)), loc) }
  end
  -- Whether the dagger rule keeps this item out of the main hand, or the off hand (Mutilate: both): a non-dagger by
  -- SimGear's extras and the client's subclass (15 = dagger).
  local function barredBy(rule, id, item, subclassID)
    if not ctx.mainDagger then return false end
    local c = ns.Bis.scored(id, item, d)
    c.classID, c.subclassID = c.classID or (subclassID and 2), c.subclassID or subclassID
    return rule(c, { mainDagger = ctx.mainDagger })
  end
  function ctx.barredMain(...) return barredBy(ns.Score.barredFromMainHand, ...) end
  function ctx.barredOff(...) return barredBy(ns.Score.barredFromOffHand, ...) end
  function ctx.points(id, item, offHand)
    return points(id, offHand and ns.Score.inOffHand(item) or item, set.ws)
  end
  ctx.setBonusAt = ns.Bis.setBonusAt
  return ctx
end

-- Where you have an item: "worn", "bags", "bank" (and not in your bags), or nil.
function Core.itemPlace(id)
  local isEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem -- 12.x dropped the global
  if isEquipped and isEquipped(id) then return "worn" end
  if itemCount(id, false) > 0 then return "bags" end
  if itemCount(id, true) > 0 then return "bank" end
end

-- The whole view ---------------------------------------------------------------------------------------------
local function blockers()
  return ns.Attune.blockers({
    raids = { "ONYXIA" }, -- the raids open on Forever, whatever the content target
    faction = UnitFactionGroup("player"),
    itemPlace = function(id)
      local place = Core.itemPlace(id)
      return place == "worn" and "bags" or place -- worn is carried, as bags are
    end,
    questDone = function(q) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) or false end,
  })
end

-- Everything the tracker, buff bar and /prep commands show. Rebuilt on every change.
-- Your level: the game's, or the one PLAYER_LEVEL_UP just announced if the game hasn't caught up yet.
function Core.level()
  return math.max(UnitLevel("player") or 0, Core.dingLevel or 0)
end

-- Below 60 (#73): the pre-raid plan for the tracker (50-59) and where you have each target, for the slot panel.
local function preraidPart(view, state, gearTodos, faction)
  local sd = view.slotData
  local places = {}
  for inv, b in pairs(sd.bis) do
    if type(inv) == "number" and b then places[b.id] = Core.itemPlace(b.id) end
  end
  sd.places, sd.level, sd.faction = places, state.level, faction
  if ns.Leveling.band(state.level) ~= "preraid" then return end
  local gains = {}
  for _, t in ipairs(gearTodos) do if t.id then gains[t.id] = math.max(gains[t.id] or 0, t.gain or 0) end end
  state.preraid = ns.Leveling.plan({ bis = sd.bis, level = state.level, faction = faction, gains = gains,
    place = function(id) return places[id] end,
    tradable = function(id) return sd.bop ~= nil and not sd.bop[id] end })
end

function Core.compute()
  local level = Core.level()
  local inInstance, kind = IsInInstance()
  local inRaid = inInstance and kind == "raid"
  local inDungeon = inInstance and kind == "party"
  local state = { level = level, collapsed = ns.cdb.collapsed, inRaid = inRaid, blockers = blockers(),
    faction = UnitFactionGroup and UnitFactionGroup("player") or nil }
  local view = { state = state, instance = inInstance and kind or "none" }
  local spec, choices = Core.spec()
  state.specChoices = (level >= ns.Leveling.BAND) and choices or nil
  view.spec = spec
  view.profile = Core.profile()
  local d, problem = Core.data()
  local set = d and spec and weightSet(spec)
  -- What the badge's hover says (SlotPanel.badgeHelp); the raw load reasons stay in /prep debug.
  state.dataNote = { dataTitle = dataTitle() }
  if not set then
    state.badge = d and "No weights for this spec" or "No gear data"
    view.problem = problem
    return view
  end
  state.badge = ns.Score.isPlaceholder(set.ws) and "Est. weights" or nil
  local gear, gearTodos, rows, worn, scored, hitRow = gearPart(spec, set)
  -- Below 60: the level-60 targets to collect, with no readiness, gains or buff bar (#73).
  if level < LEVEL then
    view.rows, view.set = rows, set
    view.slotData = { bis = bisFor(spec, set), auto = bisFor(spec, set, true), worn = scored, bop = d.profTagged,
      simSetAside = set.simSetAside, simMissing = set.simMissing }
    preraidPart(view, state, gearTodos, state.faction)
    return view
  end
  local ench, enchTodos = enchantPart(spec, set, worn)
  local plan, shown = consumablePlan(spec, set, false)
  local steps = {}
  for _, t in ipairs(gearTodos) do steps[#steps + 1] = t end
  for _, t in ipairs(enchTodos) do steps[#steps + 1] = t end
  local r = ns.Readiness.compute({ gear = gear, enchants = ench, consumables = { have = plan.have, bis = plan.bis } }, steps)
  state.prep, state.todos, state.consumables = r.pct, r.steps, shown
  view.consumableRows, view.classBuffs = plan.rows, plan.classBuffs
  view.readiness, view.rows, view.set = r, rows, set
  view.slotData = { bis = bisFor(spec, set), auto = bisFor(spec, set, true), worn = scored, total = gear.bis + ench.bis + plan.bis, bop = d.profTagged,
    sim = simFor(spec, set), simSetAside = set.simSetAside, simMissing = set.simMissing, hitRow = hitRow,
    weigh = set.sim and weigher(spec, set) or nil }
  -- Buffs up right now: the Raid now score inside a raid, and the buff bar wherever it shows.
  if inRaid or inDungeon or ns.db.buffBar == "always" then
    local raidPlan, raidShown = consumablePlan(spec, set, true)
    if inRaid then
      local now = ns.Readiness.compute({ gear = gear, enchants = ench, consumables = { have = raidPlan.have, bis = raidPlan.bis } })
      state.raidNow = now.pct
    end
    view.buffSlots = raidShown
  end
  return view
end

-- One spec measured against what you wear now, for the sheet sync and the loot alert (Watch.lua):
-- readiness with its steps, Raid Ready-style slot rows, each enchant row, consumable counts (bags +
-- bank) and the BiS item IDs. nil when the spec has no weights.
function Core.measure(spec)
  local d = Core.data()
  local set = d and spec and weightSet(spec)
  if not set then return nil end
  local gear, gearTodos, _, worn, wornPts = gearPart(spec, set)
  local ench, enchTodos, enchRows = enchantPart(spec, set, worn)
  local plan, _, stock = consumablePlan(spec, set, false)
  local steps = {}
  for _, t in ipairs(gearTodos) do steps[#steps + 1] = t end
  for _, t in ipairs(enchTodos) do steps[#steps + 1] = t end
  local r = ns.Readiness.compute({ gear = gear, enchants = ench, consumables = { have = plan.have, bis = plan.bis } }, steps)
  local bis, bisPts, bisIDs = bisFor(spec, set), {}, {}
  for inv, b in pairs(bis) do
    if type(inv) == "number" then bisPts[inv], bisIDs[b.id] = { id = b.id, points = b.points }, true end
  end
  -- Counts for every consumable open to the spec, not just the planned stack: the sheet looks up its
  -- own picks by item ID, and those can differ from Prepped's.
  local cons = {}
  for id, n in pairs(stock) do cons[id] = n end
  local relic = bis[18] and bis[18].item.slot == "INVTYPE_RELIC"
  return { readiness = r, slots = ns.Sync.slotRows(wornPts, bisPts, relic), enchants = enchRows, cons = cons, bis = bisIDs }
end

-- In bags, bank or worn: what Raid Ready counted as owned.
function Core.owns(id)
  if itemCount(id, true) > 0 then return true end
  for inv = 1, 19 do if GetInventoryItemID("player", inv) == id then return true end end
  return false
end

-- A tier 0.5 quest is done when the game says so (Forever's quest, or the classic one it reissues) or you
-- own any piece it gives (each quest gives all its slots at once); after that Deliana sells the other variants.
function Core.tradeInDone(q)
  if ns.TradeIns.done(q, C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return true end
  for _, id in ipairs(Core.tradeInPieces and Core.tradeInPieces[q] or {}) do
    if Core.owns(id) then return true end
  end
  return false
end

-- Where a tier 0.5 quest stands: its hand-ins in bags and bank, and whether the chain has reached it.
function Core.tradeInStatus(q)
  local flagged = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
  local afterDone = q.after and flagged and flagged(q.after.id) or false
  return ns.TradeIns.status(q, function(id) return itemCount(id, true) end, Core.tradeInDone(q), afterDone)
end

-- A tier 0.5 hand-in item (Wildheart Kilt...): the first quest still to do that takes it, and the
-- names of the BiS pieces it leads to for the given specs that you don't own yet, sorted. nil when it
-- isn't a hand-in or its quests are done. bisIDsFor(spec): { [inv] = item ID } for that spec's BiS.
function Core.handIn(id, specs, bisIDsFor)
  local d = Core.data()
  if not d then return nil end
  local quests = ns.TradeIns.usedFor(ns.TradeInData, classToken(), UnitFactionGroup("player"), id)
  for _, q in ipairs(quests) do
    if not Core.tradeInDone(q) then
      local targets, seen = {}, {}
      for _, spec in ipairs(specs) do
        for _, bid in pairs(bisIDsFor(spec) or {}) do
          local item = d.items[bid]
          if item and item.tradeIn == q and not seen[bid] and not Core.owns(bid) then
            seen[bid] = true
            targets[#targets + 1] = item.name
          end
        end
      end
      table.sort(targets)
      return q, targets
    end
  end
end

-- Errors: the first one since login is kept with its stack for /prep debug (Report.lua); later ones
-- count, and the last one's message is kept too (Core.lastError, which the badge and tests read).
Core.errors = { count = 0 }
function Core.noteError(msg, stack)
  msg = tostring(msg)
  local e = Core.errors
  e.count = e.count + 1
  if not e.first then e.first = { msg = msg, stack = stack } end
  e.last = msg
  Core.lastError = msg
end

-- The stack where an error was raised, read from an xpcall handler: the game's debugstack, else Lua's.
local function stackHere()
  if debugstack then return debugstack(3) end
  return debug and debug.traceback and debug.traceback("", 3) or nil
end

-- pcall with the error noted (Core.noteError), stack and all. Returns ok and fn's first result, or false
-- and the message.
function Core.try(fn, ...)
  local args, n = { ... }, select("#", ...)
  local stack
  local ok, r = xpcall(function() return fn(unpack(args, 1, n)) end, function(err) stack = stackHere(); return err end)
  if not ok then Core.noteError(r, stack) end
  return ok, r
end

-- Refresh plumbing: changes are batched, then every listener redraws from one compute.
Core.listeners = {}
local pending = false
function Core.changed(full)
  if full then bisCache, itemsCache, setCache = {}, {}, {}; classesSeen = {} end
  if pending then return end
  pending = true
  C_Timer.After(0.3, function()
    pending = false
    local ok, view = Core.try(Core.compute)
    if not ok then view = { state = { level = UnitLevel("player"), badge = "Error: /prep debug" } } end
    Core.view = view
    -- Dinged 60 (#73): one chat line, once per character, with the readiness that just switched on.
    if Core.dinged and view.state and (view.state.level or 0) >= LEVEL then
      Core.dinged = nil
      if not ns.cdb.ding60 then
        ns.cdb.ding60 = true
        Core.print(ns.Leveling.dingText(view.state.prep))
      end
    end
    for _, fn in ipairs(Core.listeners) do Core.try(fn, view) end
  end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, arg1, ...)
  -- Equipping a set (the equipment manager or /equipset) names it: that set is scored from then on.
  if event == "EQUIPMENT_SWAP_FINISHED" then
    local ok, setID = arg1, select(1, ...)
    local name = ok and setID and C_EquipmentSet.GetEquipmentSetInfo(setID)
    if name then ns.cdb.lastSetup = name end
  end
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    initDB()
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED",
      "BANKFRAME_CLOSED", "QUEST_TURNED_IN", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_LEVEL_UP",
      "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "SPELLS_CHANGED", "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED" }) do
      pcall(self.RegisterEvent, self, e)
    end
    pcall(self.RegisterUnitEvent, self, "UNIT_AURA", "player")
    pcall(self.RegisterUnitEvent, self, "UNIT_INVENTORY_CHANGED", "player")
    if ns.UI and ns.UI.onLoad then ns.UI.onLoad() end
    return
  end
  -- UnitLevel may lag the event: its own level counts until the game catches up.
  if event == "PLAYER_LEVEL_UP" then
    Core.dingLevel = tonumber(arg1)
    if (Core.dingLevel or 0) >= LEVEL then Core.dinged = true end
  end
  -- New talents or spells can change the weight set (dual wield, cat form).
  Core.changed(event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "SPELLS_CHANGED"
    or event == "PLAYER_LEVEL_UP")
end)

-- Settings that change BiS call this.
function Core.settingsChanged() Core.changed(true) end


-- /prep harvest [from to]: asks the game about every item ID in a range (by default the tier 0.5
-- sets, 226700-226900) and saves what comes back to PreppedDB.harvest. Forever sends these items
-- from the server, so the game is the only source. Saved on /reload, used from then on.
local HARVEST_FROM, HARVEST_TO = 226700, 226900
local IN_FLIGHT, TICK, PATIENCE = 40, 0.2, 25 -- PATIENCE ticks without an answer = no such item

function Core.harvest(from, to)
  if Core.harvesting then Core.print("harvest already running"); return end
  from, to = from or HARVEST_FROM, to or HARVEST_TO
  if to < from or to - from > 20000 then Core.print("harvest: give a range of at most 20000 IDs"); return end
  local tokens = Core.classTokens()
  ns.db.harvest = ns.db.harvest or { records = {} }
  local h = ns.db.harvest
  h.records = h.records or {}
  h.build = select(1, GetBuildInfo())
  h.ranges = h.ranges or {}
  local range = from .. "-" .. to
  local seen = false
  for _, r in ipairs(h.ranges) do seen = seen or r == range end
  if not seen then h.ranges[#h.ranges + 1] = range end
  local nextID, waiting, found, none = from, {}, 0, 0
  Core.harvesting = true
  Core.print(("harvest: asking the game about items %d-%d..."):format(from, to))
  local ticker
  ticker = C_Timer.NewTicker(TICK, function()
    while nextID <= to and #waiting < IN_FLIGHT do
      pcall(C_Item.RequestLoadItemDataByID, nextID)
      waiting[#waiting + 1] = { id = nextID, ticks = 0 }
      nextID = nextID + 1
    end
    for i = #waiting, 1, -1 do
      local w = waiting[i]
      w.ticks = w.ticks + 1
      local name, link, quality, itemLevel, minLevel, _, _, _, equipLoc, _, _, _, _, _, _, setID = C_Item.GetItemInfo(w.id)
      if name and link then
        local raw = GetItemStatsFn and GetItemStatsFn(link) or {}
        local lines = Core.tooltipLines(w.id)
        local classes = ns.ForeverItems.classesFrom(lines, tokens, ITEM_CLASSES_ALLOWED)
        local set
        if setID and setID > 0 then
          local setName = C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setID)
          set = { id = setID, name = setName, bonuses = ns.ForeverItems.setBonusesFrom(lines, ITEM_SET_BONUS_GRAY) }
        end
        h.records[w.id] = ns.ForeverItems.record({ name = name, quality = quality, itemLevel = itemLevel,
          minLevel = minLevel, equipLoc = equipLoc }, raw, classes, set)
        found = found + 1
        table.remove(waiting, i)
      elseif w.ticks >= PATIENCE then
        none = none + 1
        table.remove(waiting, i)
      end
    end
    if nextID > to and #waiting == 0 then
      ticker:Cancel()
      Core.harvesting = false
      Core.resetItems()
      Core.changed(true)
      Core.print(("harvest done: %d items, %d IDs with nothing. In use now; /reload to save them."):format(found, none))
    end
  end)
end

-- /prep harvest vendor, with a vendor's window open: records every item it sells and the price,
-- saved to PreppedDB.vendors. SimGear gives no source for vendor gear such as the Undermine Reals
-- items, so without this Prepped never targets them.
function Core.harvestVendor()
  local n = GetMerchantNumItems and GetMerchantNumItems() or 0
  if n == 0 then
    Core.print("harvest vendor: no vendor items to read (open the vendor's window, then type the command)")
    return
  end
  local name = UnitName("npc") or "Vendor"
  local entry = { name = name, zone = GetZoneText and GetZoneText() or nil, items = {} }
  local count = 0
  for i = 1, n do
    local id = GetMerchantItemID(i)
    if id then
      local copper = 0
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
        if ok and type(info) == "table" then copper = info.price or 0 end
      elseif GetMerchantItemInfo then
        copper = select(3, GetMerchantItemInfo(i)) or 0
      end
      local costs = {}
      local nCosts = GetMerchantItemCostInfo and GetMerchantItemCostInfo(i) or 0
      for j = 1, nCosts do
        local _, amount, link, currency = GetMerchantItemCostItem(i, j)
        local costName = currency or (link and C_Item.GetItemInfo(link)) or "?"
        costs[#costs + 1] = { amount = amount or 0, name = costName }
      end
      entry.items[id] = ns.ForeverItems.costText(copper, costs)
      count = count + 1
    end
  end
  ns.db.vendors = ns.db.vendors or {}
  ns.db.vendors[name] = entry
  Core.resetItems()
  Core.changed(true)
  Core.print(("harvest vendor: %d items from %s. In use now; /reload to save them."):format(count, name))
end
