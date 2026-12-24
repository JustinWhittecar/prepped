-- Upgrade arrows on bag icons (BagArrows.lua) in EllesmereUI's bags, against its overlay API: painters run per
-- slot with (btn, data), draw on btn._textOverlay only, and data is valid during the call only.
local T = dofile("test/lib.lua")

local function widget()
  local w = { shown = false, scripts = {}, textures = {} }
  function w:CreateTexture() local t = widget(); self.textures[#self.textures + 1] = t; return t end
  function w:SetPoint(...) self.point = { ... } end
  function w:SetShown(v) self.shown = v end
  function w:SetScript(k, fn) self.scripts[k] = fn end
  function w:SetTexture() end
  function w:SetSize() end
  function w:RegisterEvent() end
  return w
end

-- Loads BagArrows.lua and logs in. up: links that count as upgrades.
local function login(up)
  local ev
  _G.CreateFrame = function() ev = widget(); return ev end
  local ns = { Core = { listeners = {}, try = function(fn, ...) return fn(...) end },
    ItemTooltip = { isUpgrade = function(link) return up[link] end } }
  T.load(ns, "BagArrows.lua")
  ev.scripts.OnEvent(ev, "PLAYER_LOGIN")
  return function() for _, fn in ipairs(ns.Core.listeners) do fn() end end
end

local function ellesmere()
  local painters = {}
  _G.EUI_Bags = { RegisterItemOverlayIcon = function(name, fn) painters[name] = fn end }
  local data = {} -- one table reused, as Ellesmere's bank does
  return painters, function(btn, link) data.itemLink = link; painters.Prepped(btn, data) end
end
-- The secure button: writing to it or drawing on it is an error.
local function slot()
  local overlay = widget()
  return setmetatable({}, { __index = { _textOverlay = overlay }, __newindex = function() error("wrote to the secure button") end }), overlay
end

local up = { sword = true }
local painters, paint = ellesmere()
local changed = login(up)
T.eq("registers a painter", type(painters.Prepped), "function")

local btn, overlay = slot()
paint(btn, "junk")
T.eq("no upgrade: no texture made", #overlay.textures, 0)
paint(btn, "sword")
T.eq("upgrade: arrow shown", overlay.textures[1].shown, true)
T.eq("bottom right, clear of the item level", overlay.textures[1].point[1], "BOTTOMRIGHT")
paint(btn, nil)
T.eq("emptied slot: arrow hidden", overlay.textures[1].shown, false)
paint(btn, "sword")
T.eq("one arrow per slot", #overlay.textures, 1)

-- Gear or spec changed: arrows follow without waiting for Ellesmere to repaint, each on its own slot's item.
local btn2, overlay2 = slot()
paint(btn2, "axe")
up.sword, up.axe = nil, true
changed()
T.eq("no longer an upgrade", overlay.textures[1].shown, false)
T.eq("now an upgrade", overlay2.textures[1] and overlay2.textures[1].shown, true)

T.eq("no overlay: no error", pcall(paint, {}, "axe"), true)

-- The game's bags still get theirs: Ellesmere's bags can be switched off in its options.
local hooked = 0
_G.hooksecurefunc = function() hooked = hooked + 1 end
_G.ContainerFrameCombinedBags = { UpdateItems = function() end }
ellesmere()
login(up)
T.eq("game's bags hooked beside Ellesmere", hooked, 1)

-- Without Ellesmere, or with one that has no overlay API, login is quiet.
_G.EUI_Bags = nil
T.eq("no Ellesmere", pcall(login, up), true)
_G.EUI_Bags = {}
T.eq("older Ellesmere", pcall(login, up), true)

T.done()
