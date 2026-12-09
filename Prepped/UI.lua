-- UI: the tracker, the buff bar, the options window, /prep and the addon compartment button.
-- Draws whatever Core.compute and the pure modules return; no scoring here.
local ADDON, ns = ...
local UI = {}
ns.UI = UI
local Core = ns.Core

local FONT = "Fonts\\FRIZQT__.TTF"
local function text(parent, size, r, g, b)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(FONT, size or 12, "")
  fs:SetTextColor(r or 1, g or 1, b or 1)
  fs:SetJustifyH("LEFT")
  return fs
end

local function backdrop(f)
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  f:SetBackdropColor(0.05, 0.05, 0.07, 0.75)
  f:SetBackdropBorderColor(0.3, 0.3, 0.35, 0.9)
end

local function savePos(frame, key)
  local a, _, b, x, y = frame:GetPoint()
  ns.db[key] = { a, b, x, y }
end

local function placeAt(frame, key, default)
  frame:ClearAllPoints()
  local p = ns.db[key]
  if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint(unpack(default)) end
end

-- Tracker -------------------------------------------------------------------------------------------
local TRACKER_DEFAULT = { "RIGHT", UIParent, "RIGHT", -260, 120 }
local WIDTH, LINE = 300, 16
local COLORS = { blocker = { 1, 0.45, 0.45 }, more = { 0.7, 0.7, 0.7 }, consumable = { 1, 0.82, 0 }, gear = { 1, 1, 1 },
  choose = { 0.35, 0.8, 1 } }

local tracker
local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end

local function headerTooltip(self)
  local v = Core.view
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("Prepped")
  local r = v and v.readiness
  if r and r.pct then
    GameTooltip:AddLine("Readiness " .. pct(r.pct) .. " for " .. (ns.Spec.NAME[v.spec] or v.spec or "?"), 1, 1, 1)
    for _, part in ipairs({ { "gear", "Gear" }, { "enchants", "Enchants" }, { "consumables", "Consumables" } }) do
      local share = r[part[1]]
      GameTooltip:AddDoubleLine(part[2], share and pct(share) or "not scored", 0.8, 0.8, 0.8, 1, 1, 1)
    end
    if r.next then GameTooltip:AddLine("Biggest next step: " .. r.next.label, 0.4, 1, 0.4, true) end
  end
  -- The data status, in the slot panel badge's words (the badge itself is left out of the header in a raid).
  local badge = v and v.state and v.state.badge
  if badge then
    local bad = badge == "No gear data" or badge == "No weights for this spec" or badge:find("^Error") ~= nil
    local c = bad and { 1, 0.4, 0.4 } or { 0.6, 0.6, 0.6 }
    GameTooltip:AddLine(ns.SlotPanel.badgeHelp(badge, v.state.dataNote), c[1], c[2], c[3], true)
  end
  GameTooltip:AddLine("Click: expand or collapse · Drag: move", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function buildTracker()
  tracker = CreateFrame("Frame", "PreppedTracker", UIParent, "BackdropTemplate")
  backdrop(tracker)
  tracker:SetSize(WIDTH, 28)
  tracker:SetMovable(true)
  tracker:SetClampedToScreen(true)
  placeAt(tracker, "trackerPos", TRACKER_DEFAULT)

  local head = CreateFrame("Button", nil, tracker)
  head:SetPoint("TOPLEFT", 6, -4)
  head:SetPoint("TOPRIGHT", -26, -4)
  head:SetHeight(20)
  head:RegisterForDrag("LeftButton")
  head:SetScript("OnDragStart", function() if not ns.db.locked then tracker:StartMoving() end end)
  head:SetScript("OnDragStop", function() tracker:StopMovingOrSizing(); savePos(tracker, "trackerPos") end)
  local function toggleList()
    ns.cdb.collapsed = not ns.cdb.collapsed
    UI.refreshTracker(Core.view)
  end
  head:SetScript("OnClick", toggleList)
  head:SetScript("OnEnter", headerTooltip)
  head:SetScript("OnLeave", GameTooltip_Hide)
  -- [+] / [-] at the header's left (#96), the game's own art: says the title opens the to-do list, and does
  -- what clicking the title does.
  local toggle = CreateFrame("Button", nil, head)
  toggle:SetSize(14, 14)
  toggle:SetPoint("LEFT", 0, 0)
  toggle:SetScript("OnClick", toggleList)
  toggle:SetScript("OnEnter", function() headerTooltip(head) end)
  toggle:SetScript("OnLeave", GameTooltip_Hide)
  tracker.toggle = toggle
  tracker.title = text(head, 13, 1, 0.82, 0)
  tracker.title:SetPoint("LEFT", 18, 0)
  tracker.title:SetPoint("RIGHT", 0, 0)
  tracker.title:SetWordWrap(false) -- one line: a header too long for the width ends in "..."

  local gear = CreateFrame("Button", nil, tracker)
  gear:SetSize(16, 16)
  gear:SetPoint("TOPRIGHT", -6, -6)
  gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  gear:SetScript("OnClick", function() UI.toggleOptions() end)
  gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Prepped options"); GameTooltip:Show()
  end)
  gear:SetScript("OnLeave", GameTooltip_Hide)

  tracker.lines, tracker.buttons = {}, {}
end

local function line(i)
  local l = tracker.lines[i]
  if not l then
    l = text(tracker, 12)
    l:SetWidth(WIDTH - 16)
    l:SetWordWrap(true) -- a long blocker line wraps instead of being cut off
    -- A hover area over the line: a line about an item shows that item's tooltip.
    local hit = CreateFrame("Frame", nil, tracker)
    hit:SetAllPoints(l)
    hit:SetScript("OnEnter", function(self)
      if not self.itemID then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetItemByID(self.itemID)
      GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", GameTooltip_Hide)
    -- Clicks and drags still reach the tracker underneath, so it moves from any line.
    if hit.SetPropagateMouseClicks then hit:SetPropagateMouseClicks(true) end
    l.hit = hit
    tracker.lines[i] = l
  end
  return l
end

local function choiceButton(i)
  local b = tracker.buttons[i]
  if not b then
    b = CreateFrame("Button", nil, tracker, "UIPanelButtonTemplate")
    b:SetHeight(18)
    b:SetScript("OnClick", function(self) Core.setSpec(self.spec) end)
    tracker.buttons[i] = b
  end
  return b
end

function UI.refreshTracker(view)
  if not tracker then return end
  if not ns.db.showTracker or not view then tracker:Hide(); return end
  tracker:SetScale(ns.db.scale or 1)
  -- Collapsing redraws without a recompute, so read the live setting, not the view's copy.
  view.state.collapsed = ns.cdb.collapsed
  local t = ns.Tracker.lines(view.state)
  tracker.title:SetText(t.header)
  -- Below 60 there's no list to open, so no [+].
  local art = ns.cdb.collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up"
  tracker.toggle:SetNormalTexture(art)
  tracker.toggle:SetShown((view.state.level or 0) >= 60)
  tracker.title:SetPoint("LEFT", tracker.toggle:IsShown() and 18 or 0, 0)
  for _, l in ipairs(tracker.lines) do l:Hide(); l.hit:Hide() end
  for _, b in ipairs(tracker.buttons) do b:Hide() end
  local y, bi = -26, 0
  for i, l in ipairs(t.lines) do
    local fs = line(i)
    local c = COLORS[l.kind] or COLORS.gear
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetText(l.text)
    fs.hit.itemID = l.itemID
    fs.hit:EnableMouse(l.itemID ~= nil) -- only item lines catch the mouse
    fs.hit:Show()
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", 8, y)
    fs:Show()
    y = y - math.max(LINE, (fs:GetStringHeight() or 0) + 3)
    if l.buttons then
      -- "Choose spec:" buttons on their own row under the text, every class alike (#87).
      local x = 8
      for _, choice in ipairs(l.buttons) do
        bi = bi + 1
        local b = choiceButton(bi)
        b.spec = choice.spec
        b:SetText(choice.label)
        b:SetWidth(math.max(44, b:GetFontString():GetStringWidth() + 16))
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, y + 2)
        b:Show()
        x = x + b:GetWidth() + 4
      end
      y = y - 20 -- the button row: 18 high, then a gap
    end
  end
  tracker:SetHeight(-y + 6)
  tracker:Show()
end

-- Buff bar: one secure button per missing buff, hidden in combat ---------------------------------------
local BUFF_DEFAULT = { "CENTER", UIParent, "CENTER", 0, 200 }
local SIZE, GAP = 40, 6
local holder, grip
local buffButtons = {}

local function buffButton(i)
  if buffButtons[i] then return buffButtons[i] end
  local b = CreateFrame("Button", "PreppedBuff" .. i, holder, "SecureActionButtonTemplate")
  b:SetSize(SIZE, SIZE)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", "item")
  b:SetAttribute("unit", "player") -- scrolls buff your target otherwise
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.count = text(b, 12)
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetItemByID(self.id)
    if self.empty then GameTooltip:AddLine("(none in your bags)", 1, 0.4, 0.4) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  buffButtons[i] = b
  return b
end

function UI.refreshBuffs(view)
  if not holder then return end
  if InCombatLockdown() then return end -- redrawn on PLAYER_REGEN_ENABLED
  local list = {}
  if view and view.buffSlots and not UnitIsDeadOrGhost("player") then
    local stock = {}
    for _, s in ipairs(view.buffSlots) do if s.item then stock[s.item.id] = C_Item.GetItemCount(s.item.id) or 0 end end
    list = ns.Buffs.missing({ mode = ns.db.buffBar, instance = view.instance, slots = view.buffSlots, stock = stock, inCombat = false })
  end
  for _, b in ipairs(buffButtons) do b:Hide() end
  if #list == 0 then holder:Hide(); return end
  for i, m in ipairs(list) do
    local b = buffButton(i)
    b.id, b.empty = m.item.id, m.bags == 0
    b:SetAttribute("item", (not b.empty) and ("item:" .. m.item.id) or nil)
    b.icon:SetTexture(C_Item.GetItemIconByID(m.item.id))
    b.icon:SetDesaturated(b.empty)
    b.count:SetText(b.empty and "(none)" or m.bags)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) * (SIZE + GAP), 0)
    b:Show()
  end
  holder:SetWidth(#list * (SIZE + GAP) - GAP)
  grip.label:SetText("Prepped: buffs missing")
  holder:Show()
end

local function buildBuffBar()
  -- Never on screen in combat: a secure state driver works under combat lockdown.
  local gate = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
  gate:SetAllPoints(UIParent)
  RegisterStateDriver(gate, "visibility", "[combat] hide; show")
  holder = CreateFrame("Frame", "PreppedBuffs", gate)
  holder:SetSize(SIZE, SIZE)
  holder:SetMovable(true)
  holder:SetClampedToScreen(true)
  placeAt(holder, "buffPos", BUFF_DEFAULT)
  holder:Hide()
  grip = CreateFrame("Frame", nil, holder)
  grip:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, 2)
  grip:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", 0, 2)
  grip:SetHeight(14)
  grip.label = text(grip, 12, 1, 0.82, 0)
  grip.label:SetPoint("BOTTOM")
  grip:EnableMouse(true)
  grip:RegisterForDrag("LeftButton")
  grip:SetScript("OnDragStart", function() if not InCombatLockdown() and not ns.db.locked then holder:StartMoving() end end)
  grip:SetScript("OnDragStop", function() holder:StopMovingOrSizing(); savePos(holder, "buffPos") end)
end

-- Options window (its own frame: a page in the game's Settings tainted SimGear's action bars) ----------------
local options

local function cycle(list, current)
  for i, v in ipairs(list) do if v == current then return list[i % #list + 1] end end
  return list[1]
end

local function check(parent, label, get, set, y)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetPoint("TOPLEFT", 16, y)
  c:SetSize(24, 24)
  local fs = text(c, 12)
  fs:SetPoint("LEFT", c, "RIGHT", 4, 0)
  fs:SetText(label)
  c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  c.refresh = function() c:SetChecked(get()) end
  return c
end

local function button(parent, label, onClick, x, y, w)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 120, 22)
  b:SetPoint("TOPLEFT", x, y)
  b:SetText(label)
  b:SetScript("OnClick", onClick)
  return b
end

local function heading(parent, label, y)
  local fs = text(parent, 13, 1, 0.82, 0)
  fs:SetPoint("TOPLEFT", 12, y)
  fs:SetText(label)
  return fs
end

-- Stat weights ---------------------------------------------------------------------------------------
-- The scored profile's SimGear weights, its choice now, and Custom's weights (AP units), or nil
-- without data. key: where the profile's Custom weights are stored.
local function weightState()
  local spec = Core.spec()
  local set = spec and Core.weightSetFor(spec)
  local simgear = set and set.raw and set.raw.weights
  if not simgear then return nil end
  local choice = Core.weightChoice(spec)
  local key = Core.pickKey(spec)
  local custom = ns.Weights.resolve("custom", spec, ns.WeightPresets, { [spec] = ns.cdb.customWeights[key] }, simgear).weights
  return { spec = spec, key = key, simgear = simgear, choice = choice, custom = custom }
end

-- The Custom weights panel, beside the options window while Custom is chosen: one box per stat
-- SimGear weighs, in attack power units. Enter or leaving a box saves it.
local ROW = 24
function UI.weightsPanel(parent)
  local panel = CreateFrame("Frame", "PreppedWeights", parent, "BackdropTemplate")
  backdrop(panel)
  panel:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
  panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 4, 0)
  panel:SetWidth(260)
  panel:Hide()
  local title = text(panel, 14, 0.2, 0.8, 1)
  title:SetPoint("TOPLEFT", 12, -10)
  local note = text(panel, 11, 0.65, 0.65, 0.65)
  note:SetPoint("TOPLEFT", 12, -30)
  note:SetWidth(236)
  note:SetWordWrap(true)
  note:SetText("Value of one point of each stat, with attack power (or spell power) = 1. Press Enter to save.")
  panel.rows = {}
  panel.buttons = {}
  local cancelled -- the box Escape left, so leaving it doesn't save

  local function save(stat, box)
    local st = weightState()
    if not st then return end
    local new = ns.Weights.withValue(st.custom, stat, box:GetText())
    if not new then
      Core.print("weights: type a number, 0 or more")
      box:SetText(string.format("%g", st.custom[stat] or 0))
      return
    end
    ns.cdb.customWeights[st.key] = new
    Core.settingsChanged()
  end

  local function row(i)
    local r = panel.rows[i]
    if r then return r end
    r = {}
    r.label = text(panel, 12)
    r.label:SetPoint("TOPLEFT", 14, -62 - (i - 1) * ROW)
    r.box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    r.box:SetSize(70, 20)
    r.box:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -14, -58 - (i - 1) * ROW)
    r.box:SetAutoFocus(false)
    r.box:SetMaxLetters(8)
    r.box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    r.box:SetScript("OnEscapePressed", function(self) cancelled = self; self:ClearFocus() end)
    r.box:SetScript("OnEditFocusLost", function(self)
      if cancelled == self then cancelled = nil; panel.refresh(); return end
      if self.stat then save(self.stat, self) end
    end)
    panel.rows[i] = r
    return r
  end

  local function startFrom(i, label, weightsFn)
    local b = panel.buttons[i]
    if not b then
      b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
      b:SetSize(232, 22)
      panel.buttons[i] = b
    end
    b:SetText(label)
    b:SetScript("OnClick", function()
      local st = weightState()
      if not st then return end
      ns.cdb.customWeights[st.key] = weightsFn(st)
      Core.settingsChanged()
    end)
    b:Show()
    return b
  end

  panel.refresh = function()
    local st = weightState()
    if not (st and st.choice == "custom") then panel:Hide(); return end
    title:SetText("Custom weights · " .. (ns.Spec.NAME[st.spec] or st.spec))
    local rows = ns.Weights.rows(st.simgear, st.custom)
    for i, r in ipairs(rows) do
      local w = row(i)
      w.label:SetText(r.label)
      w.label:Show()
      w.box.stat = r.stat
      if not w.box:HasFocus() then w.box:SetText(string.format("%g", math.floor(r.value * 100 + 0.5) / 100)) end
      w.box:Show()
    end
    for i = #rows + 1, #panel.rows do panel.rows[i].label:Hide(); panel.rows[i].box:Hide(); panel.rows[i].box.stat = nil end
    local by = -62 - #rows * ROW - 8
    local n = 1
    startFrom(n, "Start from " .. ns.Weights.SIMGEAR, function(s) return ns.Weights.inAP(s.simgear) end)
      :SetPoint("TOPLEFT", 14, by)
    for _, p in ipairs(ns.WeightPresets[st.spec] or {}) do
      n = n + 1
      local copy = p.weights
      startFrom(n, "Start from " .. p.name, function()
        local t = {}
        for k, v in pairs(copy) do t[k] = v end
        return t
      end):SetPoint("TOPLEFT", 14, by - (n - 1) * 26)
    end
    for i = n + 1, #panel.buttons do panel.buttons[i]:Hide() end
    panel:SetHeight(-by + n * 26 + 8)
    panel:Show()
  end
  return panel
end

-- Setups table ----------------------------------------------------------------------------------------
-- A choice control: the game's dropdown (WowStyle1DropdownTemplate) where this client has it, else a
-- button that cycles through the entries. :set(entries, current, onPick); entries are { value, label }.
local function choiceMenu(parent, w)
  local ok, d = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
  if ok and d and d.SetupMenu then
    d:SetWidth(w)
    function d:set(entries, current, onPick)
      self:SetupMenu(function(_, root)
        for _, e in ipairs(entries) do
          root:CreateRadio(e.label, function(v) return v == current end, function(v) onPick(v) end, e.value)
        end
      end)
    end
    return d
  end
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  function b:set(entries, current, onPick)
    local values = {}
    for i, e in ipairs(entries) do
      values[i] = e.value
      if e.value == current then self:SetText(e.label) end
    end
    self:SetScript("OnClick", function() onPick(cycle(values, current)) end)
  end
  return b
end

local function weightEntries(spec)
  local out = {}
  for _, c in ipairs(spec and ns.Weights.choices(spec, ns.WeightPresets, Core.simmed(spec)) or {}) do out[#out + 1] = { value = c.id, label = c.name } end
  return out
end

local function specEntries()
  local out = {}
  for _, s in ipairs(ns.Spec.specsOf(select(2, UnitClass("player")))) do out[#out + 1] = { value = s, label = ns.Spec.NAME[s] or s } end
  return out
end

local SETUP_ROW, SETUP_MAX = 26, 10 -- the game allows 10 equipment sets

StaticPopupDialogs["PREPPED_REMOVE_SETUP"] = {
  text = "Remove the setup for %s?\n\nIts slot picks, consumable picks and Custom weights go with it. The equipment set stays.",
  button1 = YES or "Yes", button2 = NO or "No",
  OnAccept = function(_, name) Core.removeSetup(name) end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- The Character section: one row per setup (equipment set, spec, weights), the worn one marked, then
-- a row for any other gear (the talent group's spec, chosen or detected, and its weights), then Add.
-- Sets parent.setupHeight to the height it takes.
function UI.setupTable(parent, top)
  local t = { rows = {} }
  local cols = { name = 18, spec = 118, weights = 236, aoe = 354, del = 384 }
  local head = {}
  for k, label in pairs({ name = "Gear set", spec = "Spec", weights = "Stat weights", aoe = "AoE" }) do
    head[k] = text(parent, 11, 0.6, 0.6, 0.6)
    head[k]:SetPoint("TOPLEFT", cols[k] + ((k == "name" or k == "aoe") and 0 or 4), top)
    head[k]:SetText(label)
  end
  local function row(i)
    local r = t.rows[i]
    if r then return r end
    r = {}
    r.name = text(parent, 12)
    r.name:SetWidth(98)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.spec = choiceMenu(parent, 114)
    r.weights = choiceMenu(parent, 116)
    -- AoE: area damage (Seeping Willow, Chained Essence of Eranikus) counts on a pack, not one target. For a
    -- simmed healer (r.switch "tank") the same box is the healing-demand profile: ticked, the tank healer's.
    r.aoe = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    r.aoe:SetSize(24, 24)
    r.aoe:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if r.switch == "tank" then
        GameTooltip:SetText("Tank healer")
        GameTooltip:AddLine("Rank gear for healing the tank (the damage the tank takes in UBRS boss kills) instead of "
          .. "the rest of the group. Holy starts on the group, Discipline on the tank.", 1, 1, 1, true)
      else
        GameTooltip:SetText("AoE pulls")
        GameTooltip:AddLine("Count area damage (Seeping Willow, Chained Essence of Eranikus) on a pack of "
          .. ns.AREA_TARGETS .. " enemies instead of your target alone.", 1, 1, 1, true)
      end
      GameTooltip:Show()
    end)
    r.aoe:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.del = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    r.del:SetSize(22, 22)
    r.del:SetText("x")
    r.place = function(y)
      r.name:SetPoint("TOPLEFT", cols.name, y - 5)
      r.spec:SetPoint("TOPLEFT", cols.spec, y)
      r.weights:SetPoint("TOPLEFT", cols.weights, y)
      r.aoe:SetPoint("TOPLEFT", cols.aoe, y + 1)
      r.del:SetPoint("TOPLEFT", cols.del, y)
    end
    t.rows[i] = r
    return r
  end
  local addBtn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  addBtn:SetSize(200, 22)
  addBtn:SetText("Add setup from equipment set")
  local note = text(parent, 11, 0.6, 0.6, 0.6)
  note:SetWidth(380)
  note:SetJustifyH("LEFT")
  note:SetWordWrap(true)

  local function unusedSets()
    local names = {}
    for _, e in ipairs(Core.equipmentSets()) do names[#names + 1] = e.name end
    return ns.Setups.unused(names, ns.cdb.setups)
  end
  local function addSet(name)
    local spec = Core.groupSpec()
    if not spec then Core.print("choose a spec for this talent group first"); return end
    Core.addSetup(name, spec)
  end
  addBtn:SetScript("OnClick", function(self)
    local names = unusedSets()
    if #names == 0 then return end
    if not (MenuUtil and MenuUtil.CreateContextMenu) then addSet(names[1]); return end
    MenuUtil.CreateContextMenu(self, function(_, root)
      root:CreateTitle("Score this equipment set as its own setup")
      for _, n in ipairs(names) do root:CreateButton(n, function() addSet(n) end) end
    end)
  end)

  t.refresh = function()
    local setups = ns.cdb.setups
    local active = Core.activeSetup()
    local worn = {}
    for _, e in ipairs(Core.equipmentSets()) do worn[e.name:lower()] = true end
    local y = top - 16
    local n = 0
    local healers = 0 -- rows whose box is the tank healer switch, for the column's header
    for i = 1, math.min(#setups, SETUP_MAX) do
      local st = setups[i]
      local r = row(i)
      n = i
      r.place(y)
      local isActive = active and active.id == st.id
      local exists = worn[st.name:lower()]
      r.name:SetText((isActive and "|cff33ccff> " or "") .. st.name .. (isActive and "|r" or "")
        .. (exists and "" or " |cff999999(no set)|r"))
      r.spec:set(specEntries(), st.spec, function(v) Core.setSetupSpec(st, v) end)
      r.weights:set(weightEntries(st.spec), st.weights, function(v) st.weights = v; Core.settingsChanged() end)
      r.del:SetScript("OnClick", function() StaticPopup_Show("PREPPED_REMOVE_SETUP", st.name, nil, st.name) end)
      r.del:Show()
      r.switch = Core.setupSwitch(st.spec)
      if r.switch == "tank" then
        healers = healers + 1
        r.aoe:SetChecked(ns.Sim.healerProfile(st.spec, st.healProfile) == "tank")
        r.aoe:SetScript("OnClick", function(self) st.healProfile = self:GetChecked() and "tank" or "group"; Core.settingsChanged() end)
      else
        r.aoe:SetChecked(st.aoe == true)
        r.aoe:SetScript("OnClick", function(self) st.aoe = self:GetChecked() and true or nil; Core.settingsChanged() end)
      end
      r.aoe:Show()
      r.name:Show(); r.spec:Show(); r.weights:Show()
      y = y - SETUP_ROW
    end
    head.aoe:SetText(healers == 0 and "AoE" or healers == n and "Tank" or "AoE/Tank")
    -- The row for any other gear: the talent group's spec (chosen, or "detect") and its weights.
    local r = row(n + 1)
    r.place(y)
    local group = Core.talentGroup()
    r.name:SetText((not active and "|cff33ccff> " or "") .. (#setups > 0 and "Other gear" or "Group " .. group)
      .. (not active and "|r" or ""))
    local auto, unsure = Core.detectedSpec()
    local said = unsure and "talents can't tell" or (ns.Spec.NAME[auto] or auto or "unclear")
    local specs = { { value = false, label = "Detect (" .. said .. ")" } }
    for _, e in ipairs(specEntries()) do specs[#specs + 1] = e end
    r.spec:set(specs, ns.cdb.groupSpec[group] or false, function(v)
      ns.cdb.groupSpec[group] = v or nil
      Core.settingsChanged()
    end)
    local gspec = Core.groupSpec()
    r.weights:set(weightEntries(gspec), gspec and (ns.cdb.weights[gspec] or "simgear"), function(v)
      if gspec then ns.cdb.weights[gspec] = v ~= "simgear" and v or nil; Core.settingsChanged() end
    end)
    r.del:Hide()
    r.aoe:Hide()
    r.name:Show(); r.spec:Show(); r.weights:Show()
    y = y - SETUP_ROW
    for i = n + 2, #t.rows do
      local x = t.rows[i]
      x.name:Hide(); x.spec:Hide(); x.weights:Hide(); x.del:Hide(); x.aoe:Hide()
    end
    -- Add, or why not.
    local free = unusedSets()
    addBtn:ClearAllPoints()
    addBtn:SetPoint("TOPLEFT", cols.name - 2, y - 2)
    addBtn:SetShown(#free > 0 and #setups < SETUP_MAX)
    note:ClearAllPoints()
    local noteY = #free > 0 and y - 30 or y - 4
    if #free > 0 then
      note:SetPoint("TOPLEFT", cols.name, noteY)
      note:SetText("A setup scores its own spec and weights while its set is worn, with its own picks. "
        .. "> marks what's scored now. Item tooltips show the others too.")
    else
      note:SetPoint("TOPLEFT", cols.name, noteY)
      note:SetText(#setups == 0 and "Save equipment sets in the character pane to score each as its own setup (cat, bear, threat...)."
        or "> marks what's scored now. Item tooltips show the other setups too.")
    end
    local h = top - noteY + math.ceil(note:GetStringHeight() or 12) + 8
    parent.setupHeight = h
  end
  parent.setupHeight = 120
  return t
end

-- Restore defaults: every setting in the options window back to how a new character starts. Your
-- per-slot picks (slot panel) and Custom weight values are kept; positions have their own button.
-- Only a new key: assigning the StaticPopupDialogs global itself, even to its own value, taints it and
-- the game then blocks Blizzard actions in Prepped's name.
StaticPopupDialogs["PREPPED_RESTORE_DEFAULTS"] = {
  text = "Restore Prepped's options to their defaults?\n\nYour slot picks and Custom weight values are kept.",
  button1 = YES or "Yes", button2 = NO or "No",
  OnAccept = function() Core.restoreDefaults() end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function buildOptions()
  options = CreateFrame("Frame", "PreppedOptions", UIParent, "BackdropTemplate")
  backdrop(options)
  options:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
  options:SetSize(420, 914)
  options:SetPoint("CENTER")
  options:SetFrameStrata("DIALOG")
  options:SetMovable(true)
  options:EnableMouse(true)
  options:RegisterForDrag("LeftButton")
  options:SetScript("OnDragStart", options.StartMoving)
  options:SetScript("OnDragStop", options.StopMovingOrSizing)
  options:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "PreppedOptions") -- Escape closes it
  local close = CreateFrame("Button", nil, options, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  -- Header: the addon's icon and name, the version beside it (none in a source checkout, where the
  -- toc still says @project-version@), and a rule under it.
  local icon = options:CreateTexture(nil, "ARTWORK")
  icon:SetSize(24, 24)
  icon:SetPoint("TOPLEFT", 12, -12)
  icon:SetTexture("Interface\\Icons\\INV_Potion_93")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local title = text(options, 16, 0.2, 0.8, 1)
  title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
  title:SetText("Prepped")
  local version = C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""
  local ver = text(options, 11, 0.55, 0.55, 0.55)
  ver:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 1)
  ver:SetText(version:find("^@") and "dev build" or version)
  local rule = options:CreateTexture(nil, "ARTWORK")
  rule:SetColorTexture(1, 1, 1, 0.12)
  rule:SetHeight(1)
  rule:SetPoint("TOPLEFT", 12, -44)
  rule:SetPoint("TOPRIGHT", -12, -44)

  local widgets = {}
  local function add(w) widgets[#widgets + 1] = w; return w end
  local y = -54

  heading(options, "Character", y); y = y - 22
  add(UI.setupTable(options, y))
  add(UI.weightsPanel(options)) -- refreshed with the window: shown only while Custom is chosen
  -- Everything under the table sits in `lower`, which moves with the table's height.
  local lower = CreateFrame("Frame", nil, options)
  lower:SetSize(420, 1)
  local charTop = y
  add({ refresh = function()
    lower:ClearAllPoints()
    lower:SetPoint("TOPLEFT", options, "TOPLEFT", 0, charTop - options.setupHeight)
  end })
  y = 0 -- lower's own coordinates from here

  heading(lower, "Obtainable (BiS leaves these out)", y); y = y - 22
  for _, f in ipairs({ { "reputation", "Exclude reputation items" }, { "profession", "Exclude profession bind-on-pickup items" },
    { "pvp", "Exclude PvP rank items" }, { "darkmoon", "Exclude Darkmoon Faire items" },
    { "juju", "Exclude Winterspring Jujus (consumables)" }, { "nexus", "Exclude Nexus Crystal enchants" } }) do
    add(check(lower, f[2], function() return ns.cdb.filters[f[1]] == true end,
      function(on) ns.cdb.filters[f[1]] = on == true; Core.settingsChanged() end, y))
    y = y - 24
  end

  -- Consumables: a switch, and under it (shown only while it is on) the raid night length and the
  -- picks. Everything after the section sits in `rest`, which moves up when the body hides.
  heading(lower, "Consumables", y); y = y - 22
  add(check(lower, "Count consumables (score, to-dos, raid buff bar)", function() return Core.consumablesOn() end,
    function(on) ns.cdb.trackConsumables = on; Core.settingsChanged() end, y))
  y = y - 28
  local consTop = y
  local consBody = CreateFrame("Frame", nil, lower)
  consBody:SetPoint("TOPLEFT", 0, consTop)
  consBody:SetSize(420, 1)
  local rest = CreateFrame("Frame", nil, lower)
  rest:SetSize(420, 1)
  y = 0 -- consBody's own coordinates from here
  local hoursLabel = text(consBody, 12)
  hoursLabel:SetPoint("TOPLEFT", 18, y - 4)
  hoursLabel:SetText("Raid night length (hours):")
  local hours = CreateFrame("EditBox", nil, consBody, "InputBoxTemplate")
  hours:SetSize(50, 20)
  hours:SetPoint("LEFT", hoursLabel, "RIGHT", 10, 0)
  hours:SetAutoFocus(false)
  hours:SetMaxLetters(4)
  local function applyHours(self)
    local n = tonumber((self:GetText() or ""):gsub(",", "."))
    if n and n >= 0.5 and n <= 12 then
      ns.cdb.raidHours = n
      Core.changed()
    end
    self:SetText(ns.cdb.raidHours) -- a bad entry goes back to the saved value
    self:ClearFocus()
  end
  hours:SetScript("OnEnterPressed", applyHours)
  hours:SetScript("OnEditFocusLost", applyHours)
  hours:SetScript("OnEscapePressed", function(self) self:SetText(ns.cdb.raidHours); self:ClearFocus() end)
  add({ refresh = function() if not hours:HasFocus() then hours:SetText(ns.cdb.raidHours) end end })
  y = y - 24
  local progNote = text(consBody, 11, 0.6, 0.6, 0.6)
  progNote:SetPoint("TOPLEFT", 18, y)
  progNote:SetText(string.format("Counts assume prog: a pull every %d min, rebuffing after each wipe.",
    ns.Consumables.MINUTES_PER_PULL))
  y = y - 22
  -- The buff bar: never, in instances only (raids and 5-player dungeons), or always (anywhere out of combat, which doubles as a preview).
  local barLabel = text(consBody, 12)
  barLabel:SetPoint("TOPLEFT", 18, y - 4)
  barLabel:SetText("Buff reminder bar")
  local okBar, barMenu = pcall(CreateFrame, "DropdownButton", nil, consBody, "WowStyle1DropdownTemplate")
  if okBar and barMenu and barMenu.SetupMenu then
    barMenu:SetPoint("TOPLEFT", 140, y)
    barMenu:SetWidth(200)
    add({ refresh = function()
      barMenu:SetupMenu(function(_, root)
        local function isCurrent(v) return ns.db.buffBar == v end
        for _, m in ipairs(UI.BUFF_BAR_MODES) do root:CreateRadio(m[2], isCurrent, UI.setBuffBar, m[1]) end
      end)
    end })
  else
    local barBtn = add(button(consBody, "", function()
      local ids = {}
      for i, m in ipairs(UI.BUFF_BAR_MODES) do ids[i] = m[1] end
      UI.setBuffBar(cycle(ids, ns.db.buffBar))
    end, 140, y, 200))
    barBtn.refresh = function()
      for _, m in ipairs(UI.BUFF_BAR_MODES) do if m[1] == ns.db.buffBar then barBtn:SetText(m[2]) end end
    end
  end
  y = y - 30
  local stackNote = text(consBody, 11, 0.6, 0.6, 0.6)
  stackNote:SetPoint("TOPLEFT", 18, y)
  stackNote:SetText("Buffs of one stat don't stack: one pick per stat. Class buffs are assumed from your raid.")
  y = y - 20
  local rowsTop = y
  -- One row per choice: flask, then each stat your buffs raise (an elixir and a scroll of one stat
  -- conflict), then food and weapon. A dropdown each (Baganator's API, so present on Forever); a
  -- click-to-cycle button stands in if this client has no dropdown template.
  local MAX_ROWS = 14
  local consRows = {}
  -- Consumable choices belong to the profile scored (Core.profile): a setup's own, or the spec's.
  local function picksOf(spec) return ns.cdb.consumables[Core.pickKey(spec)] end
  local function setPick(spec, key, value)
    local pk = Core.pickKey(spec)
    ns.cdb.consumables[pk] = ns.cdb.consumables[pk] or {}
    ns.cdb.consumables[pk][key] = value
    Core.changed()
  end
  for i = 1, MAX_ROWS do
    local label = text(consBody, 12)
    label:SetPoint("TOPLEFT", 18, y - (i - 1) * 26 - 5)
    label:SetWidth(90)
    local ok, d = pcall(CreateFrame, "DropdownButton", nil, consBody, "WowStyle1DropdownTemplate")
    if not (ok and d and d.SetupMenu) then
      d = button(consBody, "", function(self)
        local v = Core.view
        if not (v and v.spec and self.key) then return end
        local list = { false }
        for _, e in ipairs(self.ranked or {}) do list[#list + 1] = e.id end
        list[#list + 1] = "none"
        local cur = picksOf(v.spec) and picksOf(v.spec)[self.key] or false
        setPick(v.spec, self.key, cycle(list, cur) or nil)
      end, 0, 0, 260)
      d.cycling = true
    end
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT", 112, y - (i - 1) * 26)
    d:SetWidth(260)
    consRows[i] = { label = label, d = d }
  end
  local LABEL = { flask = "Flask", food = "Food", extra = "Extra food", weapon = "Weapon", Agility = "Agility", Strength = "Strength",
    AttackPower = "Attack power", MeleeCrit = "Crit", SpellCrit = "Spell crit", Armor = "Armor", Health = "Health",
    Stamina = "Stamina", SpellPower = "Spell power", ShadowPower = "Shadow power", NaturePower = "Nature power",
    HolyPower = "Holy power", FrostPower = "Frost power", FirePower = "Fire power", HealingPower = "Healing",
    Intellect = "Intellect", Spirit = "Spirit", Mp5 = "Mana regen", Hp5 = "Health regen",
    ShadowResistance = "Shadow resistance" }
  -- The choices for the spec: { key, label, ranked entries }, flask first, food, extra food and weapon last.
  local function choices(spec, ws)
    local catalog = Core.consumablesFor(spec)
    local rule = { critStacks = ns.ConsumableRules.critStacks }
    local function pts(e) return ns.Score.value(e.stats, ws) end
    local byKey, statKeys = {}, {}
    local function put(key, e)
      if not byKey[key] then
        byKey[key] = {}
        if key ~= "flask" and key ~= "food" and key ~= "extra" and key ~= "weapon" then statKeys[#statKeys + 1] = key end
      end
      table.insert(byKey[key], e)
    end
    for _, e in ipairs(catalog) do
      if pts(e) > 0 or e.always then
        if e.family == "buff" then
          for _, k in ipairs(ns.Consumables.claims(e, rule)) do put(k, e) end
        elseif e.family ~= "potion" and e.family ~= "offweapon" then -- the off hand follows the weapon pick
          put(e.family, e)
        end
      end
    end
    -- Class buffs (assumed from the raid) under the stats they take, picked as "class:<id>".
    for _, cb in ipairs(ns.ClassBuffs or {}) do
      if pts(cb) > 0 then
        local e = { id = "class:" .. cb.id, name = cb.name .. " (" .. cb.class .. ")", stats = cb.stats, classBuff = cb }
        for _, k in ipairs(ns.Consumables.claims(e, rule)) do put(k, e) end
      end
    end
    table.sort(statKeys, function(a, b) return (LABEL[a] or a) < (LABEL[b] or b) end)
    local keys = { "flask" }
    for _, k in ipairs(statKeys) do keys[#keys + 1] = k end
    keys[#keys + 1] = "food"
    keys[#keys + 1] = "extra"
    keys[#keys + 1] = "weapon"
    local out = {}
    for _, k in ipairs(keys) do
      if byKey[k] then
        table.sort(byKey[k], function(a, b) return ns.Rank.ahead(pts(a), a.id, pts(b), b.id) end)
        out[#out + 1] = { key = k, label = LABEL[k] or k, ranked = byKey[k] }
      end
    end
    return out, pts
  end
  add({ refresh = function()
    local v = Core.view
    local spec = v and v.spec
    local ws = v and v.set and v.set.ws
    local list, pts = {}, nil
    if spec and ws then list, pts = choices(spec, ws) end
    local picks = spec and picksOf(spec) or {}
    -- Off: the body hides and the rest of the window moves up under the switch.
    local on = Core.consumablesOn()
    consBody:SetShown(on)
    rest:ClearAllPoints()
    if on then
      consBody:SetHeight(-rowsTop + math.min(#list, MAX_ROWS) * 26 + 8)
      rest:SetPoint("TOPLEFT", consBody, "BOTTOMLEFT")
    else
      rest:SetPoint("TOPLEFT", lower, "TOPLEFT", 0, consTop)
    end
    for i, row in ipairs(consRows) do
      local c, d = list[i], row.d
      if c then
        -- What fills this choice now, and whether a pick under another choice put it there.
        local filling
        for _, r in ipairs(v.consumableRows or {}) do
          for _, e in ipairs(c.ranked) do if r.item and r.item.id == e.id then filling = e end end
        end
        for _, cb in ipairs(v.classBuffs or {}) do
          for _, e in ipairs(c.ranked) do if e.classBuff == cb then filling = e end end
        end
        local pick = picks[c.key]
        local covered = false
        for key, value in pairs(picks) do
          if key ~= c.key and filling and value == filling.id then covered = true end
        end
        local best = "Best for you" .. (filling and (covered and (" (covered by " .. filling.name .. ")") or (" (" .. filling.name .. ")")) or "")
        row.label:SetText(c.label)
        row.label:Show()
        if d.cycling then
          local shown = best
          for _, e in ipairs(c.ranked) do if e.id == pick then shown = e.name end end
          if pick == "none" then shown = "None" end
          d.key, d.ranked = c.key, c.ranked
          d:SetText(shown)
        else
          d:SetupMenu(function(_, root)
            local function isPick(value) return (pick or false) == value end
            local function choose(value) setPick(spec, c.key, value or nil) end
            root:CreateRadio(best, isPick, choose, false)
            for _, e in ipairs(c.ranked) do root:CreateRadio(e.name, isPick, choose, e.id) end
            root:CreateRadio("None", isPick, choose, "none")
          end)
        end
        d:Show()
      else
        row.label:Hide()
        d:Hide()
      end
    end
  end })
  y = 0 -- rest's own coordinates from here
  heading(rest, "Display", y); y = y - 22
  add(check(rest, "Show tracker", function() return ns.db.showTracker end,
    function(on) ns.db.showTracker = on; UI.refreshTracker(Core.view) end, y)); y = y - 24
  add(check(rest, "Loot alert in chat when a BiS item drops", function() return ns.db.lootAlert end,
    function(on) ns.db.lootAlert = on end, y)); y = y - 24
  add(check(rest, "Lock tracker and buff bar", function() return ns.db.locked end,
    function(on) ns.db.locked = on or nil end, y)); y = y - 24
  add(check(rest, "Item tooltip lines for each spec and setup", function() return ns.db.tooltip end,
    function(on) ns.db.tooltip = on end, y)); y = y - 24
  add(check(rest, "Other specs and setups only while Shift is held", function() return ns.db.tooltipShift end,
    function(on) ns.db.tooltipShift = on or nil end, y)); y = y - 26
  local scale = add(button(rest, "", function()
    ns.db.scale = cycle({ 0.8, 0.9, 1, 1.1, 1.25, 1.5 }, ns.db.scale)
    UI.refreshTracker(Core.view)
  end, 16, y, 140))
  scale.refresh = function() scale:SetText("Tracker scale: " .. ns.db.scale) end
  button(rest, "Reset positions", function() UI.resetPositions() end, 164, y, 140)
  y = y - 26
  button(rest, "Restore defaults", function() StaticPopup_Show("PREPPED_RESTORE_DEFAULTS") end, 16, y, 140)
  y = y - 32

  heading(rest, "About", y); y = y - 18
  local about = text(rest, 11, 0.75, 0.75, 0.75)
  about:SetPoint("TOPLEFT", 16, y)
  about:SetWidth(390)
  about:SetWordWrap(true)
  local aboutTop = -y
  options.about = about

  options.refresh = function()
    for _, w in ipairs(widgets) do if w.refresh then w.refresh() end end
    local v = Core.view
    local d = Core.data()
    options.about:SetText("Gear data and scoring: SimGear Forever" .. (d and d.generated and (" (weights " .. d.generated .. ")") or "")
      .. ", simmed on the MythicSim engine. Sources: cMaNGOS classic-db. "
      .. ((v and v.slotData) and (ns.Sim.provenance(v.slotData.sim and v.slotData.sim.run, v.slotData.simSetAside, v.state and v.state.faction)
        .. (v.slotData.sim and " (wowsims/forever, MIT)" or "") .. ". ") or "")
      .. "Status: " .. ((v and v.state and v.state.badge) or "?")
      .. ". Issues: github.com/JustinWhittecar/prepped")
    -- The bottom follows the About text as it wraps, with the same margin as the sides.
    rest:SetHeight(aboutTop + math.ceil(about:GetStringHeight() or 0) + 14)
    options:SetHeight(-charTop + options.setupHeight - consTop + (consBody:IsShown() and consBody:GetHeight() or 0) + rest:GetHeight())
  end
  options:SetScript("OnShow", options.refresh)
  options:Hide()
end

function UI.toggleOptions()
  if not options then buildOptions() end
  options:SetShown(not options:IsShown())
end

function UI.resetPositions()
  ns.db.trackerPos, ns.db.buffPos = nil, nil
  placeAt(tracker, "trackerPos", TRACKER_DEFAULT)
  if not InCombatLockdown() then placeAt(holder, "buffPos", BUFF_DEFAULT) end
end

UI.BUFF_BAR_MODES = { { "never", "Never show" }, { "instances", "In instances only" }, { "always", "Always show" } }

function UI.setBuffBar(mode)
  ns.db.buffBar = mode
  Core.settingsChanged()
end

-- /pr, /prepped -------------------------------------------------------------------------------------------
local function slashTaken(cmd)
  for k, v in pairs(_G) do
    if type(k) == "string" and k:find("^SLASH_") and v == cmd and not k:find("^SLASH_PREPPED") then return k end
  end
end

-- A game call that may be missing or fail on this client: its first result, or nil.
local function ask(fn, ...)
  if not fn then return nil end
  local ok, r = pcall(fn, ...)
  if ok then return r end
end

-- What /prep debug reports (Report.lines): versions, client, character, data source, spec, the
-- scored slots and the first error with its stack.
function UI.debugInfo()
  local v = Core.view
  local d, problem = Core.data()
  local meta = C_AddOns and C_AddOns.GetAddOnMetadata
  local version, build, _, interface = nil, nil, nil, nil
  if GetBuildInfo then version, build, _, interface = GetBuildInfo() end
  local className, classToken = nil, nil
  if UnitClass then className, classToken = UnitClass("player") end
  local spec, _, why = nil, nil, nil
  local okSpec = pcall(function() spec, _, why = Core.spec() end)
  local setup = okSpec and ask(Core.activeSetup)
  local rows = {}
  for inv = 1, 19 do
    local row = v and v.rows and v.rows[inv]
    if row then
      rows[#rows + 1] = { slot = Core.SLOT_NAME[inv] or tostring(inv), name = row.bis.item.name or row.bis.id, id = row.bis.id,
        pct = row.pct }
    end
  end
  return {
    prepped = ask(meta, ADDON, "Version"), simgear = ask(meta, "SimGearForever", "Version"), pin = ns.SIMGEAR_PIN,
    client = { version = version, build = build, interface = interface, locale = ask(GetLocale) },
    class = className, classToken = classToken, faction = ask(UnitFactionGroup, "player"), level = ask(UnitLevel, "player"),
    data = { loaded = d ~= nil, problem = problem, generated = d and d.generated, snapshot = d and d.snapshot,
      liveProblem = d and d.liveProblem },
    spec = spec, specWhy = why, weights = spec and okSpec and ask(Core.weightChoice, spec), group = ask(Core.talentGroup),
    setup = setup and setup.name, instance = v and v.instance,
    readiness = v and v.readiness, rows = rows, errors = Core.errors,
  }
end

local function debug()
  for _, line in ipairs(ns.Report.lines(UI.debugInfo())) do Core.print(line) end
end

-- /prep weights: the spec's weights in use, in AP units. /prep weights <stat> <value>: set one in
-- Custom (starting from the weights in use) and switch to Custom. /prep weights simgear|<preset>|custom.
function UI.weights(arg)
  local spec, d = Core.spec(), Core.data()
  local set = spec and Core.weightSetFor(spec)
  if not (set and d) then Core.print("weights: no SimGear data for this spec yet"); return end
  local simgear = set.raw.weights or {}
  local function current() return set.weights and set.weights.weights or ns.Weights.inAP(simgear) end
  arg = arg or ""
  for _, c in ipairs(ns.Weights.choices(spec, ns.WeightPresets, Core.simmed(spec))) do
    if arg == c.id then
      Core.setWeightChoice(spec, c.id)
      Core.settingsChanged()
      Core.print("weights: " .. c.name)
      return
    end
  end
  if arg ~= "" then
    local stat, v = ns.Weights.parseEdit(arg, simgear)
    if not stat then Core.print("/prep weights <stat> <value>: a stat SimGear weighs (Agility, MeleeCrit...) and a number 0 or more"); return end
    local custom = {}
    local key = Core.pickKey(spec)
    for k, w in pairs(ns.cdb.customWeights[key] or current()) do custom[k] = w end
    custom[stat] = v
    ns.cdb.customWeights[key] = custom
    Core.setWeightChoice(spec, "custom")
    Core.settingsChanged()
    Core.print(string.format("weights: Custom, %s = %g", stat, v))
    return
  end
  local name = set.weights and set.weights.name or (set.sim and ns.Weights.SIM or ns.Weights.SIMGEAR)
  local parts = {}
  for k, w in pairs(current()) do if w ~= 0 then parts[#parts + 1] = string.format("%s %.3g", k, w) end end
  table.sort(parts)
  Core.print("weights (" .. name .. ", attack power = 1): " .. table.concat(parts, ", "))
  local ids = {}
  for _, c in ipairs(ns.Weights.choices(spec, ns.WeightPresets, Core.simmed(spec))) do ids[#ids + 1] = c.id end
  Core.print("/prep weights " .. table.concat(ids, "|") .. " to switch · /prep weights <stat> <value> to edit Custom")
end

-- /prep setup: your setups. /prep setup <equipment set> <spec> [weights]: add or replace one;
-- /prep setup remove <equipment set>. Wearing a setup's set makes Prepped score its spec and weights.
local function equipSetNamed(name)
  if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) then return nil end
  for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
    local setName = C_EquipmentSet.GetEquipmentSetInfo(id)
    if setName and setName:lower() == name:lower() then return setName end
  end
end

function UI.setup(args)
  args = args or ""
  local token = select(2, UnitClass("player"))
  local list = ns.cdb.setups
  local function weightName(spec, choice)
    for _, c in ipairs(ns.Weights.choices(spec, ns.WeightPresets, Core.simmed(spec))) do
      if c.id == (choice or "simgear") then return c.name end
    end
    return choice or ns.Weights.SIMGEAR
  end
  if args == "" then
    local active = Core.activeSetup()
    if #list == 0 then Core.print("no setups yet") end
    for _, st in ipairs(list) do
      Core.print(("%s: %s, %s weights%s"):format(st.name, ns.Spec.NAME[st.spec] or st.spec, weightName(st.spec, st.weights),
        ns.Sim.switchText(st.spec, st, Core.setupSwitch(st.spec)) .. ((active and active.name == st.name) and " (worn)" or "")))
    end
    Core.print("/prep setup <equipment set> " .. ns.Spec.usage(token) .. " [weights] · /prep setup remove <equipment set>")
    return
  end
  local removing = args:match("^[Rr][Ee][Mm][Oo][Vv][Ee]%s+(.+)$")
  if removing then
    Core.print(Core.removeSetup(removing) and ("setup " .. removing .. " removed") or ("no setup called " .. removing))
    return
  end
  local function parseSpec(word)
    local ok, value = ns.Spec.parseOverride(word, token)
    return ok and value or nil
  end
  local function weightIds(spec)
    local ids = {}
    for _, c in ipairs(ns.Weights.choices(spec, ns.WeightPresets, Core.simmed(spec))) do ids[c.id] = true end
    return ids
  end
  local st, why = ns.Setups.parse(args, parseSpec, weightIds)
  if not st then Core.print("setup: " .. why); return end
  local real = equipSetNamed(st.name)
  st = Core.addSetup(real or st.name, st.spec, st.weights)
  Core.print(("setup %s: %s, %s weights%s"):format(st.name, ns.Spec.NAME[st.spec] or st.spec, weightName(st.spec, st.weights),
    real and "" or " (no equipment set of that name yet: save one in the game's equipment manager)"))
end

local function slash(msg)
  local raw = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  msg = raw:lower()
  if msg == "" then
    ns.db.showTracker = not ns.db.showTracker
    Core.print("tracker " .. (ns.db.showTracker and "shown" or "hidden (/prep shows it again)"))
    UI.refreshTracker(Core.view)
  elseif msg == "options" or msg == "o" then
    UI.toggleOptions()
  elseif msg:match("^buffs") then
    local mode = msg:match("^buffs%s+(%a+)$")
    local known = false
    for _, m in ipairs(UI.BUFF_BAR_MODES) do if m[1] == mode then known = true end end
    if known then
      UI.setBuffBar(mode)
      for _, m in ipairs(UI.BUFF_BAR_MODES) do if m[1] == mode then Core.print("buff reminder bar: " .. m[2]:lower()) end end
    else
      Core.print("/prep buffs never | instances | always")
    end
  elseif msg == "reset" then
    UI.resetPositions()
  elseif msg == "debug" then
    debug()
  elseif msg == "harvest vendor" then -- maintainers only, like harvest
    Core.print("harvest vendor: reading the open vendor window...")
    local ok, err = pcall(Core.harvestVendor)
    if not ok then Core.print("harvest vendor failed: " .. tostring(err)) end
  elseif msg:match("^harvest") then -- maintainers only, so not in the help line (see Core.harvest)
    local a, b = msg:match("^harvest%s+(%d+)%s+(%d+)")
    Core.harvest(tonumber(a), tonumber(b))
  elseif msg == "equip" then
    ns.Equip.best()
  elseif msg:match("^pick") then
    UI.pick(msg:match("^pick%s*(.*)$"))
  elseif msg:match("^weights") then
    UI.weights(msg:match("^weights%s*(.*)$"))
  elseif msg:match("^setup") then
    UI.setup(raw:match("^%S+%s*(.*)$"))
  elseif msg:match("^spec") then
    local arg = msg:match("^spec%s+(%S+)")
    local token = select(2, UnitClass("player"))
    local ok, value = ns.Spec.parseOverride(arg, token)
    if not ok then Core.print("/prep spec " .. ns.Spec.usage(token) .. "|auto"); return end
    ns.cdb.groupSpec[Core.talentGroup()] = value or nil
    Core.settingsChanged()
    Core.print("talent group " .. Core.talentGroup() .. ": " .. (value and (ns.Spec.NAME[value] or value) or "detected from talents"))
  else
    Core.print("/prep (show or hide the tracker) · /prep options · /prep spec <name>|auto · /prep weights [stat value] · /prep setup [set spec weights] · /prep pick [slot item|auto] · /prep equip · /prep buffs never|instances|always · /prep reset · /prep debug")
  end
end

-- /prep pick names slots like this.
local SLOT_KEYS = { head = 1, neck = 2, shoulder = 3, chest = 5, waist = 6, legs = 7, feet = 8, wrist = 9, hands = 10,
  ring1 = 11, ring2 = 12, trinket1 = 13, trinket2 = 14, back = 15, mainhand = 16, offhand = 17, ranged = 18 }
local KEY_OF = {}
for k, inv in pairs(SLOT_KEYS) do KEY_OF[inv] = k end
function UI.slotKey(inv) return KEY_OF[inv] end

-- /prep pick: your picks for the spec. /prep pick <slot> <item link or ID>: pick it; /prep pick <slot>
-- auto: back to Prepped's BiS. The item must be one Prepped can score for the spec.
function UI.pick(args)
  local spec = Core.view and Core.view.spec
  if not spec then Core.print("no spec to pick for yet"); return end
  local key, rest = (args or ""):match("^(%S+)%s*(.*)$")
  if not key then
    local any = false
    for inv = 1, 18 do
      local id = Core.pickFor(spec, inv)
      if id then
        any = true
        Core.print(KEY_OF[inv] .. ": " .. (C_Item.GetItemNameByID(id) or ("item " .. id)))
      end
    end
    if not any then Core.print("no picks: every slot uses Prepped's BiS. Right-click a slot in the character sheet panel to pick.") end
    return
  end
  local inv = SLOT_KEYS[key:lower()]
  if not inv then Core.print("slots: head neck shoulder back chest wrist hands waist legs feet ring1 ring2 trinket1 trinket2 mainhand offhand ranged"); return end
  if rest:lower() == "auto" then
    Core.setPick(spec, inv, nil)
    Core.print(key .. ": Prepped's BiS")
    return
  end
  local id = tonumber(rest:match("item:(%d+)") or rest:match("^(%d+)$"))
  if not id then Core.print("/prep pick " .. key .. " <item link or ID>|auto"); return end
  local ok, why = Core.pickable(spec, inv, id)
  if not ok then Core.print("can't pick that: " .. why); return end
  Core.setPick(spec, inv, id)
  Core.print(key .. ": " .. (C_Item.GetItemNameByID(id) or ("item " .. id)))
end

local function registerSlash()
  local taken = slashTaken("/prep")
  SLASH_PREPPED1 = "/prepped"
  if taken then
    Core.print("/prep is already used by " .. taken .. ", so use /prepped.")
  else
    SLASH_PREPPED2 = "/prep"
  end
  SlashCmdList.PREPPED = slash
end

-- Addon compartment (minimap addon menu): left-click toggles the tracker, right-click opens options.
function Prepped_OnCompartmentClick(_, button)
  if button == "RightButton" then
    UI.toggleOptions()
  else
    ns.db.showTracker = not ns.db.showTracker
    UI.refreshTracker(Core.view)
  end
end

function Prepped_OnCompartmentEnter(_, frame)
  GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
  GameTooltip:AddLine("Prepped")
  GameTooltip:AddLine("Left-click: show or hide the tracker", 1, 1, 1)
  GameTooltip:AddLine("Right-click: options", 1, 1, 1)
  GameTooltip:Show()
end

function Prepped_OnCompartmentLeave() GameTooltip:Hide() end

function UI.onLoad()
  buildTracker()
  buildBuffBar()
  registerSlash()
  table.insert(Core.listeners, UI.refreshTracker)
  table.insert(Core.listeners, UI.refreshBuffs)
  table.insert(Core.listeners, function() if options and options:IsShown() then options.refresh() end end)
  Core.changed()
end
