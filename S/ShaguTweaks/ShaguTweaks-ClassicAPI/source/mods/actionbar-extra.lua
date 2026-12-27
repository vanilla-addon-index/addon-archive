local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API

local buttons, bars = {}, {}
local driver, macroRunner, ghost
local rangeDriver, bagDriver
local rangeResults = { spell = {}, item = {} }
local macroButtons, reagentCounts, cooldownInfo = {}, {}, {}
local unresolvedMacros = setmetatable({}, { __mode = "k" })
local dragSource
local isUnlockKeyDown, nativeDragHooked
local nativeGridButtons = {}
local nativeButtonPrefixes = {
  "ActionButton", "BonusActionButton", "MultiBarBottomLeftButton",
  "MultiBarBottomRightButton", "MultiBarLeftButton", "MultiBarRightButton",
}
local item, spell
local attacking, repeating
local buttonSize, spacing = 36, 6
local buttonCount = 12
local filledTexture = "Interface\\Buttons\\UI-Quickslot2"
local emptyTexture = "Interface\\Buttons\\UI-Quickslot"
local events = {
  "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE",
  "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE",
  "BAG_UPDATE", "BAG_UPDATE_COOLDOWN", "UNIT_INVENTORY_CHANGED",
  "UPDATE_MACROS", "UPDATE_BINDINGS", "GET_ITEM_INFO_RECEIVED",
  "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "CURSOR_CHANGED", "CURSOR_UPDATE",
  "PLAYER_TARGET_CHANGED",
}
local macroEvents = {
  MODIFIER_STATE_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true, PLAYER_FOCUS_CHANGED = true,
  PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, UPDATE_SHAPESHIFT_FORM = true,
  UPDATE_SHAPESHIFT_FORMS = true, UNIT_AURA = true, UNIT_DISPLAYPOWER = true,
}
local cooldownEvents = {
  SPELL_UPDATE_COOLDOWN = true, ACTIONBAR_UPDATE_COOLDOWN = true, BAG_UPDATE_COOLDOWN = true,
}
local usableEvents = { SPELL_UPDATE_USABLE = true, ACTIONBAR_UPDATE_USABLE = true }
local activeEvents = {
  ACTIONBAR_UPDATE_STATE = true,
  PLAYER_ENTER_COMBAT = true, PLAYER_LEAVE_COMBAT = true,
  START_AUTOREPEAT_SPELL = true, STOP_AUTOREPEAT_SPELL = true,
  UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true,
  UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_INTERRUPTED = true,
  UNIT_SPELLCAST_SUCCEEDED = true,
  UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_CHANNEL_STOP = true,
}

function ShaguTweaks.ForEachExtraActionButton(callback)
  for _, button in ipairs(buttons) do callback(button) end
end

local function PaintIcon(button, outOfRange)
  local r, g, b = button.usableR, button.usableG, button.usableB
  if outOfRange ~= button.outOfRange then
    if outOfRange then button.hotkey:SetVertexColor(1, .1, .1)
    else button.hotkey:SetVertexColor(.6, .6, .6) end
  end
  if r ~= button.iconR or g ~= button.iconG or b ~= button.iconB or outOfRange ~= button.outOfRange then
    button.iconR, button.iconG, button.iconB, button.outOfRange = r, g, b, outOfRange
    local paint = ShaguTweaks.PaintExtraActionRange
    if paint then paint(button, button.icon, outOfRange, r, g, b)
    else button.icon:SetVertexColor(r, g, b) end
  end
end

local function ScanRange()
  local query = ShaguTweaks.GetExtraActionRange
  local hasTarget = query and UnitExists("target")
  local watching
  for _, results in pairs(rangeResults) do
    for id in pairs(results) do results[id] = nil end
  end
  for _, button in ipairs(buttons) do
    local range
    local results = rangeResults[button.actionKind]
    local id = button.actionID
    if hasTarget and results and id and button:IsVisible() then
      watching = true
      range = results[id]
      if range == nil then
        range = query(button.actionKind, id)
        results[id] = range or false
      end
    end
    PaintIcon(button, range == 0)
  end
  if not watching and rangeDriver then rangeDriver:Hide() end
  return watching
end

local function RangeUpdate()
  this.elapsed = this.elapsed + (arg1 or 0)
  if this.elapsed < .2 then return end
  this.elapsed = 0
  ScanRange()
end

local function RefreshRange()
  if not ShaguTweaks.GetExtraActionRange or not ScanRange() then return end
  if not rangeDriver then
    rangeDriver = CreateFrame("Frame", nil, UIParent)
    rangeDriver.elapsed = 0
    rangeDriver:SetScript("OnUpdate", RangeUpdate)
  end
  rangeDriver:Show()
end

local function UpdateVisibility(button, showGrid)
  local show = showGrid or button.actions[button.index] ~= nil
  if show and not button:IsShown() then button:Show()
  elseif not show and button:IsShown() then button:Hide() end
end

local function ShowGrid()
  local always = _G.ALWAYS_SHOW_MULTIBARS
  if always == 1 or always == "1" or dragSource then return true end
  local kind = GetCursorInfo()
  return kind == "spell" or kind == "item" or kind == "macro"
end

local function UpdateGrid()
  local show = ShowGrid()
  for _, button in ipairs(buttons) do UpdateVisibility(button, show) end
end

local function BindingName(bar, index)
  return "STBAR" .. bar .. "BUTTON" .. index
end

local function StyleSlot(button, normal)
  if ShaguTweaks.StyleActionButton then
    ShaguTweaks.StyleActionButton(button, normal, true)
  else
    local border = ShaguTweaks.UIBorderOverride
    if border then ShaguTweaks.AddBorder(button, 3, border) end
    if ShaguTweaks.StyleFloatingActionButton then
      ShaguTweaks.StyleFloatingActionButton(button, normal)
    end
  end
end

local function RefreshSlotArtwork(button, filled)
  local texture = filled and filledTexture or emptyTexture
  local normal
  if ShaguTweaks.StyleActionButton then
    normal = button:GetNormalTexture()
    normal:SetTexture(texture)
  else
    -- Use the same texture setter as ActionButton_Update.
    button:SetNormalTexture(texture)
    normal = button:GetNormalTexture()
  end
  normal:SetVertexColor(1, 1, 1, filled and 1 or .5)
  StyleSlot(button, normal)
end

local function GetMacroIndex(action)
  local slot = action.macroSlot
  local body = action.macroBody
  if slot and body ~= nil then
    local name, _, currentBody = GetMacroInfo(slot)
    if name == action.id and currentBody == body then return slot end
  end
  if unresolvedMacros[action] then return end

  -- Macro indices can move. Use the saved name and body in the original
  -- scope, or require a unique name when migrating a name-only binding.
  local accountLimit = _G.MAX_ACCOUNT_MACROS
  local first = 1
  local last = math.max(36, _G.MAX_MACROS or 0, (accountLimit or 0) + (_G.MAX_CHARACTER_MACROS or 0))
  if slot and accountLimit then
    if slot <= accountLimit then last = accountLimit else first = accountLimit + 1 end
  end
  local match, matchedBody
  for index = first, last do
    local name, _, currentBody = GetMacroInfo(index)
    if name == action.id and type(currentBody) == "string" and (body == nil or currentBody == body) then
      if match then
        unresolvedMacros[action] = true
        return
      end
      match, matchedBody = index, currentBody
    end
  end
  if match then
    action.macroSlot, action.macroBody = match, matchedBody
    return match
  end
  unresolvedMacros[action] = true
end

local function DisplayAction(action)
  if action.kind ~= "macro" then return action.kind, action.id end
  local index = GetMacroIndex(action)
  if not index then return end
  local _, icon = GetMacroInfo(index)
  local spellID
  if _G.GetMacroSpell then _, _, spellID = GetMacroSpell(index) end
  if spellID and spellID > 0 then return "spell", spellID, icon end
  if _G.GetMacroItem then
    local _, link = GetMacroItem(index)
    if link then return "item", link, icon end
  end
  return "macro", index, icon
end

local function TrackMacro(button, isMacro)
  if isMacro == (macroButtons[button] ~= nil) then return end
  local hadMacros = next(macroButtons) ~= nil
  macroButtons[button] = isMacro or nil
  local hasMacros = next(macroButtons) ~= nil
  if hadMacros == hasMacros then return end
  local utils = _G.C_EventUtils
  for name in pairs(macroEvents) do
    if utils and utils.IsEventValid(name) then
      if hasMacros then driver:RegisterEvent(name)
      else driver:UnregisterEvent(name) end
    end
  end
end

local function RefreshCooldown(button, kind, id)
  local start, duration, enable
  if kind == "spell" then
    local cooldown = spell.GetSpellCooldown(id, cooldownInfo)
    if cooldown then
      start, duration, enable = cooldown.startTime, cooldown.duration, cooldown.isEnabled and 1 or 0
    end
  elseif kind == "item" then
    start, duration, enable = GetItemCooldown(id)
  end
  start, duration, enable = start or 0, duration or 0, enable or 0
  if button.start ~= start or button.duration ~= duration or button.enable ~= enable then
    button.start, button.duration, button.enable = start, duration, enable
    CooldownFrame_SetTimer(button.cooldown, start, duration, enable)
  end
end

local function RefreshActive(button)
  local checked
  local id = button.actionID
  if button.actionKind == "spell" and id then
    checked = (attacking and API.IsAutoAttackSpell and API.IsAutoAttackSpell(id))
      or (repeating and API.IsRangedAutoAttackSpell and API.IsRangedAutoAttackSpell(id))
      or (spell.IsCurrentSpell and spell.IsCurrentSpell(id))
  end
  button:SetChecked((checked == true or checked == 1) and 1 or 0)
end

local function SetUsableColor(button, red, green, blue)
  button.usableR, button.usableG, button.usableB = red, green, blue
  PaintIcon(button, button.outOfRange == true)
end

local function GetSpellColor(id)
  local usable, noMana = IsUsableSpell(id)
  if noMana then return .5, .5, 1 end
  if not usable then return .4, .4, .4 end
  return 1, 1, 1
end

local function Refresh(button, counts, deferRange)
  local action = button.actions[button.index]
  TrackMacro(button, action and action.kind == "macro" or false)
  local kind, id
  local icon, count
  local red, green, blue = 1, 1, 1
  if action then
    local macroIcon
    kind, id, macroIcon = DisplayAction(action)
    icon = macroIcon
    if kind == "spell" then
      local _, _, spellIcon = GetSpellInfo(id)
      icon = icon or spellIcon
      red, green, blue = GetSpellColor(id)
    elseif kind == "item" then
      icon = icon or item.GetItemIconByID(id)
      count = item.GetItemCount(id)
      if count == 0 then red, green, blue = .4, .4, .4 end
    end
    icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark"
  end
  if not button.iconReady or button.iconTexture ~= icon then
    button.iconReady, button.iconTexture = true, icon
    button.icon:SetTexture(icon)
    if icon then button.icon:Show() else button.icon:Hide() end
  end
  SetUsableColor(button, red, green, blue)
  local reagentCount
  if kind == "spell" and ShaguTweaks.GetExtraActionReagentCount then
    reagentCount = ShaguTweaks.GetExtraActionReagentCount(button, id, counts)
  end
  local displayCount = reagentCount or (count and count > 1 and count) or ""
  -- Native bars show the macro's name; the saved id is that name.
  local label = action and action.kind == "macro" and action.id or ""
  if button.macroLabel ~= label and button.macroName then
    button.macroLabel = label
    button.macroName:SetText(label)
  end
  if button.displayCount ~= displayCount then
    button.displayCount = displayCount
    button.count:SetText(displayCount)
  end
  local filled = action ~= nil
  if button.filled ~= filled then
    button.filled = filled
    RefreshSlotArtwork(button, filled)
  end
  RefreshCooldown(button, kind, id)
  UpdateVisibility(button, filled or ShowGrid())
  local changed = kind ~= button.actionKind or id ~= button.actionID
  if changed then
    button.actionKind, button.actionID = kind, id
    if ShaguTweaks.UpdateExtraActionCastProgress then ShaguTweaks.UpdateExtraActionCastProgress(button) end
    if ShaguTweaks.UpdateExtraActionProc then ShaguTweaks.UpdateExtraActionProc(button) end
    if not deferRange then RefreshRange() end
  end
  RefreshActive(button)
  return changed
end

local function RefreshBinding(button)
  local key = GetBindingKey(button.binding)
  button.hotkey:SetText(key and GetBindingText(key, "KEY_", 1) or "")
end

local function RefreshTooltip(button)
  local action = button.actions[button.index]
  if not action then return end
  if GetCVar("UberTooltips") == "1" and GameTooltip_SetDefaultAnchor then
    GameTooltip_SetDefaultAnchor(GameTooltip, button)
  else
    GameTooltip:SetOwner(button, button.vertical and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
  end
  if action.kind == "spell" then
    GameTooltip:SetSpellByID(action.id, action.pet, true)
  elseif action.kind == "item" then
    GameTooltip:SetItemByID(action.id)
  else
    GameTooltip:SetText(action.id)
    if not GetMacroIndex(action) then
      GameTooltip:AddLine(T["Drag the macro here again to restore this binding."], 1, .8, 0)
    end
  end
  GameTooltip:Show()
end

local function StopDrag()
  dragSource = nil
  if ghost then
    ghost:SetScript("OnUpdate", nil)
    ghost:Hide()
  end
  driver:SetScript("OnUpdate", nil)
  driver:UnregisterEvent("GLOBAL_MOUSE_UP")
  -- Release only the grid references this drag owns.
  for index = table.getn(nativeGridButtons), 1, -1 do
    ActionButton_HideGrid(table.remove(nativeGridButtons, index))
  end
  UpdateGrid()
end

local function MoveAction(button)
  local source = dragSource
  StopDrag()
  if source == button then return end
  source.actions[source.index], button.actions[button.index] =
    button.actions[button.index], source.actions[source.index]
  Refresh(source, nil, true)
  Refresh(button, nil, true)
  RefreshRange()
end

local function IsNativeButton(button)
  local name = button and button.GetName and button:GetName()
  if not name then return end
  for _, prefix in ipairs(nativeButtonPrefixes) do
    if string.find(name, "^" .. prefix .. "%d+$") then return true end
  end
end

local function BarsLocked()
  return LOCK_ACTIONBAR == "1" or LOCK_ACTIONBAR == 1
end

local function CanUnlockDrag()
  return isUnlockKeyDown and isUnlockKeyDown()
end

local function IsPetOrStanceButton(button)
  local name = button.GetName and button:GetName()
  return name and (string.find(name, "^PetActionButton%d+$") or string.find(name, "^ShapeshiftButton%d+$"))
end

local function PlaceOnNativeButton(source, target)
  if not target:IsVisible() or not _G.GetActionInfo then return end
  local slot = ActionButton_GetPagedID(target)
  if not slot or slot < 1 or slot > 120 then return end
  if GetCursorInfo() or CursorHasItem() or CursorHasSpell() or SpellIsTargeting() then return end

  local action = source.actions[source.index]
  local id = action.id
  if action.kind == "spell" and _G.FindSpellBookSlotByID then
    local bookSlot, book = FindSpellBookSlotByID(id)
    if bookSlot then PickupSpell(bookSlot, book) end
  elseif action.kind == "item" and item.PickupItem then
    item.PickupItem(id)
  elseif action.kind == "macro" then
    id = GetMacroIndex(action)
    if id then PickupMacro(id) end
  end
  local kind, cursorID, _, spellID = GetCursorInfo()
  if kind ~= action.kind or (spellID or cursorID) ~= id then
    if kind then ClearCursor() end
    return
  end

  local previousKind, previousID = GetActionInfo(slot)
  if previousKind == kind and previousID == id then
    ClearCursor()
    return
  end
  PlaceAction(slot)
  local placedKind, placedID = GetActionInfo(slot)
  if placedKind == kind and placedID == id then
    source.actions[source.index] = nil
    Refresh(source)
  else
    ClearCursor()
  end
end

local function CompleteDrag()
  -- Without a native cursor payload, FrameXML can omit OnReceiveDrag.
  local target = GetMouseFocus()
  if target and target.stActionBarMouseoverHotspot and _G.GetMouseFoci then
    target = nil
    for _, frame in ipairs(GetMouseFoci()) do
      if not frame.stActionBarMouseoverHotspot then
        target = frame
        break
      end
    end
  end
  local source = dragSource
  if target and target.stExtraActionButton then
    if target:IsVisible() then
      MoveAction(target)
      return
    end
  elseif IsNativeButton(target) then
    PlaceOnNativeButton(source, target)
  -- ClassicAPI can also send mouse-up on focus loss. Require a drop target
  -- so releasing outside the game window does not clear the action.
  elseif target and not IsPetOrStanceButton(target)
    and not GetCursorInfo() and not CursorHasItem() and not CursorHasSpell() and not SpellIsTargeting() then
    source.actions[source.index] = nil
    Refresh(source)
  end
  StopDrag()
end

local function FinishDrag()
  if not dragSource then return end
  -- Give OnReceiveDrag and OnClick the rest of this mouse dispatch.
  driver:SetScript("OnUpdate", CompleteDrag)
end

local function FollowCursor()
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

local function StartDrag()
  if BarsLocked() and not CanUnlockDrag() then return end
  local action = this.actions[this.index]
  if dragSource or not action or GetCursorInfo() or CursorHasItem() or SpellIsTargeting() then return end
  if not ghost then
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetWidth(buttonSize)
    ghost:SetHeight(buttonSize)
    ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
    ghost.icon:SetAllPoints(ghost)
  end
  dragSource = this
  for _, prefix in ipairs(nativeButtonPrefixes) do
    for index = 1, buttonCount do
      local button = _G[prefix .. index]
      if button then
        ActionButton_ShowGrid(button)
        table.insert(nativeGridButtons, button)
      end
    end
  end
  UpdateGrid()
  GameTooltip:Hide()
  ghost.icon:SetTexture(this.icon:GetTexture())
  FollowCursor()
  ghost:SetScript("OnUpdate", FollowCursor)
  ghost:Show()
  local utils = _G.C_EventUtils
  if utils and utils.IsEventValid("GLOBAL_MOUSE_UP") then driver:RegisterEvent("GLOBAL_MOUSE_UP") end
end

local function Drop(button)
  if dragSource then
    MoveAction(button)
    return true
  end

  local kind, id, book, spellID = GetCursorInfo()
  local action
  if kind == "spell" and spellID and spellID > 0 then
    action = { kind = kind, id = spellID, pet = book == "pet" or nil }
  elseif kind == "item" and id and id > 0 then
    action = { kind = kind, id = id }
  elseif kind == "macro" and id then
    local name, _, body = GetMacroInfo(id)
    if name and type(body) == "string" then
      action = { kind = kind, id = name, macroSlot = id, macroBody = body }
    end
  end
  if action then
    -- ClearCursor returns the dragged object to its native source.
    button.actions[button.index] = action
    ClearCursor()
    Refresh(button)
    UpdateGrid()
    return true
  end
  return kind or CursorHasItem() or CursorHasSpell() or (GetCursorMoney() or 0) > 0
end

local function Activate(button, mouseButton)
  local action = button.actions[button.index]
  if not action then return end
  if action.kind == "spell" then
    if not ShaguTweaks.IsAutoAttackAlreadyActive or not ShaguTweaks.IsAutoAttackAlreadyActive(action.id) then
      CastSpellByID(action.id)
    end
  elseif action.kind == "item" then
    item.UseItemByName(action.id)
  else
    if MacroFrame_SaveMacro then MacroFrame_SaveMacro() end
    local index = GetMacroIndex(action)
    if index then
      macroRunner:SetAttribute("macro", index)
      macroRunner:Click(mouseButton)
    end
  end
  RefreshActive(button)
end

local function Click()
  RefreshActive(this)
  if dragSource then return end
  if Drop(this) then return end
  if arg1 == "RightButton" and API.IsShiftKeyDown() then
    this.actions[this.index] = nil
    GameTooltip:Hide()
    Refresh(this)
    return
  end
  Activate(this, arg1)
end

local function ReceiveDrag()
  Drop(this)
end

local function ClearReagentCounts()
  for itemID in pairs(reagentCounts) do reagentCounts[itemID] = nil end
end

local function RefreshAfterBagChanges()
  bagDriver:Hide()
  ClearReagentCounts()
  local changed
  for _, button in ipairs(buttons) do
    if button.actions[button.index] and Refresh(button, reagentCounts, true) then changed = true end
  end
  if changed then RefreshRange() end
end

local function OnEvent()
  if activeEvents[event] then
    if string.find(event, "^UNIT_SPELLCAST_") and arg1 ~= "player" then return end
    if event == "PLAYER_ENTER_COMBAT" then attacking = true
    elseif event == "PLAYER_LEAVE_COMBAT" then attacking = nil
    elseif event == "START_AUTOREPEAT_SPELL" then repeating = true
    elseif event == "STOP_AUTOREPEAT_SPELL" then repeating = nil end
    for _, button in ipairs(buttons) do
      if button.actionKind == "spell" then RefreshActive(button) end
    end
    return
  end
  if event == "GLOBAL_MOUSE_UP" then
    if arg1 == "LeftButton" then FinishDrag() end
    return
  end
  if event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID"
    or event == "CURSOR_CHANGED" or event == "CURSOR_UPDATE" then
    UpdateGrid()
    return
  end
  if event == "BAG_UPDATE" or event == "UNIT_INVENTORY_CHANGED" then
    if event == "BAG_UPDATE" or arg1 == "player" then bagDriver:Show() end
    return
  end
  if (event == "UNIT_AURA" or event == "UNIT_DISPLAYPOWER") and arg1 ~= "player" then return end
  if event == "UPDATE_MACROS" or event == "PLAYER_ENTERING_WORLD" then
    for action in pairs(unresolvedMacros) do unresolvedMacros[action] = nil end
  end
  ClearReagentCounts()
  local rangeChanged
  if macroEvents[event] then
    for button in pairs(macroButtons) do
      if Refresh(button, reagentCounts, true) then rangeChanged = true end
    end
    if rangeChanged then RefreshRange() end
    return
  end
  local enteringWorld = event == "PLAYER_ENTERING_WORLD"
  if enteringWorld then
    attacking, repeating = nil, nil
    UpdateGrid()
  end
  for _, button in ipairs(buttons) do
    -- The styling modules can load after the extra buttons are created.
    if enteringWorld then StyleSlot(button, button:GetNormalTexture()) end
    if event == "UPDATE_BINDINGS" or enteringWorld then RefreshBinding(button) end
    if event ~= "UPDATE_BINDINGS" and button.actions[button.index] then
      if cooldownEvents[event] and not macroButtons[button] then
        RefreshCooldown(button, button.actionKind, button.actionID)
      elseif usableEvents[event] and not macroButtons[button] then
        if button.actionKind == "spell" then SetUsableColor(button, GetSpellColor(button.actionID)) end
      elseif Refresh(button, reagentCounts, true) then
        rangeChanged = true
      end
    end
  end
  if rangeChanged or enteringWorld or event == "PLAYER_TARGET_CHANGED" then RefreshRange() end
end

function ShaguTweaks.ExtraActionButton(bar, index, state)
  local button = bars[bar] and bars[bar][index]
  if not button or not button:IsVisible() then return end
  local onDown = GetCVar("ActionButtonUseKeyDown") == "1"
  if state == "down" then
    button:SetButtonState("PUSHED")
    if onDown then Activate(button, "LeftButton") end
  elseif state == "up" then
    button:SetButtonState("NORMAL")
    if not onDown then Activate(button, "LeftButton") end
  end
end

local function Setup()
  if driver then return true end
  item, spell = _G.C_Item, _G.C_Spell
  if not item or not item.UseItemByName or not item.GetItemCount or not item.GetItemIconByID
    or not spell or not spell.GetSpellCooldown or not _G.GetCursorInfo or not _G.CastSpellByID
    or not _G.IsUsableSpell or not _G.GetItemCooldown or not _G.GetSpellInfo
    or not GameTooltip.SetSpellByID or not GameTooltip.SetItemByID then
    return
  end
  macroRunner = CreateFrame("Button", nil, UIParent)
  if not macroRunner.SetAttribute then return end
  macroRunner:SetAttribute("type", "macro")
  macroRunner:EnableMouse(false)

  driver = CreateFrame("Frame")
  driver:SetScript("OnEvent", OnEvent)
  bagDriver = CreateFrame("Frame")
  bagDriver:Hide()
  bagDriver:SetScript("OnUpdate", RefreshAfterBagChanges)
  local utils = _G.C_EventUtils
  for _, name in ipairs(events) do
    if not utils or utils.IsEventValid(name) then driver:RegisterEvent(name) end
  end
  for name in pairs(activeEvents) do
    if not utils or utils.IsEventValid(name) then
      if API.RegisterUnitEvent and string.find(name, "^UNIT_SPELLCAST_") then API.RegisterUnitEvent(driver, name, "player")
      else driver:RegisterEvent(name) end
    end
  end
  ShaguTweaks.hooksecurefunc("MultiActionBar_UpdateGridVisibility", UpdateGrid)
  return true
end

local function CreateBar(number)
  if not Setup() then
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00ShaguTweaks:|r " .. T["Update ClassicAPI to use the extra action bars."])
    return
  end
  ShaguTweaks_config.ExtraActionBarSlots = ShaguTweaks_config.ExtraActionBarSlots or {}
  local saved = ShaguTweaks_config.ExtraActionBarSlots
  saved[number] = saved[number] or {}
  local frame = CreateFrame("Frame", "ShaguTweaksExtraActionBar" .. number, UIParent)
  local horizontal = number == 6
  local length = buttonCount * (buttonSize + spacing) - spacing
  frame:SetWidth(horizontal and length or buttonSize)
  frame:SetHeight(horizontal and buttonSize or length)
  frame:SetClampedToScreen(true)
  if ShaguTweaks.HookScript then ShaguTweaks.HookScript(frame, "OnShow", RefreshRange) end
  if horizontal then
    frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 195)
  else
    frame:SetPoint("RIGHT", UIParent, "RIGHT", -104, 0)
  end
  bars[number] = {}
  for index = 1, buttonCount do
    local name = frame:GetName() .. "Button" .. index
    local button = CreateFrame("CheckButton", name, frame, "ActionButtonTemplate")
    button.stExtraActionButton = true
    button.vertical = not horizontal
    button.actions, button.index, button.binding = saved[number], index, BindingName(number, index)
    local offset = (index - 1) * (buttonSize + spacing)
    button:SetWidth(buttonSize)
    button:SetHeight(buttonSize)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", horizontal and offset or 0, horizontal and 0 or -offset)

    button.icon = _G[name .. "Icon"]
    button.cooldown = _G[name .. "Cooldown"]
    button.hotkey = _G[name .. "HotKey"]
    button.count = _G[name .. "Count"]
    button.macroName = _G[name .. "Name"]
    if button.macroName and ShaguTweaks.hideMacroText then button.macroName:SetAlpha(0) end

    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnDragStart", StartDrag)
    button:SetScript("OnDragStop", FinishDrag)
    button:SetScript("OnReceiveDrag", ReceiveDrag)
    button:SetScript("OnClick", Click)
    button:SetScript("OnEnter", function() RefreshTooltip(this) end)
    button:SetScript("OnLeave", function()
      if GameTooltip:IsOwned(this) then GameTooltip:Hide() end
    end)
    ShaguTweaks.HookScript(button, "OnHide", function()
      this:SetButtonState("NORMAL")
      if GameTooltip:IsOwned(this) then GameTooltip:Hide() end
    end)
    bars[number][index] = button
    table.insert(buttons, button)
    Refresh(button, nil, true)
    RefreshBinding(button)
    if ShaguTweaks.RegisterExtraActionProc then ShaguTweaks.RegisterExtraActionProc(button) end
  end
  RefreshRange()
end

for bar = 6, 7 do
  local number = bar
  local title = T["Action Bar " .. number]
  _G["BINDING_HEADER_STBAR" .. number] = title
  for index = 1, buttonCount do
    _G["BINDING_NAME_" .. BindingName(number, index)] = string.format(T["%s Button %d"], title, index)
  end
  local module = ShaguTweaks:register({
    title = title,
    description = number == 6 and T["Adds a horizontal bar with 12 independent action slots."]
      or T["Adds a vertical bar with 12 independent action slots."],
    expansions = { ["vanilla"] = true },
    category = T["Action Bar"],
    enabled = nil,
  })
  module.enable = function() CreateBar(number) end
end

local unlockModule = ShaguTweaks:register({
  title = T["Hold to Unlock Action Bars"],
  description = T["Hold the selected key to drag an action button while action bars are locked."],
  expansions = { vanilla = true },
  category = T["Action Bar"],
  enabled = true,
  key = "actionBarUnlock",
  labels = { T["Disabled"], T["Hold Shift"], T["Hold Ctrl"], T["Hold Alt"] },
  values = { "disabled", "shift", "ctrl", "alt" },
  default = "shift",
})

local unlockKeys = { shift = API.IsShiftKeyDown, ctrl = API.IsControlKeyDown, alt = API.IsAltKeyDown }

local function WrapNativeDrag(button)
  local original = button:GetScript("OnDragStart")
  if not original then return end
  button:SetScript("OnDragStart", function(a1, a2)
    if not BarsLocked() or not CanUnlockDrag() then return original(a1, a2) end
    local locked = LOCK_ACTIONBAR
    LOCK_ACTIONBAR = nil
    local ok, message = pcall(original, a1, a2)
    LOCK_ACTIONBAR = locked
    if not ok then error(message, 0) end
  end)
end

unlockModule.enable = function(self)
  isUnlockKeyDown = unlockKeys[ShaguTweaks_config.actionBarUnlock or self.default]
  if nativeDragHooked or not isUnlockKeyDown then return end
  nativeDragHooked = true
  for _, prefix in ipairs(nativeButtonPrefixes) do
    for index = 1, buttonCount do
      local button = _G[prefix .. index]
      if button then WrapNativeDrag(button) end
    end
  end
end

unlockModule.disable = function() isUnlockKeyDown = nil end
