pfUI.addonskinner:RegisterSkin("BigWigs", function()
  local api = pfUI:GetEnvironment()
  local skinnedButtons = {}
  local skinnedAnchors = {}
  local editMenuButtons = {}

  local function SkinAnchorButtons(frame)
    if not frame then return end

    if frame.middlebutton then editMenuButtons[frame.middlebutton] = true end
    for _, button in pairs({frame.leftbutton, frame.middlebutton, frame.rightbutton}) do
      if not skinnedButtons[button] then
        -- These anchors build their button textures by hand.
        api.StripTextures(button)
        api.SkinButton(button)
        skinnedButtons[button] = true
      end
    end
  end

  local function HookEditWindows(module)
    if not module then return end

    local function Apply()
      local frames = module.frames
      if not frames then return end
      for _, anchor in pairs({frames.anchor, frames.emphasizeAnchor}) do
        if not skinnedAnchors[anchor] then
          api.CreateBackdrop(anchor, nil, true, .9)
          skinnedAnchors[anchor] = true
        end
        SkinAnchorButtons(anchor)
      end
      SkinAnchorButtons(frames)
    end

    api.hooksecurefunc(module, "SetupFrames", Apply)
    Apply()
  end

  HookEditWindows(BigWigsBars)
  HookEditWindows(BigWigsMessages)
  HookEditWindows(BigWigsWarningSign)
  HookEditWindows(BigWigsMageTools)

  if BigWigsProximity then
    local function SkinProximity()
      local frame = BigWigsProximityAnchor
      if not frame or skinnedAnchors[frame] then return end

      -- Keep the backdrop on the original bounds and let BigWigs color the alert border.
      local r, g, b, a
      if frame.GetBackdropBorderColor then
        r, g, b, a = frame:GetBackdropBorderColor()
      end
      api.CreateBackdrop(frame, nil, true, .75)
      if r then frame:SetBackdropBorderColor(r, g, b, a) end
      skinnedAnchors[frame] = true
    end

    api.hooksecurefunc(BigWigsProximity, "SetupFrames", SkinProximity)
    SkinProximity()
  end

  local function SkinOptionsMenus()
    if not (BigWigsOptions and AceLibrary and AceLibrary:HasInstance("Dewdrop-2.0")) then return end

    local menu = AceLibrary("Dewdrop-2.0")
    if not menu.GetOpenedParent then return end

    local backdrops = {}
    local function Apply()
      local parent = menu:GetOpenedParent()
      if not parent or (parent ~= BigWigsOptions.minimapFrame and not editMenuButtons[parent]) then return end

      local index = 1
      local level = _G["Dewdrop20Level" .. index]
      while level and level:IsShown() do
        local backdrop = backdrops[level]
        if not backdrop then
          -- Dewdrop shares these levels with other addons.
          for _, child in ipairs({level:GetChildren()}) do
            if child:GetObjectType() == "Frame" and child:GetBackdrop() then
              local skin = CreateFrame("Frame", nil, level)
              skin:SetFrameLevel(child:GetFrameLevel())
              skin:SetAllPoints(child)
              api.CreateBackdrop(skin, nil, true, .95)
              backdrop = {original = child, skin = skin}
              backdrops[level] = backdrop
              api.HookScript(level, "OnHide", function()
                skin:Hide()
                child:Show()
              end)
              break
            end
          end
        end
        if backdrop then
          backdrop.original:Hide()
          backdrop.skin:Show()
        end
        index = index + 1
        level = _G["Dewdrop20Level" .. index]
      end
    end

    api.hooksecurefunc(menu, "Open", Apply)
    -- Submenus are populated internally and do not call the public Open method.
    api.hooksecurefunc(menu, "AddLine", Apply)
    Apply()
  end

  SkinOptionsMenus()

  if pfUI then
    local font = pfUI_config.global.font_combat
    -- local font_size = tonumber(pfUI_config.global.font_size)
    local font_size = 10

      -- TODO: hook functions maybe?
    if BigWigsFrostBlast then
      BigWigsFrostBlast:SetupFrames()
      pfUI.api.CreateBackdrop(getglobal("BigWigsFrostBlastAnchor"), nil, nil, .75)  
    end
    if BigWigsIgnite then
      BigWigsIgnite:SetupFrames()
      local ignite_frame = getglobal("BigWigsIgniteFrame")
      pfUI.api.CreateBackdrop(ignite_frame, nil, nil, .75)
      ignite_frame.cheader:SetFont(font, font_size)
      ignite_frame.text:SetJustifyH("LEFT")
      ignite_frame.text:SetFont(font, font_size)
      -- TODO: skin stop button
      -- TODO: skin close button
      -- TODO: proper skining? mhm...
    end

  end
  -- seems impossible to properly skin timer bars, as they're done with ACE:CandyBar
  pfUI.addonskinner:UnregisterSkin("BigWigs")
end)