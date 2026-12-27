local root = (arg[1] or ".") .. "/"
local makeEnv = dofile(root .. "tests/fixtures/module_mock.lua")

local function Setup(config, cartographer, drawing)
  local env = makeEnv()
  local create = env.CreateFrame
  env.CreateFrame = function(kind, name, parent)
    local frame = create(kind, name, parent)
    frame.kind = kind
    function frame:SetWidth(width) self.width = width end
    function frame:SetHeight(height) self.height = height end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:SetVerticalScroll(value) self.verticalScroll = value end
    function frame:GetVerticalScroll() return self.verticalScroll or 0 end
    function frame:GetCenter() return self.cx, self.cy end
    function frame:GetEffectiveScale() return self.scale or 1 end
    function frame:GetFrameLevel() return 1 end
    function frame:IsShown() return self:IsVisible() end
    function frame:SetPoint(...) self.point = arg end
    function frame:CreateFontString() return create("FontString", nil, self) end
    function frame:CreateTexture()
      local texture = create("Texture", nil, self)
      function texture:SetTexture(path) self.texture = path end
      return texture
    end
    function frame:Enable() self.enabled = true end
    function frame:Disable() self.enabled = false end
    function frame:SetFocus() self.focus = true end
    function frame:ClearFocus() self.focus = nil end
    function frame:SetText(text)
      self.text = text
      if self.scripts.OnTextChanged then env.Invoke(self, "OnTextChanged") end
    end
    function frame:Hide()
      local wasShown = self.visible
      self.visible = false
      if wasShown and self.scripts.OnHide then env.Invoke(self, "OnHide") end
    end
    return frame
  end
  local state = { key = "Durotar", x = 200, y = 300, nativeClicks = 0, onMap = true }
  env.UIParent = env.CreateFrame("Frame", "UIParent")
  env.WorldMapFrame = env.CreateFrame("Frame", "WorldMapFrame", env.UIParent)
  local button = env.CreateFrame("Button", "WorldMapButton", env.WorldMapFrame)
  button.width, button.height, button.cx, button.cy, button.scale = 1000, 500, 500, 250, .8
  function button:IsMouseOver() return state.onMap end
  env.ShaguTweaks.AddBorder = function() end
  env.GetMapInfo = function() return state.key end
  env.GetCursorPosition = function() return state.x, state.y end
  env.IsLeftControlKeyDown = function() return state.ctrl end
  env.IsRightControlKeyDown = function() return false end
  env.WorldMapButton_OnClick = function()
    state.nativeClicks = state.nativeClicks + 1
    return "native"
  end
  local tip = env.CreateFrame("GameTooltip", "WorldMapTooltip")
  function tip:SetOwner(owner) self.owner = owner end
  function tip:IsOwned(owner) return self.owner == owner end
  function tip:AddLine(line) self.line = line end
  env.Cartographer = cartographer
  env.ShaguTweaks_config = config
  env.Load(root .. "api.lua")
  if drawing then env.Load(root .. "mods/worldmap-drawing.lua") end
  env.Load(root .. "mods/worldmap-notes.lua")
  env.module:enable()
  return env, state, button
end

local function Near(value, expected)
  assert(math.abs(value - expected) < .001)
end

local config = {}
local env, state, button = Setup(config)
assert(env.module.title == "World Map Notes" and env.module.conflicts == "Cartographer")
assert(not env.module.enabled and not config.WorldMapNotes)

assert(env.WorldMapButton_OnClick("RightButton", button) == "native")
state.ctrl, state.onMap = true, false
assert(env.WorldMapButton_OnClick("RightButton", button) == "native")
state.onMap = true
env.WorldMapButton_OnClick("RightButton", button)
local editor = assert(env.ShaguTweaksWorldMapNoteEditor)
assert(editor:IsShown() and editor.title.focus and not editor.delete:IsShown() and not editor.save.enabled)
assert(table.getn(editor.iconButtons) == 4 and editor.selectedIcon == "parchment")
assert(editor.iconButtons[1].selection:IsVisible() and not editor.iconButtons[4].selection:IsVisible())
local scroll = editor.noteScroll
assert(editor.note.parent == scroll and scroll.parent:GetHeight() == 70)
scroll:SetHeight(62)
env.arg2, env.arg4 = -12, 12
env.Invoke(editor.note, "OnCursorChanged")
assert(scroll:GetVerticalScroll() == 0)
env.arg2 = -60
env.Invoke(editor.note, "OnCursorChanged")
assert(scroll:GetVerticalScroll() == 10)
env.arg2 = 0
env.Invoke(editor.note, "OnCursorChanged")
assert(scroll:GetVerticalScroll() == 0)
env.arg2, env.arg4 = nil, nil
editor.title:SetText("  Cave entrance  ")
editor.note:SetText("Check the path\non the east side.")
assert(editor.save.enabled)
env.Invoke(editor.save, "OnClick")
assert(not editor:IsShown() and not editor.title.focus)
local first = config.WorldMapNotes.Durotar[1]
assert(first.title == "Cave entrance" and first.text == "Check the path\non the east side.")
Near(first.x, .25); Near(first.y, .25)

local pin
for _, frame in ipairs(env.frames) do
  if frame.kind == "Button" and frame.parent == button then pin = frame end
end
assert(pin and pin:IsShown() and pin.note == first)
assert(string.find(pin.icon.texture, "WorldMapNotePin%.tga$"))
first.icon = nil -- A note saved before the picker was added.
env.hooks.WorldMapFrame_Update(true)
assert(string.find(pin.icon.texture, "WorldMapNotePin%.tga$"))
Near(pin.point[4], 250); Near(pin.point[5], -125)
env.Invoke(pin, "OnEnter")
assert(env.WorldMapTooltip:GetText() == "Cave entrance" and env.WorldMapTooltip.line == first.text)
env.Invoke(pin, "OnClick", nil, "RightButton")
assert(editor:IsShown() and editor.delete:IsShown() and editor.title:GetText() == first.title)
assert(editor.selectedIcon == "parchment")
env.Invoke(editor.iconButtons[2], "OnClick")
assert(editor.selectedIcon == "star" and editor.iconButtons[2].selection:IsVisible())
assert(not editor.iconButtons[1].selection:IsVisible())
editor.note:SetText("Edited note")
env.Invoke(editor.save, "OnClick")
assert(first.text == "Edited note" and table.getn(config.WorldMapNotes.Durotar) == 1)
assert(first.icon == "star" and string.find(pin.icon.texture, "WorldMapNoteStar%.tga$"))

-- A zoomed canvas can have both a different center and scale.
button.scale, button.cx, button.cy = 1.6, 300, 200
state.x, state.y = 640, 400
env.WorldMapButton_OnClick("RightButton", button)
editor.title:SetText("Zoomed pin")
assert(editor.selectedIcon == "parchment")
env.Invoke(editor.iconButtons[4], "OnClick")
env.Invoke(editor.title, "OnEnterPressed")
local second = config.WorldMapNotes.Durotar[2]
assert(second.icon == "skull")
Near(second.x, .6); Near(second.y, .4)

-- Reposition existing pins when the native layout changes dimensions.
button.width, button.height = 800, 400
env.hooks.WorldMapFrame_Minimize()
Near(pin.point[4], 200); Near(pin.point[5], -100)
env.Invoke(pin, "OnClick", nil, "RightButton")
editor.title:SetText("Unsaved draft")
state.key = "Barrens"
env.hooks.WorldMapFrame_Update()
assert(not editor:IsShown() and not pin:IsShown() and first.title == "Cave entrance")
state.key = "Durotar"
env.hooks.WorldMapFrame_Update()
assert(pin:IsShown() and pin.note == first)
env.Invoke(pin, "OnClick", nil, "RightButton")
env.Invoke(editor.delete, "OnClick")
assert(config.WorldMapNotes.Durotar[1] == second and not config.WorldMapNotes.Durotar[2])
assert(pin.note == second)

-- Drag on the scaled canvas, keeping the original grab point.
state.x, state.y = 624, 384
state.ctrl = false
env.Invoke(pin, "OnDragStart")
assert(not pin:GetScript("OnUpdate"))
state.ctrl = true
env.Invoke(pin, "OnDragStart")
state.x, state.y = 752, 320
env.Invoke(pin, "OnUpdate")
Near(pin.point[4], 560)
Near(second.x, .6)
env.Invoke(pin, "OnDragStop")
assert(not pin:GetScript("OnUpdate"))
Near(second.x, .7)
Near(second.y, .5)

env.Invoke(pin, "OnDragStart")
state.x = 880
env.Invoke(pin, "OnUpdate")
state.onMap = false
env.Invoke(pin, "OnDragStop")
Near(pin.point[4], 560)
Near(second.x, .7)
state.onMap = true
env.Invoke(pin, "OnDragStart")
state.ctrl = false
env.Invoke(pin, "OnUpdate")
assert(not pin:GetScript("OnUpdate"))
Near(second.x, .7)

-- Reload reuses the character's saved notes; Cartographer keeps its shortcut.
local reload, _, reloadButton = Setup(config)
local reloadedPin
for _, frame in ipairs(reload.frames) do
  if frame.kind == "Button" and frame.parent == reloadButton then reloadedPin = frame end
end
assert(reloadedPin and reloadedPin.note == second)
assert(string.find(reloadedPin.icon.texture, "WorldMapNoteSkull%.tga$"))
env.Invoke(pin, "OnClick", nil, "RightButton")
assert(editor.selectedIcon == "skull")
env.Invoke(editor.iconButtons[3], "OnClick")
assert(editor.selectedIcon == "flag")
env.Invoke(editor.cancel, "OnClick")
assert(second.icon == "skull")
Near(reloadedPin.point[4], 700)
local external, externalState, externalButton = Setup(config, {})
externalState.ctrl = true
assert(external.WorldMapButton_OnClick("RightButton", externalButton) == "native")
assert(not external.ShaguTweaksWorldMapNoteEditor)

-- Tweaks can load after Notes and take over the city-map click handler.
state.key, state.x, state.y = "Ogrimmar", 640, 400
env.GetMapContinents = function() return "Kalimdor" end
env.GetMapZones = function() return "Durotar" end
env.ShaguTweaks.API.GetAreaInfo = function(id)
  if id == 14 then return "Durotar" end
end
local zoomCalls = 0
env.SetMapZoom = function(continent, zone)
  assert(continent == 1 and zone == 1)
  zoomCalls = zoomCalls + 1
end
local tweaks
env.ShaguTweaks.register = function(_, module)
  if module.title == "World Map Tweaks" then tweaks = module end
  return module
end
env.Load(root .. "mods/worldmap-crossings.lua")
env.Load(root .. "mods/worldmap-tweaks.lua")
tweaks:enable()
state.ctrl = false
env.WorldMapButton_OnClick("RightButton", button)
assert(zoomCalls == 1 and not editor:IsShown())
state.ctrl = true
env.WorldMapButton_OnClick("RightButton", button)
assert(zoomCalls == 1 and editor:IsShown())

local drawingConfig = {}
local drawing, drawingState = Setup(drawingConfig, nil, true)
local toolbar = assert(drawing.ShaguTweaksWorldMapDrawingToolbar)
local layer = assert(drawing.ShaguTweaksWorldMapDrawingLayer)
local buttons = {}
for _, frame in ipairs(drawing.frames) do
  if frame.parent == toolbar and frame:GetText() then buttons[frame:GetText()] = frame end
end
assert(not buttons.Brush:IsShown() and not buttons["Exit Drawing"]:IsShown())
drawingState.ctrl = true
drawing.WorldMapButton_OnClick("RightButton", drawing.WorldMapButton)
local drawingEditor = assert(drawing.ShaguTweaksWorldMapNoteEditor)
for _, frame in ipairs(drawing.frames) do
  if frame.parent == drawingEditor and frame:GetText() == "Drawing Mode" then
    drawing.Invoke(frame, "OnClick")
  end
end
assert(not drawingEditor:IsShown() and buttons.Brush:IsShown() and buttons["Exit Drawing"]:IsShown())
local function Choose(dropdown, index, expected)
  drawing.Invoke(dropdown, "OnClick")
  local item = dropdown.menu.rows[index]
  assert(dropdown.menu:IsShown() and item:GetText() == expected)
  drawing.Invoke(item, "OnClick")
  assert(item.selection:IsVisible() and not dropdown.menu:IsShown() and dropdown:GetText() == expected)
end
Choose(buttons.Medium, 3, "Large")
Choose(buttons.White, 10, "Brown")
drawing.Invoke(layer, "OnMouseDown", nil, "LeftButton")
drawingState.x = 260
drawing.Invoke(layer, "OnUpdate")
drawing.Invoke(layer, "OnMouseUp", nil, "LeftButton")
local strokes = drawingConfig.WorldMapDrawings.Durotar
assert(table.getn(strokes) == 1 and strokes[1].tool == 1 and not layer:GetScript("OnUpdate"))
assert(strokes[1].size == 3 and strokes[1].color == 10)
Near(strokes[1][3], .325)
for index, label in ipairs({ "Square", "Circle", "Triangle" }) do
  local selected = index + 1
  Choose(buttons.Brush, selected, label)
  drawingState.x, drawingState.y = 260, 300
  drawing.Invoke(layer, "OnMouseDown", nil, "LeftButton")
  drawingState.x, drawingState.y = 310, 260
  drawing.Invoke(layer, "OnMouseUp", nil, "LeftButton")
  assert(strokes[selected].tool == selected)
end
drawing.Invoke(buttons.Undo, "OnClick")
assert(table.getn(strokes) == 3)
drawingState.key = "Barrens"
drawing.hooks.WorldMapFrame_Update()
assert(not drawingConfig.WorldMapDrawings.Barrens)
drawingState.key = "Durotar"
drawing.hooks.WorldMapFrame_Update()
assert(drawingConfig.WorldMapDrawings.Durotar == strokes)
drawing.Invoke(buttons["Delete All"], "OnClick")
assert(not drawingConfig.WorldMapDrawings.Durotar)
drawing.Invoke(buttons["Exit Drawing"], "OnClick")
assert(not buttons["Exit Drawing"]:IsShown() and not buttons.Brush:IsShown())
print("World Map Notes: icons, Ctrl-drag, editing, reload, drawing tools, undo and per-map storage passed")
