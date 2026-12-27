local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T

local classicAPINumber = ShaguTweaks.API.classicapi_version or 0
local classicAPIVersion
if classicAPINumber == 99999999 then
  classicAPIVersion = T["Development Build"]
elseif classicAPINumber > 0 then
  classicAPIVersion = string.format("%d.%d.%d", math.floor(classicAPINumber / 10000),
    math.mod(math.floor(classicAPINumber / 100), 100), math.mod(classicAPINumber, 100))
end
ShaguTweaks:register({
  title = T["ClassicAPI"],
  description = T["Shows the version of the loaded ClassicAPI client mod."],
  expansions = { ["vanilla"] = true },
  category = T["General"],
  section = T["Client Mods"],
  clientMod = { detected = classicAPINumber > 0, version = classicAPIVersion },
})

local current_config = {}
local darkKey, goldKey = T["Dark"], T["Bronze"]
local modeKey, borderTitle = T["UI Palette"], T["UI Border"]
local modeLabels = { T["Default"], T["Dark"], T["Bronze"] }
local modeOption = {
  key = "ui-mode", widgetName = "AdvancedSettingsGUIUIMode",
  title = modeKey, category = T["Interface"], labels = modeLabels,
  description = T["Choose which palette recolors the interface: Default, Dark or Bronze."],
}
local function SelectedMode()
  return current_config[darkKey] == 1 and 2 or current_config[goldKey] == 1 and 3 or 1
end
local function StageMode(mode)
  current_config[darkKey] = mode == 2 and 1 or 0
  current_config[goldKey] = mode == 3 and 1 or 0
end
local function PreviewSettings(config)
  if ShaguTweaks.PreviewSettings then ShaguTweaks.PreviewSettings(config) end
end
local function IsChecked(title)
  return current_config[title] == 1 and true or nil
end
local panelWidth, panelHeight = 920, 724
local sidebarWidth, rowHeight = 192, 35
local labelInset, checkboxWidth, checkboxHeight = 40, 30, 29

local nativePanel = _G.SettingsPanel
local nativeChrome = nativePanel and nativePanel.NineSlice and nativePanel.NineSlice.Text and nativePanel.ClosePanelButton
local settings = CreateFrame("Frame", "AdvancedSettingsGUI", UIParent, nativeChrome and "SettingsFrameTemplate" or nil)
settings:Hide()

table.insert(UISpecialFrames, "AdvancedSettingsGUI")
settings:SetScript("OnHide", function()
  if settings.search then settings.search:ClearFocus() end
  PreviewSettings(ShaguTweaks_config)
  ShowUIPanel(GameMenuFrame)
  UpdateMicroButtons()
end)

settings:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
settings:SetWidth(panelWidth)
settings:SetHeight(panelHeight)
settings:SetMovable(true)
settings:EnableMouse(true)
settings:RegisterForDrag("LeftButton")
settings:SetScript("OnDragStart", function() this:StartMoving() end)
settings:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
settings:SetFrameStrata("DIALOG")

local panelBackdrop = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 }
}
local function ColorStrip(parent, layer, r, g, b, a)
  local strip = parent:CreateTexture(nil, layer)
  strip:SetTexture(r, g, b, a)
  return strip
end

local function UseOptionsAtlas(texture, name, useAtlasSize)
  if not texture.SetAtlas or not _G.C_Texture or not _G.C_Texture.GetAtlasInfo then return end
  if not _G.C_Texture.GetAtlasInfo(name) then return end
  texture:SetAtlas(name, useAtlasSize)
  return true
end

local function CreateDivider(parent, vertical)
  local texture = ColorStrip(parent, "ARTWORK", .52, .52, .55, .32)
  if UseOptionsAtlas(texture, "Options_HorizontalDivider") and vertical then
    -- ClassicAPI's SetAtlas makes texture coordinates relative to the atlas entry.
    texture:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
  end
  if vertical then texture:SetWidth(1)
  else texture:SetHeight(1) end
  return texture
end

local function TintDivider(texture)
  local color = ShaguTweaks.UIBorder
  if color then texture:SetVertexColor(color.r, color.g, color.b, 1)
  else texture:SetVertexColor(1, 1, 1, 1) end
end

local header, title
if nativeChrome then
  title = settings.NineSlice.Text
else
  settings:SetBackdrop(panelBackdrop)
  settings:SetBackdropColor(.12, .12, .14, .82)
  header = ColorStrip(settings, "BORDER", .16, .16, .18, .96)
  header:SetPoint("TOPLEFT", settings, "TOPLEFT", 5, -5)
  header:SetPoint("TOPRIGHT", settings, "TOPRIGHT", -5, -5)
  header:SetHeight(24)
  title = settings:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", settings, "TOP", 0, -10)
end
title:SetText(T["ShaguTweaks Options"])

local nativeTab = nativePanel and nativePanel.GameTab and _G.MinimalTabMixin
local tab = CreateFrame("Button", nil, settings, nativeTab and "MinimalTabTemplate" or nil)
tab:SetPoint("TOPLEFT", settings, "TOPLEFT", 32, -27)
if nativeTab then
  tab.tabText = "ShaguTweaks"
  tab.Text:SetText(tab.tabText)
  tab:SetWidth(tab.Text:GetStringWidth() + 40)
  tab:SetSelected(true)
  tab:SetScript("OnClick", nil)
else
  tab:SetWidth(112); tab:SetHeight(37)
  tab:SetBackdrop(panelBackdrop)
  tab:SetBackdropColor(.13, .13, .15, .84)
  tab:SetBackdropBorderColor(.35, .35, .38, .65)
  local tabText = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  tabText:SetPoint("BOTTOM", tab, "BOTTOM", 0, 6)
  tabText:SetText("ShaguTweaks")
end

local pane = CreateFrame("Frame", nil, settings)
pane:SetPoint("TOPLEFT", settings, "TOPLEFT", 12, -62)
pane:SetPoint("BOTTOMRIGHT", settings, "BOTTOMRIGHT", -12, 40)
local fill = ColorStrip(pane, "BACKGROUND", .05, .05, .07, .32)
if UseOptionsAtlas(fill, "Options_InnerFrame") then
  fill:SetPoint("TOPLEFT", settings, "TOPLEFT", 17, -64)
  fill:SetPoint("BOTTOMRIGHT", settings, "BOTTOMRIGHT", -17, 42)
else
  fill:SetAllPoints(pane)
end
local divider = CreateDivider(pane, true)
divider:SetPoint("TOPLEFT", pane, "TOPLEFT", sidebarWidth, -10)
divider:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", sidebarWidth, 10)

settings.sidebar = CreateFrame("ScrollFrame", nil, pane)
settings.sidebar:SetPoint("TOPLEFT", pane, "TOPLEFT", 9, -10)
settings.sidebar:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 9, 10)
settings.sidebar:SetWidth(sidebarWidth - 5)
settings.sidebar:EnableMouseWheel(true)
settings.sidebar:SetScript("OnMouseWheel", function()
  local range = math.max(0, settings.categoryList:GetHeight() - settings.sidebar:GetHeight())
  settings.sidebar:SetVerticalScroll(math.max(0, math.min(range, settings.sidebar:GetVerticalScroll() - arg1 * rowHeight)))
end)
settings.categoryList = CreateFrame("Frame", nil, settings.sidebar)
settings.categoryList:SetWidth(sidebarWidth - 5)
settings.categoryList:SetHeight(1)
settings.sidebar:SetScrollChild(settings.categoryList)
settings.categoryButtons = {}

local modernScroll = _G.AddonList and _G.AddonList.ScrollBar and _G.MinimalScrollBarThumbScriptsMixin
settings.scrollframe = CreateFrame("ScrollFrame", "AdvancedSettingsGUIScrollframe", pane,
  not modernScroll and "UIPanelScrollFrameTemplate" or nil)
settings.scrollframe:SetPoint("TOPLEFT", pane, "TOPLEFT", sidebarWidth + 12, -10)
settings.scrollframe:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -28, 10)
settings.container = CreateFrame("Frame", "AdvancedSettingsGUIContainer", settings.scrollframe)
settings.container:SetWidth(1)
settings.container:SetHeight(1)
settings.scrollframe:SetScrollChild(settings.container)
local scrollbar = _G.AdvancedSettingsGUIScrollframeScrollBar
local scrollRange = 0
if modernScroll then
  scrollbar = CreateFrame("EventFrame", nil, pane, "MinimalScrollBar")
  scrollbar:SetPoint("TOPLEFT", pane, "TOPRIGHT", -21, -12)
  scrollbar:SetPoint("BOTTOMLEFT", pane, "BOTTOMRIGHT", -21, 12)
  scrollbar:RegisterCallback("OnScroll", function()
    settings.scrollframe:SetVerticalScroll(scrollRange * scrollbar:GetScrollPercentage())
  end, settings)
end
local function ScrollToTop()
  if modernScroll then scrollbar:SetScrollPercentage(0, true)
  elseif scrollbar then scrollbar:SetValue(0) end
  settings.scrollframe:SetVerticalScroll(0)
end
settings.scrollframe:EnableMouseWheel(true)
settings.scrollframe:SetScript("OnMouseWheel", function()
  if scrollRange == 0 then return end
  if modernScroll then
    local position = scrollbar:GetScrollPercentage() - arg1 * rowHeight / scrollRange
    scrollbar:SetScrollPercentage(math.max(0, math.min(1, position)), true)
  elseif scrollbar then
    scrollbar:SetValue(math.max(0, math.min(scrollRange, scrollbar:GetValue() - arg1 * rowHeight)))
  end
end)
settings.empty = settings.container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
settings.empty:SetPoint("TOP", settings.container, "TOP", 0, -24)
settings.empty:SetText(T["No matching options."])
settings.empty:Hide()

local close = nativeChrome and settings.ClosePanelButton
if not close then
  close = CreateFrame("Button", nil, settings, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", settings, "TOPRIGHT", 2, 2)
end
close:SetScript("OnClick", function() settings:Hide() end)

settings.cancel = CreateFrame("Button", "AdvancedSettingsGUICancel", settings, "UIPanelButtonTemplate")
settings.cancel:SetWidth(90)
settings.cancel:SetHeight(22)
settings.cancel:SetPoint("BOTTOMRIGHT", settings, "BOTTOMRIGHT", -16, 12)
settings.cancel:SetText(CANCEL)
settings.cancel:SetScript("OnClick", function()
  current_config = {}
  settings:Hide()
end)

settings.okay = CreateFrame("Button", "AdvancedSettingsGUIOkay", settings, "UIPanelButtonTemplate")
settings.okay:SetWidth(90)
settings.okay:SetHeight(22)
settings.okay:SetPoint("RIGHT", settings.cancel, "LEFT", -6, 0)
settings.okay:SetText(APPLY or T["Apply"])
settings.okay:SetScript("OnClick", function()
  local reload

  -- save temporary config to real config
  for k, v in pairs(current_config) do
    if k ~= "overwrites" then
      -- check if reload is required
      if current_config[k] ~= ShaguTweaks_config[k] then
        reload = true
      end

      -- set new config
      ShaguTweaks_config[k] = v
    end
  end

  -- Replace the staged overwrite snapshot so Defaults also removes old keys.
  local previous = ShaguTweaks_config.overwrites or {}
  local staged = current_config.overwrites
  for k, value in pairs(staged) do
    if previous[k] ~= value then reload = true; break end
  end
  if not reload then
    for k in pairs(previous) do
      if staged[k] == nil then reload = true; break end
    end
  end
  ShaguTweaks_config.overwrites = staged

  -- reload the UI if required
  if reload then
    Minimap:SetMaskTexture("Textures\\MinimapMask")
    ReloadUI()
  end

  settings:Hide()
end)

local defaultsButton = CreateFrame("Button", "AdvancedSettingsGUIDefaults", settings, "UIPanelButtonTemplate")
defaultsButton:SetWidth(90)
defaultsButton:SetHeight(22)
defaultsButton:SetPoint("BOTTOMLEFT", settings, "BOTTOMLEFT", 16, 12)
defaultsButton:SetText(DEFAULTS)
defaultsButton:SetScript("OnClick", function()
  settings:defaults()
end)

settings.version = CreateFrame("Button", "AdvancedSettingsGUIVersion", settings, "UIPanelButtonTemplate")
settings.version:SetWidth(80)
settings.version:SetHeight(22)
settings.version:SetPoint("LEFT", defaultsButton, "RIGHT", 6, 0)
settings.version:SetText("v" .. (GetAddOnMetadata("ShaguTweaks", "Version") or "unknown"))

settings.projectLink = CreateFrame("Frame", "ShaguTweaksProjectLink", settings)
local projectLink = settings.projectLink
projectLink:SetWidth(420)
projectLink:SetHeight(110)
projectLink:SetPoint("CENTER", settings, "CENTER", 0, 0)
projectLink:SetFrameStrata("DIALOG")
projectLink:SetFrameLevel(settings:GetFrameLevel() + 10)
projectLink:EnableMouse(true)
projectLink:SetBackdrop({
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32,
  insets = { left = 11, right = 12, top = 12, bottom = 11 },
})
projectLink:Hide()
table.insert(UISpecialFrames, "ShaguTweaksProjectLink")
projectLink.label = projectLink:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
projectLink.label:SetPoint("TOP", projectLink, "TOP", 0, -16)
projectLink.label:SetText(T["Press Ctrl+C to copy the link."])
projectLink.edit = CreateFrame("EditBox", "ShaguTweaksProjectLinkEdit", projectLink, "InputBoxTemplate")
projectLink.edit:SetWidth(370)
projectLink.edit:SetHeight(24)
projectLink.edit:SetPoint("TOP", projectLink, "TOP", 0, -33)
projectLink.edit:SetAutoFocus(false)
projectLink.edit:SetScript("OnEscapePressed", function() projectLink:Hide() end)
projectLink.edit:SetScript("OnEnterPressed", function() projectLink:Hide() end)
projectLink:SetScript("OnHide", function() projectLink.edit:ClearFocus() end)
projectLink.close = CreateFrame("Button", nil, projectLink, "GameMenuButtonTemplate")
projectLink.close:SetWidth(90)
projectLink.close:SetPoint("BOTTOM", projectLink, "BOTTOM", 0, 12)
projectLink.close:SetText(CLOSE)
projectLink.close:SetScript("OnClick", function() projectLink:Hide() end)
settings.version:SetScript("OnClick", function()
  local color = ShaguTweaks.UIBorder
  if color then projectLink:SetBackdropBorderColor(color.r, color.g, color.b, 1) end
  projectLink:Show()
  projectLink.edit:SetText("https://octowow.st/git/OEVG/ShaguTweaks-ClassicAPI")
  projectLink.edit:SetFocus()
  projectLink.edit:HighlightText()
end)

local categoryParents = {
  [T["Player Auras"]] = T["Unit Frames"],
  [T["Target Auras"]] = T["Unit Frames"],
}
local searchIndex = {}
local function MatchesSearch(module, title, category, query)
  if query == "" then return true end
  if not searchIndex[module] then
    local text = title .. " " .. category .. " " .. (module.section or "") .. " " .. (module.description or "")
    if categoryParents[category] then text = text .. " " .. categoryParents[category] end
    if module.sliders then
      for _, slider in ipairs(module.sliders) do
        text = text .. " " .. (slider.label or slider.key)
      end
    end
    if module.labels then text = text .. " " .. table.concat(module.labels, " ") end
    searchIndex[module] = string.lower(text)
  end
  return string.find(searchIndex[module], query, 1, true) ~= nil
end

local nativeSearch = _G.SettingsPanel and type(_G.SearchBoxTemplate_OnTextChanged) == "function"
settings.search = CreateFrame("EditBox", "AdvancedSettingsGUISearch", settings,
  nativeSearch and "ClassicAPISearchBoxTemplate" or "InputBoxTemplate")
settings.search:SetPoint("TOPRIGHT", settings, "TOPRIGHT", nativeSearch and -18 or -50, -33)
settings.search:SetWidth(350)
settings.search:SetHeight(22)
settings.search:SetFrameLevel(settings:GetFrameLevel() + 5)
settings.search:SetAutoFocus(false)
if not nativeSearch then
  settings.search:SetScript("OnEscapePressed", function() this:ClearFocus() end)
  settings.search:SetScript("OnEnterPressed", function() this:ClearFocus() end)
end
local nativeSearchChanged = settings.search:GetScript("OnTextChanged")
settings.search:SetScript("OnTextChanged", function()
  if nativeSearchChanged then nativeSearchChanged(this) end
  local query = string.lower(string.gsub(string.gsub(this:GetText() or "", "^%s+", ""), "%s+$", ""))
  if query == (settings.query or "") then return end
  settings.query = query
  ScrollToTop()
  if settings.load then settings:load() end
end)
if not nativeSearch then
  local searchLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  searchLabel:SetPoint("RIGHT", settings.search, "LEFT", -8, 0)
  searchLabel:SetText(T["Search:"])
  settings.searchClear = CreateFrame("Button", "AdvancedSettingsGUISearchClear", settings, "UIPanelButtonTemplate")
  settings.searchClear:SetPoint("LEFT", settings.search, "RIGHT", 8, 0)
  settings.searchClear:SetWidth(22)
  settings.searchClear:SetHeight(20)
  settings.searchClear:SetText("X")
  settings.searchClear:SetScript("OnClick", function()
    settings.search:SetText("")
    settings.search:ClearFocus()
  end)
end

local function ShowSettingsTooltip(owner, title, description)
  GameTooltip:SetOwner(owner, "ANCHOR_TOPLEFT")
  GameTooltip:SetText(title, nil, nil, nil, nil, 1)
  GameTooltip:AddLine(description, 1, 1, 1, 1, 1)
  GameTooltip:Show()
end

local function ShowOptionTooltip()
  local button = this.option or this
  local module = ShaguTweaks.mods[button.title]
  ShowSettingsTooltip(button, module.title, button.unavailableReason or module.description)
end

local function HideOptionTooltip() GameTooltip:Hide() end

settings.UpdateOptionAvailability = function(self)
  if not settings.entries then return end
  for title, button in pairs(settings.entries) do
    local module = ShaguTweaks.mods[title]
    if module and (module.requires or module.conflicts or module.unavailable) then
      local conflict = module.conflicts and IsAddOnLoaded(module.conflicts)
      local reason = module.unavailable and module.unavailable(current_config)
      local available = not (conflict or reason)
      for _, required in ipairs(module.requires or {}) do
        if current_config[required] ~= 1 then available = false end
      end
      if module.state then
        button:UpdateState()
      elseif module.conflicts or module.unavailable then
        button:SetChecked(available and IsChecked(title) or nil)
      end
      button.unavailableReason = reason
      button.dependencyMet = available
      if available then button:Enable() else button:Disable() end
      local label = button.label
      if label then
        if available then label:SetTextColor(1, .82, 0)
        else label:SetTextColor(.5, .5, .5) end
      end
      -- Disabled checkboxes can lose hover events. Give their help text a
      -- separate mouse target while an external dependency is unavailable.
      if reason and not button.disabledHover then
        local hover = CreateFrame("Frame", nil, button)
        hover.option = button
        hover:SetPoint("TOPLEFT", label or button, "TOPLEFT")
        hover:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, -4)
        hover:EnableMouse(1)
        hover:SetScript("OnEnter", ShowOptionTooltip)
        hover:SetScript("OnLeave", HideOptionTooltip)
        button.disabledHover = hover
      end
      if button.disabledHover then
        if reason then button.disabledHover:Show() else button.disabledHover:Hide() end
      end
    end
  end
end

local function SelectCategory()
  settings.selectedCategory = this.category
  settings.search:ClearFocus()
  ScrollToTop()
  local searching = settings.query and settings.query ~= ""
  if settings.search:GetText() ~= "" then
    settings.search:SetText("")
  end
  if not searching then settings:load() end
end

local categoryOrder = { [T["General"]] = 1, [T["Interface"]] = 2 }
local function SortCategories(a, b)
  local firstRoot, secondRoot = categoryParents[a] or a, categoryParents[b] or b
  if firstRoot == secondRoot then
    if a == firstRoot or b == firstRoot then return a == firstRoot and b ~= firstRoot end
    return a < b
  end
  local first, second = categoryOrder[firstRoot] or 3, categoryOrder[secondRoot] or 3
  if first ~= second then return first < second end
  return firstRoot < secondRoot
end

local function LayoutSidebar(categories, query)
  local index = 0
  for _, button in pairs(settings.categoryButtons) do button:Hide() end
  for category in ShaguTweaks.spairs(categories, SortCategories) do
    if not settings.selectedCategory then settings.selectedCategory = category end
    local button = settings.categoryButtons[category]
    if not button then
      button = CreateFrame("Button", nil, settings.categoryList)
      button.category = category
      button:SetHeight(20)
      button:SetScript("OnClick", SelectCategory)
      button.selection = ColorStrip(button, "BACKGROUND", .45, .36, .15, .25)
      if UseOptionsAtlas(button.selection, "Options_List_Active", true) then
        button.selection:SetPoint("CENTER", button, "CENTER")
        local hover = button:CreateTexture(nil, "BACKGROUND")
        if UseOptionsAtlas(hover, "Options_List_Hover", true) then
          hover:SetPoint("CENTER", button, "CENTER")
          hover:Hide()
          button.hover = hover
          button:SetScript("OnEnter", function()
            if not this.selection:IsShown() then this.hover:Show() end
          end)
          button:SetScript("OnLeave", function() this.hover:Hide() end)
          button:SetScript("OnHide", function() this.hover:Hide() end)
        end
      else
        button.selection:SetAllPoints(button)
        button:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
      end
      button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      button.label:SetPoint("RIGHT", button, "RIGHT", -3, 1)
      button.label:SetPoint("LEFT", button, "LEFT", categoryParents[category] and 39 or 25, 1)
      button.label:SetJustifyH("LEFT")
      button.label:SetText(category)
      settings.categoryButtons[category] = button
    end
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", settings.categoryList, "TOPLEFT", 0, -index * 22)
    button:SetPoint("TOPRIGHT", settings.categoryList, "TOPRIGHT", 0, -index * 22)
    local selected = query == "" and category == settings.selectedCategory
    if selected then
      if button.hover then button.hover:Hide() end
      button.selection:Show()
      button.label:SetTextColor(1, 1, 1)
    else
      button.selection:Hide()
      button.label:SetTextColor(1, .82, 0)
    end
    button:Show()
    index = index + 1
  end
  settings.categoryList:SetHeight(math.max(1, index * 22))
end

local nativeMode = nativePanel and _G.SettingsDropdownControlMixin and _G.DropdownWithSteppersAndLabelMixin
local nativeCheckbox = nativePanel and _G.SettingsCheckboxMixin

local function SelectedChoice(option)
  if option == modeOption then return SelectedMode() end
  local value = current_config[option.key] or option.default
  for index, choice in ipairs(option.values) do
    if choice == value then return index end
  end
  for index, choice in ipairs(option.values) do
    if choice == option.default then return index end
  end
end

local function StageChoice(option, index)
  if option == modeOption then
    StageMode(index)
  else
    current_config[option.key] = option.values[index]
  end
  settings:UpdateOptionAvailability()
end

local function AddChoiceTooltip(frame, option)
  if not frame or not option.description then return end
  local function HideTooltip()
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
  end
  ShaguTweaks.HookScript(frame, "OnEnter", function()
    ShowSettingsTooltip(frame, option.title, option.description)
  end)
  ShaguTweaks.HookScript(frame, "OnLeave", HideTooltip)
  ShaguTweaks.HookScript(frame, "OnHide", HideTooltip)
end

local function LayoutChoice(panel, option, y, controlX, width)
  local holder = settings.entries[option.key]
  if not holder then
    holder = CreateFrame("Frame", nil, panel)
    holder:SetHeight(rowHeight)
    holder.label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    holder.label:SetPoint("LEFT", holder, "LEFT", 0, 0)
    holder.label:SetText(option.title)
    if nativeMode then
      local control = CreateFrame("Frame", nil, holder, "SettingsDropdownWithButtonsTemplate")
      control:SetHeight(26)
      control.Dropdown:SetupMenu(function(dropdown, root)
        local function IsSelected(index) return SelectedChoice(option) == index end
        local function Select(index)
          if holder.conflicted then return end
          StageChoice(option, index)
          -- ClassicAPI's stepper pick updates the label without notifying the arrows.
          dropdown:SignalUpdate()
        end
        for index, label in ipairs(option.labels) do
          root:CreateHighlightRadio(label, IsSelected, Select, index)
        end
      end)
      holder.control = control
      holder.dropdown = control.Dropdown
      AddChoiceTooltip(control.Dropdown, option)
      AddChoiceTooltip(control.DecrementButton, option)
      AddChoiceTooltip(control.IncrementButton, option)
    else
      local name = option.widgetName or "AdvancedSettingsGUI" .. option.key
      local dropdown = CreateFrame("Frame", name, holder, "UIDropDownMenuTemplate")
      UIDropDownMenu_SetWidth(option == modeOption and 110 or 172, dropdown)
      UIDropDownMenu_Initialize(dropdown, function()
        local selected = SelectedChoice(option)
        for index, label in ipairs(option.labels) do
          local choice = index
          local info = { text = label, checked = selected == index, func = function()
            if holder.conflicted then return end
            StageChoice(option, choice)
            UIDropDownMenu_SetSelectedID(dropdown, choice)
            UIDropDownMenu_SetText(option.labels[choice], dropdown)
          end }
          UIDropDownMenu_AddButton(info)
        end
      end)
      holder:SetScript("OnHide", function() if CloseDropDownMenus then CloseDropDownMenus() end end)
      holder.dropdown = dropdown
      holder.toggle = _G[name .. "Button"]
      AddChoiceTooltip(holder.toggle, option)
    end
    holder:EnableMouse(true)
    AddChoiceTooltip(holder, option)
    settings.entries[option.key] = holder
    if option == modeOption then settings.modeDropdown = holder.dropdown end
  end
  holder:ClearAllPoints()
  holder:SetPoint("TOPLEFT", panel, "TOPLEFT", labelInset, -y)
  holder:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -y)
  local dropdown = holder.dropdown
  if option.conflicts then
    holder.conflicted = IsAddOnLoaded(option.conflicts)
    local toggle = holder.control and dropdown or holder.toggle
    if toggle then
      if holder.conflicted then toggle:Disable() else toggle:Enable() end
    end
    if holder.conflicted then holder.label:SetTextColor(.5, .5, .5)
    else holder.label:SetTextColor(1, .82, 0) end
  end
  if holder.control then
    local control = holder.control
    local dropdownWidth = math.min(220, width - controlX - 78)
    control:ClearAllPoints()
    control:SetPoint("LEFT", holder, "LEFT", controlX - labelInset + 29, 0)
    control:SetWidth(dropdownWidth)
    dropdown:SetWidth(dropdownWidth)
    dropdown:SignalUpdate()
    if holder.conflicted then
      control.DecrementButton:Disable()
      control.IncrementButton:Disable()
    end
    holder:Show()
    return
  end
  dropdown:ClearAllPoints()
  dropdown:SetPoint("LEFT", holder, "LEFT", controlX - labelInset - 16, -2)
  local selected = SelectedChoice(option)
  UIDropDownMenu_SetSelectedID(dropdown, selected)
  UIDropDownMenu_SetText(option.labels[selected], dropdown)
  local color = ShaguTweaks.UIBorder
  if color then
    for _, suffix in ipairs({ "Left", "Middle", "Right" }) do
      local texture = _G[(option.widgetName or "AdvancedSettingsGUI" .. option.key) .. suffix]
      if texture then texture:SetVertexColor(color.r, color.g, color.b, 1) end
    end
  end
  holder:Show()
end

local function ToggleModule()
  if this.dependencyMet == false then
    this:SetChecked(not this.unavailableReason and IsChecked(this.title) or nil)
    return
  end
  current_config[this.title] = this:GetChecked() and 1 or 0
  settings:UpdateOptionAvailability()
  PreviewSettings(current_config)
end

local function LayoutStatus(panel, module, key, y, controlX, width)
  local row = settings.entries[key]
  if not row then
    row = CreateFrame("Frame", nil, panel)
    row:SetHeight(rowHeight)
    row:EnableMouse(true)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetText(module.title)
    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local detection = module.clientMod
    if detection.detected then
      local status = detection.version or T["Loaded"]
      row.status:SetText("|cff40ff40" .. status .. "|r")
    else
      row.status:SetText("|cff808080" .. T["Not Detected"] .. "|r")
    end
    AddChoiceTooltip(row, module)
    settings.entries[key] = row
  end
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", panel, "TOPLEFT", labelInset, -y)
  row:SetWidth(width - labelInset)
  row.status:ClearAllPoints()
  row.status:SetPoint("LEFT", row, "LEFT", controlX - labelInset, 0)
  row:Show()
end

local function LayoutModule(panel, module, key, y, controlX)
  local button = settings.entries[key]
  if not button then
    button = CreateFrame("CheckButton", "AdvancedSettingsGUI" .. key, panel,
      nativeCheckbox and "SettingsCheckboxTemplate" or "OptionsCheckButtonTemplate")
    button:SetWidth(checkboxWidth); button:SetHeight(checkboxHeight)
    button.title = key
    button:SetScript("OnClick", ToggleModule)
    button:SetScript("OnEnter", ShowOptionTooltip)
    button:SetScript("OnLeave", HideOptionTooltip)
    button:SetScript("OnHide", HideOptionTooltip)
    local text = not nativeCheckbox and _G["AdvancedSettingsGUI" .. key .. "Text"]
      or button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if _G.GameFontNormal then text:SetFontObject(_G.GameFontNormal) end
    text:ClearAllPoints()
    text:SetPoint("RIGHT", button, "LEFT", -12, 0)
    text:SetJustifyH("LEFT")
    text:SetText(module.title)
    button.label = text
    settings.entries[key] = button
  end
  button.label:SetWidth(controlX - labelInset - 12)
  button:SetHitRectInsets(labelInset - controlX, 0, -3, -3)
  button:ClearAllPoints()
  button:SetPoint("TOPLEFT", panel, "TOPLEFT", controlX, -y - (rowHeight - checkboxHeight) / 2)
  button:SetChecked(IsChecked(key))
  button:Show()
end

local function UpdateStateButton(button)
  local state = ShaguTweaks.mods[button.title].state
  button:SetText(state.get() and (state.stop or T["Stop Test"]) or (state.start or T["Start Test"]))
end

local function ToggleState()
  local state = ShaguTweaks.mods[this.title].state
  state.set(not state.get())
  PreviewSettings(current_config)
  this:UpdateState()
end

local function LayoutStateButton(panel, module, key, y, controlX)
  local button = settings.entries[key]
  if not button then
    button = CreateFrame("Button", "AdvancedSettingsGUI" .. key, panel, "UIPanelButtonTemplate")
    button:SetWidth(110)
    button:SetHeight(22)
    button.title = key
    button.UpdateState = UpdateStateButton
    button:SetScript("OnClick", ToggleState)
    button:SetScript("OnEnter", ShowOptionTooltip)
    button:SetScript("OnLeave", HideOptionTooltip)
    button:SetScript("OnHide", HideOptionTooltip)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.label:SetPoint("RIGHT", button, "LEFT", -12, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetText(module.title)
    settings.entries[key] = button
  end
  button.label:SetWidth(controlX - labelInset - 12)
  button:ClearAllPoints()
  button:SetPoint("TOPLEFT", panel, "TOPLEFT", controlX, -y - (rowHeight - 22) / 2)
  button:UpdateState()
  button:Show()
end

local function UpdateSliderValue()
  local value = math.floor(this:GetValue() + .5)
  this.label:SetText(this.labelText .. ": " .. value)
  current_config.overwrites = current_config.overwrites or {}
  current_config.overwrites[this.settingKey] = value
  PreviewSettings(current_config)
end

local function SliderValue(definition)
  local value = tonumber(current_config.overwrites and current_config.overwrites[definition.key])
    or definition.default or definition.min
  return math.max(definition.min, math.min(definition.max, value))
end

local function LayoutSlider(panel, definition, y, controlX, width, module)
  local key = "slider:" .. definition.key
  local slider = settings.entries[key]
  if not slider then
    local name = "AdvancedSettingsGUISlider" .. string.gsub(definition.key, "[^%w]", "_")
    slider = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
    slider.label = _G[name .. "Text"]
    slider.labelText = definition.label or definition.key
    slider.settingKey = definition.key
    if module then
      slider.title = module.title
      slider:SetScript("OnEnter", ShowOptionTooltip)
      slider:SetScript("OnLeave", HideOptionTooltip)
      slider:SetScript("OnHide", HideOptionTooltip)
    end
    _G[name .. "Low"]:SetText(definition.min)
    _G[name .. "High"]:SetText(definition.max)
    slider:SetMinMaxValues(definition.min, definition.max)
    slider:SetValueStep(definition.step or 1)
    settings.entries[key] = slider
  end
  slider:ClearAllPoints()
  slider:SetPoint("TOPLEFT", panel, "TOPLEFT", 24, -y - 15)
  slider:SetWidth(math.min(width - 52, controlX + 105))
  local value = SliderValue(definition)
  slider:SetScript("OnValueChanged", nil)
  slider:SetValue(value)
  slider.label:SetText(slider.labelText .. ": " .. value)
  slider:SetScript("OnValueChanged", UpdateSliderValue)
  slider:Show()
end

local nativeSlider = _G.MinimalSliderWithSteppersMixin
local function LayoutSettingSlider(panel, module, y, controlX, width)
  local definition = module.slider
  if not nativeSlider then
    LayoutSlider(panel, definition, y, controlX, width, module)
    return 42
  end

  local key = "slider:" .. definition.key
  local slider = settings.entries[key]
  if not slider then
    slider = CreateFrame("Frame", nil, panel, "MinimalSliderWithSteppersTemplate")
    slider.label = slider:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    slider.label:SetJustifyH("LEFT")
    slider.label:SetText(module.title)
    local function DisplayValue(value) return tostring(math.floor(value + .5)) end
    slider:Init(definition.default, definition.min, definition.max,
      (definition.max - definition.min) / (definition.step or 1), { [nativeSlider.Label.Right] = DisplayValue })
    slider:RegisterCallback(nativeSlider.Event.OnValueChanged, function(_, value)
      if slider.loading then return end
      current_config.overwrites[definition.key] = math.floor(value + .5)
      PreviewSettings(current_config)
    end, slider)
    slider.Slider.title = module.title
    ShaguTweaks.HookScript(slider.Slider, "OnEnter", ShowOptionTooltip)
    ShaguTweaks.HookScript(slider.Slider, "OnLeave", HideOptionTooltip)
    slider:SetScript("OnHide", HideOptionTooltip)
    settings.entries[key] = slider
  end
  local x = controlX - 16
  slider:ClearAllPoints()
  slider:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y - (rowHeight - 30) / 2)
  slider:SetWidth(math.min(250, width - x - 45))
  slider:SetHeight(30)
  slider.label:ClearAllPoints()
  slider.label:SetPoint("LEFT", slider, "LEFT", labelInset - x, 0)
  slider.label:SetWidth(x - labelInset - 6)
  slider.loading = true
  slider:SetValue(math.floor(SliderValue(definition) + .5))
  slider.loading = nil
  slider:Show()
  return rowHeight
end

local function LayoutCategory(category, entries, showMode, y, width)
  local panel = settings.category[category]
  if not panel then
    panel = CreateFrame("Frame", nil, settings.container)
    panel.heading = panel:CreateFontString(nil, "OVERLAY", _G.GameFontHighlightHuge and "GameFontHighlightHuge" or "GameFontHighlightLarge")
    panel.heading:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -22)
    panel.heading:SetText(category)
    panel.rule = CreateDivider(panel)
    panel.rule:SetPoint("TOP", panel, "TOP", 0, -50)
    settings.category[category] = panel
  end
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", settings.container, "TOPLEFT", 0, -y)
  panel:SetWidth(width)
  panel.rule:SetWidth(math.max(1, math.min(630, width - 22)))
  TintDivider(panel.rule)
  panel:Show()

  local controlX = math.min(width - 155, 252)
  local offset = 58
  if showMode then
    LayoutChoice(panel, modeOption, offset, controlX, width)
    offset = offset + rowHeight
  end

  local orderedTitles = {}
  for key in pairs(entries) do
    table.insert(orderedTitles, key)
  end
  table.sort(orderedTitles, function(a, b)
    if a == borderTitle or b == borderTitle then return a == borderTitle and b ~= borderTitle end
    local first, second = entries[a].section or "", entries[b].section or ""
    if first ~= second then return first < second end
    local firstOrder, secondOrder = entries[a].sortOrder or 0, entries[b].sortOrder or 0
    if firstOrder ~= secondOrder then return firstOrder < secondOrder end
    local firstAfter, secondAfter = entries[a].sortAfter, entries[b].sortAfter
    if firstAfter == b or secondAfter == a then return secondAfter == a end
    return (firstAfter or a) < (secondAfter or b)
  end)
  for _, heading in pairs(panel.sectionHeadings or {}) do heading:Hide() end
  local section
  local hasRows = showMode
  for _, key in ipairs(orderedTitles) do
    local module = entries[key]
    if module.section and module.section ~= section then
      if hasRows then offset = offset + 12 end
      section = module.section
      panel.sectionHeadings = panel.sectionHeadings or {}
      local heading = panel.sectionHeadings[section]
      if not heading then
        heading = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        heading:SetText(section)
        panel.sectionHeadings[section] = heading
      end
      heading:ClearAllPoints()
      heading:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -offset - 6)
      heading:Show()
      offset = offset + 45
    end
    if module.slider then
      offset = offset + LayoutSettingSlider(panel, module, offset, controlX, width)
    else
      if module.clientMod then LayoutStatus(panel, module, key, offset, controlX, width)
      elseif module.values then LayoutChoice(panel, module, offset, controlX, width)
      elseif module.state then LayoutStateButton(panel, module, key, offset, controlX)
      else LayoutModule(panel, module, key, offset, controlX) end
      offset = offset + rowHeight
    end
    hasRows = true
    if module.sliders then
      for _, definition in ipairs(module.sliders) do
        LayoutSlider(panel, definition, offset, controlX, width)
        offset = offset + 42
      end
    end
  end
  panel:SetHeight(offset + 12)
  return offset + 12
end

settings.load = function()
  TintDivider(divider)
  local width = math.min(UIParent:GetWidth() - 24, panelWidth)
  local height = math.min(UIParent:GetHeight() - 28, panelHeight)
  settings:SetWidth(width)
  settings:SetHeight(height)
  settings.search:SetWidth(math.min(350, width - 240))
  local contentWidth = width - sidebarWidth - 64
  local viewHeight = height - 122
  settings.container:SetWidth(contentWidth)
  settings.entries = settings.entries or {}
  settings.category = settings.category or {}
  for _, widget in pairs(settings.entries) do widget:Hide() end
  for _, panel in pairs(settings.category) do panel:Hide() end

  local query = settings.query or ""
  local expansion = ShaguTweaks:GetExpansion()
  local categories = {}
  local matches = {}
  for key, module in pairs(ShaguTweaks.mods) do
    if key ~= darkKey and key ~= goldKey and module.expansions[expansion] then
      local category = module.category or T["General"]
      categories[category] = true
      if MatchesSearch(module, key, category, query) then
        matches[category] = matches[category] or {}
        matches[category][key] = module
      end
    end
  end
  if expansion == "vanilla" then
    for _, option in ipairs(ShaguTweaks.errorOptions or {}) do
      local category = option.category
      categories[category] = true
      if MatchesSearch(option, option.title, category, query) then
        matches[category] = matches[category] or {}
        matches[category][option.title] = option
      end
    end
  end

  local hasMode = expansion == "vanilla" and (ShaguTweaks.mods[darkKey] or ShaguTweaks.mods[goldKey])
  local showMode = hasMode and MatchesSearch(modeOption, modeKey, modeOption.category, query)
  if hasMode then categories[modeOption.category] = true end
  if showMode then matches[modeOption.category] = matches[modeOption.category] or {} end

  if not categories[settings.selectedCategory] then
    settings.selectedCategory = nil
  end
  LayoutSidebar(categories, query)
  local requiredHeight = 0
  for category, entries in ShaguTweaks.spairs(matches, SortCategories) do
    if query ~= "" or category == settings.selectedCategory then
      local withMode = showMode and category == modeOption.category
      requiredHeight = requiredHeight + LayoutCategory(category, entries, withMode, requiredHeight, contentWidth)
    end
  end
  settings:UpdateOptionAvailability()
  if requiredHeight == 0 then settings.empty:Show() else settings.empty:Hide() end
  settings.container:SetHeight(math.max(viewHeight, requiredHeight))
  scrollRange = math.max(0, requiredHeight - viewHeight)
  settings.scrollframe:UpdateScrollChildRect()

  if modernScroll then
    if scrollRange > 0 then
      scrollbar:Show()
      scrollbar:SetVisibleExtentPercentage(viewHeight / requiredHeight)
      scrollbar:SetPanExtentPercentage(math.min(1, rowHeight / scrollRange))
      settings.scrollframe:SetVerticalScroll(scrollRange * scrollbar:GetScrollPercentage())
    else
      scrollbar:Hide()
      ScrollToTop()
    end
  elseif scrollRange == 0 then
    ScrollToTop()
  end
end

settings.defaults = function()
  -- read default settings from modules
  for title, mod in pairs(ShaguTweaks.mods) do
    if mod.values then
      current_config[mod.key] = mod.default
    elseif not mod.clientMod and not mod.slider and not mod.state then
      current_config[title] = mod.enabled and 1 or 0
    end
  end
  for _, option in ipairs(ShaguTweaks.errorOptions or {}) do
    current_config[option.key] = option.default
  end

  -- reset slider overwrite values to module defaults
  current_config.overwrites = {}
  for title, mod in pairs(ShaguTweaks.mods) do
    if mod.config then
      for k, v in pairs(mod.config) do
        current_config.overwrites[k] = v
      end
    end
  end
  for _, mod in pairs(ShaguTweaks.mods) do
    if mod.slider then current_config.overwrites[mod.slider.key] = mod.slider.default end
  end

  settings:load()
  PreviewSettings(current_config)
end

settings:SetScript("OnShow", function()
  -- read current config to temporary config
  current_config = {}
  for k, v in pairs(ShaguTweaks_config) do
    current_config[k] = v
  end
  -- Existing saves may contain both old toggles; retain Dark precedence.
  if current_config[darkKey] == 1 then current_config[goldKey] = 0 end
  -- copy overwrites into a separate table so Cancel discards slider changes
  current_config.overwrites = {}
  for k, v in pairs(ShaguTweaks_config.overwrites or {}) do
    current_config.overwrites[k] = v
  end

  if header then
    local color = ShaguTweaks.UIBorder
    if color then
      settings:SetBackdropBorderColor(color.r, color.g, color.b, 1)
    else
      settings:SetBackdropBorderColor(.6, .6, .62, 1)
    end
    if ShaguTweaks.GoldMode then
      header:SetTexture(.20, .14, .08, .96)
    elseif ShaguTweaks.DarkMode then
      header:SetTexture(.09, .09, .10, .96)
    end
  end
  ScrollToTop()
  settings:load()
end)

-- Keep the existing frame name for addons that anchor to this button.
GameMenuFrame:SetWidth(GameMenuFrame:GetWidth() - 10)
GameMenuFrame:SetHeight(GameMenuFrame:GetHeight() + 10)
local advanced = CreateFrame("Button", "GameMenuButtonAdvancedOptions", GameMenuFrame, "GameMenuButtonTemplate")
advanced:SetPoint("TOP", GameMenuButtonUIOptions, "BOTTOM", 0, -1)
advanced:SetText("ShaguTweaks")
advanced:SetScript("OnClick", function()
  HideUIPanel(GameMenuFrame)
  settings:Show()
end)

GameMenuButtonKeybindings:ClearAllPoints()
GameMenuButtonKeybindings:SetPoint("TOP", advanced, "BOTTOM", 0, -1)
