pfUI.addonskinner:RegisterSkin("RABuffs", function()
  local api = pfUI:GetEnvironment()
  if RAB_Title then
    local left, right, top, bottom = RAB_Title:GetHitRectInsets()
    api.CreateBackdrop(RAB_Title)
    RAB_Title:SetHitRectInsets(left, right, top, bottom)
    -- The native title overlaps the main frame by five units.
    RAB_Title.backdrop:SetPoint("TOPLEFT", RAB_Title, "TOPLEFT", 2, -1)
    RAB_Title.backdrop:SetPoint("BOTTOMRIGHT", RAB_Title, "BOTTOMRIGHT", -2, 3)
  end
  api.CreateBackdrop(RABFrame)

  if RAB_SettingsFrame then
    local r, g, b = PFUI_CLASS_COLORS[UnitClassBase("player")]:GetRGB()
    local bgR, bgG, bgB, bgA = api.GetStringColor(pfUI_config.appearance.border.background)
    local opacity = math.min(tonumber(bgA), .85)

    local function CreateUnderlay(frame)
      local underlay = CreateFrame("Frame", nil, frame)
      underlay:SetFrameLevel(math.max(frame:GetFrameLevel() - 1, 0))
      api.CreateBackdrop(underlay, nil, true, .85)
      return underlay
    end

    -- Match the rectangular body of the four PaperDoll textures, excluding the portrait.
    local body = CreateUnderlay(RAB_SettingsFrame)
    body:SetPoint("TOPLEFT", RAB_SettingsFrame, "TOPLEFT", 10, -13)
    body:SetPoint("BOTTOMRIGHT", RAB_SettingsFrame, "BOTTOMRIGHT", -35, 76)
    api.StripTextures(RAB_SettingsFrame, true, "ARTWORK")
    if RAB_SettingsFrameTex then RAB_SettingsFrameTex:Hide() end

    local function SkinTabs(prefix, count, inset, selected, selector, centerText)
      local tabs = {}
      for index = 1, count do
        local tab = _G[prefix .. index]
        if tab then
          api.StripTextures(tab)
          local field = CreateUnderlay(tab)
          field:SetPoint("TOPLEFT", tab, "TOPLEFT", inset, -6)
          field:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -inset, 6)
          tabs[index] = field
        end
      end
      local function Update(id)
        for index, field in pairs(tabs) do
          local tint = index == id and .18 or 0
          field:SetBackdropColor(bgR + (r - bgR) * tint, bgG + (g - bgG) * tint, bgB + (b - bgB) * tint, opacity)
          if centerText then
            local label = _G[prefix .. index]:GetFontString()
            if label then
              -- PanelTemplates offsets the label when the selected tab changes.
              label:ClearAllPoints()
              label:SetPoint("CENTER", field, "CENTER")
            end
          end
        end
      end
      Update(selected or 1)
      api.hooksecurefunc(selector, Update)
    end

    SkinTabs("RAB_SettingsFrameTab", 4, 10, RAB_SettingsFrame.selectedTab, "RABui_Settings_SelectTab")
    if RAB_Settings_TabFrame1 then
      SkinTabs("RAB_Settings_TabFrame1Tab", 3, 4, RAB_Settings_TabFrame1.selectedTab, "RABui_Settings_SelectUTab", true)
    end

    for _, frame in pairs({RAB_BarDetailFrame, RAB_BuffDetailFrame}) do
      -- The stock dialog border has transparent pixels around its visible edge.
      frame:SetBackdrop(nil)
      local detail = CreateUnderlay(frame)
      detail:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
      detail:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
    end
    if RAB_BarDetailCorner then RAB_BarDetailCorner:Hide() end
    if RAB_BuffDetailCorner then RAB_BuffDetailCorner:Hide() end

    for _, button in pairs({RAB_SettingsCloseButton, RAB_BarDetailFrameCloseButton, RAB_BuffDetailFrameCloseButton}) do
      -- The native button is larger than its artwork. Keep it as the click target.
      api.StripTextures(button)
      local visual = CreateFrame("Button", nil, button)
      visual:SetPoint("CENTER", button, "CENTER")
      visual:EnableMouse(false)
      api.SkinCloseButton(visual)
      button.backdrop = visual
      api.SetHighlight(button, 1, .25, .25)
    end
    for _, button in pairs({RAB_Settings_ClearAllBars, RAB_Settings_BarLine20, RAB_BarDetail_Accept, RAB_BarDetail_Remove}) do
      api.SkinButton(button)
    end

    for _, panel in pairs({RAB_Settings_TabFrame4, RAB_BarDetailFrame}) do
      for _, child in ipairs({panel:GetChildren()}) do
        local kind = child:GetObjectType()
        if kind == "CheckButton" then
          local l, rr, t, btm = child:GetHitRectInsets()
          api.SkinCheckbox(child)
          child:SetHitRectInsets(l, rr, t, btm)
        elseif kind == "EditBox" then
          api.StripTextures(child, true, "BACKGROUND")
          api.CreateBackdrop(child, nil, true)
        end
      end
    end

    for _, name in ipairs({"RAB_Settings_Tab1ScrollFrame", "RAB_Settings_BuffListScrollBar", "RAB_Settings_LayoutScrollBar"}) do
      local barName = name .. "ScrollBar"
      local bar = _G[barName]
      if bar and bar:GetThumbTexture() and _G[barName .. "ScrollUpButton"] and _G[barName .. "ScrollDownButton"] then
        api.SkinScrollbar(bar)
      end
    end

    for _, prefix in ipairs({"RAB_Settings_BuffList", "RAB_Settings_BarLine"}) do
      for index = 1, 15 do
        local name = prefix .. index
        local row = _G[name]
        local highlight = row and row:GetHighlightTexture()
        if highlight then
          highlight:SetColorTexture(r, g, b, .25)
          highlight:SetBlendMode("BLEND")
        end
        api.SkinArrowButton(_G[name .. "MoveUp"], "up")
        api.SkinArrowButton(_G[name .. "MoveDown"], "down")
      end
    end

    for _, dropdown in pairs({
      RAB_Settings_localizationSelector, RAB_BarDetail_Type, RAB_BarDetail_OutputTarget,
      RAB_BarDetail_Groups, RAB_BarDetail_Classes,
    }) do
      local name = dropdown:GetName()
      local button = _G[name .. "Button"]
      local leftCap, middle, rightCap = _G[name .. "Left"], _G[name .. "Middle"], _G[name .. "Right"]
      if button and leftCap and middle and rightCap then
        -- Keep the native selection text and click target above a separate backdrop.
        local field = CreateUnderlay(dropdown)
        field:SetHeight(20)
        field:SetPoint("LEFT", leftCap, "LEFT", 16, 2)
        field:SetPoint("RIGHT", button, "RIGHT")
        leftCap:Hide()
        middle:Hide()
        rightCap:Hide()

        api.StripTextures(button)
        local arrow = CreateFrame("Button", nil, button)
        arrow:SetPoint("CENTER", button, "CENTER")
        arrow:EnableMouse(false)
        api.SkinArrowButton(arrow, "down", 16)
      end
    end

    local slider = RAB_BarDetail_Priority
    local thumb = slider and slider:GetThumbTexture()
    if thumb then
      api.CreateBackdrop(slider, nil, true)
      local grip = slider:CreateTexture(nil, "OVERLAY")
      grip:SetPoint("CENTER", thumb, "CENTER")
      grip:SetSize(14, 10)
      grip:SetColorTexture(1, .82, 0)
      thumb:SetAlpha(0)
    end
  end

  pfUI.addonskinner:UnregisterSkin("RABuffs")
end)
