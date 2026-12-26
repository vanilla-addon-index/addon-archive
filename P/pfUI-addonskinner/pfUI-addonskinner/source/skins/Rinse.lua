pfUI.addonskinner:RegisterSkin("Rinse", function()
  local api = pfUI:GetEnvironment()
  if not RinseFrame then return end

  -- Rinse owns the control dimensions, anchors and fonts. The legacy
  -- backdrop also preserves the hit rectangles of the options checkboxes.
  local function SkinBackdrop(frame, opacity)
    if frame then
      api.CreateBackdrop(frame, nil, true, opacity)
    end
  end

  local function SkinWindow(frame)
    if not frame then return end
    api.StripTextures(frame, true, "BACKGROUND")
    SkinBackdrop(frame, .9)
    api.CreateBackdropShadow(frame)
  end

  local function SkinIconButton(button, texture)
    if not button then return end
    api.StripTextures(button)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(texture)
    api.SkinButton(button, nil, nil, nil, icon)
  end

  local function SkinTextButton(button)
    if not button then return end
    local label = button:GetFontString()
    local font, size, flags
    if label then font, size, flags = label:GetFont() end

    api.StripTextures(button)
    api.SkinButton(button)

    if font then label:SetFont(font, size, flags) end
  end

  -- Keep the button anchored while matching its hit rectangle to the skin.
  local function CreateButtonFace(button, size)
    api.StripTextures(button)
    local face = CreateFrame("Button", nil, button)
    face:SetPoint("CENTER", button, "CENTER")
    face:SetSize(size, size)
    face:EnableMouse(false)
    button.backdrop = face

    local width, height = button:GetSize()
    local xInset, yInset = (width - size) / 2, (height - size) / 2
    button:SetHitRectInsets(xInset, xInset, yInset, yInset)
    return face
  end

  local function SkinCloseButton(button)
    if not button then return end
    api.SkinCloseButton(CreateButtonFace(button, 15))
    api.SetHighlight(button, 1, .25, .25)
  end

  local function SkinMainBackdrop()
    if RINSE_CONFIG and RINSE_CONFIG.BACKDROP then
      SkinBackdrop(RinseFrame, .5)
    end
  end

  SkinMainBackdrop()
  api.hooksecurefunc("Rinse_ToggleBackdrop", SkinMainBackdrop)

  SkinIconButton(RinseFramePrioListButton, pfUI.media["img:sort"])
  SkinIconButton(RinseFrameSkipListButton, pfUI.media["img:empty"])
  SkinIconButton(RinseFrameOptionsButton, pfUI.path .. "\\img\\Gear_64Grey")

  local function SkinScrollbar(scrollName)
    local scrollbar = _G[scrollName .. "ScrollBar"]
    local up = _G[scrollName .. "ScrollBarScrollUpButton"]
    local down = _G[scrollName .. "ScrollBarScrollDownButton"]
    if not (scrollbar and up and down and scrollbar:GetThumbTexture()) then return end

    local upInsets = up.GetHitRectInsets and {up:GetHitRectInsets()} or {0, 0, 0, 0}
    local downInsets = down.GetHitRectInsets and {down:GetHitRectInsets()} or {0, 0, 0, 0}
    local scroll = _G[scrollName]
    api.StripTextures(scroll)
    if scroll then
      for _, child in ipairs({scroll:GetChildren()}) do
        local backdrop = not child:GetName() and child.GetBackdrop and child:GetBackdrop()
        if backdrop and backdrop.edgeFile and string.find(backdrop.edgeFile, "UI-SliderBar-Border", 1, true) then
          child:SetBackdrop(nil)
        end
      end
    end

    api.SkinScrollbar(scrollbar)
    up:SetHitRectInsets(unpack(upInsets))
    down:SetHitRectInsets(unpack(downInsets))
  end

  for _, name in ipairs({"RinseSkipList", "RinsePrioList"}) do
    SkinWindow(_G[name .. "Frame"])
    SkinScrollbar(name .. "ScrollFrame")
    SkinCloseButton(_G[name .. "Close"])
    for _, suffix in ipairs({"AddTarget", "AddGroup", "AddClass", "AddName", "FrameClear"}) do
      SkinTextButton(_G[name .. suffix])
    end
  end

  SkinWindow(RinseOptionsFrame)
  SkinCloseButton(RinseOptionsFrameCloseButton)
  if RinseOptionsFrameSelectClass then
    local face = CreateButtonFace(RinseOptionsFrameSelectClass, 16)
    SkinIconButton(face, pfUI.media["img:down"])
    api.SetHighlight(RinseOptionsFrameSelectClass)
  end

  local function SkinListAction(button, scroll, point, relativePoint, x)
    if not (button and scroll) then return end
    SkinTextButton(button)
    -- The Rinse list border extends 8 units below the scroll frame.
    button:ClearAllPoints()
    button:SetPoint(point, scroll, relativePoint, x, -13)
    button:SetSize(86, 18)
  end

  for _, list in ipairs({"Filter", "ClassFilter", "Blacklist"}) do
    local scrollName = "RinseOptionsFrame" .. list .. "ScrollFrame"
    local scroll = _G[scrollName]
    SkinScrollbar(scrollName)
    SkinListAction(_G["RinseOptionsFrameAddTo" .. list], scroll, "TOPLEFT", "BOTTOMLEFT", -5)
    SkinListAction(_G["RinseOptionsFrameReset" .. list], scroll, "TOPRIGHT", "BOTTOMRIGHT", 30)
  end

  for _, suffix in ipairs({
    "WyvernSting", "MutatingInjection", "IgnoreAbolish", "Shadowform",
    "Pets", "Print", "MSBT", "Sound", "Backdrop", "ShowHeader", "Lock", "Flip",
    "FilterMagic", "FilterDisease", "FilterPoison", "FilterCurse", "FilterSnare",
  }) do
    local checkbox = _G["RinseOptionsFrame" .. suffix]
    if checkbox then
      -- The fallback is the hit rectangle in RinseOptionsCheckButtonTemplate.
      local insets = checkbox.GetHitRectInsets and {checkbox:GetHitRectInsets()} or {0, -120, 5, 5}
      api.SkinCheckbox(checkbox)
      checkbox:SetHitRectInsets(unpack(insets))

      -- The native 32-unit frame also positions the label and next row.
      checkbox.backdrop:ClearAllPoints()
      checkbox.backdrop:SetPoint("CENTER", checkbox, "CENTER")
      checkbox.backdrop:SetSize(14, 14)
      local checked = checkbox:GetCheckedTexture()
      local disabled = checkbox.GetDisabledCheckedTexture and checkbox:GetDisabledCheckedTexture()
      for _, mark in pairs({checked, disabled}) do
        mark:ClearAllPoints()
        mark:SetPoint("CENTER", checkbox, "CENTER")
        mark:SetSize(18, 18)
      end
    end
  end

  for _, suffix in ipairs({"ScaleSlider", "OpacitySlider", "ButtonsSlider"}) do
    local slider = _G["RinseOptionsFrame" .. suffix]
    if slider then
      SkinBackdrop(slider, .75)
      local thumb = slider:GetThumbTexture()
      if thumb then
        thumb:SetColorTexture(1, .82, 0)
        thumb:SetSize(17, 10)
      end
    end
  end

  pfUI.addonskinner:UnregisterSkin("Rinse")
end)
