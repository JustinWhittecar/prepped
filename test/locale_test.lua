-- Non-English clients (#74, #75): what Prepped reads from the game is localized, so nothing may hinge on
-- English text. Food is found by Well Fed's spell IDs and its localized name, the "Classes:" and "(N) Set:"
-- lines by the client's own templates (ITEM_CLASSES_ALLOWED, ITEM_SET_BONUS_GRAY), and bag items read
-- their class restriction too. Through tools/smoke.lua's stubs and real SimGear Druid data, plus a stubbed
-- German client.
local T = dofile("test/lib.lua")
local testName = arg and arg[0]

-- Pure: ForeverItems with a client's templates ---------------------------------------------------------
do
  local F = T.load({}, "ForeverItems.lua").ForeverItems
  local TOKENS = { Paladin = "PALADIN", Druide = "DRUID", Krieger = "WARRIOR", Druid = "DRUID" }
  T.eq("template: classes", F.templatePattern("Klassen: %s"), "^Klassen: (.+)$")
  T.eq("template: set bonus", F.templatePattern("(%d) Set: %s"), "^%((%d+)%) Set: (.+)$")
  T.eq("template: positional", F.templatePattern("(%1$d) Set: %2$s"), "^%((%d+)%) Set: (.+)$")
  T.eq("template: no amount", F.templatePattern("Klassen"), nil)
  T.eq("template: not a string", F.templatePattern(nil), nil)

  local c = F.classesFrom({ "Lichtgeschmiedete Brustplatte", "Klassen: Paladin" }, TOKENS, "Klassen: %s")
  T.eq("German Classes line", c and c.PALADIN, true)
  c = F.classesFrom({ "x", "Klassen: Krieger, Paladin" }, TOKENS, "Klassen: %s")
  T.eq("German two classes", c and c.WARRIOR and c.PALADIN, true)
  c = F.classesFrom({ "x", "Classes : Druide" }, TOKENS, "Classes : %s")
  T.eq("French spacing", c and c.DRUID, true)
  c = F.classesFrom({ "x", "Classes: |cffff7c0aDruid|r" }, TOKENS, "Classes: %s")
  T.eq("class names in colour codes", c and c.DRUID, true)
  c = F.classesFrom({ "x", "Classes: Druid" }, TOKENS, "Klassen: %s")
  T.eq("English line still read beside another template", c and c.DRUID, true)
  T.eq("German line, no template: not read", F.classesFrom({ "Klassen: Paladin" }, TOKENS), nil)

  local b = F.setBonusesFrom({ "(2) Set: +200 Rüstung.", "(4) Set: +40 Stärke." }, "(%d) Set: %s")
  T.eq("German set bonuses", b and #b, 2)
  T.eq("German set bonus count", b and b[2].count, 4)
  T.eq("German set bonus text", b and b[1].text, "+200 Rüstung.")
  b = F.setBonusesFrom({ "(3) Ensemble : +10 Agilité." }, "(%d) Ensemble : %s")
  T.eq("French set bonus", b and b[1].count, 3)
  b = F.setBonusesFrom({ "(2) Set: +200 Armor." }, "(%d) Ensemble : %s")
  T.eq("English set line still read", b and b[1].count, 2)
end

-- Through the addon --------------------------------------------------------------------------------------
local realPrint = print
print = function() end
arg = { [0] = "tools/smoke.lua", "Druid", "-" }
local ok, err = pcall(dofile, "tools/smoke.lua")
print = realPrint
assert(ok, err)
local ns = _G.PREPPED_NS
local Core, IT = ns.Core, ns.ItemTooltip
local SPEC = "FERAL_CAT"

-- #74: food on a German client, where Well Fed is "Satt" ---------------------------------------------------
local FOOD = { id = 20452, family = "food" }
local byName, byID = {}, {}
_G.C_Spell = { GetSpellName = function(id) return id == 19705 and "Satt" or nil end }
_G.C_UnitAuras = {
  GetPlayerAuraBySpellID = function(id) return byID[id] and {} or nil end,
  GetAuraDataBySpellName = function(unit, name, filter)
    return unit == "player" and filter == "HELPFUL" and byName[name] and { name = name } or nil
  end,
}
T.eq("no food: not up", Core.buffStatus(FOOD), false)
byName.Satt = true
T.eq("German Well Fed by its own name", Core.buffStatus(FOOD), true)
byName.Satt = nil
byName["Well Fed"] = true -- an English name never shows on this client; it mustn't be what's asked for
T.eq("English name not trusted on a German client", Core.buffStatus(FOOD), false)
byName["Well Fed"] = nil
byID[1248422] = true -- Smoked Desert Dumplings' Well Fed (Forever's Nutritious Food)
T.eq("Well Fed by spell ID, whatever the name", Core.buffStatus(FOOD), true)
byID[1248422] = nil
-- A client without C_Spell.GetSpellName: the classic GetSpellInfo gives the name.
_G.C_Spell = nil
_G.GetSpellInfo = function(id) return id == 19705 and "Bien nourri" or nil end
byName["Bien nourri"] = true
T.eq("French Well Fed through GetSpellInfo", Core.buffStatus(FOOD), true)
byName["Bien nourri"] = nil
_G.GetSpellInfo = nil

-- #75: other classes' items, in a German client ------------------------------------------------------------
_G.ITEM_CLASSES_ALLOWED = "Klassen: %s"
_G.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druide", PALADIN = "Paladin", WARRIOR = "Krieger" }
local restricted = {} -- [id] = the tooltip's class line
_G.C_TooltipInfo = { GetItemByID = function(id)
  return { lines = { { leftText = "item " .. id }, restricted[id] and { leftText = restricted[id] } or nil } }
end }
Core.resetClassTokens()

-- The cat's best head, nothing worn: an upgrade. With PvP rank items in (a new character leaves them out, #72),
-- that's an item only the tooltip can class: Forever's T0.5 head is classed by its records.
ns.cdb.filters.pvp = false
Core.changed(true)
local head
for _, c in ipairs(Core.pickChoices(SPEC, 1, 15)) do
  if not head and not ns.ForeverItemData[c.id] and not c.filtered then head = c.id end
end
local link = "item:" .. head .. "::::::::60"
Core.view.spec = SPEC
Core.changed(true); IT.reset()
T.eq("upgrade arrow for the druid's own item", IT.isUpgrade(link), true)
T.eq("tooltip line for the druid's own item", IT.lineFor(SPEC, head, link, nil, { "item", "Klassen: Druide" }) ~= nil, true)

restricted[head] = "Klassen: Paladin"
Core.changed(true); IT.reset()
T.eq("no bag arrow on a paladin item", IT.isUpgrade(link), false)
T.eq("no tooltip line on a paladin item (German)", IT.lineFor(SPEC, head, link, nil, { "item", "Klassen: Paladin" }), nil)

-- Equip best leaves a paladin item in the bags.
local container = _G.C_Container
_G.C_Container = {
  GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
  GetContainerItemID = function(bag, slot) return bag == 0 and slot == 1 and head or nil end,
  GetContainerItemLink = function(bag, slot) return bag == 0 and slot == 1 and link or nil end,
}
local function equipsHead()
  local best = Core.bestOwned(SPEC)
  for _, m in ipairs(best and best.moves or {}) do if m.link == link then return true end end
  return false
end
T.eq("equip best skips a paladin item", equipsHead(), false)
restricted[head] = nil
Core.changed(true); IT.reset()
T.eq("equip best takes the druid's own", equipsHead(), true)

-- A bag item's class line is read once, not on every refresh (classesSeen); a full refresh reads it again.
local reads, plain = 0, _G.C_TooltipInfo.GetItemByID
_G.C_TooltipInfo.GetItemByID = function(id) if id == head then reads = reads + 1 end return plain(id) end
restricted[head] = "Klassen: Paladin"
Core.changed(true)
T.eq("first class check reads the tooltip", Core.otherClass(head, "DRUID"), true)
Core.otherClass(head, "DRUID"); Core.otherClass(head, "DRUID")
T.eq("later checks don't read it again", reads, 1)
Core.changed(true); Core.otherClass(head, "DRUID")
T.eq("a full refresh reads it again", reads, 2)

_G.C_Container = container
_G.ITEM_CLASSES_ALLOWED, _G.C_TooltipInfo = nil, nil
arg = { [0] = testName }
T.done()
