local _G = ShaguTweaks.GetGlobalEnv()
local API, T = ShaguTweaks.API, ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Addon Button Panel"],
  description = T["Collects minimap addon buttons in a panel. Right-click its launcher to release or recollect individual buttons."],
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["Minimap"],
  enabled = false,
})

local backdrop = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 8, edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local placementScripts = { "OnDragStart", "OnDragStop", "OnUpdate" }
local excluded = {
  MiniMapWorldMapButton = true, MiniMapBattlefieldFrame = true, MinimapButton = true,
  MinimapZoneTextButton = true, GameTimeFrame = true, QueueStatusMinimapButton = true,
  MiniMapInstanceDifficulty = true, GuildInstanceDifficulty = true,
}
local extraButtons = { "OutfitterMinimapButton", "TrinketMenu_IconFrame", "AtlasCFMButtonFrame", "VCB_BF_MINIMAP_FRAME" }
local VISIBLE_ROWS, ROW_HEIGHT, LABEL_WIDTH, PADDING = 8, 21, 180, 8
local docks = {
  { label = T["Left"], point = "TOPRIGHT", relative = "TOPLEFT", x = -4, y = 0, vertical = true },
  { label = T["Top"], point = "BOTTOM", relative = "TOP", x = 0, y = 4 },
  { label = T["Right"], point = "TOPLEFT", relative = "TOPRIGHT", x = 4, y = 0, vertical = true },
  { label = T["Bottom"], point = "TOP", relative = "BOTTOM", x = 0, y = -4 },
}
local layoutOptions = {
  { key = "dock", label = T["Dock side"], min = 1, max = table.getn(docks), default = 1, step = 1 },
  { key = "launcherSize", label = T["Launcher size"], min = 16, max = 48, default = 22, step = 2 },
  { key = "size", label = T["Icon size"], min = 16, max = 48, default = 32, step = 2 },
  { key = "count", label = T["Icons per row or column"], min = 1, max = 12, default = 6, step = 1 },
  { key = "spacing", label = T["Spacing"], min = 0, max = 16, default = 8, step = 1 },
}

local function FitLabel(measure, name)
  local label = name
  measure:SetText(label)
  local last = string.len(name)
  while measure:GetStringWidth() > LABEL_WIDTH do
    -- Step back over one UTF-8 character before appending the ellipsis.
    local byte = string.byte(name, last)
    while byte and byte >= 128 and byte < 192 do
      last = last - 1
      byte = string.byte(name, last)
    end
    last = last - 1
    if last < 1 then return "..." end
    label = string.sub(name, 1, last) .. "..."
    measure:SetText(label)
  end
  return label
end

local function Skin(frame)
  local color = ShaguTweaks.UIBorder
  frame:SetBackdrop(backdrop)
  frame:SetBackdropColor(.05, .05, .05, .95)
  frame:SetBackdropBorderColor(color and color.r or .7, color and color.g or .7, color and color.b or .7, 1)
end

local function CreateControl(parent, width, height)
  local template = _G.AddonList and _G.AddonList.OkayButton and "SharedButtonSmallTemplate" or "UIPanelButtonTemplate"
  local button = CreateFrame("Button", nil, parent, template)
  button:SetWidth(width)
  button:SetHeight(height)
  return button
end

local function FindAddonListCommand()
  if not _G.AddonList or not _G.SlashCmdList then return end
  for name, handler in pairs(_G.SlashCmdList) do
    local prefix = "SLASH_" .. name
    local index = 1
    while _G[prefix .. index] do
      if string.lower(_G[prefix .. index]) == "/addons" then return handler end
      index = index + 1
    end
  end
end

local function SuspendScripts(state, frame)
  for _, script in ipairs(placementScripts) do
    local ok, handler = pcall(frame.GetScript, frame, script)
    if ok and handler then
      table.insert(state.scripts, { frame, script, handler })
      frame:SetScript(script, nil)
    end
  end
end

local function Collect(entry, drawer)
  local root, button = entry.root, entry.button
  local buttonScale = button ~= root and button:GetScale() or 1
  local state = { parent = root:GetParent(), scale = root:GetScale(), alpha = root:GetAlpha(),
    strata = root:GetFrameStrata(), level = root:GetFrameLevel(), points = {}, scripts = {},
    size = math.max(root:GetWidth(), root:GetHeight(), button:GetWidth() * buttonScale, button:GetHeight() * buttonScale, 1) }
  for index = 1, root:GetNumPoints() do
    state.points[index] = { root:GetPoint(index) }
  end
  if button ~= root then state.buttonLevel = button:GetFrameLevel() end
  SuspendScripts(state, root)
  if button ~= root then SuspendScripts(state, button) end
  entry.state = state
  root:ClearAllPoints()
  root:SetParent(drawer)
  ShaguTweaks.InvalidateMinimapButtonCache()
  root:SetFrameStrata(drawer:GetFrameStrata())
  root:SetFrameLevel(drawer:GetFrameLevel() + 1)
  if button ~= root then button:SetFrameLevel(root:GetFrameLevel() + 1) end
  root:SetAlpha(1)
end

local function Release(entry)
  local state, root = entry.state, entry.root
  if not state then return end
  root:ClearAllPoints()
  root:SetParent(state.parent)
  ShaguTweaks.InvalidateMinimapButtonCache()
  root:SetScale(state.scale)
  root:SetAlpha(state.alpha)
  root:SetFrameStrata(state.strata)
  root:SetFrameLevel(state.level)
  if state.buttonLevel then entry.button:SetFrameLevel(state.buttonLevel) end
  for _, point in ipairs(state.points) do
    root:SetPoint(point[1], point[2], point[3], point[4], point[5])
  end
  for _, saved in ipairs(state.scripts) do
    if not saved[1]:GetScript(saved[2]) then saved[1]:SetScript(saved[2], saved[3]) end
  end
  entry.state = nil
end

module.enable = function(self)
  if self.launcher or not Minimap then return end
  ShaguTweaks_config.AddonPanelReleased = ShaguTweaks_config.AddonPanelReleased or {}
  ShaguTweaks_config.AddonPanelLayout = ShaguTweaks_config.AddonPanelLayout or {}
  local released = ShaguTweaks_config.AddonPanelReleased
  local layout = ShaguTweaks_config.AddonPanelLayout
  for _, option in ipairs(layoutOptions) do
    local value = math.floor(tonumber(layout[option.key]) or option.default)
    layout[option.key] = math.max(option.min, math.min(option.max, value))
  end
  local entries, byFrame, rows = {}, {}, {}

  local launcher = CreateFrame("Button", "ShaguTweaksAddonPanelButton", Minimap)
  self.launcher = launcher
  local function ResizeLauncher()
    launcher:SetWidth(layout.launcherSize)
    launcher:SetHeight(layout.launcherSize)
  end
  ResizeLauncher()
  local function PositionLauncher()
    local position = ShaguTweaks_config.AddonPanelPosition
    local anchor = launcher:GetParent()
    launcher:ClearAllPoints()
    if position then
      launcher:SetPoint("CENTER", anchor, "CENTER", position.x, position.y)
    else
      launcher:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 4, 4)
    end
  end
  PositionLauncher()
  launcher:SetFrameLevel(Minimap:GetFrameLevel() + 8)
  launcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  launcher:RegisterForDrag("LeftButton")
  launcher:SetMovable(true)
  launcher:SetClampedToScreen(true)
  launcher:SetNormalFontObject(GameFontNormalSmall)
  launcher:SetHighlightFontObject(GameFontHighlightSmall)
  launcher:SetText("+")
  Skin(launcher)

  local drawer = CreateFrame("Frame", "ShaguTweaksAddonButtonDrawer", launcher)
  local settings = CreateFrame("Frame", "ShaguTweaksAddonButtonSettings", launcher)
  local options = CreateFrame("Frame", "ShaguTweaksAddonButtonOptions", launcher)
  for _, panel in ipairs({ drawer, settings, options }) do
    panel:SetFrameStrata("DIALOG")
    panel:SetPoint("TOPRIGHT", launcher, "TOPLEFT", -4, 0)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:Hide()
    Skin(panel)
    table.insert(UISpecialFrames, panel:GetName())
  end
  settings:SetWidth(304); settings:SetHeight(233)
  options:SetWidth(282); options:SetHeight(36 + 23 * table.getn(layoutOptions))

  local empty = drawer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  empty:SetPoint("CENTER", drawer, "CENTER", 0, 0)
  empty:SetText(T["No collected buttons"])
  local title = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("TOP", settings, "TOP", 0, -9)
  title:SetText(T["Addon Button Panel"])
  local divider = settings:CreateTexture(nil, "ARTWORK")
  divider:SetPoint("TOPLEFT", settings, "TOPLEFT", 10, -24)
  divider:SetPoint("TOPRIGHT", settings, "TOPRIGHT", -10, -24)
  divider:SetHeight(1)
  local measure = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  measure:Hide()

  local function Layout()
    local dock = docks[layout.dock]
    drawer:ClearAllPoints()
    drawer:SetPoint(dock.point, launcher, dock.relative, dock.x, dock.y)
    local size, spacing, limit = layout.size, layout.spacing, layout.count
    local stride = size + spacing
    local count = 0
    for _, entry in ipairs(entries) do
      if entry.state and entry.root:IsShown() and entry.button:IsShown() then
        local column, row = math.mod(count, limit), math.floor(count / limit)
        if dock.vertical then column, row = row, column end
        local scale = size / entry.state.size
        entry.root:SetScale(scale)
        entry.root:ClearAllPoints()
        entry.root:SetPoint("CENTER", drawer, "TOPLEFT",
          (PADDING + size / 2 + column * stride) / scale, -(PADDING + size / 2 + row * stride) / scale)
        count = count + 1
      end
    end
    if count == 0 then
      empty:Show()
      drawer:SetWidth(140); drawer:SetHeight(30)
      return
    end
    empty:Hide()
    local columns, rows = math.min(count, limit), math.ceil(count / limit)
    if dock.vertical then columns, rows = rows, columns end
    drawer:SetWidth(2 * PADDING + columns * stride - spacing)
    drawer:SetHeight(2 * PADDING + rows * stride - spacing)
  end

  local optionsTitle = options:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  optionsTitle:SetPoint("TOPLEFT", options, "TOPLEFT", 10, -9)
  optionsTitle:SetText(T["Addon Button Panel Layout"])

  local function RefreshOption(row)
    local option = row.option
    local value = layout[option.key]
    row.value:SetText(option.key == "dock" and docks[value].label or tostring(value))
    if value > option.min then row.less:Enable() else row.less:Disable() end
    if value < option.max then row.more:Enable() else row.more:Disable() end
  end

  local function AdjustOption()
    local row = this:GetParent()
    local option = row.option
    local value = layout[option.key] + this.direction * option.step
    layout[option.key] = math.max(option.min, math.min(option.max, value))
    if option.key == "launcherSize" then ResizeLauncher() end
    RefreshOption(row)
  end

  for index, option in ipairs(layoutOptions) do
    local row = CreateFrame("Frame", nil, options)
    row.option = option
    row:SetPoint("TOPLEFT", options, "TOPLEFT", 10, -(26 + (index - 1) * 23))
    row:SetWidth(262); row:SetHeight(20)
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetText(option.label)
    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.value:SetPoint("RIGHT", row, "RIGHT", -27, 0)
    row.value:SetWidth(46)
    row.less = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.more = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.less:SetPoint("RIGHT", row, "RIGHT", -76, 0)
    row.more:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.less:SetText(option.key == "dock" and "<" or "-")
    row.more:SetText(option.key == "dock" and ">" or "+")
    row.less.direction, row.more.direction = -1, 1
    for _, button in ipairs({ row.less, row.more }) do
      button:SetWidth(24); button:SetHeight(18)
      button:SetScript("OnClick", AdjustOption)
    end
    RefreshOption(row)
  end

  local scroll, legacySlider
  local modern = _G.AddonList and _G.AddonList.ScrollBar and _G.MinimalScrollBarThumbScriptsMixin
  if modern then
    scroll = CreateFrame("EventFrame", nil, settings, "MinimalScrollBar")
    scroll:SetPoint("TOPLEFT", settings, "TOPRIGHT", -21, -30)
    scroll:SetPoint("BOTTOMLEFT", settings, "BOTTOMRIGHT", -21, 35)
    scroll:Hide()
  else
    scroll = CreateFrame("ScrollFrame", "ShaguTweaksAddonButtonSettingsScroll", settings, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", settings, "TOPLEFT", 9, -30)
    scroll:SetPoint("BOTTOMRIGHT", settings, "BOTTOMRIGHT", -31, 35)
    legacySlider = _G[scroll:GetName() .. "ScrollBar"]
  end
  local maxOffset = 0
  local function ScrollWithWheel()
    if not scroll:IsShown() then return end
    if modern then
      local position = scroll:GetScrollPercentage() - arg1 / maxOffset
      scroll:SetScrollPercentage(math.max(0, math.min(1, position)), true)
    else
      legacySlider:SetValue(legacySlider:GetValue() - arg1 * ROW_HEIGHT)
    end
  end
  settings:EnableMouseWheel(true)
  settings:SetScript("OnMouseWheel", ScrollWithWheel)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", ScrollWithWheel)
  local addonList = CreateControl(settings, 88, 16)
  addonList:SetPoint("BOTTOMLEFT", settings, "BOTTOMLEFT", 8, 8)
  addonList:SetText(T["AddOn List"])
  local openAddonList
  addonList:SetScript("OnClick", function()
    if not openAddonList then return end
    settings:Hide()
    openAddonList("")
  end)

  local function UpdateRows()
    local offset
    if modern then
      offset = math.floor(scroll:GetScrollPercentage() * maxOffset + .5)
    else
      offset = FauxScrollFrame_GetOffset(scroll)
    end
    for index, row in ipairs(rows) do
      local entry = entries[offset + index]
      if row.entry ~= entry and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
      row.entry = entry
      if entry then
        row.label:SetText(FitLabel(measure, entry.name))
        row.action:SetText(entry.state and T["Release"] or T["Recollect"])
        row:Show()
      else row:Hide() end
    end
  end

  local function RefreshSettings()
    local count = table.getn(entries)
    if modern then
      local previous = maxOffset
      maxOffset = math.max(0, count - VISIBLE_ROWS)
      if maxOffset > 0 then
        scroll:Show()
        scroll:SetVisibleExtentPercentage(VISIBLE_ROWS / count)
        scroll:SetPanExtentPercentage(1 / maxOffset)
        if maxOffset ~= previous then
          scroll:SetScrollPercentage(math.min(1, scroll:GetScrollPercentage() * previous / maxOffset), true)
        end
      else
        scroll:Hide()
      end
    else
      FauxScrollFrame_Update(scroll, count, VISIBLE_ROWS, ROW_HEIGHT)
    end
    UpdateRows()
  end

  if modern then
    scroll:RegisterCallback("OnScroll", UpdateRows, settings)
  else
    scroll:SetScript("OnVerticalScroll", function()
      FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, UpdateRows)
    end)
  end

  settings:SetScript("OnShow", function()
    local color = ShaguTweaks.UIBorderOverride or (ShaguTweaks.GoldMode and ShaguTweaks.UIBorder)
    local r, g, b = color and color.r or .65, color and color.g or .65, color and color.b or .65
    divider:SetTexture(r, g, b, 1)
    openAddonList = FindAddonListCommand()
    if openAddonList then addonList:Enable() else addonList:Disable() end
    RefreshSettings()
  end)

  local function ToggleEntry()
    local entry = this:GetParent().entry
    if entry.state then
      released[entry.name] = true
      Release(entry)
    elseif entry.root:GetParent() == entry.originalParent then
      released[entry.name] = nil
      Collect(entry, drawer)
    end
    Layout()
    RefreshSettings()
  end
  local function ShowEntryName()
    if not this.entry then return end
    GameTooltip:SetOwner(this, "ANCHOR_TOP")
    GameTooltip:SetText(this.entry.name)
    GameTooltip:Show()
  end
  local function HideEntryName()
    if GameTooltip:IsOwned(this) then GameTooltip:Hide() end
  end
  for index = 1, VISIBLE_ROWS do
    local row = CreateFrame("Frame", nil, settings)
    row:SetPoint("TOPLEFT", settings, "TOPLEFT", 9, -(30 + (index - 1) * ROW_HEIGHT))
    row:SetWidth(264); row:SetHeight(20)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetWidth(LABEL_WIDTH); row.label:SetHeight(18); row.label:SetJustifyH("LEFT")
    row:EnableMouse(true)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", ScrollWithWheel)
    row:SetScript("OnEnter", ShowEntryName)
    row:SetScript("OnLeave", HideEntryName)
    row:SetScript("OnHide", HideEntryName)
    row.action = CreateControl(row, 68, 15)
    row.action:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.action:EnableMouseWheel(true)
    row.action:SetScript("OnMouseWheel", ScrollWithWheel)
    row.action:SetScript("OnClick", ToggleEntry)
    rows[index] = row
  end

  local function Track(root, button)
    local name = button:GetName() or root:GetName()
    if not name or excluded[name] or byFrame[root] then return end
    local entry = { name = name, root = root, button = button, originalParent = root:GetParent() }
    byFrame[root] = entry
    table.insert(entries, entry)
    if not released[name] then Collect(entry, drawer) end
    return true
  end

  local function IsSmallButton(frame)
    if frame:GetObjectType() ~= "Button" then return false end
    local width, height = frame:GetWidth(), frame:GetHeight()
    if width < 16 or width > 48 or height < 16 or height > 48 or width / height < .7 or width / height > 1.4 then return false end
    local normal = frame:GetNormalTexture()
    if normal and normal:GetTexture() then return true end
    for _, region in ipairs({ frame:GetRegions() }) do
      if region:GetObjectType() == "Texture" and region:GetTexture() then return true end
    end
    return false
  end

  local function Discover(map)
    if not map then return end
    local changed
    for _, child in ipairs({ map:GetChildren() }) do
      local name = child:GetName()
      if child ~= launcher and child ~= Minimap and child ~= MinimapBackdrop and not excluded[name] and not byFrame[child]
        and child:IsShown() and ShaguTweaks.IsMinimapAddonButton(child) then
        local button = IsSmallButton(child) and child
        if not button then
          for _, nested in ipairs({ child:GetChildren() }) do
            if IsSmallButton(nested) and nested:IsShown() then
              if button then button = nil; break end
              button = nested
            end
          end
        end
        if button and Track(child, button) then changed = true end
      end
    end
    return changed
  end

  local function Scan()
    local minimapChanged = Discover(Minimap)
    local backdropChanged = Discover(MinimapBackdrop)
    local namedChanged
    for _, name in ipairs(extraButtons) do
      local button = _G[name]
      if button and button:IsShown() then
        local parent = button:GetParent()
        if (parent == UIParent or parent == Minimap or parent == MinimapBackdrop) and Track(button, button) then namedChanged = true end
      end
    end
    if minimapChanged or backdropChanged or namedChanged then
      table.sort(entries, function(a, b) return a.name < b.name end)
      if drawer:IsShown() then Layout() end
      if settings:IsShown() then RefreshSettings() end
    end
  end

  local queued
  local function RunScan()
    queued = nil
    Scan()
  end
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("ADDON_LOADED")
  events:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" then Skin(launcher); Skin(drawer); Skin(settings); Skin(options) end
    if queued then return end
    queued = true
    API.Defer(RunScan)
  end)
  local moving
  local function FinishDrag()
    if not moving then return end
    moving = nil
    local x, y = launcher:GetCenter()
    local anchor = launcher:GetParent()
    local mapX, mapY = anchor:GetCenter()
    local ratio = launcher:GetEffectiveScale() / anchor:GetEffectiveScale()
    launcher:StopMovingOrSizing()
    launcher:SetUserPlaced(false)
    if x and mapX then
      ShaguTweaks_config.AddonPanelPosition = { x = x * ratio - mapX, y = y * ratio - mapY }
    end
    PositionLauncher()
  end
  launcher:SetScript("OnDragStart", function()
    if not API.AreMoveModifiersDown() then return end
    moving = true
    drawer:Hide()
    settings:Hide()
    options:Hide()
    GameTooltip:Hide()
    launcher:StartMoving()
  end)
  launcher:SetScript("OnDragStop", FinishDrag)
  launcher:SetScript("OnHide", FinishDrag)
  launcher:SetScript("OnClick", function()
    if moving or (arg1 == "LeftButton" and API.AreMoveModifiersDown()) then return end
    if arg1 == "RightButton" then
      if API.AreMoveModifiersDown() then
        ShaguTweaks_config.AddonPanelPosition = nil
        PositionLauncher()
        return
      end
      drawer:Hide()
      if API.IsShiftKeyDown() then
        settings:Hide()
        if options:IsShown() then options:Hide() else options:Show() end
        return
      end
      options:Hide()
      if settings:IsShown() then settings:Hide(); return end
      Scan()
      settings:Show()
    else
      settings:Hide()
      options:Hide()
      if drawer:IsShown() then drawer:Hide(); return end
      Scan()
      Layout()
      drawer:Show()
    end
  end)
  launcher:SetScript("OnEnter", function()
    GameTooltip:SetOwner(launcher, "ANCHOR_LEFT")
    GameTooltip:SetText(T["Addon Button Panel"])
    GameTooltip:AddLine(T["Right-click to release or recollect buttons."], 1, 1, 1)
    GameTooltip:AddLine(T["Shift+right-click for layout options."], 1, 1, 1)
    GameTooltip:AddLine(T["Ctrl+Shift+Alt + left-drag to move."], 1, 1, 1)
    GameTooltip:AddLine(T["Ctrl+Shift+Alt + right-click to reset position."], 1, 1, 1)
    GameTooltip:Show()
  end)
  launcher:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
