local root = (arg and arg[1]) or "."
local env = dofile(root .. "/tests/fixtures/module_mock.lua")()
local create = env.CreateFrame
local function addProperty(frame, suffix, initial)
  frame["Get" .. suffix] = function() return initial end
  frame["Set" .. suffix] = function(_, value) initial = value end
end

env.CreateFrame = function(kind, name, parent, template)
  local frame = create(kind, name, parent)
  frame.template = template
  addProperty(frame, "Parent", parent)
  addProperty(frame, "Width", 36)
  addProperty(frame, "Height", 36)
  addProperty(frame, "Scale", 1)
  addProperty(frame, "Alpha", 1)
  addProperty(frame, "FrameStrata", "MEDIUM")
  addProperty(frame, "FrameLevel", 1)
  frame.GetObjectType = function() return kind end
  frame.IsShown = frame.IsVisible
  frame.GetChildren = function(self)
    local children = {}
    for _, child in ipairs(env.frames) do
      if child:GetParent() == self then table.insert(children, child) end
    end
    return unpack(children)
  end
  frame.GetNormalTexture = function(self)
    if self.artwork then return { GetTexture = function() return "Icon" end } end
  end
  frame.CreateFontString = function()
    local label = create("FontString")
    label.GetStringWidth = function(self) return string.len(self:GetText()) * 7 end
    addProperty(label, "Width", nil)
    addProperty(label, "Height", nil)
    return label
  end
  local points = {}
  frame.SetPoint = function(_, point, relative, relativePoint, x, y)
    table.insert(points, { point, relative, relativePoint, x, y })
  end
  frame.ClearAllPoints = function() points = {} end
  frame.GetNumPoints = function() return table.getn(points) end
  frame.GetPoint = function(_, index)
    local point = points[index]
    return point[1], point[2], point[3], point[4], point[5]
  end
  frame.CreateTexture = function(self)
    local texture = {}
    function texture:SetPoint() end
    function texture:SetWidth(width) self.width = width end
    function texture:SetHeight(height) self.height = height end
    function texture:SetTexture(r, g, b, a) self.color = { r, g, b, a } end
    self.texture = texture
    return texture
  end
  frame.Enable = function(self) self.disabled = false end
  frame.Disable = function(self) self.disabled = true end
  if template == "FauxScrollFrameTemplate" then
    local barName = name .. "ScrollBar"
    local bar = env.CreateFrame("Slider", barName, frame)
    create("Button", barName .. "ScrollUpButton", bar)
    create("Button", barName .. "ScrollDownButton", bar)
    frame.offset, bar.value, bar.maximum = 0, 0, 0
    bar.GetValue = function(self) return self.value end
    bar.SetValue = function(self, value)
      self.value = math.max(0, math.min(self.maximum, value))
      env.Invoke(frame, "OnVerticalScroll", nil, self.value)
    end
    frame.bar = bar
  elseif template == "MinimalScrollBar" then
    env.modernScroll = frame
    addProperty(frame, "VisibleExtentPercentage", 0)
    addProperty(frame, "PanExtentPercentage", 0)
    frame.percentage = 0
    frame.RegisterCallback = function(self, event, callback, owner)
      assert(event == "OnScroll")
      self.callback, self.owner = callback, owner
    end
    frame.GetScrollPercentage = function(self) return self.percentage end
    frame.SetScrollPercentage = function(self, percentage)
      self.percentage = percentage
      self.callback(self.owner, percentage)
    end
  end
  return frame
end

env.FauxScrollFrame_GetOffset = function(scroll) return scroll.offset end
env.FauxScrollFrame_Update = function(scroll, count, visible, rowHeight)
  scroll.bar.maximum = math.max(0, count - visible) * rowHeight
  if count > visible then scroll:Show() else scroll:Hide() end
  if scroll.bar.value > scroll.bar.maximum then scroll.bar:SetValue(scroll.bar.maximum) end
end
env.FauxScrollFrame_OnVerticalScroll = function(rowHeight, update)
  env.this.offset = math.floor(env.arg1 / rowHeight + .5)
  update()
end

local longName = "FuBarPluginNampower SettingsFrameMinimapButton"
local released = { [longName] = true }
env.ShaguTweaks_config = { AddonPanelReleased = released }
env.UISpecialFrames = {}
env.UIParent = env.CreateFrame("Frame", "UIParent")
env.MinimapBackdrop = env.CreateFrame("Frame", "MinimapBackdrop", env.UIParent)
env.Minimap = env.CreateFrame("Frame", "Minimap", env.MinimapBackdrop)
env.Minimap.GetCenter = function() return 800, 600 end
env.Minimap.GetEffectiveScale = function() return .5 end
local modifiers = false
local shift = false
env.ShaguTweaks.API.AreMoveModifiersDown = function() return modifiers end
env.ShaguTweaks.API.IsShiftKeyDown = function() return shift end
env.GameTooltip = {
  SetOwner = function(self, owner) self.owner = owner end,
  IsOwned = function(self, owner) return self.owner == owner end,
  SetText = function(self, label) self.text = label end,
  Show = function(self) self.visible = true end,
  Hide = function(self) self.visible = false; self.owner = nil end,
}
local pending = {}
env.ShaguTweaks.API.Defer = function(callback) table.insert(pending, callback) end
local click = function() end
local drag = function() end
local function button(name, parent)
  local frame = env.CreateFrame("Button", name, parent)
  frame.artwork = true
  frame:SetScript("OnClick", click)
  return frame
end

local normal = button("NormalLauncher", env.Minimap)
normal:SetScript("OnDragStart", drag)
normal:SetAlpha(.5)
normal:SetScale(1.2)
normal:SetFrameLevel(9)
normal:SetPoint("TOP", env.Minimap, "TOP", 0, 7)
normal:SetPoint("LEFT", env.Minimap, "LEFT", 5, 0)
local lft = button("LFTMinimapButton", env.Minimap)
local plain = button("Helper", env.Minimap)
plain.artwork = nil
local wrapper = env.CreateFrame("Frame", "LauncherWrapper", env.MinimapBackdrop)
local nested = button("NestedLauncher", wrapper)
nested:SetPoint("CENTER", wrapper, "CENTER", 0, 0)
local known = button("VCB_BF_MINIMAP_FRAME", env.UIParent)
local old = button(longName, env.Minimap)
local otherDrawer = env.CreateFrame("Frame", "OtherCollector", env.UIParent)
local owned = button("OutfitterMinimapButton", otherDrawer)

env.Load(root .. "/mods/minimap-clean.lua")
env.Load(root .. "/mods/minimap-addon-panel.lua")
assert(env.module.enabled == false)
env.module:enable()
local launcher = env.ShaguTweaksAddonPanelButton
local drawer = env.ShaguTweaksAddonButtonDrawer
local settings = env.ShaguTweaksAddonButtonSettings
local options = env.ShaguTweaksAddonButtonOptions
local events = env.frames[table.getn(env.frames)]
assert(not events.scripts.OnUpdate)
env.Invoke(events, "OnEvent", "ADDON_LOADED")
env.Invoke(events, "OnEvent", "PLAYER_ENTERING_WORLD")
assert(table.getn(pending) == 1, "coalesce deferred scans")
table.remove(pending, 1)()
assert(not drawer:IsShown() and normal:GetParent() == drawer)
assert(normal:GetScript("OnClick") == click and not normal:GetScript("OnDragStart"))
assert(wrapper:GetParent() == drawer and nested:GetParent() == wrapper)
local _, nestedAnchor = nested:GetPoint(1)
assert(nestedAnchor == wrapper and known:GetParent() == drawer)
assert(old:GetParent() == env.Minimap and lft:GetParent() == env.Minimap)
assert(plain:GetParent() == env.Minimap and owned:GetParent() == otherDrawer)

env.Invoke(launcher, "OnClick", nil, "LeftButton")
assert(drawer:IsShown() and drawer:GetWidth() == 48 and drawer:GetHeight() == 128)
env.Invoke(launcher, "OnClick", nil, "RightButton")
assert(not drawer:IsShown() and settings:IsShown())
local addonListButton
for _, child in ipairs({ settings:GetChildren() }) do
  if child:GetText() == "AddOn List" then addonListButton = child end
end
assert(addonListButton and addonListButton.disabled)
assert(addonListButton:GetWidth() == 88 and addonListButton:GetHeight() == 16)
assert(addonListButton.template == "UIPanelButtonTemplate")
local scroll = env.ShaguTweaksAddonButtonSettingsScroll
assert(not scroll:IsShown(), "hide the scrollbar when every entry fits")
local footerPoint, footerAnchor = addonListButton:GetPoint(1)
assert(footerPoint == "BOTTOMLEFT" and footerAnchor == settings)
assert(settings.texture.height == 1 and settings.texture.color[1] == settings.texture.color[3])

local opened
env.AddonList = {}
env.SlashCmdList = { ADDONLIST = function(message) opened = message end }
env.SLASH_ADDONLIST1 = "/addons"
env.ShaguTweaks.GoldMode = true
env.ShaguTweaks.UIBorder = { r = .8, g = .62, b = .32 }
settings:Hide()
settings:Show()
assert(not addonListButton.disabled and settings.texture.color[3] == .32)
env.Invoke(addonListButton, "OnClick")
assert(opened == "" and not settings:IsShown())
settings:Show()
local action
for _, child in ipairs({ settings:GetChildren() }) do
  if child.entry and child.entry.name == "NormalLauncher" then action = child.action end
  if child.entry and child.entry.name == longName then
    assert(child.label:GetHeight() < child:GetHeight())
    assert(child.label:GetStringWidth() <= child.label:GetWidth())
    assert(string.sub(child.label:GetText(), -3) == "...")
    assert(child.action:GetText() == "Recollect")
    env.Invoke(child, "OnEnter")
    assert(env.GameTooltip.visible and env.GameTooltip.text == longName)
    env.Invoke(child, "OnLeave")
    assert(not env.GameTooltip.visible)
  end
end
assert(action and action:GetText() == "Release")
assert(action:GetWidth() == 68 and action:GetHeight() == 15)
env.Invoke(action, "OnClick")
assert(released.NormalLauncher and normal:GetParent() == env.Minimap and normal:GetNumPoints() == 2)
local _, anchor, _, x, y = normal:GetPoint(2)
assert(anchor == env.Minimap and x == 5 and y == 0)
assert(normal:GetScale() == 1.2 and normal:GetAlpha() == .5 and normal:GetFrameLevel() == 9)
assert(normal:GetScript("OnDragStart") == drag)
normal:SetParent(otherDrawer)
env.Invoke(action, "OnClick")
assert(released.NormalLauncher and normal:GetParent() == otherDrawer)
normal:SetParent(env.Minimap)
env.Invoke(action, "OnClick")
assert(not released.NormalLauncher and normal:GetParent() == drawer)

local late = button("LateLauncher", env.Minimap)
env.Invoke(events, "OnEvent", "ADDON_LOADED")
table.remove(pending, 1)()
assert(late:GetParent() == drawer)

shift = true
env.Invoke(launcher, "OnClick", nil, "RightButton")
assert(options:IsShown() and not settings:IsShown() and not drawer:IsShown())
env.Invoke(launcher, "OnClick", nil, "RightButton")
assert(not options:IsShown())
env.Invoke(launcher, "OnClick", nil, "RightButton")
local controls = {}
for _, row in ipairs({ options:GetChildren() }) do controls[row.option.key] = row end
assert(controls.dock.value:GetText() == "Left")
assert(controls.launcherSize.value:GetText() == "22")
assert(launcher:GetWidth() == 22 and launcher:GetHeight() == 22)
assert(controls.size.value:GetText() == "32" and controls.count.value:GetText() == "6")
assert(controls.spacing.value:GetText() == "8")
for index = 1, 3 do
  env.Invoke(controls.dock.more, "OnClick")
  env.Invoke(controls.count.less, "OnClick")
end
env.Invoke(controls.dock.more, "OnClick")
env.Invoke(controls.launcherSize.more, "OnClick")
assert(launcher:GetWidth() == 24 and launcher:GetHeight() == 24)
assert(controls.launcherSize.value:GetText() == "24" and controls.size.value:GetText() == "32")
env.Invoke(controls.size.more, "OnClick")
env.Invoke(controls.spacing.more, "OnClick")
assert(controls.dock.value:GetText() == "Bottom")
shift = false
env.Invoke(launcher, "OnClick", nil, "LeftButton")
assert(not options:IsShown() and drawer:IsShown())
assert(drawer:GetWidth() == 136 and drawer:GetHeight() == 93)
local dockPoint, dockAnchor, dockRelative = drawer:GetPoint(1)
assert(dockPoint == "TOP" and dockAnchor == launcher and dockRelative == "BOTTOM")
assert(normal:GetScale() == 34 / 36 and old:GetScale() == 1)
local _, _, _, firstX, firstY = late:GetPoint(1)
local _, _, _, secondX, secondY = wrapper:GetPoint(1)
assert(firstY == secondY and math.abs((secondX - firstX) * normal:GetScale() - 43) < .001)

local started, stopped
launcher.StartMoving = function() started = true end
launcher.StopMovingOrSizing = function() stopped = true end
launcher.GetCenter = function() return 820, 580 end
launcher.GetEffectiveScale = function() return .5 end
env.Invoke(launcher, "OnDragStart", nil, "LeftButton")
assert(not started)
modifiers = true
env.Invoke(launcher, "OnDragStart", nil, "LeftButton")
assert(started and not settings:IsShown() and not drawer:IsShown())
env.Invoke(launcher, "OnClick", nil, "LeftButton")
assert(not drawer:IsShown())
modifiers = false
env.Invoke(launcher, "OnDragStop")
assert(stopped and env.ShaguTweaks_config.AddonPanelPosition.x == 20)
assert(env.ShaguTweaks_config.AddonPanelPosition.y == -20)
local point, relative, relativePoint, offsetX, offsetY = launcher:GetPoint(1)
assert(point == "CENTER" and relative == env.Minimap and relativePoint == "CENTER")
assert(offsetX == 20 and offsetY == -20)
env.Invoke(launcher, "OnClick", nil, "LeftButton")
assert(drawer:IsShown())

local last
for index = 1, 8 do last = button("ZZLauncher" .. index, env.Minimap) end
env.Invoke(launcher, "OnClick", nil, "RightButton")
assert(scroll:IsShown() and scroll.offset == 0)
local visibleRows = {}
for _, row in ipairs({ settings:GetChildren() }) do
  if row.action then table.insert(visibleRows, row) end
end
assert(table.getn(visibleRows) == 8)
local firstEntry = visibleRows[1].entry
env.Invoke(visibleRows[1], "OnEnter")
env.Invoke(visibleRows[1].action, "OnMouseWheel", nil, -1)
assert(scroll.offset == 1 and visibleRows[1].entry ~= firstEntry and not env.GameTooltip.visible)
scroll.bar:SetValue(scroll.bar.maximum)
local lastOffset = scroll.offset
local lastRow = visibleRows[8]
assert(lastOffset > 1 and lastRow.entry.root == last)
env.Invoke(lastRow.action, "OnClick")
assert(released.ZZLauncher8 and last:GetParent() == env.Minimap and scroll.offset == lastOffset)
env.Invoke(lastRow.action, "OnClick")
assert(not released.ZZLauncher8 and last:GetParent() == drawer and scroll.offset == lastOffset)
env.Invoke(settings, "OnMouseWheel", nil, 20)
assert(scroll.offset == 0 and visibleRows[1].entry == firstEntry)

env.AddonList.OkayButton = {}
env.AddonList.ScrollBar = {}
env.MinimalScrollBarThumbScriptsMixin = {}
env.Load(root .. "/mods/minimap-addon-panel.lua")
env.module:enable()
local newLauncher, newSettings = env.ShaguTweaksAddonPanelButton, env.ShaguTweaksAddonButtonSettings
local modernLast
for index = 1, 9 do modernLast = button("ZZZLauncher" .. index, env.Minimap) end
env.Invoke(newLauncher, "OnClick", nil, "RightButton")
assert(env.modernScroll:IsShown() and env.modernScroll:GetVisibleExtentPercentage() < 1)
local modernRows = {}
for _, child in ipairs({ newSettings:GetChildren() }) do
  if child.action then
    assert(child.action.template == "SharedButtonSmallTemplate")
    table.insert(modernRows, child)
  elseif child:GetText() == "AddOn List" then
    assert(child.template == "SharedButtonSmallTemplate")
  end
end
local firstModernEntry = modernRows[1].entry
env.Invoke(modernRows[1], "OnMouseWheel", nil, -1)
assert(modernRows[1].entry ~= firstModernEntry)
env.modernScroll:SetScrollPercentage(1, true)
assert(modernRows[8].entry.root == modernLast)
env.Invoke(newLauncher, "OnClick", nil, "RightButton")
local _, _, _, restoredX, restoredY = env.ShaguTweaksAddonPanelButton:GetPoint(1)
assert(restoredX == 20 and restoredY == -20, "restore launcher position on reload")
assert(env.ShaguTweaksAddonPanelButton:GetWidth() == 24 and env.ShaguTweaksAddonPanelButton:GetHeight() == 24)
local saved = env.ShaguTweaks_config.AddonPanelLayout
assert(saved.dock == 4 and saved.size == 34 and saved.count == 3 and saved.spacing == 9)
shift = true
env.Invoke(env.ShaguTweaksAddonPanelButton, "OnClick", nil, "RightButton")
for _, row in ipairs({ env.ShaguTweaksAddonButtonOptions:GetChildren() }) do
  if row.option.key == "dock" then assert(row.value:GetText() == "Bottom") end
end
env.Invoke(env.ShaguTweaksAddonPanelButton, "OnClick", nil, "RightButton")
assert(not env.ShaguTweaksAddonButtonOptions:IsShown())
modifiers = true
env.Invoke(env.ShaguTweaksAddonPanelButton, "OnClick", nil, "RightButton")
assert(not env.ShaguTweaksAddonButtonOptions:IsShown() and not env.ShaguTweaksAddonButtonSettings:IsShown())
assert(not env.ShaguTweaks_config.AddonPanelPosition)
local resetPoint, resetAnchor, resetRelative, resetX, resetY = env.ShaguTweaksAddonPanelButton:GetPoint(1)
assert(resetPoint == "BOTTOMLEFT" and resetAnchor == env.Minimap and resetRelative == "BOTTOMLEFT")
assert(resetX == 4 and resetY == 4)
assert(env.ShaguTweaks_config.AddonPanelLayout == saved and saved.dock == 4 and saved.launcherSize == 24)
print("minimap addon panel tests passed")
