pfUI.addonskinner:RegisterSkin("TrinketMenu", function()

  local font, font_size_key, font_color_key
  if pfUI_config.bars then
    font = pfUI_config.bars.font or pfUI_config.global.font_default
    font_size_key = tonumber(pfUI_config.bars.bind_size) or tonumber(pfUI_config.global.font_size)
    font_color_key = {pfUI.api.strsplit(",", pfUI_config.bars.bind_color or "0, 0, 0, 0")}
  else
    font = pfUI_config.global.font_default
    font_size_key = tonumber(pfUI_config.global.font_size)
    font_color_key = {pfUI.api.strsplit(",", "0, 0, 0, 0")}
  end

  for i=0,30 do
    local frames = {}
    table.insert(frames, getglobal("TrinketMenu_Trinket" .. i))
    table.insert(frames, getglobal("TrinketMenu_Menu" .. i))
    for k, f in pairs(frames) do
      pfUI.addonskinner.api.SkinActionButton(f)
      local keybind = getglobal(f:GetName() .. "HotKey")
      if keybind then
        keybind:SetFont(font, font_size_key, "OUTLINE")
        keybind:SetTextColor(unpack(font_color_key))
      end
    end
  end

  -- skin main actionbutton frame
  local main_frame = getglobal("TrinketMenu_MainFrame")
  pfUI.api.CreateBackdrop(main_frame)
  main_frame.backdrop:SetPoint("TOPLEFT", main_frame, "TOPLEFT", 2, -2)
  main_frame.backdrop:SetPoint("BOTTOMRIGHT", main_frame, "BOTTOMRIGHT", -2, 2)
  main_frame.backdrop:Hide()

  local main_resize_button = getglobal("TrinketMenu_MainResizeButton")

  main_resize_button:SetScript("OnShow", function()
    main_frame.backdrop:Show()
  end)
  main_resize_button:SetScript("OnHide", function()
    main_frame.backdrop:Hide()
  end)

  -- skin trinketlist frame
  local list_frame = getglobal("TrinketMenu_MenuFrame")
  pfUI.api.CreateBackdrop(list_frame)
  list_frame.backdrop:SetPoint("TOPLEFT", list_frame, "TOPLEFT", 2, -2)
  list_frame.backdrop:SetPoint("BOTTOMRIGHT", list_frame, "BOTTOMRIGHT", -2, 2)
  list_frame.backdrop:Hide()

  local list_resize_button = getglobal("TrinketMenu_MenuResizeButton")

  list_resize_button:SetScript("OnShow", function()
    list_frame.backdrop:Show()
  end)
  list_resize_button:SetScript("OnHide", function()
    list_frame.backdrop:Hide()
  end)
  
  local function SkinOptions()
    if not TrinketMenu_OptFrame then return end
    local api = pfUI:GetEnvironment()

    local panels = {
      TrinketMenu_OptFrame, TrinketMenu_SubOptFrame, TrinketMenu_SubQueueFrame,
      TrinketMenu_SortListFrame, TrinketMenu_ProfilesFrame, TrinketMenu_ProfilesListFrame,
    }
    for _, panel in pairs(panels) do
      api.StripTextures(panel, true, "BACKGROUND")
      -- Only the outer window supplies a fill so nested panels do not darken it.
      api.CreateBackdrop(panel, nil, true, panel == TrinketMenu_OptFrame and .85 or 0)
      for _, child in ipairs({panel:GetChildren()}) do
        local kind = child:GetObjectType()
        if kind == "CheckButton" then
          local left, right, top, bottom = child:GetHitRectInsets()
          api.SkinCheckbox(child)
          child:SetHitRectInsets(left, right, top, bottom)
        elseif kind == "EditBox" then
          api.StripTextures(child, true, "BACKGROUND")
          api.CreateBackdrop(child, nil, true)
        end
      end
    end

    local r, g, b = PFUI_CLASS_COLORS[UnitClassBase("player")]:GetRGB()
    local colors = pfUI_config.appearance.border
    local bgR, bgG, bgB, bgA = api.GetStringColor(colors.background)
    local borderR, borderG, borderB = api.GetStringColor(colors.color)
    local opacity = math.min(tonumber(bgA), .85)
    local selectedR = bgR + (r - bgR) * .18
    local selectedG = bgG + (g - bgG) * .18
    local selectedB = bgB + (b - bgB) * .18

    for index = 1, 4 do
      local tab = _G["TrinketMenu_Tab" .. index]
      if tab then
        local highlight = tab:GetHighlightTexture()
        local selected = highlight and highlight:IsShown()
        api.SkinButton(tab,
          borderR + (r - borderR) * .35,
          borderG + (g - borderG) * .35,
          borderB + (b - borderB) * .35)

        local lock, unlock = tab.LockHighlight, tab.UnlockHighlight
        tab.LockHighlight = function()
          lock(tab)
          tab:SetBackdropColor(selectedR, selectedG, selectedB, opacity)
        end
        tab.UnlockHighlight = function()
          unlock(tab)
          tab:SetBackdropColor(bgR, bgG, bgB, opacity)
        end

        if selected then
          tab:LockHighlight()
        else
          tab:UnlockHighlight()
        end
      end
    end

    for _, suffix in ipairs({"Delete", "Load", "Save", "Cancel"}) do
      api.SkinButton(_G["TrinketMenu_Profiles" .. suffix])
    end

    -- The lock and profile icons are updated in place by TrinketMenu.
    for _, suffix in ipairs({"CloseButton", "LockButton", "Profiles", "Delete", "MoveTop", "MoveUp", "MoveDown", "MoveBottom"}) do
      local button = _G["TrinketMenu_" .. suffix]
      if button then
        api.CreateBackdrop(button, nil, true)
        api.SetHighlight(button)
      end
    end

    for _, suffix in ipairs({"SortScroll", "ProfileScroll"}) do
      local name = "TrinketMenu_" .. suffix .. "ScrollBar"
      local bar = _G[name]
      local up, down = _G[name .. "ScrollUpButton"], _G[name .. "ScrollDownButton"]
      if bar and up and down and bar:GetThumbTexture() then
        local upInsets, downInsets = {up:GetHitRectInsets()}, {down:GetHitRectInsets()}
        api.StripTextures(_G["TrinketMenu_" .. suffix], true, "BACKGROUND")
        api.SkinScrollbar(bar)
        up:SetHitRectInsets(unpack(upInsets))
        down:SetHitRectInsets(unpack(downInsets))
      end
    end

    local slider = TrinketMenu_OptColumnsSlider
    local thumb = slider and slider:GetThumbTexture()
    if thumb then
      slider:SetBackdrop(nil)
      local track = CreateFrame("Frame", nil, slider)
      track:SetFrameLevel(math.max(slider:GetFrameLevel() - 1, 0))
      track:SetPoint("LEFT", slider, "LEFT")
      track:SetPoint("RIGHT", slider, "RIGHT")
      track:SetHeight(8)
      api.CreateBackdrop(track, nil, true)

      local grip = slider:CreateTexture(nil, "OVERLAY")
      grip:SetPoint("CENTER", thumb, "CENTER")
      grip:SetSize(14, 10)
      grip:SetColorTexture(1, .82, 0)
      thumb:SetAlpha(0)
    end

    for index = 1, 9 do
      local highlight = _G["TrinketMenu_Sort" .. index .. "Highlight"]
      if highlight then
        highlight:SetColorTexture(r, g, b, .25)
        highlight:SetBlendMode("BLEND")
      end
    end
    for index = 1, 7 do
      local row = _G["TrinketMenu_Profile" .. index]
      local highlight = row and row:GetHighlightTexture()
      if highlight then
        highlight:SetColorTexture(r, g, b, .25)
        highlight:SetBlendMode("BLEND")
      end
    end
  end

  SkinOptions()

  pfUI.addonskinner:UnregisterSkin("TrinketMenu")
end)