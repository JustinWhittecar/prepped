-- The slot panel's pick menu (SlotPanelUI.pickMenu): every item entry shows that item's tooltip on hover.
local T = dofile("test/lib.lua")

local ns = { Core = {}, UI = { slotKey = function() return "chest" end } }
T.load(ns, "SlotPanel.lua")
_G.C_Item = { GetItemNameByID = function(id) return "Item" .. id end }
_G.CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end

local entries -- text -> element description
local function newDesc(text)
  local d = { text = text }
  function d:SetTooltip(f) self.tooltip = f end
  entries[text] = d
  return d
end
local root = {
  CreateTitle = function(_, text) return newDesc(text) end,
  CreateRadio = function(_, text) return newDesc(text) end,
  CreateDivider = function() end,
}
-- A submenu: its entries land in the same table.
root.CreateButton = function(_, text) newDesc(text); return root end
_G.MenuUtil = { CreateContextMenu = function(_, build) entries = {}; build(nil, root) end }

local C = ns.Core
C.view = { spec = "FERAL_CAT" }
C.pickChoices = function() return { { id = 10, share = 1 }, { id = 20, share = 0.93 }, { id = 40, share = 0.8, filtered = "reputation" } }, 10 end
C.pickFor = function() return 30 end -- a pick typed with /prep pick, not in the list
C.setPick = function() end
C.enchantChoices = function() return nil, "no enchants for that slot" end
T.load(ns, "SlotPanelUI.lua")

ns.SlotPanelUI.pickMenu(nil, 5)

local function shown(text)
  local d = entries[text]
  if not (d and d.tooltip) then return nil end
  local tip = {}
  function tip:SetItemByID(id) self.id = id end
  d.tooltip(tip, d)
  return tip.id
end
T.eq("BiS entry: its item's tooltip", shown("Prepped's BiS (Item10)"), 10)
T.eq("listed item: its tooltip", shown("Item20 (93%)"), 20)
T.eq("filtered item: listed with its filter", shown("Item40 (80%, filtered: reputation)"), 40)
T.eq("typed pick: its tooltip", shown("Item30 (typed)"), 30)
T.eq("title has no tooltip", entries["Others: /prep pick chest <item link>"].tooltip, nil)

-- An older menu without SetTooltip still builds.
root.CreateRadio = function(_, text) entries[text] = { text = text }; return entries[text] end
ns.SlotPanelUI.pickMenu(nil, 5)
T.eq("no SetTooltip: menu still builds", entries["Item20 (93%)"] ~= nil, true)

-- With sim rankings each entry shows its share of Prepped's BiS as the slot panel words it (simText).
root.CreateRadio = function(_, text) return newDesc(text) end
C.pickChoices = function() return { { id = 10, simText = "BiS" }, { id = 20, simText = "≈ BiS" }, { id = 40, simText = "80%", filtered = "reputation" },
  { id = 50, simText = "~75%" } }, 10 end
ns.SlotPanelUI.pickMenu(nil, 5)
T.eq("sim: tie entry", entries["Item20 (≈ BiS)"] ~= nil, true)
T.eq("sim: filtered entry", entries["Item40 (80%, filtered: reputation)"] ~= nil, true)
T.eq("sim: estimated entry", entries["Item50 (~75%)"] ~= nil, true)

-- The game hasn't loaded Prepped's BiS yet: its entry reads Prepped's own name for it, not "item 10".
_G.C_Item = { GetItemNameByID = function(id) if id ~= 10 then return "Item" .. id end end, RequestLoadItemDataByID = function() end }
C.pickChoices = function() return { { id = 20, share = 0.93 } }, 10, "Ring Ten" end
ns.SlotPanelUI.pickMenu(nil, 5)
T.eq("uncached BiS: Prepped's name", entries["Prepped's BiS (Ring Ten)"] ~= nil, true)
T.eq("no enchants for the slot: no submenu", entries["Enchant"], nil)

-- The slot's enchants (#215): a submenu here, and a menu of its own from a tracker line.
local set = {}
root.CreateRadio = function(_, text, isSelected, choose)
  local d = newDesc(text)
  d.on, d.choose = isSelected, choose
  return d
end
C.setEnchantPick = function(spec, inv, id) set = { spec, inv, id } end
C.enchantChoices = function(_, inv)
  return { auto = "Recovery", current = 1900, list = { { id = 8721, name = "Recovery", simText = "≈ 0%" }, { id = 1900, name = "Crusader", simText = "≈ 0%" },
    { id = 2, name = "Superior Agility", share = 1.2, filtered = "nexus" }, { id = 3, name = "Fishing" } } }
end
for _, open in ipairs({ "pickMenu", "enchantMenu" }) do
  ns.SlotPanelUI[open](nil, 16)
  T.eq(open .. ": submenu only in the slot's menu", entries["Enchant"] ~= nil, open == "pickMenu")
  T.eq(open .. ": title", entries["Main hand enchant: your pick"] ~= nil, true)
  T.eq(open .. ": reset entry, not selected", entries["Prepped's pick (Recovery)"].on(), false)
  T.eq(open .. ": your pick selected", entries["Crusader (≈ 0%)"].on(), true)
  T.eq(open .. ": filtered", entries["Superior Agility (120%, filtered: nexus)"] ~= nil, true)
  T.eq(open .. ": unscored", entries["Fishing"] ~= nil, true)
  entries["Fishing"].choose()
  T.eq(open .. ": choose", set[1] .. set[2] .. set[3], "FERAL_CAT163")
  entries["Prepped's pick (Recovery)"].choose()
  T.eq(open .. ": reset", set[3], nil)
end
_G.MenuUtil = nil
local said
C.print = function(s) said = s end
ns.UI.slotKey = function() return "mainhand" end
ns.SlotPanelUI.enchantMenu(nil, 16)
T.eq("no menus: the slash form", said, "no menu on this client: use /prep pick mainhand enchant <name>|auto")

T.done()
