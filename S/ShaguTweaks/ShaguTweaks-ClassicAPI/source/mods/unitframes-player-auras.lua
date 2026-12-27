local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API
local Auras = ShaguTweaks.Auras

local TITLE = T["Player Auras"]
local BUFFS, DEBUFFS, WEAPONS = T["Buffs"], T["Debuffs"], T["Weapon Enchants"]
local STANDALONE = "VCB"

local MAX_BUFFS, MAX_DEBUFFS = 32, 16
local TIMER_INTERVAL, TOOLTIP_INTERVAL = .2, 1
local FLASH_TIME, FLASH_FADE, FLASH_ALPHA = 30, .75, .3
local HOME_X, HOME_Y = -205, -13
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local PlayerAuras = { title = TITLE, settings = {}, commands = {} }
ShaguTweaks.PlayerAuras = PlayerAuras
local settings = PlayerAuras.settings

PlayerAuras.groupBuffs = {
  { T["Mark of the Wild"], T["Gift of the Wild"], class = "DRUID", spell = 9885 },
  { T["Power Word: Fortitude"], T["Prayer of Fortitude"], class = "PRIEST", spell = 10938 },
  { T["Divine Spirit"], T["Prayer of Spirit"], class = "PRIEST", spell = 27841, level = 30 },
  { T["Shadow Protection"], T["Prayer of Shadow Protection"], class = "PRIEST", spell = 10958, level = 30 },
  { T["Arcane Intellect"], T["Arcane Brilliance"], class = "MAGE", spell = 10157 },
  { T["Trueshot Aura"], class = "HUNTER", spell = 20906, level = 40, partyOnly = true },
  { T["Blessing of Kings"], T["Greater Blessing of Kings"], blessing = true, spell = 20217 },
  { T["Blessing of Might"], T["Greater Blessing of Might"], blessing = true, spell = 25291 },
  { T["Blessing of Wisdom"], T["Greater Blessing of Wisdom"], blessing = true, spell = 25290 },
  { T["Blessing of Light"], T["Greater Blessing of Light"], blessing = true, spell = 19979 },
  { T["Blessing of Salvation"], T["Greater Blessing of Salvation"], blessing = true, spell = 1038 },
  { T["Blessing of Sanctuary"], T["Greater Blessing of Sanctuary"], blessing = true, spell = 20914 },
}

local module = ShaguTweaks:register({
  title = TITLE,
  description = T["Replaces your buff, debuff and weapon enchant icons. Right-click a buff to cancel it, or hold Shift over it to see who nearby is missing it. Hold Ctrl+Shift+Alt to drag a group; right-click with those keys held to reset it. Type /playerauras test to preview the layout."],
  expansions = { ["vanilla"] = true },
  category = TITLE,
  enabled = nil,
  conflicts = STANDALONE,
  unavailable = function()
    if IsAddOnLoaded(STANDALONE) then
      return T["Disable the VCB addon to use this module."]
    end
  end,
})

local options = Auras.CreateOptions(TITLE, "playerauras")

PlayerAuras.AddSettings = function(toggles, sliders)
  Auras.AddOptions(options, toggles, sliders)
end

PlayerAuras.AddSettings({
  { field = "timers", title = T["Player Auras Countdown Text"], enabled = true,
    description = T["Shows the remaining time on your buffs, debuffs and weapon enchants."] },
  { field = "inside", title = T["Player Auras Countdown Inside"],
    description = T["Shows the countdown text inside the icon instead of below it."] },
  { field = "flash", title = T["Player Auras Flash"], enabled = true,
    description = T["Fades icons in and out during their last 30 seconds."] },
  { field = "sweeps", title = T["Player Auras Cooldown Sweeps"],
    description = T["Adds a reverse cooldown sweep to buffs and debuffs. Weapon enchants have no sweep because the game does not report their full duration."] },
  { field = "growRight", title = T["Player Auras Grow Right"],
    description = T["Adds icons to the right instead of the left. Drag the groups away from the minimap first."] },
  { field = "inline", section = WEAPONS, title = T["Player Weapon Enchants in Buff Row"], enabled = true,
    description = T["Shows weapon enchants at the start of the buffs instead of in their own group."] },
}, {
  { field = "timerSize", title = T["Player Auras Countdown Size"], min = 6, max = 20, default = 10,
    description = T["Sets the font size of the countdown text."] },
  { field = "warning", title = T["Player Auras Countdown Warning"], min = 0, max = 120, default = 10,
    description = T["Turns the countdown red at this many seconds left."] },
  { field = "spacing", title = T["Player Auras Icon Spacing"], min = 0, max = 20, default = 5,
    description = T["Sets the gap between icons and rows."] },
  { field = "buffSize", section = BUFFS, title = T["Player Buffs Size"], min = 16, max = 50, default = 30,
    description = T["Sets the size of buffs."] },
  { field = "buffsPerRow", section = BUFFS, title = T["Player Buffs per Row"], min = 1, max = MAX_BUFFS, default = 8,
    description = T["Sets the icons in each row of buffs. 1 makes a column."] },
  { field = "debuffSize", section = DEBUFFS, title = T["Player Debuffs Size"], min = 16, max = 50, default = 30,
    description = T["Sets the size of debuffs."] },
  { field = "debuffsPerRow", section = DEBUFFS, title = T["Player Debuffs per Row"], min = 1, max = MAX_DEBUFFS, default = 8,
    description = T["Sets the icons in each row of debuffs. 1 makes a column."] },
  { field = "weaponSize", section = WEAPONS, title = T["Player Weapon Enchants Size"], min = 16, max = 50, default = 30,
    description = T["Sets the size of weapon enchants in their own group. In the buff row they use Player Buffs Size."] },
})

local function Print(message)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00ShaguTweaks:|r " .. message)
end
PlayerAuras.Print = Print

PlayerAuras.AddName = function(list, name)
  local _, _, trimmed = string.find(name, "^%s*(.-)%s*$")
  if trimmed ~= "" then list[string.lower(trimmed)] = trimmed end
end

local function ImportNames(source)
  if type(source) ~= "table" then return end
  local list = {}
  for _, name in pairs(source) do
    if type(name) == "string" then PlayerAuras.AddName(list, name) end
  end
  return list
end

ShaguTweaks.MigratePlayerAuras = function(config)
  local saved = _G.VCB_SAVE
  if config.PlayerAuras or type(saved) ~= "table" or not IsAddOnLoaded(STANDALONE) then return end
  config.PlayerAuras = {
    consolidated = ImportNames(_G.Consolidated_Buffs),
    cancelled = ImportNames(_G.Banned_Buffs),
  }
  config[TITLE] = 1
  local flags = {
    sweeps = saved.Timer_buffSweep or saved.Timer_debuffSweep,
    consolidate = not saved.MISC_disable_CF,
    autoCancel = not saved.MISC_disable_BB,
  }
  for _, toggle in ipairs(options.toggles) do
    if flags[toggle.field] ~= nil then config[toggle.title] = flags[toggle.field] and 1 or 0 end
  end
  local numbers = {
    buffsPerRow = saved.BF_GENERAL_numperrow,
    debuffsPerRow = saved.DBF_GENERAL_numperrow,
    consolidatedPerRow = saved.CF_BF_numperrow,
  }
  for _, slider in ipairs(options.sliders) do
    if numbers[slider.field] then
      config.overwrites[slider.key] = Auras.ReadNumber(slider, numbers[slider.field])
    end
  end
  Print(T["VCB settings were copied to Player Auras. Disable the VCB addon and reload to use them."])
end

local driver, running
local positions
local lists
local slots, auraData = {}, {}
local buttonsByID, changedIDs = {}, {}
local activeTimers, activeTimerCount, flashCount, timerElapsed = {}, 0, 0, 0
local allHaveIDs, fullRefresh
local hovered, tooltipActive, tooltipElapsed = nil, false, 0
local drag, sweeps = {}, nil

local testMode, testBuffs, testDebuffs, testStart = false, MAX_BUFFS, MAX_DEBUFFS, 0

local buffs = { key = "buffs", prefix = "ShaguTweaksPlayerBuff", max = MAX_BUFFS,
  sizeField = "buffSize", perRowField = "buffsPerRow" }
local debuffs = { key = "debuffs", prefix = "ShaguTweaksPlayerDebuff", max = MAX_DEBUFFS,
  sizeField = "debuffSize", perRowField = "debuffsPerRow" }
local weapons = { key = "weapons", prefix = "ShaguTweaksPlayerWeapon", max = 2,
  sizeField = "weaponSize" }
local book = { key = "consolidated", max = 1, sizeField = "buffSize", buttons = {}, count = 0 }
local movable = { buffs, debuffs, weapons, book }

local OnUpdate

local function RefreshDriver()
  local needed = (fullRefresh or drag.group or activeTimerCount > 0 or next(changedIDs)
    or hovered and tooltipActive or lists.IsPopupOpen() or lists.WantsGroup()) and true or false
  if running == needed then return end
  running = needed
  driver:SetScript("OnUpdate", needed and OnUpdate or nil)
end
PlayerAuras.RefreshDriver = RefreshDriver

local function QueueRefresh()
  fullRefresh = true
  if driver then RefreshDriver() end
end
PlayerAuras.QueueRefresh = QueueRefresh

local function ClearRequests()
  fullRefresh = nil
  for id in pairs(changedIDs) do changedIDs[id] = nil end
end

local function StopFlash(button)
  if not button.flashing then return end
  button.flashing = nil
  flashCount = flashCount - 1
  button:SetAlpha(1)
end

local function HideTimer(button)
  if not button.timerText then return end
  button.timerText = nil
  button.timer:Hide()
end

local function StopTimer(button)
  if activeTimers[button] then
    activeTimers[button] = nil
    activeTimerCount = activeTimerCount - 1
  end
  HideTimer(button)
  StopFlash(button)
end

local function UpdateTimer(button, now)
  local remaining = button.expiration - now
  if settings.flash and remaining <= FLASH_TIME then
    if not button.flashing then
      button.flashing = true
      flashCount = flashCount + 1
    end
  else
    StopFlash(button)
  end
  if not settings.timers then
    HideTimer(button)
    return
  end
  local text = Auras.FormatTime(remaining)
  if button.timerText ~= text then
    button.timerText = text
    button.timer:SetText(text)
    button.timer:Show()
  end
  local color = remaining <= settings.warning and "red" or settings.inside and "white" or "gold"
  if button.timerColor ~= color then
    button.timerColor = color
    if color == "red" then button.timer:SetTextColor(1, .1, .1)
    elseif color == "white" then button.timer:SetTextColor(1, 1, 1)
    else button.timer:SetTextColor(1, .82, 0) end
  end
end

local function StartTimer(button, now)
  if button.expiration <= now or not settings.timers and not settings.flash then
    StopTimer(button)
    return
  end
  if not activeTimers[button] then
    activeTimers[button] = true
    activeTimerCount = activeTimerCount + 1
  end
  UpdateTimer(button, now)
end

local function SetIcon(button, texture)
  if button.iconTexture == texture then return end
  button.iconTexture = texture
  button.icon:SetTexture(texture)
  button.icon:SetVertexColor(1, 1, 1)
end

PlayerAuras.SetIcon = SetIcon

local function SetCount(button, count)
  count = count and count > 1 and count or nil
  if button.stacks == count then return end
  button.stacks = count
  if count then
    button.count:SetText(count)
    button.count:Show()
  else
    button.count:Hide()
  end
end

local function SetBorderColor(button, r, g, b)
  local palette = button.ShaguTweaks_border
  if palette then
    palette.stPreserveRarityColor = true
    palette:SetBackdropBorderColor(r, g, b, 1)
    button.border:Hide()
  else
    button.border:SetVertexColor(r, g, b)
    button.border:Show()
  end
end

PlayerAuras.BuffVersions = function(name)
  local key = string.lower(name)
  for _, versions in ipairs(PlayerAuras.groupBuffs) do
    for _, version in ipairs(versions) do
      if string.lower(version) == key then return versions end
    end
  end
  return { name }
end

local function AddMissingMembers(name)
  local raid, party = GetNumRaidMembers(), GetNumPartyMembers()
  if raid == 0 and party == 0 then return end
  local versions, missing = PlayerAuras.BuffVersions(name), {}
  for index = 1, raid > 0 and raid or party do
    local unit = (raid > 0 and "raid" or "party") .. index
    if UnitIsConnected(unit) and UnitIsVisible(unit) and not UnitIsDeadOrGhost(unit) then
      local buffed
      for _, version in ipairs(versions) do
        if C_UnitAuras.GetAuraDataBySpellName(unit, version, "HELPFUL") then buffed = true end
      end
      if not buffed then
        local _, class = UnitClass(unit)
        local color = class and RAID_CLASS_COLORS[class] or NORMAL_FONT_COLOR
        table.insert(missing, string.format("|cff%02x%02x%02x%s|r",
          color.r * 255, color.g * 255, color.b * 255, UnitName(unit)))
      end
    end
  end
  if table.getn(missing) == 0 then return end
  GameTooltip:AddLine(T["Missing on"] .. ":", .3, 1, .8)
  GameTooltip:AddLine(table.concat(missing, ", "), 1, 1, 1, 1)
end

local function ShowTooltip(button)
  tooltipActive, tooltipElapsed = button.expiration > GetTime(), 0
  GameTooltip:ClearLines()
  if button.missing then
    lists.ShowMissing(button)
  elseif testMode then
    GameTooltip:SetText(T["Test aura"] .. " " .. button.index)
  elseif button.weaponSlot then
    GameTooltip:SetInventoryItem("player", button.weaponSlot)
  else
    local aura
    if button.auraID then
      GameTooltip:SetUnitAuraByAuraInstanceID("player", button.auraID, button.filter)
      aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", button.auraID, auraData)
    else
      GameTooltip:SetUnitAura("player", button.index, button.filter)
      aura = C_UnitAuras.GetAuraDataByIndex("player", button.index, button.filter)
    end
    if aura then Auras.AddCaster(aura) end
    if button.filter == "HELPFUL" and API.IsShiftKeyDown() then AddMissingMembers(button.auraName) end
  end
  GameTooltip:Show()
end

local function RefreshTooltip()
  if GameTooltip:IsOwned(hovered) and GameTooltip:IsShown() then
    ShowTooltip(hovered)
  else
    tooltipActive = false
  end
end

PlayerAuras.RefreshTooltip = function(button)
  if hovered == button then RefreshTooltip() end
end

local function ButtonOnEnter()
  if drag.group then return end
  hovered = this
  GameTooltip:SetOwner(this, "ANCHOR_BOTTOMLEFT")
  ShowTooltip(this)
  RefreshDriver()
end

local function ButtonOnLeave()
  hovered = nil
  GameTooltip:Hide()
  RefreshDriver()
end

local function GetStep(size)
  local text = settings.timers and not settings.inside and settings.timerSize + 2 or 0
  return size + settings.spacing, size + settings.spacing + text
end

local function SizeButton(button, size)
  if button.size ~= size then
    button.size = size
    button:SetWidth(size)
    button:SetHeight(size)
    button.border:SetWidth(size + 3)
    button.border:SetHeight(size + 2)
  end
  if not button.timer then return end
  if button.timerSize ~= settings.timerSize then
    button.timerSize = settings.timerSize
    button.timer:SetFont(FONT, settings.timerSize, "OUTLINE")
  end
  if button.timerInside ~= settings.inside then
    button.timerInside = settings.inside
    button.timer:ClearAllPoints()
    if settings.inside then
      button.timer:SetPoint("CENTER", button, "CENTER", 0, 0)
    else
      button.timer:SetPoint("TOP", button, "BOTTOM", 0, -1)
    end
  end
end

PlayerAuras.LayoutCells = function(frame, cells, size, perRow, inset)
  inset = inset or 0
  local across, down = GetStep(size)
  local point = settings.growRight and "TOPLEFT" or "TOPRIGHT"
  local direction = settings.growRight and 1 or -1
  local count = table.getn(cells)
  for index, button in ipairs(cells) do
    local column = math.mod(index - 1, perRow)
    local x = direction * (inset + column * across)
    local y = -inset - (index - 1 - column) / perRow * down
    SizeButton(button, size)
    if button.cellFrame ~= frame or button.cellPoint ~= point or button.cellX ~= x or button.cellY ~= y then
      button.cellFrame, button.cellPoint, button.cellX, button.cellY = frame, point, x, y
      button:ClearAllPoints()
      button:SetPoint(point, frame, point, x, y)
    end
  end
  return math.ceil(count / perRow), across, down
end

local function PlaceGroup(group, x, y)
  if group.x == x and group.y == y then return end
  group.x, group.y = x, y
  group.frame:ClearAllPoints()
  group.frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x, y)
end

local cells = {}
local function AddCells(group)
  for index = 1, group.count do table.insert(cells, group.buttons[index]) end
end

local function IsInline(group)
  return group == weapons and settings.inline or group == book and settings.consolidatedInline
end

local function LayoutGroups()
  local scale = MinimapCluster and MinimapCluster:GetScale() or 1
  local homeX = HOME_X - (scale > 1 and MinimapCluster:GetWidth() * (scale - 1) or 0)
  local y = HOME_Y
  for _, group in ipairs(movable) do
    for index = table.getn(cells), 1, -1 do table.remove(cells, index) end
    if group == buffs then
      if IsInline(book) then AddCells(book) end
      if IsInline(weapons) then AddCells(weapons) end
    end
    if not IsInline(group) then AddCells(group) end

    local size = settings[group.sizeField]
    group.frame:SetWidth(size)
    group.frame:SetHeight(size)
    local rows, _, down = PlayerAuras.LayoutCells(group.frame, cells, size,
      group.perRowField and settings[group.perRowField] or group.max)
    local saved = positions[group.key]
    if saved then
      PlaceGroup(group, saved.x, saved.y)
      rows = 1
    else
      PlaceGroup(group, homeX, y)
    end
    if not IsInline(group) then y = y - math.max(1, rows) * down end
  end
end

local function MoveTarget(button)
  if IsInline(button.group) then return buffs end
  return button.group.frame and button.group
end

local function StopDrag()
  drag.group, drag.button = nil, nil
  sweeps.SetDragging(false)
  QueueRefresh()
end

local function MoveDrag()
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  local saved = positions[drag.group.key] or {}
  positions[drag.group.key] = saved
  saved.x = drag.x + (x - drag.cursorX) / scale
  saved.y = drag.y + (y - drag.cursorY) / scale
  PlaceGroup(drag.group, saved.x, saved.y)
  drag.group.frame:GetLeft()
  lists.ResolvePopup()
end

sweeps = Auras.CreateSweeps(function(sweep, button)
  sweep:SetAllPoints(button)
end, function()
  if drag.group and drag.button:IsShown() then MoveDrag() end
end)

local function ButtonOnDragStart()
  if drag.group or not API.AreMoveModifiersDown() then return end
  local group = MoveTarget(this)
  if not group then return end
  drag.group, drag.button = group, this
  drag.cursorX, drag.cursorY = GetCursorPosition()
  drag.x, drag.y = group.x, group.y
  if GameTooltip:IsOwned(this) then GameTooltip:Hide() end
  sweeps.SetDragging(true)
  RefreshDriver()
end

local function ButtonOnDragStop()
  if drag.button ~= this then return end
  if this:IsShown() then MoveDrag() end
  StopDrag()
end

local function ResetGroup(group)
  positions[group.key] = nil
  if drag.group == group then StopDrag() else QueueRefresh() end
end

local function ButtonOnClick()
  if API.AreMoveModifiersDown() then
    local group = MoveTarget(this)
    if group then ResetGroup(group) end
  elseif this.missing then
    if API.IsShiftKeyDown() then lists.ClickMissing(this, arg1) end
  elseif testMode or this.filter ~= "HELPFUL" then
    return
  elseif API.IsShiftKeyDown() then
    lists.ToggleConsolidated(this.auraName)
  elseif API.IsControlKeyDown() then
    lists.AddCancelled(this.auraName)
  else
    C_Spell.CancelSpellByID(this.spellID)
  end
end

PlayerAuras.CreateButton = function(group, name, parent)
  local button = CreateFrame("Button", name, parent)
  button.group = group
  button.expiration = 0
  button:Hide()
  button.icon = button:CreateTexture(name .. "Icon", "BACKGROUND")
  button.icon:SetAllPoints(button)

  local overlay = CreateFrame("Frame", nil, button)
  overlay:SetAllPoints(button)
  overlay:SetFrameLevel(button:GetFrameLevel() + 3)
  button.count = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
  button.count:Hide()
  button.timer = overlay:CreateFontString(nil, "OVERLAY")
  button.timer:SetFont(FONT, settings.timerSize, "OUTLINE")
  button.timerSize = settings.timerSize
  button.timer:Hide()
  button.border = overlay:CreateTexture(nil, "OVERLAY")
  button.border:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
  button.border:SetTexCoord(.296875, .5703125, 0, .515625)
  button.border:SetPoint("CENTER", button, "CENTER", 0, 0)
  button.border:Hide()

  button:RegisterForClicks("RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", ButtonOnClick)
  button:SetScript("OnDragStart", ButtonOnDragStart)
  button:SetScript("OnDragStop", ButtonOnDragStop)
  button:SetScript("OnEnter", ButtonOnEnter)
  button:SetScript("OnLeave", ButtonOnLeave)
  if ShaguTweaks.DarkenFrame then ShaguTweaks.DarkenFrame(button) end
  return button
end

PlayerAuras.CreateButtons = function(group, parent)
  group.buttons, group.count = {}, 0
  for index = 1, group.max do
    group.buttons[index] = PlayerAuras.CreateButton(group, group.prefix .. index, parent)
  end
end

local function HideButton(button)
  if not button:IsShown() then return end
  button.auraID, button.filter, button.index = nil, nil, nil
  button.expiration = 0
  StopTimer(button)
  sweeps.Clear(button)
  if hovered == button then
    hovered = nil
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  end
  button:Hide()
end

local function RenderAura(button, stacks, dispelType, duration, expiration, now)
  button.expiration = expiration or 0
  SetCount(button, stacks)
  if button.filter == "HARMFUL" then
    local color = DebuffTypeColor[dispelType or "none"] or DebuffTypeColor["none"]
    SetBorderColor(button, color.r, color.g, color.b)
  end
  sweeps.Update(button, settings.sweeps and duration, now)
  StartTimer(button, now)
  if hovered == button then RefreshTooltip() end
end

local function ScanAuras(filter, now)
  local harmful = filter == "HARMFUL"
  local count, _
  if testMode then
    count = harmful and testDebuffs or testBuffs
  else
    _, count = C_UnitAuras.GetAuraSlots("player", filter, harmful and MAX_DEBUFFS or MAX_BUFFS, nil, slots)
  end
  for index = 1, count or 0 do
    local name, icon, stacks, dispelType, duration, expiration, source, spellID, id
    if testMode then
      name, icon, stacks, dispelType, duration, expiration = Auras.GetTestAura(index, harmful, testStart)
    else
      name, icon, stacks, dispelType, duration, expiration, source, _, _, spellID, _, _, _, _, _, id =
        C_UnitAuras.UnitAuraBySlot("player", slots[index])
    end
    if not name then break end

    local group = harmful and debuffs or lists.GetGroup(name, source, testMode and index, id, expiration) or buffs
    group.count = group.count + 1
    local button = group.buttons[group.count]
    button.filter, button.index, button.auraName = filter, index, name
    button.spellID, button.auraID = spellID, id
    if id then buttonsByID[id] = button else allHaveIDs = false end
    SetIcon(button, icon)
    button:Show()
    RenderAura(button, stacks, dispelType, duration, expiration, now)
    if not harmful and not testMode then lists.CheckCancel(name, spellID, id or name) end
  end
end

local function ShowWeapon(slot, milliseconds, charges, now)
  weapons.count = weapons.count + 1
  local button = weapons.buttons[weapons.count]
  button.weaponSlot, button.index = slot, weapons.count
  button.expiration = milliseconds and milliseconds > 0 and now + milliseconds / 1000 or 0
  SetIcon(button, GetInventoryItemTexture("player", slot) or Auras.GetTestIcon(weapons.count))
  SetCount(button, charges)
  SetBorderColor(button, GetItemQualityColor(GetInventoryItemQuality("player", slot) or 1))
  button:Show()
  StartTimer(button, now)
  if hovered == button then RefreshTooltip() end
end

local function ScanWeapons(now)
  if testMode then
    ShowWeapon(16, 1800000, 0, now)
    ShowWeapon(17, 600000, 40, now)
    return
  end
  local mainHand, mainTime, mainCharges, offHand, offTime, offCharges = GetWeaponEnchantInfo()
  if mainHand then ShowWeapon(16, mainTime, mainCharges, now) end
  if offHand then ShowWeapon(17, offTime, offCharges, now) end
end

local function UpdateAuras()
  ClearRequests()
  for id in pairs(buttonsByID) do buttonsByID[id] = nil end
  allHaveIDs = not testMode
  buffs.count, debuffs.count, weapons.count = 0, 0, 0
  lists.BeginScan()

  local now = GetTime()
  if testMode or PlayerAuras.active then
    ScanAuras("HELPFUL", now)
    ScanAuras("HARMFUL", now)
    ScanWeapons(now)
  end
  lists.EndScan(HideButton, testMode)
  for _, group in ipairs(movable) do
    for index = group.count + 1, table.getn(group.buttons) do HideButton(group.buttons[index]) end
  end
  LayoutGroups()
  RefreshDriver()
end

local function UpdateChangedAuras()
  local now = GetTime()
  for id in pairs(changedIDs) do
    local button = buttonsByID[id]
    local aura = button and C_UnitAuras.GetAuraDataByAuraInstanceID("player", id, auraData)
    if not aura or aura.spellId ~= button.spellID or aura.icon ~= button.iconTexture
      or lists.IsBlessing(button.auraName) then return end
    RenderAura(button, aura.applications, aura.dispelName, aura.duration, aura.expirationTime, now)
  end
  return true
end

local function UpdateTimers(now)
  for button in pairs(activeTimers) do
    if button.expiration > now then
      UpdateTimer(button, now)
    else
      StopTimer(button)
      if testMode then fullRefresh = true end
    end
  end
end

OnUpdate = function()
  local elapsed, now = arg1 or 0, GetTime()
  if drag.group then
    if drag.button:IsShown() then MoveDrag() end
    if not API.AreMoveModifiersDown() or not drag.button:IsShown() then StopDrag() end
  end

  if fullRefresh or lists.UpdateGroup() or next(changedIDs) and not UpdateChangedAuras() then
    UpdateAuras()
    return
  end
  ClearRequests()

  timerElapsed = timerElapsed + elapsed
  if timerElapsed >= TIMER_INTERVAL then
    timerElapsed = 0
    UpdateTimers(now)
  end
  if flashCount > 0 then
    local phase = math.mod(now, FLASH_FADE * 2) / FLASH_FADE
    local alpha = FLASH_ALPHA + (1 - FLASH_ALPHA) * (phase < 1 and phase or 2 - phase)
    for button in pairs(activeTimers) do
      if button.flashing then button:SetAlpha(alpha) end
    end
  end
  if hovered and tooltipActive then
    tooltipElapsed = tooltipElapsed + elapsed
    if tooltipElapsed >= TOOLTIP_INTERVAL then RefreshTooltip() end
  end
  lists.UpdatePopup(elapsed)
  RefreshDriver()
end

local function OnEvent()
  if event == "MODIFIER_STATE_CHANGED" then
    if hovered then RefreshTooltip() end
  elseif event == "UNIT_AURA_DELTA" then
    local delta = arg2
    if not allHaveIDs or not delta or delta.isFullUpdate or delta.addedAuraInstanceIDs
      or delta.removedAuraInstanceIDs or not delta.updatedAuraInstanceIDs then
      fullRefresh = true
    else
      for _, id in ipairs(delta.updatedAuraInstanceIDs) do changedIDs[id] = true end
    end
  elseif event == "UNIT_VISIBILITY_CHANGED" or event == "UNIT_CONNECTION" then
    if not string.find(arg1 or "", "^party%d") and not string.find(arg1 or "", "^raid%d") then return end
    lists.GroupChanged()
  elseif event == "GROUP_ROSTER_UPDATE" then
    lists.GroupChanged()
  elseif event == "SPELLS_CHANGED" then
    lists.SpellsChanged()
  else
    if event == "PLAYER_ENTERING_WORLD" then lists.GroupChanged() end
    fullRefresh = true
  end
  RefreshDriver()
end

local function HideStockAuras()
  for _, frame in ipairs({ BuffFrame, TemporaryEnchantFrame }) do
    frame:UnregisterAllEvents()
    frame:Hide()
  end
  local index = 0
  local button = _G["BuffButton0"]
  while button do
    button:UnregisterAllEvents()
    button:Hide()
    index = index + 1
    button = _G["BuffButton" .. index]
  end
end

local function Create()
  if driver then return end
  local saved = ShaguTweaks_config.PlayerAuras or {}
  ShaguTweaks_config.PlayerAuras = saved
  saved.positions = saved.positions or {}
  positions = saved.positions
  Auras.ReadOptions(options, settings, ShaguTweaks_config)

  driver = CreateFrame("Frame")
  for _, group in ipairs(movable) do
    group.frame = CreateFrame("Frame", nil, UIParent)
    group.frame:SetFrameStrata("LOW")
    group.frame:SetClampedToScreen(true)
    if group ~= book then PlayerAuras.CreateButtons(group, group.frame) end
  end
  for _, button in ipairs(weapons.buttons) do ShaguTweaks.AddBorder(button, 3) end
  lists = PlayerAuras.lists
  lists.Enable(saved, book)

  local previewSettings = ShaguTweaks.PreviewSettings
  ShaguTweaks.PreviewSettings = function(config)
    if previewSettings then previewSettings(config) end
    if Auras.ReadOptions(options, settings, config) then QueueRefresh() end
  end
end

PlayerAuras.Create = Create

local function ShowStockAuras(shown)
  for _, frame in ipairs({ BuffFrame, TemporaryEnchantFrame }) do
    if shown then frame:Show() else frame:Hide() end
  end
end

local function SetTest(enabled, buffCount, debuffCount)
  Create()
  if not PlayerAuras.active and enabled ~= testMode then ShowStockAuras(not enabled) end
  testMode = enabled
  testBuffs = math.min(MAX_BUFFS, buffCount or testBuffs)
  testDebuffs = math.min(MAX_DEBUFFS, debuffCount or testDebuffs)
  testStart = GetTime()
  QueueRefresh()
  if AdvancedSettingsGUI then AdvancedSettingsGUI:UpdateOptionAvailability() end
end

ShaguTweaks:register({
  title = T["Player Auras Test Mode"],
  description = T["Shows test buffs, debuffs and weapon enchants. Works before you enable Player Auras. Stays on until you stop it or reload."],
  expansions = { ["vanilla"] = true },
  category = TITLE,
  sortAfter = TITLE,
  unavailable = module.unavailable,
  state = {
    get = function() return testMode end,
    set = SetTest,
  },
})

PlayerAuras.commands.test = function(value)
  local _, _, buffCount, debuffCount = string.find(value, "^(%d+)%s*(%d*)$")
  SetTest(value == "on" or buffCount ~= nil or value == "" and not testMode,
    tonumber(buffCount), tonumber(debuffCount))
end

PlayerAuras.commands.resetpositions = function()
  for _, group in ipairs(movable) do ResetGroup(group) end
end

local function OnSlashCommand(message)
  local _, _, command, value = string.find(message or "", "^%s*(%a*)%s*(.-)%s*$")
  local run = PlayerAuras.commands[string.lower(command)]
  if run then
    local reason = module.unavailable()
    if reason then
      Print(reason)
      return
    end
    Create()
    run(value)
    return
  end
  Print(T["/playerauras test [buffs] [debuffs] toggles test auras, /playerauras resetpositions restores the positions."])
  Print(T["/playerauras list shows your lists. /playerauras consolidate <buff> and /playerauras autocancel <buff> add a buff or remove it."])
end

_G.SLASH_PLAYERAURAS1 = "/playerauras"
SlashCmdList["PLAYERAURAS"] = OnSlashCommand

module.enable = function()
  if PlayerAuras.active then return end
  Create()
  HideStockAuras()
  PlayerAuras.active = true
  driver:SetScript("OnEvent", OnEvent)
  API.RegisterUnitEvent(driver, "UNIT_AURA_DELTA", "player")
  driver:RegisterEvent("WEAPON_ENCHANT_CHANGED")
  driver:RegisterEvent("WEAPON_SLOT_CHANGED")
  driver:RegisterEvent("PLAYER_ENTERING_WORLD")
  driver:RegisterEvent("MODIFIER_STATE_CHANGED")
  driver:RegisterEvent("GROUP_ROSTER_UPDATE")
  driver:RegisterEvent("SPELLS_CHANGED")
  driver:RegisterEvent("UNIT_VISIBILITY_CHANGED")
  driver:RegisterEvent("UNIT_CONNECTION")
  QueueRefresh()
end
