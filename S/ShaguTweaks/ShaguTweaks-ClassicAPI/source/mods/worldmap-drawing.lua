local T, API = ShaguTweaks.T, ShaguTweaks.API
local colors = {
  { "White", 1, 1, 1 }, { "Black", .05, .05, .05 }, { "Yellow", 1, .96, .41 },
  { "Green", .67, .83, .45 }, { "Red", .78, .12, .23 }, { "Blue", .25, .78, .92 },
  { "Purple", .58, .51, .79 }, { "Pink", .96, .55, .73 }, { "Orange", 1, .49, .04 },
  { "Brown", .78, .61, .43 },
}
local sizes = { 3, 6, 10 }
local tools = { "Brush", "Square", "Circle", "Triangle" }
local maxMarks = 3500
local brushTexture = "Interface\\AddOns\\ShaguTweaks\\img\\WorldMapBrush.tga"

ShaguTweaks.EnableWorldMapDrawing = function(map, button)
  local layer = CreateFrame("Frame", "ShaguTweaksWorldMapDrawingLayer", button)
  layer:SetAllPoints(button)
  layer:SetFrameLevel(button:GetFrameLevel() + 3)
  layer:EnableMouse(false)
  local bar = CreateFrame("Frame", "ShaguTweaksWorldMapDrawingToolbar", map)
  bar:SetFrameStrata("FULLSCREEN_DIALOG")
  bar:SetWidth(585)
  bar:SetHeight(28)

  local marks, controls = {}, {}
  local active, draft, key, width, height, openMenu
  local count, committed = 0, 0
  local color, size, tool = 1, 2, 1

  local function DrawButton(label, x, span, click)
    local item = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    item:SetPoint("LEFT", bar, "LEFT", x, 0)
    item:SetWidth(span)
    item:SetHeight(20)
    item:SetText(T[label])
    item:SetScript("OnClick", click)
    return item
  end

  local function ClearFrom(index)
    for i = index + 1, count do marks[i]:Hide() end
    count = index
  end

  local function Dot(stroke, x, y)
    if count >= maxMarks then return end
    count = count + 1
    local dot = marks[count]
    if not dot then
      dot = layer:CreateTexture(nil, "OVERLAY")
      dot:SetTexture(brushTexture)
      marks[count] = dot
    end
    local rgb = colors[stroke.color]
    local diameter = sizes[stroke.size] * width / 1000
    dot:SetWidth(diameter)
    dot:SetHeight(diameter)
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", layer, "TOPLEFT", x * width, -y * height)
    dot:SetVertexColor(rgb[2], rgb[3], rgb[4], 1)
    dot:Show()
  end

  local function Line(stroke, x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local distance = math.sqrt((dx * 1000)^2 + (dy * height / width * 1000)^2)
    local steps = math.min(maxMarks - count, math.ceil(distance / (sizes[stroke.size] * .40)))
    for i = 1, steps do
      local t = i / steps
      Dot(stroke, x1 + t * dx, y1 + t * dy)
    end
  end

  local function Shape(stroke)
    local x, y, ex, ey = stroke[1], stroke[2], stroke[3], stroke[4]
    if not ex then return end
    local dy = ey - y
    if stroke.tool == 4 then
      local mid = (x + ex) / 2
      Dot(stroke, mid, y)
      Line(stroke, mid, y, ex, ey)
      Line(stroke, ex, ey, x, ey)
      Line(stroke, x, ey, mid, y)
      return
    end
    local dx = ex - x
    local span = math.min(math.abs(dx), math.abs(dy) * height / width)
    ex, ey = x + (dx < 0 and -span or span), y + (dy < 0 and -span or span) * width / height
    if stroke.tool == 2 then
      Dot(stroke, x, y)
      Line(stroke, x, y, ex, y)
      Line(stroke, ex, y, ex, ey)
      Line(stroke, ex, ey, x, ey)
      Line(stroke, x, ey, x, y)
    else
      local mx, my = (x + ex) / 2, (y + ey) / 2
      local rx, ry = (ex - x) / 2, (ey - y) / 2
      local px, py = ex, my
      Dot(stroke, px, py)
      for i = 1, 40 do
        local angle = i * math.pi / 20
        local nx, ny = mx + rx * math.cos(angle), my + ry * math.sin(angle)
        Line(stroke, px, py, nx, ny)
        px, py = nx, ny
      end
    end
  end

  local function Redraw()
    ClearFrom(0)
    local data = ShaguTweaks_config.WorldMapDrawings
    for _, stroke in ipairs(data and data[key] or {}) do
      if stroke.tool == 1 then
        Dot(stroke, stroke[1], stroke[2])
        for i = 3, table.getn(stroke), 2 do
          Line(stroke, stroke[i - 2], stroke[i - 1], stroke[i], stroke[i + 1])
        end
      else
        Shape(stroke)
      end
    end
    committed = count
  end

  local function Cancel()
    if not draft then return end
    draft = nil
    layer:SetScript("OnUpdate", nil)
    ClearFrom(committed)
  end

  local function Refresh(force)
    if not map:IsShown() then return end
    local viewport = button.zoomViewport or button
    if bar.viewport ~= viewport then
      bar.viewport = viewport
      bar:ClearAllPoints()
      bar:SetPoint("BOTTOMLEFT", viewport, "BOTTOMLEFT", 8, 4)
    end
    local nextKey, w, h = GetMapInfo(), button:GetWidth(), button:GetHeight()
    if not w or not h or w <= 0 or h <= 0 then return end
    if force ~= true and key == nextKey and w == width and h == height then return end
    Cancel()
    key, width, height = nextKey, w, h
    Redraw()
  end

  local function Cursor()
    if API.regionmouseover and not API.IsMouseOver(button.zoomViewport or button) then return end
    local x, y = API.GetWorldMapCursorPosition(button)
    if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
  end

  local function Sample()
    if GetMapInfo() ~= key then Cancel(); return end
    if draft.tool == 1 and count >= maxMarks then return end
    local x, y = Cursor()
    if not x then return end
    local n = table.getn(draft)
    if draft.tool == 1 then
      local px, py = draft[n - 1], draft[n]
      if math.abs(x - px) < .002 and math.abs(y - py) < .002 then return end
      Line(draft, px, py, x, y)
      draft[n + 1], draft[n + 2] = x, y
    else
      if draft[3] == x and draft[4] == y then return end
      draft[3], draft[4] = x, y
      ClearFrom(committed)
      Shape(draft)
    end
  end

  local function CloseMenu()
    if not openMenu then return end
    openMenu:Hide()
    openMenu = nil
  end

  layer:SetScript("OnMouseDown", function()
    if openMenu then CloseMenu(); return end
    if not active or arg1 ~= "LeftButton" or draft or not key or key == "" or count >= maxMarks then return end
    local x, y = Cursor()
    if not x then return end
    draft = { x, y, color = color, size = size, tool = tool }
    if tool == 1 then Dot(draft, x, y) end
    layer:SetScript("OnUpdate", Sample)
  end)
  layer:SetScript("OnMouseUp", function()
    if arg1 ~= "LeftButton" or not draft then return end
    Sample()
    if not draft then return end
    if count > committed then
      local data = ShaguTweaks_config.WorldMapDrawings or {}
      ShaguTweaks_config.WorldMapDrawings = data
      data[key] = data[key] or {}
      table.insert(data[key], draft)
      committed = count
    end
    Cancel()
  end)

  local function SetActive(enabled)
    Cancel()
    active = enabled
    layer:SetFrameLevel(button:GetFrameLevel() + (enabled and 5 or 3))
    layer:EnableMouse(enabled and 1 or false)
    if not enabled then CloseMenu() end
    for _, control in ipairs(controls) do
      if enabled then control:Show() else control:Hide() end
    end
  end

  local function StyleDropdown(frame)
    frame:SetBackdrop({
      bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 9, insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    frame:SetBackdropColor(.09, .08, .07, .98)
    local border = ShaguTweaks.UIBorder or TOOLTIP_DEFAULT_COLOR
    if border then frame:SetBackdropBorderColor(border.r, border.g, border.b, 1) end
  end

  local function Dropdown(name, x, span, choices, selected, onSelect, palette)
    local dropdown = CreateFrame("Button", "ShaguTweaksWorldMapDrawing" .. name, bar)
    dropdown:SetWidth(span)
    dropdown:SetHeight(22)
    dropdown:SetPoint("LEFT", bar, "LEFT", x + 12, 0)
    StyleDropdown(dropdown)
    local caption = dropdown:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    caption:SetPoint("CENTER", dropdown, "CENTER", -7, 0)
    dropdown:SetFontString(caption)
    local blackCaption
    if palette then
      blackCaption = dropdown:CreateTexture(nil, "BORDER")
      blackCaption:SetWidth(42)
      blackCaption:SetHeight(15)
      blackCaption:SetPoint("CENTER", caption, "CENTER")
      blackCaption:SetTexture(.75, .72, .65, 1)
    end
    local arrow = dropdown:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arrow:SetWidth(14)
    arrow:SetHeight(14)
    arrow:SetPoint("RIGHT", dropdown, "RIGHT", -3, 0)

    local menu = CreateFrame("Frame", nil, dropdown)
    dropdown.menu = menu
    menu.rows = {}
    menu:SetPoint("BOTTOMLEFT", dropdown, "TOPLEFT", 0, 2)
    menu:SetWidth(span)
    menu:SetHeight(8 + 18 * table.getn(choices))
    menu:SetFrameLevel(dropdown:GetFrameLevel() + 6)
    menu:EnableMouse(true)
    StyleDropdown(menu)
    menu:Hide()

    local function Select(index)
      onSelect(index)
      dropdown:SetText(T[choices[index]])
      if palette then
        local rgb = palette[index]
        caption:SetTextColor(rgb[2], rgb[3], rgb[4])
        if choices[index] == "Black" then blackCaption:Show() else blackCaption:Hide() end
      end
      for i, row in ipairs(menu.rows) do
        if i == index then row.selection:Show() else row.selection:Hide() end
      end
    end

    for index, label in ipairs(choices) do
      local row = CreateFrame("Button", nil, menu)
      row:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (index - 1) * 18)
      row:SetWidth(span - 8)
      row:SetHeight(18)
      row.choice = index
      row.selection = row:CreateTexture(nil, "BACKGROUND")
      row.selection:SetAllPoints(row)
      row.selection:SetTexture(1, .82, 0, .23)
      local text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
      text:SetPoint("CENTER", row, "CENTER")
      row:SetFontString(text)
      row:SetText(T[label])
      if palette then
        local rgb = palette[index]
        text:SetTextColor(rgb[2], rgb[3], rgb[4])
        if label == "Black" then
          local background = row:CreateTexture(nil, "BORDER")
          background:SetWidth(42)
          background:SetHeight(14)
          background:SetPoint("CENTER", row, "CENTER")
          background:SetTexture(.75, .72, .65, 1)
        end
      end
      row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
      row:SetScript("OnClick", function()
        Select(this.choice)
        CloseMenu()
      end)
      menu.rows[index] = row
    end
    Select(selected)
    dropdown:SetScript("OnClick", function()
      local wasOpen = openMenu == menu
      CloseMenu()
      if not wasOpen then
        openMenu = menu
        menu:Show()
      end
    end)
    table.insert(controls, dropdown)
  end

  table.insert(controls, DrawButton("Exit Drawing", 0, 90, function() SetActive(false) end))
  Dropdown("Tool", 89, 79, tools, tool, function(value) tool = value end)
  Dropdown("Size", 193, 67, { "Small", "Medium", "Large" }, size, function(value) size = value end)
  local labels = {}
  for index, rgb in ipairs(colors) do labels[index] = rgb[1] end
  Dropdown("Color", 285, 79, labels, color, function(value) color = value end, colors)

  table.insert(controls, DrawButton("Undo", 445, 58, function()
    Cancel()
    local data = ShaguTweaks_config.WorldMapDrawings
    if not key or not data or not data[key] then return end
    table.remove(data[key])
    if table.getn(data[key]) == 0 then data[key] = nil end
    Redraw()
  end))
  table.insert(controls, DrawButton("Delete All", 506, 76, function()
    Cancel()
    CloseMenu()
    local data = ShaguTweaks_config.WorldMapDrawings
    if not key or key ~= GetMapInfo() or not data or not data[key] then return end
    data[key] = nil
    Redraw()
  end))
  SetActive(false)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Update", Refresh)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", Refresh)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", Refresh)
  ShaguTweaks.HookScript(map, "OnShow", Refresh)
  ShaguTweaks.HookScript(map, "OnHide", function()
    SetActive(false)
  end)
  Refresh()
  return function() SetActive(true) end
end
