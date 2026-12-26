pfUI.addonskinner:RegisterSkin("AutoLFM", function()
  local main = AutoLFM_MainFrame
  if not (main and AutoLFM and AutoLFM.UI) then return end

  local api = pfUI:GetEnvironment()
  local styled = {}
  local red, green, blue = api.GetStringColor(pfUI_config.appearance.border.background)
  local classRed, classGreen, classBlue = PFUI_CLASS_COLORS[UnitClassBase("player")]:GetRGB()

  local function SkinWindow(frame, opacity)
    api.CreateBackdrop(frame, nil, true, opacity)
    api.CreateBackdropShadow(frame)
  end

  local function SkinIconButton(button)
    if not button then return end
    api.StripTextures(button, true, "BACKGROUND")
    api.CreateBackdrop(button, nil, true)
    api.SetHighlight(button)
  end

  local function SkinCheckbox(checkbox)
    local insets = checkbox.GetHitRectInsets and {checkbox:GetHitRectInsets()} or {0, 0, 0, 0}
    api.SkinCheckbox(checkbox)
    checkbox:SetHitRectInsets(unpack(insets))

    local backdrop = checkbox.backdrop
    backdrop:ClearAllPoints()
    backdrop:SetPoint("CENTER", checkbox, "CENTER")
    backdrop:SetSize(14, 14)

    local check = checkbox:GetCheckedTexture()
    local disabled = checkbox.GetDisabledCheckedTexture and checkbox:GetDisabledCheckedTexture()
    for _, mark in pairs({check, disabled}) do
      mark:ClearAllPoints()
      mark:SetPoint("CENTER", checkbox, "CENTER")
      mark:SetSize(18, 18)
    end
  end

  local function SkinScrollbar(scroll)
    local name = scroll:GetName()
    local bar = name and _G[name .. "ScrollBar"]
    local up = name and _G[name .. "ScrollBarScrollUpButton"]
    local down = name and _G[name .. "ScrollBarScrollDownButton"]
    if not (bar and up and down and bar:GetThumbTexture()) then return end

    api.SkinScrollbar(bar)
    styled[bar], styled[up], styled[down] = true, true, true
  end

  local function SkinPresetButton(button)
    for _, region in ipairs({button:GetRegions()}) do
      local texture = region.GetTexture and region:GetTexture()
      if type(texture) == "string" then
        local _, _, icon = string.find(texture, "([^\\/]+)$")
        if icon == "Up" or icon == "Down" then
          api.StripTextures(button)
          api.SkinArrowButton(button, string.lower(icon), 14)
          return
        elseif icon == "Close" then
          api.StripTextures(button)
          api.SkinCloseButton(button)
          return
        end
      end
    end
  end

  local function SkinDefaultPanelDropdown(frame)
    if not pfUIDropdownMixin then return end

    local storage = AutoLFM.Core.Storage
    local parent = frame:GetParent()
    local dropdown = CreateFrame("DropdownButton", nil, parent, "pfUIDropdownTemplate")
    dropdown:SetPoint("LEFT", parent, "LEFT", 16, -1)
    dropdown:SetWidth(frame:GetWidth() - 32)
    api.CreateBackdrop(dropdown, nil, true)
    styled[dropdown] = true
    styled[dropdown.Arrow] = true

    local function IsDefaultPanel(panel)
      return (storage.GetDefaultPanel() or "dungeons") == panel
    end

    local function SetDefaultPanel(panel)
      storage.SetDefaultPanel(panel)
    end

    dropdown:SetupMenu(function(_, menu)
      for _, label in ipairs({"Dungeons", "Raids", "Quests", "Messaging", "Presets"}) do
        menu:CreateRadio(label, IsDefaultPanel, SetDefaultPanel, string.lower(label))
      end
    end)
    api.HookScript(dropdown, "OnShow", function() dropdown:GenerateMenu() end)
    dropdown:GenerateMenu()
    frame:Hide()
  end

  local function SkinControls(frame)
    local parentName = frame:GetName() or ""
    for _, child in ipairs({frame:GetChildren()}) do
      if not styled[child] then
        styled[child] = true
        local name = child:GetName() or ""
        local kind = child:GetObjectType()
        if kind == "ScrollFrame" then
          SkinScrollbar(child)
        elseif kind == "CheckButton" then
          -- Dungeon filters use their original textures to show difficulty and selection.
          if not string.find(name, "Radio$") and not string.find(name, "_FiltersContainer_Filter%u+$") then
            SkinCheckbox(child)
          end
        elseif kind == "Slider" then
          local thumb = child:GetThumbTexture()
          if thumb then
            api.CreateBackdrop(child, nil, true)
            thumb:SetSize(17, 10)
            thumb:SetColorTexture(1, .82, 0)
          end
        elseif kind == "EditBox" and not string.find(parentName, "_EditBoxContainer$") then
          api.StripTextures(child, true, "BACKGROUND")
          api.CreateBackdrop(child, nil, true)
        elseif kind == "Frame" and string.find(name, "_EditBoxContainer$") then
          api.CreateBackdrop(child, nil, true)
        elseif kind == "Frame" and string.find(name, "_DefaultPanelDropdown$") then
          local button = _G[name .. "Button"]
          if button then
            styled[button] = true
            SkinDefaultPanelDropdown(child)
          end
        elseif kind == "Button" then
          if string.find(parentName, "^AutoLFM_PresetRow%d+$") then
            SkinPresetButton(child)
          elseif string.find(name, "_Var%aButton$") then
            SkinIconButton(child)
          elseif not string.find(name, "^AutoLFM_PresetRow%d+$") and (name ~= "" or child:GetText()) then
            api.StripTextures(child, true, "BACKGROUND")
            api.SkinButton(child)
          end
        end
      end
      SkinControls(child)
    end
  end

  api.StripTextures(main, true, "BACKGROUND")
  api.StripTextures(main, true, "ARTWORK")
  -- MainFrame.blp includes transparent space below and beside the panel.
  local body = CreateFrame("Frame", nil, main)
  body:SetFrameLevel(math.max(main:GetFrameLevel() - 1, 0))
  body:SetPoint("TOPLEFT", main, "TOPLEFT", 15, -13)
  body:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -32, 74)
  SkinWindow(body, .85)
  main:SetHitRectInsets(15, 32, 13, 74)

  local eye = AutoLFM_MainFrame_Icon
  if eye then
    -- Use the same circular texture as the pfUI radar, centered on the eye.
    local disc = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    local rim = main:CreateTexture(nil, "BACKGROUND")
    rim:SetTexture(disc)
    rim:SetSize(54, 54)
    rim:SetPoint("CENTER", eye, "CENTER")
    rim:SetVertexColor(.38, .38, .38)

    local portrait = main:CreateTexture(nil, "BORDER")
    portrait:SetTexture(disc)
    portrait:SetSize(50, 50)
    portrait:SetPoint("CENTER", eye, "CENTER")
    portrait:SetVertexColor(red, green, blue)
  end

  api.CreateBackdrop(AutoLFM_MainFrame_ContentContainer, nil, true, .45)
  api.CreateBackdrop(AutoLFM_MainFrame_MessagePreview, nil, true, .45)
  api.SkinButton(AutoLFM_MainFrame_MainButton)

  for _, child in ipairs({main:GetChildren()}) do
    if not child:GetName() and child:GetObjectType() == "Button" and child:GetPoint(1) == "TOPRIGHT" then
      api.SkinCloseButton(child, body, -6, -6)
      break
    end
  end

  for _, role in ipairs({"Tank", "Heal", "DPS"}) do
    local name = "AutoLFM_MainFrame_Role" .. role
    local button, checkbox = _G[name], _G[name .. "Checkbox"]
    if button and checkbox then
      -- pfUI places its checkbox backdrop one level below the checkbox.
      checkbox:SetFrameLevel(button:GetFrameLevel() + 2)
      SkinCheckbox(checkbox)
    end
  end
  for index = 1, 5 do
    local button = _G["AutoLFM_MainFrame_SideTab" .. index]
    SkinIconButton(button)
    if button and index == 1 then
      button:ClearAllPoints()
      button:SetPoint("TOPLEFT", body, "TOPRIGHT", 5, -150)
    end
    local check = button and button.GetCheckedTexture and button:GetCheckedTexture()
    if check then check:SetColorTexture(classRed, classGreen, classBlue, .25) end
  end

  local tabs = {}
  local previousTab
  for index = 1, 4 do
    local tab = _G["AutoLFM_MainFrame_Tab" .. index]
    if tab then
      tabs[index] = tab
      tab:SetSize(80, 23)
      tab:ClearAllPoints()
      if previousTab then
        tab:SetPoint("LEFT", previousTab, "RIGHT", 4, 0)
      else
        tab:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 1, -5)
      end
      SkinIconButton(tab)
      previousTab = tab
      local highlight = _G[tab:GetName() .. "_Highlight"]
      if highlight then highlight:SetAlpha(0) end
    end
  end
  local function UpdateTabs(bottom, side)
    for index, tab in pairs(tabs) do
      if bottom == index and not side then
        local tint = .18
        tab:SetBackdropColor(
          red + (classRed - red) * tint,
          green + (classGreen - green) * tint,
          blue + (classBlue - blue) * tint,
          .85
        )
      else
        tab:SetBackdropColor(red, green, blue, .85)
      end
    end
  end

  api.hooksecurefunc(AutoLFM.UI.MainFrame, "UpdateTabVisuals", UpdateTabs)
  if AutoLFM.Logic and AutoLFM.Logic.MainFrame then
    local logic = AutoLFM.Logic.MainFrame
    UpdateTabs(logic.GetCurrentBottomTab(), logic.GetCurrentSideTab())
  end

  for _, name in ipairs({"Dungeons", "Raids", "Quests", "Messaging", "Presets", "AutoInvite", "Settings"}) do
    local panel = _G["AutoLFM_Content_" .. name]
    if panel then
      SkinControls(panel)
      api.HookScript(panel, "OnShow", function() SkinControls(panel) end)
      local handler = AutoLFM.UI.Content and AutoLFM.UI.Content[name]
      if handler then api.hooksecurefunc(handler, "Refresh", function() SkinControls(panel) end) end
    end
  end

  local popup = AutoLFM_SavePresetPopup
  if popup then
    SkinWindow(popup, .9)
    SkinControls(popup)
  end

  local components = AutoLFM.Components
  if components then
    local darkUI = components.DarkUI
    if darkUI and darkUI.DarkenFrame then
      local DarkenFrame = darkUI.DarkenFrame
      darkUI.DarkenFrame = function(frame)
        -- Let pfUI own the appearance of these windows while its skin is active.
        if frame and frame ~= main and frame ~= popup and frame ~= AutoLFM_DebugWindow then
          return DarkenFrame(frame)
        end
      end
    end

    if components.Debug then
      api.hooksecurefunc(components.Debug, "CreateFrame", function()
        local frame = AutoLFM_DebugWindow
        if frame then
          SkinWindow(frame, .9)
          SkinControls(frame)
        end
      end)
    end
    if components.WelcomePopup then
      api.hooksecurefunc(components.WelcomePopup, "Show", function()
        local frame = AutoLFM_WelcomePopup
        if frame and not styled[frame] then
          SkinWindow(frame, .85)
          styled[frame] = true
        end
      end)
    end
  end

  pfUI.addonskinner:UnregisterSkin("AutoLFM")
end)
