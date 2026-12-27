local T = ShaguTweaks.T
local API = ShaguTweaks.API
local icons = {
  { id = "parchment", label = T["Parchment"], file = "WorldMapNotePin.tga" },
  { id = "star", label = T["Star"], file = "WorldMapNoteStar.tga" },
  { id = "flag", label = T["Flag"], file = "WorldMapNoteFlag.tga" },
  { id = "skull", label = T["Skull"], file = "WorldMapNoteSkull.tga" },
}
local iconTextures = {}
for _, icon in ipairs(icons) do
  iconTextures[icon.id] = "Interface\\AddOns\\ShaguTweaks\\img\\" .. icon.file
end
local defaultIcon = icons[1].id

local module = ShaguTweaks:register({
  title = T["World Map Notes"],
  description = T["Ctrl-right-click the map to add a note. Ctrl-left-drag a pin to move it, or right-click it to edit or delete it."],
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = false,
  conflicts = "Cartographer",
})

local function Trim(text)
  return (string.gsub(text or "", "^%s*(.-)%s*$", "%1"))
end

local function SelectIcon(editor, id)
  editor.selectedIcon = iconTextures[id] and id or defaultIcon
  for _, choice in ipairs(editor.iconButtons) do
    if choice.iconID == editor.selectedIcon then choice.selection:Show()
    else choice.selection:Hide() end
  end
end

local function CreateEditor(map, startDrawing)
  local editor = CreateFrame("Frame", "ShaguTweaksWorldMapNoteEditor", map)
  editor:Hide()
  editor:SetWidth(322)
  editor:SetHeight(243)
  editor:SetPoint("CENTER", map, "CENTER")
  editor:SetFrameStrata("FULLSCREEN_DIALOG")
  editor:EnableMouse(true)
  local backdrop = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  }
  editor:SetBackdrop(backdrop)
  editor:SetBackdropColor(.08, .08, .08, .98)
  local border = ShaguTweaks.UIBorder or TOOLTIP_DEFAULT_COLOR
  if border then editor:SetBackdropBorderColor(border.r, border.g, border.b, border.a or 1) end

  local heading = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  heading:SetPoint("TOP", editor, "TOP", 0, -13)
  heading:SetText(module.title)

  editor.iconButtons = {}
  for i, icon in ipairs(icons) do
    local choice = CreateFrame("Button", nil, editor)
    choice.iconID = icon.id
    choice:SetWidth(26)
    choice:SetHeight(26)
    choice:SetPoint("TOPLEFT", editor, "TOPLEFT", 14 + (i - 1) * 33, -33)
    choice.selection = choice:CreateTexture(nil, "BACKGROUND")
    choice.selection:SetAllPoints(choice)
    choice.selection:SetTexture(1, .82, 0, .34)
    local art = choice:CreateTexture(nil, "ARTWORK")
    art:SetPoint("TOPLEFT", choice, "TOPLEFT", 3, -3)
    art:SetPoint("BOTTOMRIGHT", choice, "BOTTOMRIGHT", -3, 3)
    art:SetTexture(iconTextures[icon.id])
    choice:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    choice:SetScript("OnClick", function() SelectIcon(editor, this.iconID) end)
    local label = icon.label
    choice:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_TOP")
      GameTooltip:SetText(label)
      GameTooltip:Show()
    end)
    choice:SetScript("OnLeave", function() GameTooltip:Hide() end)
    choice:SetScript("OnHide", function()
      if GameTooltip:IsOwned(this) then GameTooltip:Hide() end
    end)
    editor.iconButtons[i] = choice
  end

  local function Input(labelText, y, height, maxLetters, multiline)
    local label = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", editor, "TOPLEFT", 14, y)
    label:SetText(labelText)
    local field = CreateFrame("Frame", nil, editor)
    field:SetWidth(294)
    field:SetHeight(height)
    field:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -3)
    field:SetBackdrop(backdrop)
    field:SetBackdropColor(0, 0, 0, .7)
    if border then field:SetBackdropBorderColor(border.r, border.g, border.b, border.a or 1) end

    local scroll
    if multiline then
      scroll = CreateFrame("ScrollFrame", nil, field)
      scroll:SetPoint("TOPLEFT", field, "TOPLEFT", 4, -4)
      scroll:SetPoint("BOTTOMRIGHT", field, "BOTTOMRIGHT", -4, 4)
    end
    local input = CreateFrame("EditBox", nil, scroll or field)
    input:SetAutoFocus(false)
    input:SetFontObject(GameFontHighlightSmall)
    input:SetMaxLetters(maxLetters)
    input:SetMultiLine(multiline)
    if scroll then
      -- Vanilla resizes multiline EditBoxes to their text. Keep the field
      -- backdrop on the fixed frame and scroll as the cursor moves.
      input:SetWidth(286)
      input:SetHeight(height - 8)
      input:SetPoint("TOPLEFT", scroll, "TOPLEFT")
      input:SetTextInsets(2, 2, 0, 0)
      scroll:SetScrollChild(input)
      input:SetScript("OnCursorChanged", function()
        local offset, visibleHeight = scroll:GetVerticalScroll(), scroll:GetHeight()
        if not arg2 or not arg4 or not visibleHeight or visibleHeight <= 0 then return end
        local top, bottom = -arg2, -arg2 + arg4
        if top < offset then
          scroll:SetVerticalScroll(top)
        elseif bottom > offset + visibleHeight then
          scroll:SetVerticalScroll(bottom - visibleHeight)
        end
      end)
      field:EnableMouse(true)
      field:SetScript("OnMouseDown", function() input:SetFocus() end)
    else
      input:SetAllPoints(field)
      input:SetTextInsets(6, 6, 4, 4)
    end
    input:SetScript("OnEscapePressed", function() editor:Hide() end)
    return input, scroll
  end

  editor.title = Input(T["Title"], -72, 24, 60, false)
  editor.note, editor.noteScroll = Input(T["Note"], -116, 70, 240, true)

  local function Button(text, x)
    local button = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    button:SetWidth(86)
    button:SetHeight(22)
    button:SetPoint("BOTTOM", editor, "BOTTOM", x, 10)
    button:SetText(text)
    return button
  end

  editor.delete = Button(DELETE or T["Delete"], -96)
  editor.save = Button(SAVE or T["Save"], 0)
  editor.cancel = Button(CANCEL or T["Cancel"], 96)
  editor.cancel:SetScript("OnClick", function() editor:Hide() end)
  if startDrawing then
    local draw = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    draw:SetWidth(112)
    draw:SetHeight(22)
    draw:SetPoint("TOPRIGHT", editor, "TOPRIGHT", -14, -35)
    draw:SetText(T["Drawing Mode"])
    draw:SetScript("OnClick", function()
      editor:Hide()
      startDrawing()
    end)
  end
  editor.title:SetScript("OnTextChanged", function()
    if Trim(editor.title:GetText()) ~= "" then editor.save:Enable()
    else editor.save:Disable() end
  end)
  return editor
end

module.enable = function(self)
  local map, button = WorldMapFrame, WorldMapButton
  if self.installed or not map or not button or not WorldMapButton_OnClick or Cartographer then return end
  self.installed = true

  local pins = {}
  local shownMap, shownWidth, shownHeight
  local editor, draft
  local startDrawing
  local draggedPin, dragOffsetX, dragOffsetY
  local tooltip = WorldMapTooltip or GameTooltip
  local RefreshPins

  local function GetNotes(key)
    local notes = ShaguTweaks_config.WorldMapNotes
    return notes and notes[key]
  end

  local function IsCurrentDraft()
    return draft and map:IsShown() and GetMapInfo() == draft.key
  end

  local function SaveNote()
    if not IsCurrentDraft() then
      editor:Hide()
      return
    end
    local title = Trim(editor.title:GetText())
    if title == "" then
      editor.title:SetFocus()
      return
    end

    local saved = ShaguTweaks_config.WorldMapNotes or {}
    local list = saved[draft.key] or {}
    local note = draft.index and list[draft.index]
    if not note then
      note = { x = draft.x, y = draft.y }
      table.insert(list, note)
      saved[draft.key] = list
      ShaguTweaks_config.WorldMapNotes = saved
    end
    note.title, note.text = title, Trim(editor.note:GetText())
    note.icon = editor.selectedIcon
    editor:Hide()
    RefreshPins(true)
  end

  local function DeleteNote()
    if IsCurrentDraft() and draft.index then
      local list = GetNotes(draft.key)
      if list and list[draft.index] then
        table.remove(list, draft.index)
        if table.getn(list) == 0 then ShaguTweaks_config.WorldMapNotes[draft.key] = nil end
      end
    end
    editor:Hide()
    RefreshPins(true)
  end

  local function OpenEditor(key, x, y, index)
    local list = GetNotes(key)
    local note = index and list and list[index]
    if index and not note then return end
    if not editor then
      editor = CreateEditor(map, startDrawing)
      editor.save:SetScript("OnClick", SaveNote)
      editor.delete:SetScript("OnClick", DeleteNote)
      editor.title:SetScript("OnEnterPressed", SaveNote)
      editor:SetScript("OnHide", function()
        draft = nil
        editor.title:ClearFocus()
        editor.note:ClearFocus()
      end)
    end
    draft = { key = key, x = x, y = y, index = index }
    editor.title:SetText(note and note.title or "")
    editor.note:SetText(note and note.text or "")
    SelectIcon(editor, note and note.icon)
    editor.noteScroll:SetVerticalScroll(0)
    if note then editor.delete:Show() else editor.delete:Hide() end
    editor:Show()
    editor.title:SetFocus()
    editor.title:HighlightText()
  end

  local function HidePinTooltip()
    if tooltip:IsOwned(this) then tooltip:Hide() end
  end

  local function MapCursor()
    if API.regionmouseover and not API.IsMouseOver(button.zoomViewport or button) then return end
    local x, y = API.GetWorldMapCursorPosition(button)
    if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
  end

  local function PositionPin(pin, x, y)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", button, "TOPLEFT", x * shownWidth, -y * shownHeight)
  end

  local function DragPosition()
    local x, y = MapCursor()
    if not x then return end
    return math.max(0, math.min(1, x + dragOffsetX)), math.max(0, math.min(1, y + dragOffsetY))
  end

  local function StopDrag(save)
    local pin = draggedPin
    if not pin then return end
    local note = pin.note
    if save and API.IsControlKeyDown() and map:IsShown() and GetMapInfo() == shownMap then
      local x, y = DragPosition()
      if x then note.x, note.y = x, y end
    end
    draggedPin = nil
    pin:SetScript("OnUpdate", nil)
    PositionPin(pin, note.x, note.y)
  end

  local function UpdateDrag()
    if not API.IsControlKeyDown() or GetMapInfo() ~= shownMap then
      StopDrag()
      return
    end
    local x, y = DragPosition()
    if x then PositionPin(draggedPin, x, y) end
  end

  local function StartDrag()
    if draggedPin or not this.note or GetMapInfo() ~= shownMap or not API.IsControlKeyDown() then return end
    local x, y = MapCursor()
    if not x then return end
    draggedPin = this
    dragOffsetX, dragOffsetY = this.note.x - x, this.note.y - y
    HidePinTooltip()
    this:SetScript("OnUpdate", UpdateDrag)
  end

  local function CreatePin()
    local pin = CreateFrame("Button", nil, button)
    pin:SetWidth(16)
    pin:SetHeight(16)
    pin:SetFrameLevel(button:GetFrameLevel() + 4)
    pin:RegisterForClicks("RightButtonUp")
    pin:RegisterForDrag("LeftButton")
    pin:SetScript("OnDragStart", StartDrag)
    pin:SetScript("OnDragStop", function()
      if draggedPin == this then StopDrag(true) end
    end)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints(pin)
    pin:SetScript("OnEnter", function()
      local note = this.note
      if not note or draggedPin then return end
      tooltip:SetOwner(this, "ANCHOR_RIGHT")
      tooltip:SetText(note.title, 1, .82, 0)
      if note.text ~= "" then tooltip:AddLine(note.text, 1, 1, 1, 1) end
      tooltip:Show()
    end)
    pin:SetScript("OnLeave", HidePinTooltip)
    pin:SetScript("OnHide", HidePinTooltip)
    pin:SetScript("OnClick", function()
      if not draggedPin and this.note and shownMap == GetMapInfo() then
        HidePinTooltip()
        OpenEditor(shownMap, this.note.x, this.note.y, this.index)
      end
    end)
    return pin
  end

  RefreshPins = function(force)
    if not map:IsShown() then return end
    local key = GetMapInfo()
    if key ~= shownMap and editor and editor:IsShown() then editor:Hide() end
    local width, height = button:GetWidth(), button:GetHeight()
    if not width or not height or width <= 0 or height <= 0 then return end
    if force ~= true and key == shownMap and width == shownWidth and height == shownHeight then return end
    StopDrag()
    shownMap, shownWidth, shownHeight = key, width, height
    local notes = key and GetNotes(key)
    local count = notes and table.getn(notes) or 0
    for i = 1, count do
      local note = notes[i]
      local pin = pins[i] or CreatePin()
      pins[i] = pin
      pin.note, pin.index = note, i
      pin.icon:SetTexture(iconTextures[note.icon] or iconTextures[defaultIcon])
      PositionPin(pin, note.x, note.y)
      pin:Show()
    end
    for i = count + 1, table.getn(pins) do
      pins[i].note, pins[i].index = nil, nil
      pins[i]:Hide()
    end
  end

  local function TryOpenNote()
    if not API.IsControlKeyDown() or not map:IsShown() then return end
    local key = GetMapInfo()
    if not key or key == "" then return end
    local x, y = MapCursor()
    if not x then return end
    if CloseDropDownMenus then CloseDropDownMenus() end
    OpenEditor(key, x, y)
    return true
  end
  ShaguTweaks.TryOpenWorldMapNote = TryOpenNote

  local originalClick = WorldMapButton_OnClick
  function WorldMapButton_OnClick(mouseButton, owner)
    if mouseButton == "RightButton" and TryOpenNote() then return end
    return originalClick(mouseButton, owner)
  end

  ShaguTweaks.hooksecurefunc("WorldMapFrame_Update", RefreshPins)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", RefreshPins)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", RefreshPins)
  ShaguTweaks.HookScript(map, "OnShow", RefreshPins)
  ShaguTweaks.HookScript(map, "OnHide", function()
    StopDrag()
    if editor then editor:Hide() end
  end)
  RefreshPins()
  if ShaguTweaks.EnableWorldMapDrawing then startDrawing = ShaguTweaks.EnableWorldMapDrawing(map, button) end
end
