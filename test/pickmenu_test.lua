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
_G.MenuUtil = { CreateContextMenu = function(_, build) entries = {}; build(nil, root) end }

local C = ns.Core
C.view = { spec = "FERAL_CAT" }
C.pickChoices = function() return { { id = 10, share = 1 }, { id = 20, share = 0.93 }, { id = 40, share = 0.8, filtered = "reputation" } }, 10 end
C.pickFor = function() return 30 end -- a pick typed with /prep pick, not in the list
C.setPick = function() end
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

-- With sim rankings each entry shows its difference from Prepped's BiS as the slot panel words it (simText).
root.CreateRadio = function(_, text) return newDesc(text) end
C.pickChoices = function() return { { id = 10, simText = "BiS" }, { id = 20, simText = "≈ BiS" }, { id = 40, simText = "-2%", filtered = "reputation" },
  { id = 50, simText = "~-3%" } }, 10 end
ns.SlotPanelUI.pickMenu(nil, 5)
T.eq("sim: tie entry", entries["Item20 (≈ BiS)"] ~= nil, true)
T.eq("sim: filtered entry", entries["Item40 (-2%, filtered: reputation)"] ~= nil, true)
T.eq("sim: estimated entry", entries["Item50 (~-3%)"] ~= nil, true)

-- The game hasn't loaded Prepped's BiS yet: its entry reads Prepped's own name for it, not "item 10".
_G.C_Item = { GetItemNameByID = function(id) if id ~= 10 then return "Item" .. id end end, RequestLoadItemDataByID = function() end }
C.pickChoices = function() return { { id = 20, share = 0.93 } }, 10, "Ring Ten" end
ns.SlotPanelUI.pickMenu(nil, 5)
T.eq("uncached BiS: Prepped's name", entries["Prepped's BiS (Ring Ten)"] ~= nil, true)

T.done()
