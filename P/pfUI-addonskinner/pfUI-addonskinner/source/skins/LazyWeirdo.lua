pfUI.addonskinner:RegisterSkin("LazyWeirdo", function()
  local api = pfUI:GetEnvironment()
  local dropdowns = {}

  local function SkinDropdown(dropdown, name, button)
    local left, middle, right = _G[name .. "Left"], _G[name .. "Middle"], _G[name .. "Right"]
    if not (left and middle and right) then return end

    -- The native button and right cap still position the selected text.
    local field = CreateFrame("Frame", nil, dropdown)
    field:SetFrameLevel(math.max(dropdown:GetFrameLevel() - 1, 0))
    field:SetHeight(20)
    field:SetPoint("LEFT", left, "LEFT", 16, 2)
    field:SetPoint("RIGHT", button, "RIGHT")
    api.CreateBackdrop(field, nil, true, .85)
    left:Hide()
    middle:Hide()
    right:Hide()

    api.StripTextures(button)
    local arrow = CreateFrame("Button", nil, button)
    arrow:SetPoint("CENTER", button, "CENTER")
    arrow:EnableMouse(false)
    api.SkinArrowButton(arrow, "down", 16)
    button.backdrop = arrow
    api.SetHighlight(button)
    dropdowns[name] = true
  end

  local function SkinDropdownMenus()
    local styles = {}
    api.hooksecurefunc("ToggleDropDownMenu", function()
      local owner = UIDROPDOWNMENU_OPEN_MENU
      if not owner or not dropdowns[owner] then return end

      -- Blizzard reuses its dropdown lists for other addons.
      for index = 1, UIDROPDOWNMENU_MAXLEVELS or 2 do
        local name = "DropDownList" .. index
        local list = _G[name]
        if list and list:IsShown() then
          local style = styles[list]
          if not style then
            local backdrop = CreateFrame("Frame", nil, list)
            backdrop:SetFrameLevel(list:GetFrameLevel())
            backdrop:SetAllPoints(list)
            api.CreateBackdrop(backdrop, nil, true, .95)
            style = {backdrop = backdrop}
            styles[list] = style
            api.HookScript(list, "OnHide", function()
              backdrop:Hide()
              if style.original then
                style.original:Show()
                style.original = nil
              end
            end)
          end
          local menuBackdrop = _G[name .. "MenuBackdrop"]
          local original = menuBackdrop and menuBackdrop:IsShown() and menuBackdrop or _G[name .. "Backdrop"]
          if not style.original and original then
            style.original = original
            original:Hide()
          end
          style.backdrop:Show()
        end
      end
    end)
  end

  local function Apply()
    local frame = LazyWeirdoConfigFrame
    if not frame or frame.pfLazyWeirdoSkinned then return end

    api.CreateBackdrop(frame, nil, true, .85)
    api.CreateBackdropShadow(frame)

    local r, g, b = PFUI_CLASS_COLORS[UnitClassBase("player")]:GetRGB()
    for _, button in ipairs({frame:GetChildren()}) do
      local name = button:GetName()
      local arrow = name and _G[name .. "Button"]
      if arrow then
        SkinDropdown(button, name, arrow)
      elseif not name and button:GetObjectType() == "Button" then
        if button:GetPoint() == "TOPRIGHT" then
          api.StripTextures(button)
          local close = CreateFrame("Button", nil, button)
          close:SetPoint("CENTER", button, "CENTER")
          close:EnableMouse(false)
          api.SkinCloseButton(close)
          button.backdrop = close
          api.SetHighlight(button, 1, .25, .25)
        else
          local highlight = button:GetHighlightTexture()
          if highlight then
            highlight:SetColorTexture(r, g, b, .2)
            highlight:SetBlendMode("BLEND")
          end
        end
      end
    end

    local popup = LazyWeirdoRaidPopup
    if popup then
      api.CreateBackdrop(popup, nil, true, .9)
    end

    SkinDropdownMenus()
    frame.pfLazyWeirdoSkinned = true
  end

  if LazyWeirdoConfigFrame then
    Apply()
  elseif LazyWeirdo then
    -- LazyWeirdo creates its windows during VARIABLES_LOADED.
    api.hooksecurefunc(LazyWeirdo, "CreateConfig", Apply)
  end

  pfUI.addonskinner:UnregisterSkin("LazyWeirdo")
end)
