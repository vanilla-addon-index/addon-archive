pfUI.addonskinner:RegisterSkin("StatCompare", function()
  if pfUI and pfUI.api and pfUI_config then
    local penv = pfUI:GetEnvironment()
    local StripTextures, CreateBackdrop, CreateBackdropShadow = penv.StripTextures, penv.CreateBackdrop, penv.CreateBackdropShadow
    local SkinButton, SkinCloseButton, SetAllPointsOffset = penv.SkinButton, penv.SkinCloseButton, penv.SetAllPointsOffset
    local HookScript, GetStringColor = penv.HookScript, penv.GetStringColor

    local function SkinOptions(frame)
      if not frame then return end

      CreateBackdrop(frame, nil, true, .85)
      CreateBackdropShadow(frame)
      SkinButton(StatCompareOkButton)

      local close = StatCompareOptCloseButton
      if close then
        local width, height = close:GetSize()
        SkinCloseButton(close)
        close:SetSize(width, height)
      end

      local colors = pfUI_config.appearance.border
      local bgR, bgG, bgB, alpha = GetStringColor(colors.background)
      alpha = math.min(tonumber(alpha), .85)
      local classR, classG, classB = PFUI_CLASS_COLORS[UnitClassBase("player")]:GetRGB()
      local selectedR = bgR + (classR - bgR) * .18
      local selectedG = bgG + (classG - bgG) * .18
      local selectedB = bgB + (classB - bgB) * .18

      for index = 1, 2 do
        local tab = _G["StatCompareOptTab" .. index]
        local panel = _G["StatCompareOptSubFrame" .. index]
        if tab then
          SkinButton(tab, nil, nil, nil, nil, true)
          -- Keep StatCompare's tab selection callbacks and use a muted fill.
          function tab:LockHighlight()
            self:SetBackdropColor(selectedR, selectedG, selectedB, alpha)
          end
          function tab:UnlockHighlight()
            self:SetBackdropColor(bgR, bgG, bgB, alpha)
          end

          if panel and panel:IsShown() then
            tab:LockHighlight()
          else
            tab:UnlockHighlight()
          end
        end

        if panel then
          for _, child in ipairs({panel:GetChildren()}) do
            if child:GetObjectType() == "CheckButton" then
              local left, right, top, bottom = child:GetHitRectInsets()
              penv.SkinCheckbox(child)
              child:SetHitRectInsets(left, right, top, bottom)
            end
          end
        end
      end

      local slider = StatCompareMinimapPosSlider
      local thumb = slider and slider:GetThumbTexture()
      if thumb then
        CreateBackdrop(slider, nil, true)
        local grip = slider:CreateTexture(nil, "OVERLAY")
        grip:SetPoint("CENTER", thumb, "CENTER")
        grip:SetSize(14, 10)
        grip:SetColorTexture(1, .82, 0)
        thumb:SetAlpha(0)
      end
    end

    SkinOptions(StatCompareOptFrame)

    local frames = { "StatCompareSelfFrame", "StatCompareTargetFrame" }

    local function SkinStatCompareFrame(frame)
      if not frame or frame.pfSkinned then return end
      StripTextures(frame)
      if frame.SetBackdrop then frame:SetBackdrop(nil) end
      if frame.SetBackdropColor then frame:SetBackdropColor(0, 0, 0, 0) end
      CreateBackdrop(frame, nil, nil, .8)
      CreateBackdropShadow(frame)
      if frame.backdrop then
        frame.backdrop:SetBackdropColor(0, 0, 0, .8)
        local er, eg, eb, ea = GetStringColor(pfUI_config.appearance.border.color)
        frame.backdrop:SetBackdropBorderColor(er, eg, eb, ea)
      end

      local closeBtn = _G[frame:GetName() .. "CloseButton"]
      if closeBtn then
        SkinCloseButton(closeBtn, frame.backdrop)
      end

      local otherButtons = { "ArmorButton", "StatsButton", "SpellsButton" }
      local textures = {
        "Interface\\Icons\\inv_misc_book_08",
        "Interface\\Icons\\inv_misc_note_01",
        "Interface\\Icons\\inv_helmet_10",
      }

      for i, suffix in ipairs(otherButtons) do
        local btn = _G[frame:GetName() .. suffix]
        if btn and not btn.pfMoved then
          SkinButton(btn)
          btn:ClearAllPoints()
          btn:SetPoint("TOPRIGHT", closeBtn, "TOPLEFT", -(i - 1) * btn:GetWidth(), 0)
          btn.pfMoved = true
          if not btn.pfIcon then
            btn.pfIcon = btn:CreateTexture(nil, "OVERLAY")
            btn.pfIcon:SetTexture(textures[i])
            btn.pfIcon:SetTexCoord(.08, .92, .08, .92)
            SetAllPointsOffset(btn.pfIcon, btn, 3)
          end
        end
      end

      frame.pfSkinned = true
    end

    for _, name in ipairs(frames) do
      local f = _G[name]
      if f then
        SkinStatCompareFrame(f)
        HookScript(f, "OnShow", function()
          SkinStatCompareFrame(this)
        end)
      end
    end

    local origSCShowFrame = SCShowFrame
    if origSCShowFrame then
      _G.SCShowFrame = function(frame, target, tiptitle, tiptext, anchorx, anchory)
        origSCShowFrame(frame, target, tiptitle, tiptext, anchorx, anchory)
        SkinStatCompareFrame(frame)
      end
    end
  end
  pfUI.addonskinner:UnregisterSkin("StatCompare")
end)
