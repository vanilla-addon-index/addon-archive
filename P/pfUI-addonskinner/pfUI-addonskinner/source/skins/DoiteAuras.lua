pfUI.addonskinner:RegisterSkin("DoiteAuras", function()
  local main = DoiteAurasFrame
  if not main then return end

  -- ============================================
  -- ENVIRONMENT & FONT SETUP
  -- ============================================
  local penv = pfUI:GetEnvironment()
  local StripTextures = penv.StripTextures
  local CreateBackdrop = penv.CreateBackdrop
  local SkinButton = penv.SkinButton
  local SkinCheckbox = penv.SkinCheckbox
  local SkinCloseButton = penv.SkinCloseButton
  local SkinScrollbar = penv.SkinScrollbar
  local SkinSlider = penv.SkinSlider
  
  local function SkinActionButton(button)
    if not button or button.pfui_skinned then return end
    SkinButton(button)
    button.pfui_skinned = true
  end

  local function SkinControlCheckbox(checkbox)
    if not checkbox or checkbox.pfui_skinned then return end
    local left, right, top, bottom = checkbox:GetHitRectInsets()
    SkinCheckbox(checkbox)
    checkbox:SetHitRectInsets(left, right, top, bottom)
    checkbox.pfui_skinned = true
  end

  local function SkinMoveButton(button, direction)
    if not button or button.pfui_skinned then return end
    local left, right, top, bottom = button:GetHitRectInsets()
    penv.SkinArrowButton(button, direction)
    button:SetHitRectInsets(left, right, top, bottom)
    button.pfui_skinned = true
  end

  -- Strip default backdrop and apply pfUI backdrop
  local function ApplyPfUIFrame(frame, alpha)
    if not frame then return end
    frame:SetBackdrop(nil)
    StripTextures(frame, true)
    CreateBackdrop(frame, nil, nil, alpha or .75)
  end
  
  -- Skin edit boxes (input fields)
  local function SkinEditBox(editbox)
    if not editbox then return end
    StripTextures(editbox, true, "BACKGROUND")
    CreateBackdrop(editbox, nil, true)
  end
  
  -- ============================================
  -- MAIN FRAME (DoiteAurasFrame)
  -- ============================================
  local function SkinMainFrame()
    local frame = DoiteAurasFrame
    if not frame or frame.pfui_skinned then return end
    
    ApplyPfUIFrame(frame)
    
    local children = {frame:GetChildren()}
    for _, child in ipairs(children) do
      local kind = child:GetObjectType()
      if kind == "Button" then
        if not child:GetName() and child:GetPoint(1) == "TOPRIGHT" then
          SkinCloseButton(child, frame.backdrop, -5, -6)
        else
          SkinActionButton(child)
        end
      elseif kind == "CheckButton" then
        SkinControlCheckbox(child)
      end
    end

    -- Input box
    if DoiteAurasInput then
      SkinEditBox(DoiteAurasInput)
    end
    
    -- Dropdowns - DON'T skin them, they have issues
    -- Let DoiteAurasAbilityDropDown, DoiteAurasItemDropDown, DoiteAurasBarDropDown stay default
    
    -- Scrollbar
    if DoiteAurasScrollScrollBar then
      SkinScrollbar(DoiteAurasScrollScrollBar)
    end
    
    -- Remove list container backdrop (frame already has one)
    for i = 1, table.getn(children) do
      local child = children[i]
      if child and child.SetBackdrop and child:GetObjectType() == "Frame" then
        local subChildren = {child:GetChildren()}
        for j = 1, table.getn(subChildren) do
          if subChildren[j]:GetObjectType() == "ScrollFrame" then
            child:SetBackdrop(nil)
            break
          end
        end
      end
    end
    
    frame.pfui_skinned = true
  end
  
  -- ============================================
  -- DYNAMIC LIST ELEMENTS (GROUPS & AURAS)
  -- ============================================
  local function SkinListElements()
    local listContent = DoiteAurasListContent
    if not listContent then return end

    for _, row in ipairs({listContent:GetChildren()}) do
      SkinActionButton(row.toggleBtn)
      SkinActionButton(row.editBtn)
      SkinActionButton(row.removeBtn)
      SkinActionButton(row.renameBtn)
      SkinActionButton(row.renameAddBtn)
      SkinActionButton(row.renameResetBtn)
      SkinActionButton(row.renameBackBtn)
      SkinMoveButton(row.upBtn, "up")
      SkinMoveButton(row.downBtn, "down")
      SkinControlCheckbox(row.disableCheck)
      SkinControlCheckbox(row.sortTime)
      SkinControlCheckbox(row.sortPrio)
      SkinControlCheckbox(row.fixedCheck)
    end
  end

  -- ============================================
  -- EDIT/CONDITIONS FRAME (DoiteConditionsFrame)
  -- ============================================
  local function SkinEditFrame()
    local frame = DoiteConditionsFrame
    if not frame or frame.pfui_skinned then return end
    
    ApplyPfUIFrame(frame)
    
    -- Close button
    local closeBtn = frame.closeBtn
    if closeBtn then
      SkinCloseButton(closeBtn, frame.backdrop, -5, -6)
    end
    
    -- Dropdowns - DON'T skin them (they have visibility issues)
    -- DoiteConditions_GroupDD, DoiteConditions_GrowthDD, DoiteConditions_NumAurasDD
    -- and all the condition dropdowns - leave them default
    
    -- Sliders
    if DoiteConditions_SpacingSlider then SkinSlider(DoiteConditions_SpacingSlider) end
    if DoiteConditions_SliderX then SkinSlider(DoiteConditions_SliderX) end
    if DoiteConditions_SliderY then SkinSlider(DoiteConditions_SliderY) end
    if DoiteConditions_SliderSize then SkinSlider(DoiteConditions_SliderSize) end
    
    -- Group actions are unnamed direct children, including buttons on later steps.
    for _, child in ipairs({frame:GetChildren()}) do
      if child ~= closeBtn and child:GetObjectType() == "Button" then
        SkinActionButton(child)
      end
    end

    if DoiteConditionsScrollScrollBar then
      SkinScrollbar(DoiteConditionsScrollScrollBar)
    end
    
    -- Checkboxes
    if frame.leaderCB then SkinCheckbox(frame.leaderCB, 20) end
    if frame.categoryCheck then SkinCheckbox(frame.categoryCheck, 20) end
    
    -- Edit boxes
    if frame.categoryInput then SkinEditBox(frame.categoryInput) end
    if frame.sliderXBox then SkinEditBox(frame.sliderXBox) end
    if frame.sliderYBox then SkinEditBox(frame.sliderYBox) end
    if frame.sliderSizeBox then SkinEditBox(frame.sliderSizeBox) end
    if frame.spacingEdit then SkinEditBox(frame.spacingEdit) end
    
    -- Category button
    SkinActionButton(frame.categoryButton)
    
    -- Test All button
    SkinActionButton(frame.testAllBtn)
    
    frame.pfui_skinned = true
  end
  
  -- ============================================
  -- CONDITION ROWS (DYNAMIC)
  -- ============================================
  local function SkinConditionRows()
    local frame = DoiteConditionsFrame
    if not frame then return end
    
    local anchors = {
      frame.abilityAuraAnchor, frame.auraAuraAnchor, frame.itemAuraAnchor,
      frame.abilityVfxAnchor, frame.auraVfxAnchor, frame.itemVfxAnchor,
    }
    for _, anchor in pairs(anchors) do
      for _, row in ipairs({anchor:GetChildren()}) do
        if row:GetObjectType() == "Button" then
          SkinActionButton(row)
        else
          for _, button in pairs({row.btn1, row.btn2, row.btn3, row.btn4, row.closeBtn, row.addButton, row.okBtn}) do
            if not button.pfui_skinned then
              SkinActionButton(button)
              if button == row.closeBtn or button == row.addButton or button == row.okBtn then
                -- These actions can rebuild the rows before the editor is reopened.
                penv.HookScript(button, "OnClick", SkinConditionRows)
              end
            end
          end
          SkinControlCheckbox(row.checkBox)
          SkinControlCheckbox(row.stacksCB)
          SkinControlCheckbox(row.glowCB)
          SkinControlCheckbox(row.greyCB)
          SkinControlCheckbox(row.fadeCB)
          if row.editBox and not row.editBox.pfui_skinned then
            SkinEditBox(row.editBox)
            row.editBox.pfui_skinned = true
          end
        end
      end
    end
  end

  -- ============================================
  -- EXPORT FRAME
  -- ============================================
  local function SkinExportFrame()
    local frame = DoiteAurasExportFrame
    if not frame or frame.pfui_skinned then return end
    
    ApplyPfUIFrame(frame)
    
    -- Close button
    local children = {frame:GetChildren()}
    for i = 1, table.getn(children) do
      local child = children[i]
      if child and child:GetObjectType() == "Button" and not child:GetName() then
        SkinCloseButton(child, frame.backdrop, -5, -6)
        break
      end
    end
    
    -- Scrollbar
    if DoiteAurasExportScrollScrollBar then
      SkinScrollbar(DoiteAurasExportScrollScrollBar)
    end
    
    -- Edit box
    if DoiteAurasExportEditBox then
      SkinEditBox(DoiteAurasExportEditBox)
    end
    
    -- Buttons
    if DoiteAurasCreateExportButton then SkinButton(DoiteAurasCreateExportButton) end
    if DoiteAurasClearExportButton then SkinButton(DoiteAurasClearExportButton) end
    if DoiteAurasCopyExportButton then SkinButton(DoiteAurasCopyExportButton) end
    
    frame.pfui_skinned = true
  end
  
  -- ============================================
  -- IMPORT FRAME
  -- ============================================
  local function SkinImportFrame()
    local frame = DoiteAurasImportFrame
    if not frame or frame.pfui_skinned then return end
    
    ApplyPfUIFrame(frame)
    
    -- Close button
    local children = {frame:GetChildren()}
    for i = 1, table.getn(children) do
      local child = children[i]
      if child and child:GetObjectType() == "Button" and not child:GetName() then
        SkinCloseButton(child, frame.backdrop, -5, -6)
        break
      end
    end
    
    -- Scrollbar
    if DoiteAurasImportScrollScrollBar then
      SkinScrollbar(DoiteAurasImportScrollScrollBar)
    end
    
    -- Edit box
    if DoiteAurasImportEditBox then
      SkinEditBox(DoiteAurasImportEditBox)
    end
    
    -- Button
    if DoiteAurasImportDoButton then SkinButton(DoiteAurasImportDoButton) end
    
    frame.pfui_skinned = true
  end
  
  -- ============================================
  -- SETTINGS FRAME
  -- ============================================
  local function SkinSettingsFrame()
    local frame = DoiteAurasSettingsFrame
    if not frame or frame.pfui_skinned then return end
    
    ApplyPfUIFrame(frame)
    
    -- Close button and other buttons
    local children = {frame:GetChildren()}
    local unnamedCount = 0
    for i = 1, table.getn(children) do
      local child = children[i]
      if child and child:GetObjectType() == "Button" then
        if not child:GetName() then
          unnamedCount = unnamedCount + 1
          if unnamedCount == 1 then
            SkinCloseButton(child, frame.backdrop, -5, -6)
          else
            SkinButton(child)
          end
        else
          SkinButton(child)
        end
      end
    end
    
    frame.pfui_skinned = true
  end
  
  -- ============================================
  -- CATEGORY CONFIRM DIALOG
  -- ============================================
  local function SkinCategoryConfirm()
    local frame = DoiteCond_CategoryConfirmFrame
    if not frame or frame.pfui_skinned then return end
    
    ApplyPfUIFrame(frame)
    
    -- Inner frame and buttons
    local children = {frame:GetChildren()}
    for i = 1, table.getn(children) do
      local child = children[i]
      if child and child:GetObjectType() == "Frame" then
        StripTextures(child, true)
        CreateBackdrop(child, nil, nil, .85)
        
        local buttons = {child:GetChildren()}
        for j = 1, table.getn(buttons) do
          local btn = buttons[j]
          if btn and btn:GetObjectType() == "Button" then
            SkinButton(btn)
          end
        end
      end
    end
    
    frame.pfui_skinned = true
  end
  
  local function SkinMainOnShow()
    SkinMainFrame()
    -- The slash command and minimap button rebuild the list after showing the frame.
    RunNextFrame(SkinListElements)
  end

  penv.HookScript(main, "OnShow", SkinMainOnShow)
  if main:IsVisible() then SkinMainOnShow() end
  penv.hooksecurefunc("DoiteAuras_RefreshList", SkinListElements)
  if DoiteAurasAddBtn then
    penv.HookScript(DoiteAurasAddBtn, "OnClick", SkinListElements)
  end

  -- These windows are created on demand by their public open functions.
  local function SkinEditor()
    SkinEditFrame()
    SkinConditionRows()
  end

  local function SkinLogicButtons()
    local frame = DoiteAuraLogicFrame
    if not frame then return end
    SkinActionButton(frame.okButton)
    SkinActionButton(frame.cancelButton)
  end

  if DoiteLogic then
    penv.hooksecurefunc(DoiteLogic, "OpenAuraLogicEditor", SkinLogicButtons)
    SkinLogicButtons()
  end

  penv.hooksecurefunc("DoiteConditions_Show", SkinEditor)
  penv.hooksecurefunc("DoiteExport_ShowExportFrame", SkinExportFrame)
  penv.hooksecurefunc("DoiteExport_ShowImportFrame", SkinImportFrame)
  penv.hooksecurefunc("DoiteAuras_ShowSettings", SkinSettingsFrame)

  SkinEditor()
  SkinExportFrame()
  SkinImportFrame()
  SkinSettingsFrame()
  if DoiteCond_CategoryConfirmFrame then
    penv.HookScript(DoiteCond_CategoryConfirmFrame, "OnShow", SkinCategoryConfirm)
    if DoiteCond_CategoryConfirmFrame:IsVisible() then SkinCategoryConfirm() end
  end

  pfUI.addonskinner:UnregisterSkin("DoiteAuras")
end)
