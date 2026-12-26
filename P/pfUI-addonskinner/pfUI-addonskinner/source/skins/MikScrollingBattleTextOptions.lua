-- Mik's Scrolling Battle Text -- the options window.
--
-- MSBT itself is scrolling text on the WorldFrame and has nothing to skin. Its
-- configuration lives in the load-on-demand MikScrollingBattleTextOptions
-- addon, which includes a main window and three configuration dialogs.
--
-- Registered under the options addon's own folder name so ADDON_LOADED fires
-- the skin at the moment the window is first opened, rather than at login when
-- none of these frames exist yet.
pfUI.addonskinner:RegisterSkin("MikScrollingBattleTextOptions", function()
  if not (pfUI and pfUI.api and pfUI_config) then return end

  local penv = pfUI:GetEnvironment()
  local StripTextures, CreateBackdrop = penv.StripTextures, penv.CreateBackdrop
  local CreateBackdropShadow = penv.CreateBackdropShadow
  local SkinButton, SkinCloseButton = penv.SkinButton, penv.SkinCloseButton
  local SkinScrollbar = penv.SkinScrollbar
  local SkinTab = penv.SkinTab

  -- Isolate every widget. The skinner already wraps the whole skin in one
  -- pcall, which means a single bad call takes the rest of the window with it:
  -- passing a ScrollFrame to SkinScrollbar (it wants the scrollbar) aborted the
  -- walk on the first tab that had one, so the General tab came out perfect and
  -- every tab after it was left completely unskinned. One widget failing must
  -- not cost the other hundred and fifty.
  local function try(fn, a, b, c, d)
    if not fn then return end
    return pcall(fn, a, b, c, d)
  end

  local skinnedDropdowns = {}

  local function SkinDropdown(frame, button)
    local name = frame:GetName()
    local left, middle, right = _G[name .. "Left"], _G[name .. "Middle"], _G[name .. "Right"]
    if left and middle and right then
      -- The stock textures extend beyond the visible field. Follow the
      -- existing arrow and left cap so MSBT still controls the field width.
      local field = CreateFrame("Frame", nil, frame)
      field:SetFrameLevel(math.max(frame:GetFrameLevel() - 1, 0))
      field:SetHeight(20)
      field:SetPoint("LEFT", left, "LEFT", 16, 2)
      field:SetPoint("RIGHT", button, "RIGHT")
      CreateBackdrop(field, nil, true)
      left:Hide()
      middle:Hide()
      right:Hide()
    end

    StripTextures(button)
    local arrow = CreateFrame("Button", nil, button)
    arrow:SetPoint("CENTER", button, "CENTER")
    arrow:EnableMouse(false)
    penv.SkinArrowButton(arrow, "down", 16)
    arrow.pfSkinned = true
    button.backdrop = arrow
    penv.SetHighlight(button)

    local function UpdateArrow()
      arrow.icon:SetAlpha(button:IsEnabled() == 0 and .25 or .8)
    end
    UpdateArrow()
    button:HookScript("OnEnable", UpdateArrow)
    button:HookScript("OnDisable", UpdateArrow)
    skinnedDropdowns[name] = true
  end

  local function SkinDropdownList()
    local list = _G.DropDownList1
    local dialogBackdrop, menuBackdrop = _G.DropDownList1Backdrop, _G.DropDownList1MenuBackdrop
    if not (list and dialogBackdrop and menuBackdrop) then return end

    local backdrop = CreateFrame("Frame", nil, list)
    backdrop:SetFrameLevel(list:GetFrameLevel())
    backdrop:SetAllPoints(list)
    CreateBackdrop(backdrop, nil, true)
    backdrop:Hide()

    local originalBackdrop
    list:HookScript("OnShow", function()
      if not skinnedDropdowns[UIDROPDOWNMENU_OPEN_MENU] then return end
      originalBackdrop = menuBackdrop:IsShown() and menuBackdrop or dialogBackdrop
      originalBackdrop:Hide()
      backdrop:Show()
    end)
    list:HookScript("OnHide", function()
      backdrop:Hide()
      if originalBackdrop then
        originalBackdrop:Show()
        originalBackdrop = nil
      end
    end)
  end

  local function SkinCheckbox(checkbox)
    local insets = checkbox.GetHitRectInsets and {checkbox:GetHitRectInsets()} or {0, 0, 0, 0}
    penv.SkinCheckbox(checkbox)
    checkbox:SetHitRectInsets(unpack(insets))

    local backdrop = checkbox.backdrop
    backdrop:ClearAllPoints()
    backdrop:SetPoint("CENTER", checkbox, "CENTER")
    backdrop:SetSize(14, 14)

    local checked = checkbox:GetCheckedTexture()
    local disabled = checkbox.GetDisabledCheckedTexture and checkbox:GetDisabledCheckedTexture()
    for _, mark in pairs({checked, disabled}) do
      mark:ClearAllPoints()
      mark:SetPoint("CENTER", checkbox, "CENTER")
      mark:SetSize(18, 18)
    end
  end

  local function SkinSlider(frame)
    CreateBackdrop(frame, nil, true)
    local thumb = frame:GetThumbTexture()
    if thumb then
      thumb:SetColorTexture(1, .82, 0)
      thumb:SetSize(17, 10)
    end
  end

  -- Enumerating names is hopeless here -- the event and trigger rows alone are
  -- generated from templates in the hundreds -- so walk the tree and skin by
  -- object type. Each widget is marked so reopening the window is a no-op.
  local function SkinChildren(frame, depth)
    if not frame or depth > 6 then return end

    local children = { frame:GetChildren() }
    for _, child in ipairs(children) do
      if child and not child.pfSkinned then
        local name = child.GetName and child:GetName() or nil
        local otype = child.GetObjectType and child:GetObjectType() or nil

        if otype == "Button" then
          if name and string.find(name, "CloseButton") then
            -- anchored to the backdrop by the caller, which owns it
          elseif name and string.find(name, "Tab%d+$") then
            -- Anchored to the END of the name on purpose. The six tab buttons
            -- are MSBTFrameOptionsTab1..Tab6, but every widget inside a tab is
            -- named through it -- MSBTFrameOptionsTab3FrameEvent1EditFontSettingsButton
            -- and so on -- so an unanchored "Tab%d" matched all of them and sent
            -- every button in the window through SkinTab instead of SkinButton.
            child.pfSkinned = try(SkinTab, child, true)
          elseif name and string.find(name, "ColorSwatch") then
            -- a colour swatch IS its texture; skinning it would hide the colour
          else
            try(SkinButton, child)
            child.pfSkinned = true
          end

        elseif otype == "CheckButton" then
          try(SkinCheckbox, child)
          child.pfSkinned = true

        elseif otype == "EditBox" then
          -- pfUI has no SkinEditBox; the convention elsewhere is to strip the
          -- Blizzard art and give it the standard backdrop.
          try(StripTextures, child)
          if child.SetBackdrop then child:SetBackdrop(nil) end
          try(CreateBackdrop, child, nil, nil, .8)
          child.pfSkinned = true

        elseif otype == "Slider" then
          try(SkinSlider, child)
          child.pfSkinned = true

        elseif otype == "ScrollFrame" then
          -- SkinScrollbar wants the scrollbar, not the scroll frame. Handing it
          -- the frame is what broke every tab past General.
          try(StripTextures, child)
          local scrollbar = name and _G[name .. "ScrollBar"]
          if scrollbar and try(SkinScrollbar, scrollbar) then
            scrollbar.pfSkinned = true
            local up = _G[name .. "ScrollBarScrollUpButton"]
            local down = _G[name .. "ScrollBarScrollDownButton"]
            if up then up.pfSkinned = true end
            if down then down.pfSkinned = true end
            child.pfSkinned = true
          end

        elseif otype == "Frame" and name and string.find(name, "Dropdown") then
          local button = _G[name .. "Button"]
          if button then
            child.pfSkinned = try(SkinDropdown, child, button)
            button.pfSkinned = child.pfSkinned
          end
        end
      end

      -- recurse regardless: tab frames hold most of the real widgets
      if child and child.GetChildren then SkinChildren(child, depth + 1) end
    end
  end

  local function SkinWindow(frame, name)
    if frame.pfSkinned then return end
    StripTextures(frame, true)

    local body = frame
    if name == "MSBTFrameOptions" then
      -- The options XML excludes the rightmost 35 units from its hit area.
      body = CreateFrame("Frame", nil, frame)
      body:SetFrameLevel(math.max(frame:GetFrameLevel() - 1, 0))
      body:SetPoint("TOPLEFT", frame, "TOPLEFT")
      body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -35, 0)
    end
    try(CreateBackdrop, body, nil, true, .9)
    try(CreateBackdropShadow, body)

    if name == "MSBTFrameOptions" then
      local icon = frame:CreateTexture(nil, "OVERLAY")
      icon:SetTexture("Interface\\FriendsFrame\\FriendsFrameScrollIcon")
      icon:SetSize(48, 48)
      icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -8)

      local title = MSBTFrameOptionsTitleText
      if title then
        title:ClearAllPoints()
        title:SetPoint("TOP", frame, "TOP", 0, -12)
      end
    end

    local close = _G[frame:GetName() .. "CloseButton"]
    if close then try(SkinCloseButton, close, body, -6, -6) end

    SkinChildren(frame, 0)
    frame.pfSkinned = true
  end

  local windows = {
    "MSBTFrameOptions",
    "MSBTFontSettingsFrame",
    "MSBTTriggerConfigFrame",
    "MSBTScrollAreaMoverControlFrame",
  }

  for _, name in ipairs(windows) do
    local frame = _G[name]
    if frame then
      SkinWindow(frame, name)
      penv.HookScript(frame, "OnShow", function()
        SkinChildren(frame, 0)
      end)
    end
  end

  SkinDropdownList()
  pfUI.addonskinner:UnregisterSkin("MikScrollingBattleTextOptions")
end)
