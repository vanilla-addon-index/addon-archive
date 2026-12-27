local root = (arg[1] or ".") .. "/"
local env = setmetatable({}, { __index = getfenv(0) })
local modules, frames, casts = {}, {}, {}
local methods = {}
local saved = {}
local cursor, keydown, shift, ctrl, alt, tooltip, cooldownCalls, focus

local function NewFrame(kind, name, parent, template)
  local frame = setmetatable({ kind = kind, name = name, parent = parent, template = template,
    scripts = {}, events = {}, attributes = {}, shown = true }, { __index = methods })
  table.insert(frames, frame)
  if name then env[name] = frame end
  if template == "ActionButtonTemplate" then
    env[name .. "Icon"] = NewFrame("Texture", nil, frame)
    env[name .. "HotKey"] = NewFrame("FontString", nil, frame)
    env[name .. "Count"] = NewFrame("FontString", nil, frame)
    env[name .. "Name"] = NewFrame("FontString", nil, frame)
    env[name .. "Cooldown"] = NewFrame("Model", nil, frame, "CooldownFrameTemplate")
    frame.normal = NewFrame("Texture", nil, frame)
  end
  return frame
end
function methods:GetName() return self.name end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(level) self.level = level end
function methods:SetPoint(...) self.point = arg end
function methods:ClearAllPoints() self.point = nil end
function methods:SetWidth(value) self.width = value end
function methods:SetHeight(value) self.height = value end
function methods:SetScript(key, value) self.scripts[key] = value end
function methods:GetScript(key) return self.scripts[key] end
function methods:RegisterEvent(key) self.events[key] = true end
function methods:UnregisterEvent(key) self.events[key] = nil end
function methods:SetAttribute(key, value) self.attributes[key] = value end
function methods:Click(button) table.insert(casts, { self.attributes.macro, button }) end
function methods:SetButtonState(value) self.buttonState = value end
function methods:GetEffectiveScale() return 1 end
function methods:Hide() self.shown = false end
function methods:Show() self.shown = true end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:CreateTexture() return NewFrame("Texture", nil, self) end
function methods:CreateFontString() return NewFrame("FontString", nil, self) end
function methods:SetText(text) self.text = text; self.textWrites = (self.textWrites or 0) + 1 end
function methods:SetTexture(texture) self.texture = texture; self.textureWrites = (self.textureWrites or 0) + 1 end
function methods:SetNormalTexture(texture) self.normal.texture = texture end
function methods:GetNormalTexture() return self.normal end
function methods:GetTexture() return self.texture end
function methods:SetVertexColor(...) self.color = arg end
for _, name in ipairs({ "SetClampedToScreen", "SetHighlightTexture", "SetPushedTexture",
  "SetAllPoints", "SetFrameStrata", "RegisterForDrag", "RegisterForClicks", "EnableMouse" }) do
  methods[name] = function() end
end
function methods:SetChecked(checked) self.checked = checked end

env.UIParent = NewFrame("Frame", "UIParent")
env.CreateFrame = NewFrame
env.ShaguTweaks = {
  T = setmetatable({}, { __index = function(_, key) return key end }),
  API = {
    IsShiftKeyDown = function() return shift end,
    IsControlKeyDown = function() return ctrl end,
    IsAltKeyDown = function() return alt end,
  },
  GetGlobalEnv = function() return env end,
  register = function(_, module) modules[module.title] = module; return module end,
}
env.ShaguTweaks_config = saved
env.ShaguTweaks.HookScript = function(frame, name, script) frame:SetScript(name, script) end
local updateGrid
env.ShaguTweaks.hooksecurefunc = function(name, callback)
  assert(name == "MultiActionBar_UpdateGridVisibility")
  updateGrid = callback
end
env.C_EventUtils = { IsEventValid = function() return true end }
env.GetCursorInfo = function() if cursor then return unpack(cursor) end end
env.CursorHasItem = function() end
env.CursorHasSpell = function() end
env.GetCursorMoney = function() return 0 end
env.ClearCursor = function() cursor = nil end
local nativeAction, rejectPlacement
env.ActionButton_ShowGrid = function(button)
  button.grid = (button.grid or 0) + 1
  button:Show()
end
env.ActionButton_HideGrid = function(button)
  button.grid = button.grid - 1
  assert(button.grid >= 0)
  if button.grid == 0 and not (button == env.ActionButton1 and nativeAction) then button:Hide() end
end
env.ActionButton_GetPagedID = function(button) assert(button == env.ActionButton1); return 73 end
env.GetActionInfo = function(slot) assert(slot == 73); if nativeAction then return unpack(nativeAction) end end
env.FindSpellBookSlotByID = function(id) if id == 456 then return 8, "spell" end end
env.PickupSpell = function(slot, book)
  assert(slot == 8 and book == "spell")
  cursor = { "spell", slot, book, 456 }
end
env.PlaceAction = function(slot)
  assert(slot == 73)
  if not rejectPlacement then nativeAction, cursor = { "spell", cursor[4] }, nil end
end
env.CastSpellByID = function(id) table.insert(casts, id) end
env.GetSpellInfo = function() return "Spell", nil, "spell-icon" end
env.IsUsableSpell = function() return 1 end
env.GetItemCooldown = function() return 1, 10, 1 end
env.GetMacroInfo = function(id) if id == 9 then return "My Macro", "macro-icon", "/cast Spell" end end
env.GetBindingKey = function(binding) if binding == "STBAR6BUTTON1" then return "SHIFT-1" end end
env.GetBindingText = function(key) return key end
env.GetCVar = function() return keydown and "1" or "0" end
env.GetMouseFocus = function() return focus end
env.GetCursorPosition = function() return 10, 20 end
env.SpellIsTargeting = function() end
env.CooldownFrame_SetTimer = function() cooldownCalls = (cooldownCalls or 0) + 1 end
local currentSpell, cooldownReads, cooldownBuffer
env.C_Spell = {
  GetSpellCooldown = function(_, buf)
    cooldownReads, cooldownBuffer = (cooldownReads or 0) + 1, assert(buf)
    buf.startTime, buf.duration, buf.isEnabled = 1, 2, true
    return buf
  end,
  IsCurrentSpell = function(id) return id == currentSpell end,
}
env.C_Item = {
  UseItemByName = function(id) table.insert(casts, id) end,
  GetItemCount = function() return 4 end,
  GetItemIconByID = function() return "item-icon" end,
}
local tooltipAnchor
env.GameTooltip = {
  SetOwner = function(_, owner, anchor) tooltipAnchor = anchor end,
  IsOwned = function() return false end, Show = function() end, Hide = function() end,
  SetSpellByID = function(_, id) tooltip = id end, SetItemByID = function(_, id) tooltip = id end,
  SetText = function(_, text) tooltip = text end, AddLine = function(_, text) tooltip = text end,
}
local function Call(frame, script, button)
  env.this, env.arg1 = frame, button
  frame.scripts[script]()
  env.this, env.arg1 = nil, nil
end

local module = assert(loadfile(root .. "mods/actionbar-extra.lua"))
setfenv(module, env)
module()
local nativeTarget = NewFrame("CheckButton", "ActionButton1", env.UIParent)
local nativeDrags, nativeError = 0, false
nativeTarget:SetScript("OnDragStart", function()
  assert(env.this == nativeTarget)
  if env.LOCK_ACTIONBAR == "1" or env.LOCK_ACTIONBAR == 1 then return end
  if nativeError then error("drag handler error") end
  nativeDrags = nativeDrags + 1
end)
local unlockModule = modules["Hold to Unlock Action Bars"]
assert(unlockModule.enabled and unlockModule.default == "shift")
unlockModule:enable()
env.LOCK_ACTIONBAR = "1"
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 0 and env.LOCK_ACTIONBAR == "1")
shift = true
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 1 and env.LOCK_ACTIONBAR == "1")
nativeError = true
assert(not pcall(Call, nativeTarget, "OnDragStart"))
assert(env.LOCK_ACTIONBAR == "1")
nativeError = false
unlockModule:disable()
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 1 and env.LOCK_ACTIONBAR == "1")
env.LOCK_ACTIONBAR = nil
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 2)
env.LOCK_ACTIONBAR = "1"
saved.actionBarUnlock = "ctrl"
unlockModule:enable()
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 2)
ctrl = true
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 3 and env.LOCK_ACTIONBAR == "1")
saved.actionBarUnlock = "alt"
unlockModule:enable()
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 3)
alt = true
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 4 and env.LOCK_ACTIONBAR == "1")
saved.actionBarUnlock = "disabled"
unlockModule:enable()
Call(nativeTarget, "OnDragStart")
assert(nativeDrags == 4)
saved.actionBarUnlock = nil
unlockModule:enable()
env.LOCK_ACTIONBAR, ctrl, alt = nil, false, false
shift = false
nativeTarget:Hide()
assert(not modules["Action Bar 6"].enabled and not modules["Action Bar 7"].enabled)
assert(not env.ShaguTweaksExtraActionBar6 and not env.ShaguTweaksExtraActionBar7)
env.ShaguTweaks.ExtraActionButton(6, 1, "up")
assert(table.getn(casts) == 0)
local xml = assert(io.open(root .. "Bindings.xml", "r"))
local bindings = xml:read("*a")
xml:close()
for number = 6, 7 do
  assert(env["BINDING_HEADER_STBAR" .. number] == "Action Bar " .. number)
  for index = 1, 12 do
    assert(env["BINDING_NAME_STBAR" .. number .. "BUTTON" .. index])
    assert(string.find(bindings, 'name="STBAR' .. number .. 'BUTTON' .. index .. '"', 1, true))
    assert(string.find(bindings, "ExtraActionButton(" .. number .. ", " .. index .. ", keystate)", 1, true))
  end
end

modules["Action Bar 6"]:enable()
assert(not env.ShaguTweaksExtraActionBar7)
saved.ExtraActionBarSlots[7] = { [1] = { kind = "spell", id = 456 } }
modules["Action Bar 7"]:enable()
local horizontal, vertical = env.ShaguTweaksExtraActionBar6, env.ShaguTweaksExtraActionBar7
assert(horizontal.width > horizontal.height and vertical.height > vertical.width)
local a, b = env.ShaguTweaksExtraActionBar6Button1, env.ShaguTweaksExtraActionBar7Button1
assert(a.hotkey.text == "SHIFT-1" and b.icon.texture == "spell-icon")
assert(a.template == "ActionButtonTemplate" and not a.icon.shown and b.icon.shown)
assert(a.normal.color[4] == .5 and b.normal.color[4] == 1)
assert(a.normal:GetTexture() == "Interface\\Buttons\\UI-Quickslot")
assert(b.normal:GetTexture() == "Interface\\Buttons\\UI-Quickslot2")
assert(a.cooldown.template == "CooldownFrameTemplate")
assert(not a:IsShown() and b:IsShown() and horizontal:IsShown())
env.ALWAYS_SHOW_MULTIBARS = "1"
updateGrid()
assert(a:IsShown() and b:IsShown())
env.ALWAYS_SHOW_MULTIBARS = 0
updateGrid()
assert(not a:IsShown() and b:IsShown())

cursor = { "spell", 3, "spell", 123 }
env.event = "CURSOR_CHANGED"
for _, frame in ipairs(frames) do
  if frame.events.CURSOR_CHANGED then Call(frame, "OnEvent") end
end
assert(a:IsShown())
Call(a, "OnReceiveDrag")
assert(not cursor and saved.ExtraActionBarSlots[6][1].id == 123)
assert(a:IsShown() and not env.ShaguTweaksExtraActionBar6Button2:IsShown())
assert(a.normal.color[4] == 1)
assert(a.normal:GetTexture() == "Interface\\Buttons\\UI-Quickslot2")
Call(a, "OnEnter")
assert(tooltip == 123 and tooltipAnchor == "ANCHOR_RIGHT")
Call(b, "OnEnter")
assert(tooltipAnchor == "ANCHOR_LEFT")
env.ShaguTweaks.ExtraActionButton(6, 1, "down")
assert(table.getn(casts) == 0 and a.buttonState == "PUSHED")
env.ShaguTweaks.ExtraActionButton(6, 1, "up")
assert(casts[1] == 123 and a.buttonState == "NORMAL")
keydown = true
env.ShaguTweaks.ExtraActionButton(6, 1, "down")
env.ShaguTweaks.ExtraActionButton(6, 1, "up")
assert(casts[2] == 123 and table.getn(casts) == 2)

env.LOCK_ACTIONBAR = "1"
Call(a, "OnDragStart")
Call(b, "OnReceiveDrag")
assert(saved.ExtraActionBarSlots[6][1].id == 123)
shift = true
unlockModule:disable()
Call(a, "OnDragStart")
Call(a, "OnDragStop")
assert(saved.ExtraActionBarSlots[6][1].id == 123)
unlockModule:enable()
Call(a, "OnDragStart")
Call(a, "OnDragStop")
Call(b, "OnReceiveDrag")
assert(saved.ExtraActionBarSlots[6][1].id == 456 and saved.ExtraActionBarSlots[7][1].id == 123)
local function ReleaseDragOutside(button, refocus)
  focus = refocus
  Call(button, "OnDragStart")
  Call(button, "OnDragStop")
  for _, frame in ipairs(frames) do
    if frame.kind == "Frame" and frame.events.PLAYER_ENTERING_WORLD and frame.scripts.OnUpdate then
      Call(frame, "OnUpdate")
    end
  end
end
ReleaseDragOutside(a, env.UIParent)
assert(not saved.ExtraActionBarSlots[6][1] and not a:IsShown())
ReleaseDragOutside(b)
assert(saved.ExtraActionBarSlots[7][1].id == 123, "missing mouse focus cancels the drag")
ReleaseDragOutside(b, NewFrame("CheckButton", "PetActionButton1", env.UIParent))
assert(saved.ExtraActionBarSlots[7][1].id == 123, "pet buttons are not valid drop targets")
ReleaseDragOutside(b, NewFrame("Frame", "WorldFrame", env.UIParent))
assert(not saved.ExtraActionBarSlots[7][1] and not b:IsShown())
cursor = { "spell", 8, "spell", 456 }
Call(a, "OnReceiveDrag")
cursor = { "spell", 3, "spell", 123 }
Call(b, "OnReceiveDrag")
local c = env.ShaguTweaksExtraActionBar6Button2
assert(not c:IsShown())
focus = c
Call(a, "OnDragStart")
assert(c:IsShown())
Call(a, "OnDragStop")
Call(a, "OnClick", "LeftButton")
for _, frame in ipairs(frames) do
  if frame.events.PLAYER_ENTERING_WORLD and frame.scripts.OnUpdate then Call(frame, "OnUpdate") end
end
assert(not saved.ExtraActionBarSlots[6][1] and saved.ExtraActionBarSlots[6][2].id == 456)
assert(not a:IsShown() and c:IsShown())
Call(c, "OnDragStart")
Call(a, "OnReceiveDrag")
nativeTarget:Hide()
local existingGrid = NewFrame("CheckButton", "MultiBarBottomLeftButton1", env.UIParent)
existingGrid.grid = 1
local motionOverlay = { stActionBarMouseoverHotspot = true }
focus = motionOverlay
env.GetMouseFoci = function() return { motionOverlay, nativeTarget } end
local function DropOnNative()
  Call(a, "OnDragStart")
  assert(nativeTarget:IsVisible() and nativeTarget.grid == 1 and existingGrid.grid == 2)
  Call(a, "OnDragStart")
  assert(nativeTarget.grid == 1 and existingGrid.grid == 2)
  Call(a, "OnDragStop")
  for _, frame in ipairs(frames) do
    if frame.events.PLAYER_ENTERING_WORLD and frame.scripts.OnUpdate then Call(frame, "OnUpdate") end
  end
  assert(nativeTarget.grid == 0 and existingGrid.grid == 1 and existingGrid:IsVisible())
end
rejectPlacement = true
DropOnNative()
assert(not nativeAction and not cursor and saved.ExtraActionBarSlots[6][1].id == 456)
assert(not nativeTarget:IsVisible())
rejectPlacement = false
DropOnNative()
assert(nativeAction[2] == 456 and not cursor and not saved.ExtraActionBarSlots[6][1])
assert(nativeTarget:IsVisible())
cursor = { "spell", 8, "spell", 456 }
Call(a, "OnReceiveDrag")
Call(a, "OnClick", "RightButton")
assert(not saved.ExtraActionBarSlots[6][1])
assert(a.normal.color[4] == .5)
shift = false

cursor = { "item", 888 }
Call(a, "OnClick", "LeftButton")
assert(not cursor and a.count.text == 4 and table.getn(casts) == 2)
Call(a, "OnClick", "LeftButton")
assert(casts[3] == 888)
cursor = { "macro", 9 }
Call(a, "OnReceiveDrag")
assert(not cursor and a.icon.texture == "macro-icon")
Call(a, "OnClick", "RightButton")
assert(casts[4][1] == 9 and casts[4][2] == "RightButton")
cursor = { "money", 20 }
Call(a, "OnClick", "LeftButton")
assert(cursor and table.getn(casts) == 4)
horizontal:Hide()
env.ShaguTweaks.ExtraActionButton(6, 1, "down")
assert(table.getn(casts) == 4)
assert(cooldownCalls > 0)
local target = true
env.UnitExists = function() return target end
env.GetMacroSpell = function() return "Spell", "Rank", 321 end
env.ShaguTweaks.GetExtraActionRange = function(kind, id)
  if kind == "spell" and id == 321 then return 0 end
end
env.ShaguTweaks.PaintExtraActionRange = function(_, icon, outOfRange, r, g, b)
  if outOfRange then icon:SetVertexColor(.85, .18, .18)
  else icon:SetVertexColor(r, g, b) end
end
horizontal:Show()
local function FireEvent(event, unit)
  env.event = event
  for _, frame in ipairs(frames) do
    if frame.events[event] then Call(frame, "OnEvent", unit) end
  end
end
local emptyExtra = env.ShaguTweaksExtraActionBar6Button12
for _, name in ipairs({ "MainMenuBar", "MainMenuExpBar", "MainMenuBarMaxLevelBar",
  "MainMenuBarPerformanceBarFrameButton", "ReputationWatchBar", "ReputationWatchStatusBar",
  "ReputationWatchStatusBarBackground" }) do
  NewFrame("Frame", name, env.UIParent)
end
function methods:SetStatusBarTexture() end
function methods:GetRegions() end
function methods:SetAlpha() end
local stock = NewFrame("CheckButton", "MultiBarBottomRightButton1", env.UIParent, "ActionButtonTemplate")
env.MultiBarBottomRightButton1NormalTexture = stock.normal
env.NUM_ACTIONBAR_BUTTONS = 12
env.ShaguTweaks.AddBorder = function(button, inset, color)
  button.borderInset, button.borderColor = inset, color
end
env.ShaguTweaks.hooksecurefunc = function() end
local floating = assert(loadfile(root .. "mods/actionbar-float.lua"))
setfenv(floating, env)
floating()
modules["Floating Actionbar"]:enable()

local themeCalls = 0
env.ShaguTweaks.StyleActionButton = function() themeCalls = themeCalls + 1 end
FireEvent("PLAYER_ENTERING_WORLD")
assert(themeCalls == 24 and not emptyExtra.borderInset and not b.borderInset)
env.ShaguTweaks.StyleActionButton = nil

FireEvent("PLAYER_ENTERING_WORLD")
assert(stock.borderInset == 3 and stock.borderColor.r == .7 and stock.normal.width == 60)
assert(emptyExtra.normal.color[4] == .5 and b.normal.color[4] == 1)
for _, button in ipairs({ a, b, emptyExtra }) do
  assert(button.borderInset == stock.borderInset and button.borderColor == stock.borderColor)
  assert(button.normal.width == stock.normal.width and button.normal.height == stock.normal.height)
  assert(button.normal.point[1] == "CENTER" and button.normal.point[2] == 0 and button.normal.point[3] == 0)
  assert(not button.icon.point)
  assert(button.width == 36 and button.height == 36)
end
FireEvent("PLAYER_TARGET_CHANGED")
assert(a.actionID == 321 and a.icon.color[1] == .85 and a.icon.color[2] == .18)
assert(a.hotkey.color[1] == 1 and a.hotkey.color[2] == .1)
local rangeReads = 0
local originalRange = env.ShaguTweaks.GetExtraActionRange
env.ShaguTweaks.GetExtraActionRange = function(kind, id)
  if kind == "spell" and id == 321 then rangeReads = rangeReads + 1 end
  return originalRange(kind, id)
end
FireEvent("PLAYER_TARGET_CHANGED")
assert(rangeReads == 1, "one query per spell for the whole target change")
rangeReads = 0
local savedKind, savedID = b.actionKind, b.actionID
b.actionKind, b.actionID = a.actionKind, a.actionID
local rangeDriver
for _, frame in ipairs(frames) do
  if frame.elapsed == 0 and frame.scripts.OnUpdate and not next(frame.events) then rangeDriver = frame end
end
assert(rangeDriver)
Call(rangeDriver, "OnUpdate", .2)
assert(rangeReads == 1 and b.icon.color[1] == .85)
assert(b.hotkey.color[1] == 1 and b.hotkey.color[2] == .1)
b.actionKind, b.actionID = savedKind, savedID
env.ShaguTweaks.GetExtraActionRange = originalRange
target = false
FireEvent("PLAYER_TARGET_CHANGED")
assert(a.icon.color[1] == 1 and a.icon.color[2] == 1)
assert(a.hotkey.color[1] == .6 and a.hotkey.color[2] == .6)
assert(b.hotkey.color[1] == .6 and b.hotkey.color[2] == .6)

-- Load the actual counter after both bars have already created their buttons.
assert(a.count.text == "" and b.count.text == "")
local api = env.ShaguTweaks.API
local owned = { [1001] = 1, [1002] = 6 }
local bagReads = 0
api.GetSpellReagents = function(id)
  if id == 321 then return { { itemID = 1001 }, { itemID = 1002 } } end
  if id == 123 then return { { itemID = 1002 } } end
end
api.GetItemCount = function(id, includeBank, includeUses)
  assert(includeBank == false and includeUses == false)
  bagReads = bagReads + 1
  return owned[id]
end
env.ShaguTweaks.hooksecurefunc = function(name) assert(name == "ActionButton_UpdateCount") end
local reagents = assert(loadfile(root .. "mods/actionbar-reagents.lua"))
setfenv(reagents, env)
reagents()
modules["Reagent Counter"]:enable()
assert(a.count.text == 1 and b.count.text == 6)
owned[1001], owned[1002] = 0, 4
FireEvent("BAG_UPDATE")
FireEvent("BAG_UPDATE")
assert(a.count.text == 1 and b.count.text == 6 and bagReads == 2)
local function RunBagRefresh()
  for _, frame in ipairs(frames) do
    if frame.shown and frame.scripts.OnUpdate and not next(frame.events) then Call(frame, "OnUpdate") end
  end
end
RunBagRefresh()
assert(a.count.text == 0 and b.count.text == 4)
local bIconWrites, bCountWrites = b.icon.textureWrites, b.count.textWrites
env.GetMacroSpell = function() return "Spell", "Rank", 123 end
FireEvent("UNIT_AURA", "target")
assert(a.actionID == 321)
FireEvent("UNIT_AURA", "player")
assert(a.actionID == 123 and a.count.text == 4 and b.count.textWrites == bCountWrites)
bagReads = 0
FireEvent("BAG_UPDATE")
FireEvent("UNIT_INVENTORY_CHANGED", "player")
RunBagRefresh()
assert(bagReads == 1 and b.icon.textureWrites == bIconWrites and b.count.textWrites == bCountWrites)
bagReads = 0
FireEvent("SPELL_UPDATE_COOLDOWN")
assert(bagReads == 1 and b.icon.textureWrites == bIconWrites and b.count.textWrites == bCountWrites)
env.GetMacroSpell = function() return "Spell", "Rank", 456 end
FireEvent("PLAYER_REGEN_DISABLED")
assert(a.count.text == "" and b.count.text == 4)
cursor = { "item", 888 }
Call(a, "OnReceiveDrag")
assert(a.count.text == 4)
for _, frame in ipairs(frames) do
  if frame.events.CURSOR_CHANGED then assert(not frame.events.UNIT_AURA and not frame.events.PLAYER_REGEN_DISABLED) end
end
shift = true
Call(a, "OnClick", "RightButton")
assert(a.count.text == "")

local macroBodies = { [8] = "/cast Spell A", [9] = "/cast Spell B", [19] = "/cast Spell B" }
env.MAX_ACCOUNT_MACROS = 18
env.GetMacroInfo = function(id)
  if macroBodies[id] then return "Duplicate", "macro-icon", macroBodies[id] end
end
env.GetMacroSpell = function() end
cursor = { "macro", 9 }
Call(a, "OnReceiveDrag")
assert(a.actions[1].macroBody == "/cast Spell B")
macroBodies[8], macroBodies[9] = macroBodies[9], macroBodies[8]
FireEvent("UPDATE_MACROS")
Call(a, "OnClick", "LeftButton")
assert(a.actions[1].macroSlot == 8 and casts[table.getn(casts)][1] == 8)

-- Editing the body must not bind to a same-named replacement or a macro in
-- the other scope. A fresh drop explicitly binds the edited macro again.
macroBodies[8] = "/cast Edited Spell"
FireEvent("UPDATE_MACROS")
local castCount = table.getn(casts)
Call(a, "OnClick", "LeftButton")
assert(table.getn(casts) == castCount and a.actionID == nil)
Call(a, "OnEnter")
assert(tooltip == "Drag the macro here again to restore this binding.")
cursor = { "macro", 8 }
Call(a, "OnReceiveDrag")
Call(a, "OnClick", "LeftButton")
assert(a.actions[1].macroBody == "/cast Edited Spell" and casts[table.getn(casts)][1] == 8)

-- Legacy bindings migrate only if the name identifies one macro in scope.
a.actions[1] = { kind = "macro", id = "Duplicate", macroSlot = 9 }
FireEvent("UPDATE_MACROS")
castCount = table.getn(casts)
Call(a, "OnClick", "LeftButton")
assert(table.getn(casts) == castCount and a.actions[1].macroBody == nil)
macroBodies[9] = nil
FireEvent("UPDATE_MACROS")
assert(a.actions[1].macroSlot == 8 and a.actions[1].macroBody == "/cast Edited Spell")
-- Macro buttons show the macro's name like the native bars.
assert(env[a:GetName() .. "Name"].text == "Duplicate")

-- Test the enabled module with real extra-bar dispatch, including keybinds.
local shoot, attack = 5019, 6603
api.autoattack, api.autoattackbook, api.actioninfo = true, true, true
api.GetSpellInfo = function(id) return tostring(id) end
api.IsAutoAttackSpell = function(id) return id == attack end
api.IsRangedAutoAttackSpell = function(id) return id == shoot end
env.strlower = string.lower
local noToggle = assert(loadfile(root .. "mods/no-toggle.lua"))
setfenv(noToggle, env)
noToggle()
modules["No Toggle Auto-Attack"]:enable()
cursor = { "spell", 8, "spell", shoot }
Call(a, "OnReceiveDrag")
Call(a, "OnClick", "LeftButton")
assert(casts[table.getn(casts)] == shoot)
FireEvent("START_AUTOREPEAT_SPELL")
assert(a.checked == 1)
castCount = table.getn(casts)
Call(a, "OnClick", "LeftButton")
env.ShaguTweaks.ExtraActionButton(6, 1, "down")
env.ShaguTweaks.ExtraActionButton(6, 1, "up")
assert(table.getn(casts) == castCount)
FireEvent("STOP_AUTOREPEAT_SPELL")
assert(a.checked == 0)
Call(a, "OnClick", "LeftButton")
assert(table.getn(casts) == castCount + 1 and casts[castCount + 1] == shoot)
cursor = { "spell", 8, "spell", attack }
Call(a, "OnReceiveDrag")
FireEvent("PLAYER_ENTER_COMBAT")
assert(a.checked == 1)
Call(a, "OnClick", "LeftButton")
assert(table.getn(casts) == castCount + 1)
FireEvent("PLAYER_LEAVE_COMBAT")
assert(a.checked == 0)
Call(a, "OnClick", "LeftButton")
assert(casts[castCount + 2] == attack)
currentSpell = attack
FireEvent("UNIT_SPELLCAST_START", "target")
assert(a.checked == 0)
FireEvent("UNIT_SPELLCAST_START", "player")
assert(a.checked == 1)
currentSpell = nil
FireEvent("UNIT_SPELLCAST_STOP", "player")
assert(a.checked == 0)
do
  local bar = env.ShaguTweaksExtraActionBar6
  local button = env.ShaguTweaksExtraActionBar6Button5
  local driver
  for _, frame in ipairs(frames) do
    if frame.events.SPELL_UPDATE_USABLE then driver = frame end
  end
  local usable, noMana = 1, nil
  env.IsUsableSpell = function() return usable, noMana end
  cursor = { "spell", 3, "spell", 123 }
  Call(button, "OnReceiveDrag")
  assert(bar and button.icon.color[1] == 1)
  local buffer, reads = cooldownBuffer, cooldownReads
  usable = nil
  env.event = "SPELL_UPDATE_USABLE"
  Call(driver, "OnEvent")
  assert(button.icon.color[1] == .4 and cooldownReads == reads, "usable events only repaint")
  noMana = 1
  env.event = "ACTIONBAR_UPDATE_USABLE"
  Call(driver, "OnEvent")
  assert(button.icon.color[1] == .5 and button.icon.color[3] == 1)
  env.event = "SPELL_UPDATE_COOLDOWN"
  Call(driver, "OnEvent")
  assert(cooldownReads > reads and cooldownBuffer == buffer, "cooldown reads share one table")
end

print("Extra action bars: layouts, saved actions, input, cooldowns, drag/drop, reagents, macro identity, and auto-attack passed")

local loadGryphons = assert(loadfile(root .. "mods/actionbar-df-gryphon.lua"))
setfenv(loadGryphons, env)
loadGryphons()
local gryphons = modules.Gryphons
local function EndCap()
  return {
    Hide = function(self) self.hidden = true end,
    SetTexture = function(self, path) self.path = path end,
    SetParent = function(self, parent) self.parent = parent end,
  }
end
local left, right = EndCap(), EndCap()
env.MainMenuBarLeftEndCap, env.MainMenuBarRightEndCap = left, right
local frameCount = table.getn(frames)
saved.gryphonStyle = "default"
gryphons:enable()
assert(table.getn(frames) == frameCount and not left.hidden and not right.hidden)
saved.gryphonStyle = "dragonflight"
local faction = "Horde"
env.UnitFactionGroup = function() return faction end
gryphons:enable()
local art = frames[table.getn(frames)]
assert(art.events.PLAYER_ENTERING_WORLD)
local function CheckArt(filename)
  Call(art, "OnEvent")
  assert(string.find(left.path, filename, 1, true) and left.path == right.path)
  assert(left.parent == art and right.parent == art)
end
CheckArt("df-wyvern")
faction = "Alliance"
CheckArt("df-gryphon")
gryphons.config["dragonfly.gryphon"] = "beta"
CheckArt("df-gryphon-beta")
saved.gryphonStyle = "hidden"
gryphons:enable()
assert(left.hidden and right.hidden and table.getn(frames) == frameCount + 1)
