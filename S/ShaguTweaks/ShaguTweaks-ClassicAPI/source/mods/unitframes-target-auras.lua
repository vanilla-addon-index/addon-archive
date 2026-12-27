local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API
local Auras = ShaguTweaks.Auras

local TITLE = T["Target Auras"]
local RESIZE_BUFFS = T["Target Buffs Resize Mine"]
local BUFFS, DEBUFFS = T["Buffs"], T["Debuffs"]
local STANDALONE = "TargetFrameBuff"

local MAX_BUFFS, MAX_DEBUFFS, AURA_SIZE = 32, 16, 21
local TIMER_INTERVAL, TOOLTIP_INTERVAL, TEST_INTERVAL = .2, 1, 1
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local module = ShaguTweaks:register({
  title = TITLE,
  description = T["Shows up to 32 buffs and 16 debuffs on the target frame with countdowns, stacks and casters. Hold Ctrl+Shift+Alt to drag the buffs or debuffs; right-click with those keys held to reset them. Type /targetauras test to preview the layout."],
  expansions = { ["vanilla"] = true },
  category = TITLE,
  enabled = nil,
  conflicts = STANDALONE,
  unavailable = function()
    if IsAddOnLoaded(STANDALONE) then
      return T["Disable the TargetFrameBuff addon to use this module."]
    end
  end,
})

local options = Auras.CreateOptions(TITLE, "targetauras")

Auras.AddOptions(options, {
  { field = "timers", title = T["Target Auras Countdown Text"], enabled = true,
    description = T["Shows the remaining time on target buffs and debuffs."] },
  { field = "highlight", section = BUFFS, title = T["Target Buffs Highlight Removable"], enabled = true,
    description = T["Adds a gold border to enemy buffs you can remove."] },
  { field = "bigbuffs", section = BUFFS, title = RESIZE_BUFFS,
    description = T["Uses Target Buffs Mine Size for buffs from you and your pet."] },
  { field = "sweeps", title = T["Target Auras Cooldown Sweeps"],
    description = T["Adds a reverse cooldown sweep to target buffs and debuffs."] },
  { field = "bigdebuffs", section = DEBUFFS, title = T["Target Debuffs Resize Mine"],
    description = T["Uses Target Debuffs Mine Size for debuffs from you and your pet."] },
  { field = "onlymine", section = DEBUFFS, title = T["Target Debuffs Only Mine"],
    description = T["Shows only debuffs from you and your pet."] },
}, {
  { field = "timerSize", title = T["Target Auras Countdown Size"], min = 6, max = 20, default = 9,
    description = T["Sets the font size of the countdown text."] },
  { field = "warning", title = T["Target Auras Countdown Warning"], min = 0, max = 30, default = 5,
    description = T["Turns the countdown red at this many seconds left."] },
  { field = "maxBuffs", section = BUFFS, title = T["Target Buffs Limit"], min = 0, max = MAX_BUFFS, default = MAX_BUFFS,
    description = T["Sets the most buffs shown."] },
  { field = "maxDebuffs", section = DEBUFFS, title = T["Target Debuffs Limit"], min = 0, max = MAX_DEBUFFS, default = MAX_DEBUFFS,
    description = T["Sets the most debuffs shown. At 16, extra debuffs use free buff slots."] },
  { field = "debuffSize", section = DEBUFFS, title = T["Target Debuffs Size"], min = 17, max = 27, default = AURA_SIZE,
    description = T["Sets the size of debuffs."] },
  { field = "ownDebuffSize", section = DEBUFFS, title = T["Target Debuffs Mine Size"], min = 17, max = 27, default = AURA_SIZE,
    description = T["Sets the size of debuffs from you and your pet. Requires Target Debuffs Resize Mine."] },
  { field = "buffSize", section = BUFFS, title = T["Target Buffs Size"], min = 17, max = 27, default = AURA_SIZE,
    description = T["Sets the size of buffs."] },
  { field = "ownBuffSize", section = BUFFS, title = T["Target Buffs Mine Size"], min = 17, max = 27, default = AURA_SIZE,
    description = T["Sets the size of buffs from you and your pet. Requires Target Buffs Resize Mine."] },
  { field = "buffsPerRow", section = BUFFS, title = T["Target Buffs per Row"], min = 0, max = MAX_BUFFS, default = 0,
    description = T["Sets the buffs in each row. 0 uses rows of 5, 11, 11 and 5."] },
  { field = "debuffsPerRow", section = DEBUFFS, title = T["Target Debuffs per Row"], min = 0, max = MAX_DEBUFFS, default = 0,
    description = T["Sets the debuffs in each row. 0 uses rows of 4, 4 and 8."] },
  { field = "spacing", title = T["Target Auras Icon Spacing"], min = -1, max = 12, default = -1,
    description = T["Sets the gap between icons and rows. -1 uses 3 across and 2 between rows."] },
})

local settings, positions = {}, {}

local function ImportStandalone(config)
  local saved = _G.TargetFrameBuffDB
  if config.TargetAuras or type(saved) ~= "table" then return end
  local function Offset(key)
    local value = tonumber(saved[key])
    return value and value - value == 0 and value or 0
  end
  config.TargetAuras = {
    buffX = Offset("buffOffsetX"), buffY = Offset("buffOffsetY"),
    debuffX = Offset("debuffOffsetX"), debuffY = Offset("debuffOffsetY"),
  }
  config[TITLE] = 1
  for _, toggle in ipairs(options.toggles) do
    if type(saved[toggle.field]) == "boolean" then
      config[toggle.title] = saved[toggle.field] and 1 or 0
    end
  end
  config[RESIZE_BUFFS] = nil
  for _, slider in ipairs(options.sliders) do
    config.overwrites[slider.key] = Auras.ReadNumber(slider, saved[slider.field])
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00ShaguTweaks:|r "
    .. T["TargetFrameBuff settings were copied to Target Auras. Disable the TargetFrameBuff addon and reload to use them."])
end

ShaguTweaks.MigrateTargetAuras = function(config)
  ImportStandalone(config)
  local size = config.overwrites["targetauras.ownBuffSize"]
  if config[RESIZE_BUFFS] == nil and size and size ~= AURA_SIZE then config[RESIZE_BUFFS] = 1 end
end

local driver
local buffRow = {
  buttons = {}, margin = 0, point = "BOTTOMLEFT", relativePoint = "TOPLEFT", direction = 1,
  x = 5, y = -10, xKey = "buffX", yKey = "buffY", lift = 0,
  perRowField = "buffsPerRow", starts = { 1, 6, 17, 28 },
}
local debuffRow = {
  buttons = {}, margin = 0, point = "TOPLEFT", relativePoint = "BOTTOMLEFT", direction = -1,
  x = 5, y = 32, xKey = "debuffX", yKey = "debuffY", lift = 0,
  perRowField = "debuffsPerRow", starts = { 1, 5, 9 },
}
local rows = { buffRow, debuffRow }

local slots, auraData = {}, {}
local buttonsByID, changedIDs = {}, {}
local activeTimers, activeTimerCount, timerElapsed = {}, 0, 0
local allHaveIDs, fullRefresh, running
local drag, sweeps = {}, nil
local hovered, tooltipActive, tooltipElapsed
local removableColor = { r = 1, g = .82, b = 0 }

local testMode, testBuffs, testDebuffs, testStart, testElapsed = false, MAX_BUFFS, MAX_DEBUFFS, 0, 0

local OnUpdate

local function RefreshDriver()
  local needed = (drag.row or fullRefresh or next(changedIDs)
    or TargetFrame:IsShown() and (testMode or activeTimerCount > 0
      or hovered and tooltipActive)) and true or false
  if running == needed then return end
  running = needed
  driver:SetScript("OnUpdate", needed and OnUpdate or nil)
end

local function QueueRefresh()
  fullRefresh = true
  RefreshDriver()
end

local function ClearRequests()
  fullRefresh = nil
  for id in pairs(changedIDs) do changedIDs[id] = nil end
end

local function GetOffsets(row)
  local x, y = positions[row.xKey] or 0, positions[row.yKey] or 0
  if x == 0 and y == 0 then y = row.lift end
  return x, y
end

local function PositionRow(row)
  local x, y = GetOffsets(row)
  y = y + row.direction * row.margin
  if row.appliedX == x and row.appliedY == y then return end
  row.appliedX, row.appliedY = x, y
  local anchor = row.buttons[1]
  anchor:ClearAllPoints()
  anchor:SetPoint(row.point, TargetFrame, row.relativePoint, row.x + x, row.y + y)
  return true
end

local function SpaceRow(row)
  local perRow, spacing, buttons = settings[row.perRowField], settings.spacing, row.buttons
  local changed = row.perRow ~= perRow or row.spacing ~= spacing
  row.perRow, row.spacing = perRow, spacing
  local across = spacing == -1 and 3 or spacing
  local gap = spacing == -1 and 2 or spacing
  local stop = table.getn(buttons) + 1
  local first, line, margin, previous = 1, 1, 0, nil
  while first < stop do
    local button, tallest = buttons[first], 0
    local nextFirst = math.min(stop, perRow == 0 and (row.starts[line + 1] or stop) or first + perRow)
    for index = first, nextFirst - 1 do
      if index <= row.count then tallest = math.max(tallest, buttons[index].auraSlot) end
      if changed and index > first then
        buttons[index]:ClearAllPoints()
        buttons[index]:SetPoint("LEFT", buttons[index - 1], "RIGHT", across, 0)
      end
    end
    local lineMargin = tallest > 0 and (tallest - button.auraSlot) / 2 or 0
    if previous then
      local offset = row.direction * (gap + margin + lineMargin)
      if changed or button.auraOffset ~= offset then
        button.auraOffset = offset
        button:ClearAllPoints()
        button:SetPoint(row.point, previous, row.relativePoint, 0, offset)
      end
    else
      row.margin = lineMargin
    end
    first, line, margin, previous = nextFirst, line + 1, lineMargin, button
  end
  PositionRow(row)
end

local function NotifyLayout()
  if ShaguTweaks.OnTargetAurasChanged then ShaguTweaks.OnTargetAurasChanged() end
end

local function ClearDrag()
  if not drag.row then return end
  drag.row, drag.button = nil, nil
  sweeps.SetDragging(false)
end

local function StopDrag()
  ClearDrag()
  NotifyLayout()
  RefreshDriver()
end

local function ResetRow(row)
  positions[row.xKey], positions[row.yKey] = nil, nil
  PositionRow(row)
  if drag.row == row then StopDrag() else NotifyLayout() end
end

ShaguTweaks.LiftTargetBuffs = function(height)
  buffRow.lift = height
  if driver and PositionRow(buffRow) then NotifyLayout() end
end

local function MoveDrag()
  local row = drag.row
  local x, y = GetCursorPosition()
  local scale = row.buttons[1]:GetEffectiveScale()
  positions[row.xKey] = drag.offsetX + (x - drag.cursorX) / scale
  positions[row.yKey] = drag.offsetY + (y - drag.cursorY) / scale
  if PositionRow(row) then
    for index = 1, row.count do row.buttons[index]:GetLeft() end
  end
end

local function AuraDragStart()
  if drag.row or not API.AreMoveModifiersDown() then return end
  local row = this.auraRow
  drag.row, drag.button = row, this
  drag.cursorX, drag.cursorY = GetCursorPosition()
  drag.offsetX, drag.offsetY = GetOffsets(row)
  if GameTooltip:IsOwned(this) then GameTooltip:Hide() end
  sweeps.SetDragging(true)
  RefreshDriver()
end

local function AuraDragStop()
  if drag.button ~= this then return end
  if TargetFrame:IsShown() and this:IsShown() then MoveDrag() end
  StopDrag()
end

local function AuraMouseUp()
  if arg1 == "RightButton" and API.AreMoveModifiersDown() then
    ResetRow(this.auraRow)
  elseif this.auraOriginalMouseUp then
    this.auraOriginalMouseUp()
  end
end

local function AnchorRegion(region, button, inset)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
  region:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
end

local function SizeAura(button, size)
  local palette = button.ShaguTweaks_border
  if button.auraSize == size and button.auraPalette == palette then return end
  button.auraSize, button.auraPalette = size, palette
  local slot = math.max(AURA_SIZE, size)
  local inset = (slot - size) / 2
  button.auraInset, button.auraSlot = inset, slot
  button:SetWidth(slot)
  button:SetHeight(slot)
  AnchorRegion(button.auraTexture, button, inset)
  if button.sweep then AnchorRegion(button.sweep, button, inset) end
  if palette then AnchorRegion(palette, button, inset - 3) end
  button.auraCount:ClearAllPoints()
  button.auraCount:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1 - inset, inset - 1)
  button.auraBorder:SetWidth(size + 2)
  button.auraBorder:SetHeight(size + 2)
end

local function UpdateTimer(button, now)
  local timer = button.auraTimer
  if button.timerSize ~= settings.timerSize then
    button.timerSize = settings.timerSize
    timer:SetFont(FONT, settings.timerSize, "OUTLINE")
  end
  local remaining = button.expiration - now
  local text = Auras.FormatTime(remaining)
  if button.timerText ~= text then
    button.timerText = text
    timer:SetText(text)
    timer:Show()
  end
  local warning = remaining <= settings.warning
  if button.timerWarning ~= warning then
    button.timerWarning = warning
    local other = warning and .1 or 1
    timer:SetTextColor(1, other, other)
  end
end

local function StopTimer(button)
  if activeTimers[button] then
    activeTimers[button] = nil
    activeTimerCount = activeTimerCount - 1
  end
  if button.timerText then
    button.timerText = nil
    button.auraTimer:Hide()
  end
end

sweeps = Auras.CreateSweeps(function(sweep, button)
  AnchorRegion(sweep, button, button.auraInset)
end, function()
  if drag.row and drag.button:IsShown() then MoveDrag() end
end)

local function ShowTooltip(button, aura)
  tooltipActive, tooltipElapsed = button.expiration > GetTime(), 0
  GameTooltip:ClearLines()
  if testMode then
    GameTooltip:SetText((button.auraFilter == "HARMFUL" and T["Test debuff"] or T["Test buff"]) .. " " .. button.auraIndex)
  else
    if button.auraID then
      GameTooltip:SetUnitAuraByAuraInstanceID("target", button.auraID, button.auraFilter)
      aura = aura or C_UnitAuras.GetAuraDataByAuraInstanceID("target", button.auraID, auraData)
    else
      GameTooltip:SetUnitAura("target", button.auraIndex, button.auraFilter)
      aura = aura or C_UnitAuras.GetAuraDataByIndex("target", button.auraIndex, button.auraFilter)
    end
    if aura then Auras.AddCaster(aura) end
  end
  GameTooltip:Show()
end

local function RefreshTooltip(aura)
  if GameTooltip:IsOwned(hovered) and GameTooltip:IsShown() then
    ShowTooltip(hovered, aura)
  else
    tooltipActive = false
  end
end

local function HideAura(button)
  if not button.auraIndex and not button:IsShown() then return end
  button.auraIndex, button.auraFilter, button.auraID = nil, nil, nil
  StopTimer(button)
  sweeps.Clear(button)
  if hovered == button then
    hovered = nil
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  end
  button:Hide()
end

local function RenderAura(button, stacks, dispelType, duration, expiration, removable, now, aura)
  button.expiration = expiration or 0
  stacks = stacks and stacks > 1 and stacks or nil
  if button.auraStacks ~= stacks then
    button.auraStacks = stacks
    if stacks then
      button.auraCount:SetText(stacks)
      button.auraCount:Show()
    else
      button.auraCount:Hide()
    end
  end

  local color
  if button.auraFilter == "HARMFUL" then
    color = DebuffTypeColor[dispelType or "none"] or DebuffTypeColor["none"]
  elseif removable and settings.highlight then
    color = removableColor
  end
  if button.auraColor ~= color then
    button.auraColor = color
    if color then
      button.auraBorder:SetVertexColor(color.r, color.g, color.b)
      button.auraBorder:Show()
    else
      button.auraBorder:Hide()
    end
  end

  sweeps.Update(button, settings.sweeps and duration, now)
  if settings.timers and button.expiration > now then
    if not activeTimers[button] then
      activeTimers[button] = true
      activeTimerCount = activeTimerCount + 1
    end
    UpdateTimer(button, now)
  else
    StopTimer(button)
  end
  if hovered == button then RefreshTooltip(aura) end
end

local function AuraSize(harmful, owned)
  if harmful then
    return owned and settings.bigdebuffs and settings.ownDebuffSize or settings.debuffSize
  end
  return owned and settings.bigbuffs and settings.ownBuffSize or settings.buffSize
end

local function AssignAura(row, icon, size, id)
  row.count = row.count + 1
  local button = row.buttons[row.count]
  if button.auraIcon ~= icon then
    button.auraIcon = icon
    button.auraTexture:SetTexture(icon)
  end
  if id and not buttonsByID[id] then
    buttonsByID[id] = button
  else
    allHaveIDs = false
  end
  SizeAura(button, size)
  if not button:IsShown() then button:Show() end
  return button
end

local function ScanAuras(filter, limit, now)
  if limit <= 0 then return end
  local harmful = filter == "HARMFUL"
  local onlyMine = harmful and settings.onlymine
  local scanLimit = onlyMine and MAX_BUFFS + MAX_DEBUFFS or limit
  local count, _
  if testMode then
    count = math.min(scanLimit, harmful and testDebuffs or testBuffs)
  else
    _, count = C_UnitAuras.GetAuraSlots("target", filter, scanLimit, nil, slots)
  end

  for index = 1, count or 0 do
    local name, icon, stacks, dispelType, duration, expiration, source, removable, spellID, canApply, id
    if testMode then
      name, icon, stacks, dispelType, duration, expiration = Auras.GetTestAura(index, harmful, testStart)
      source = math.mod(index, 2) == 0 and "party1" or "player"
      removable = not harmful and math.mod(index, 5) == 0
    else
      name, icon, stacks, dispelType, duration, expiration, source, removable, _, spellID, canApply, _, _, _, _, id =
        C_UnitAuras.UnitAuraBySlot("target", slots[index])
    end
    if not name and not icon then break end

    local owned = source == "player" or source == "pet"
    if owned or not onlyMine then
      local row = harmful and debuffRow.count < settings.maxDebuffs and debuffRow or buffRow
      local button = AssignAura(row, icon, AuraSize(harmful, owned), id)
      button.auraFilter, button.auraIndex, button.auraID = filter, index, id
      button.auraSpellID, button.auraOwned, button.auraCanApply = spellID, owned, canApply and true or false
      RenderAura(button, stacks, dispelType, duration, expiration, removable, now)
      limit = limit - 1
      if limit == 0 then break end
    end
  end
end

local function UpdateAuras()
  ClearRequests()
  for id in pairs(buttonsByID) do buttonsByID[id] = nil end
  allHaveIDs = not testMode
  buffRow.count, debuffRow.count = 0, 0

  local now = GetTime()
  ScanAuras("HELPFUL", settings.maxBuffs, now)
  local limit = settings.maxDebuffs
  if limit == MAX_DEBUFFS then limit = limit + settings.maxBuffs - buffRow.count end
  ScanAuras("HARMFUL", limit, now)

  for _, row in ipairs(rows) do
    for index = row.count + 1, table.getn(row.buttons) do HideAura(row.buttons[index]) end
    SpaceRow(row)
  end
  NotifyLayout()
  RefreshDriver()
end

local function RetimeAuras()
  local now = GetTime()
  for id in pairs(changedIDs) do
    local button = buttonsByID[id]
    local aura = button and C_UnitAuras.GetAuraDataByAuraInstanceID("target", id, auraData)
    if not aura or aura.icon ~= button.auraIcon or aura.spellId ~= button.auraSpellID
      or (aura.isHelpful and true or false) ~= (button.auraFilter == "HELPFUL")
      or (aura.sourceUnit == "player" or aura.sourceUnit == "pet") ~= button.auraOwned
      or (aura.canApplyAura and true or false) ~= button.auraCanApply then
      return
    end
    RenderAura(button, aura.applications, aura.dispelName, aura.duration,
      aura.expirationTime, aura.isStealable, now, aura)
  end
  return true
end

OnUpdate = function()
  local elapsed = arg1 or 0
  local shown = TargetFrame:IsShown()
  if drag.row then
    if shown and drag.button:IsShown() then
      MoveDrag()
      if not API.AreMoveModifiersDown() then StopDrag() end
    else
      StopDrag()
    end
  end

  if testMode and shown then
    testElapsed = testElapsed + elapsed
    if testElapsed >= TEST_INTERVAL then
      testElapsed = 0
      fullRefresh = true
    end
  end

  local changed = next(changedIDs)
  if fullRefresh or changed and not RetimeAuras() then
    UpdateAuras()
    return
  end
  if changed then ClearRequests() end

  timerElapsed = timerElapsed + elapsed
  if timerElapsed >= TIMER_INTERVAL then
    timerElapsed = 0
    local now = GetTime()
    for button in pairs(activeTimers) do
      if button.expiration <= now then StopTimer(button) else UpdateTimer(button, now) end
    end
  end
  if hovered and tooltipActive then
    tooltipElapsed = tooltipElapsed + elapsed
    if tooltipElapsed >= TOOLTIP_INTERVAL then RefreshTooltip() end
  end
  RefreshDriver()
end

local function OnEvent()
  if event == "UNIT_AURA_DELTA" then
    local delta = arg2
    if not allHaveIDs or not delta or delta.isFullUpdate or delta.addedAuraInstanceIDs
      or delta.removedAuraInstanceIDs or not delta.updatedAuraInstanceIDs then
      fullRefresh = true
    elseif not fullRefresh then
      for _, id in ipairs(delta.updatedAuraInstanceIDs) do changedIDs[id] = true end
    end
  else
    fullRefresh = true
    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
      ClearDrag()
      if hovered and GameTooltip:IsOwned(hovered) then GameTooltip:Hide() end
      hovered = nil
    end
  end
  RefreshDriver()
end

local function AuraOnEnter()
  if drag.row then return end
  local aura
  if fullRefresh or not testMode and not this.auraID then
    UpdateAuras()
  elseif not testMode then
    aura = C_UnitAuras.GetAuraDataByAuraInstanceID("target", this.auraID, auraData)
    if not aura then
      GameTooltip:Hide()
      QueueRefresh()
      return
    end
  end
  if not this.auraIndex then
    GameTooltip:Hide()
    return
  end
  hovered = this
  GameTooltip:SetOwner(this, "ANCHOR_BOTTOMRIGHT", 15, -25)
  ShowTooltip(this, aura)
  RefreshDriver()
end

local function AuraOnLeave()
  hovered = nil
  GameTooltip:Hide()
  RefreshDriver()
end

local function SetupButton(row, index, name)
  local button = _G[name .. index]
  if not button then
    button = CreateFrame("Button", name .. index, TargetFrame, "TargetBuffButtonTemplate")
    button:SetID(index)
    button:Hide()
    if ShaguTweaks.DarkenFrame then ShaguTweaks.DarkenFrame(button) end
  end
  row.buttons[index] = button
  button.auraRow = row
  button.auraTexture = _G[name .. index .. "Icon"]

  local overlay = CreateFrame("Frame", nil, button)
  overlay:SetAllPoints(button)
  overlay:SetFrameLevel(button:GetFrameLevel() + 2)
  button.auraTimer = overlay:CreateFontString(nil, "OVERLAY")
  button.auraTimer:SetFont(FONT, settings.timerSize, "OUTLINE")
  button.auraTimer:SetPoint("CENTER", button, "CENTER", 0, 0)
  button.auraTimer:Hide()
  button.timerSize = settings.timerSize
  button.auraCount = overlay:CreateFontString(nil, "OVERLAY")
  button.auraCount:SetFont(FONT, 9, "OUTLINE")
  button.auraCount:Hide()

  button.auraBorder = _G[name .. index .. "Border"]
  if not button.auraBorder then
    button.auraBorder = overlay:CreateTexture(nil, "OVERLAY")
    button.auraBorder:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
    button.auraBorder:SetTexCoord(.296875, .5703125, 0, .515625)
    button.auraBorder:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.auraBorder:Hide()
  end
  local stockCount = _G[name .. index .. "Count"]
  if stockCount then stockCount:Hide() end

  button.auraOriginalMouseUp = button:GetScript("OnMouseUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnDragStart", AuraDragStart)
  button:SetScript("OnDragStop", AuraDragStop)
  button:SetScript("OnMouseUp", AuraMouseUp)
  button:SetScript("OnEnter", AuraOnEnter)
  button:SetScript("OnLeave", AuraOnLeave)
  button:SetScript("OnUpdate", nil)
end

local function SetTest(enabled, buffs, debuffs)
  testMode = enabled
  testBuffs = math.min(MAX_BUFFS, buffs or testBuffs)
  testDebuffs = math.min(MAX_BUFFS, debuffs or testDebuffs)
  testStart, testElapsed = GetTime(), 0
  if enabled and not UnitExists("target") then TargetUnit("player") end
  QueueRefresh()
  if AdvancedSettingsGUI then AdvancedSettingsGUI:UpdateOptionAvailability() end
end

ShaguTweaks:register({
  title = T["Target Auras Test Mode"],
  description = T["Shows test auras on your target, or on you if you have no target. Stays on until you stop it or reload. Drag this window aside if it covers the target frame."],
  expansions = { ["vanilla"] = true },
  category = TITLE,
  sortAfter = TITLE,
  unavailable = function()
    if not driver then return T["Enable Target Auras and click Apply first."] end
  end,
  state = {
    get = function() return testMode end,
    set = SetTest,
  },
})

local function OnSlashCommand(message)
  local _, _, command, value = string.find(string.lower(message or ""), "^%s*(%a*)%s*(.-)%s*$")
  local _, _, buffs, debuffs = string.find(value, "^(%d+)%s*(%d*)$")
  if command == "test" and (value == "" or value == "on" or value == "off" or buffs) then
    SetTest(value == "on" or buffs ~= nil or value == "" and not testMode, tonumber(buffs), tonumber(debuffs))
  elseif command == "resetpositions" then
    for _, row in ipairs(rows) do ResetRow(row) end
  else
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00ShaguTweaks:|r "
      .. T["/targetauras test [buffs] [debuffs] toggles test auras, /targetauras resetpositions restores the positions."])
  end
end

module.enable = function()
  if driver then return end
  ShaguTweaks_config.TargetAuras = ShaguTweaks_config.TargetAuras or {}
  positions = ShaguTweaks_config.TargetAuras
  Auras.ReadOptions(options, settings, ShaguTweaks_config)

  driver = CreateFrame("Frame")
  for index = 1, MAX_BUFFS do SetupButton(buffRow, index, "TargetFrameBuff") end
  for index = 1, MAX_DEBUFFS do SetupButton(debuffRow, index, "TargetFrameDebuff") end
  ShaguTweaks.TargetAuraGroups = { buffRow.buttons, debuffRow.buttons }

  TargetDebuffButton_Update = function() end
  driver:SetScript("OnEvent", OnEvent)
  API.RegisterUnitEvent(driver, "UNIT_AURA_DELTA", "target")
  driver:RegisterEvent("SPELLS_CHANGED")
  API.RegisterUnitEvent(driver, "UNIT_PET", "player")
  driver:RegisterEvent("PLAYER_TARGET_CHANGED")
  driver:RegisterEvent("PLAYER_ENTERING_WORLD")

  local previewSettings = ShaguTweaks.PreviewSettings
  ShaguTweaks.PreviewSettings = function(config)
    if previewSettings then previewSettings(config) end
    if Auras.ReadOptions(options, settings, config) then QueueRefresh() end
  end

  _G.SLASH_TARGETAURAS1, _G.SLASH_TARGETAURAS2 = "/targetauras", "/tfb"
  SlashCmdList["TARGETAURAS"] = OnSlashCommand
  QueueRefresh()
end
