local root = (arg[1] or ".") .. "/"
local mock = dofile(root .. "tests/fixtures/module_mock.lua")

local function CheckFocus(nativeEvents)
  local env = mock()
  local api = env.ShaguTweaks.API
  local current, visible, target = nil, false, "current target"
  local maxHealth, health, maxPower, power = 1000, 620, 200, 72
  local powerType, powerToken = 0, "MANA"
  local unitLevel, classification = 60, "normal"
  local moving = false
  env.UIParent = env.CreateFrame("Frame", "UIParent")
  env.ShaguTweaks_config = { unitFrameClassColors = "name" }
  env.ShaguTweaks.UIBorder = { r = .8, g = .6, b = .25 }
  env.RAID_CLASS_COLORS = { WARLOCK = { r = .5, g = .4, b = .9 } }
  env.PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } }
  env.C_EventUtils = { IsEventValid = function(name)
    return nativeEvents or (name ~= "UNIT_VISIBILITY_CHANGED" and name ~= "UNIT_POWER_UPDATE" and name ~= "UNIT_MAXPOWER")
  end }
  api.focus, api.unitguid, api.eventutils = true, true, true
  api.UnitGUID = function(unit) assert(unit == "focus"); return current end
  api.AreMoveModifiersDown = function() return moving end
  api.RegisterUnitEvent = function(frame, name, unit)
    assert(unit == "focus")
    frame:RegisterEvent(name)
  end
  local focusEvents
  api.ClearFocus = function()
    current = nil
    env.Invoke(focusEvents, "OnEvent", "PLAYER_FOCUS_CHANGED")
  end
  env.UnitName = function() if visible then return current end end
  env.UnitIsVisible = function() return visible and 1 or nil end
  env.UnitLevel = function() return unitLevel end
  env.UnitClassification = function() return classification end
  env.UnitClass = function() return "Warlock", "WARLOCK" end
  env.UnitIsPlayer = function() return true end
  env.UnitHealth, env.UnitHealthMax = function() return health end, function() return maxHealth end
  env.UnitMana, env.UnitManaMax = function() return power end, function() return maxPower end
  env.UnitPowerType = function() return powerType, powerToken end
  env.SetPortraitTexture = function(texture, unit) assert(unit == "focus"); texture.path = current end
  env.TargetUnit = function(unit) assert(unit == "focus"); target = current end
  env.GameTooltip = {
    SetOwner = function(self, owner) self.owner = owner end,
    IsOwned = function(self, owner) return self.owner == owner end,
    SetUnit = function(self, unit) self.unit = unit end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.owner, self.shown = nil, false end,
  }

  local create = env.CreateFrame
  local bars = {}
  local watcher, skull, nameBg
  env.CreateFrame = function(kind, name, parent)
    local frame = create(kind, name, parent)
    frame.texts = {}
    frame.CreateTexture = function(self)
      local texture = create("Texture", nil, self)
      texture.SetTexture = function(region, path)
        region.path = path
        if path == "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" then skull = region end
        if path == "Interface\\TargetingFrame\\UI-TargetingFrame-LevelBackground" then nameBg = region end
      end
      texture.SetVertexColor = function(region, r, g, b) region.tint = { r, g, b } end
      return texture
    end
    frame.GetFrameLevel = function(self) return self.level or 1 end
    frame.SetFrameLevel = function(self, value) self.level = value end
    frame.CreateFontString = function(self)
      local text = create("FontString", nil, self)
      table.insert(self.texts, text)
      return text
    end
    frame.SetBackdropBorderColor = function(self, r, g, b) self.border = { r, g, b } end
    frame.SetStatusBarTexture = function(self, texture) self.texture = texture end
    frame.SetStatusBarColor = function(self, r, g, b) self.color = { r, g, b } end
    frame.SetMinMaxValues = function(self, _, max) self.maximum = max end
    frame.SetValue = function(self, value) self.value = value; self.writes = (self.writes or 0) + 1 end
    frame.RegisterGUIDEvent = nativeEvents and function(self, name, guid)
      assert(name == "UNIT_VISIBILITY_CHANGED")
      self.guid = guid
      watcher = self
    end or false
    frame.UnregisterGUIDEvent = nativeEvents and function(self, name)
      assert(name == "UNIT_VISIBILITY_CHANGED" and self.guid)
      self.guid = nil
    end or false
    if kind == "StatusBar" then table.insert(bars, frame) end
    return frame
  end

  env.Load(root .. "mods/unitframes-classcolor.lua")
  env.Load(root .. "mods/unitframes-focus.lua")
  assert(not env.module.enabled)
  env.module:enable()
  local frame = env.ShaguTweaksFocusFrame
  -- Name and level live on the artwork layer above the bars.
  local art
  for _, candidate in ipairs(env.frames) do
    if candidate.parent == frame and candidate.texts and table.getn(candidate.texts) >= 2 then art = candidate end
  end
  for _, candidate in ipairs(env.frames) do
    if candidate.events.PLAYER_FOCUS_CHANGED then focusEvents = candidate end
  end
  local function Emit(event, unit) env.Invoke(focusEvents, "OnEvent", event, unit) end
  assert(not frame.visible and focusEvents.events.UNIT_HEALTH)
  assert((frame.scripts.OnUpdate == nil) == nativeEvents)
  assert((focusEvents.events.UNIT_POWER_UPDATE ~= nil) == nativeEvents)
  assert((focusEvents.events.UNIT_MANA ~= nil) ~= nativeEvents)

  current, visible = "First focus", true
  Emit("PLAYER_FOCUS_CHANGED")
  assert(frame.visible and art.texts[1].text == current and art.texts[2].text == 60)
  assert(not skull.visible and art.texts[2].visible)
  unitLevel = -1
  Emit("UNIT_LEVEL", "focus")
  assert(skull.visible and not art.texts[2].visible)
  unitLevel, classification = 63, "worldboss"
  Emit("UNIT_CLASSIFICATION_CHANGED", "focus")
  assert(frame.artwork.path == "Interface\\TargetingFrame\\UI-TargetingFrame-Elite")
  assert(skull.visible and not art.texts[2].visible)
  unitLevel, classification = 60, "normal"
  Emit("UNIT_LEVEL", "focus")
  assert(not skull.visible and art.texts[2].visible and art.texts[2].text == 60)
  assert(frame.artwork.tint[1] == .8 and bars[1].color[3] == .9)
  assert(nameBg.tint[1] == .5 and nameBg.tint[3] == .9) -- class color name background
  assert(frame.artwork.path == "Interface\\TargetingFrame\\UI-TargetingFrame")
  assert(bars[1].value == 620 and bars[1].texts[1].text == "62%" and bars[2].value == 72)
  local writes = bars[1].writes
  Emit("UNIT_HEALTH", "focus")
  assert(bars[1].writes == writes)
  health, power = 450, 37
  Emit("UNIT_HEALTH", "target")
  assert(bars[1].value == 620)
  Emit("UNIT_HEALTH", "focus")
  Emit(nativeEvents and "UNIT_POWER_UPDATE" or "UNIT_MANA", "focus")
  assert(bars[1].texts[1].text == "45%" and bars[2].value == 37)
  local defaultTexture = "Interface\\TargetingFrame\\UI-StatusBar"
  assert(bars[1].texture == defaultTexture and bars[2].texture == defaultTexture)
  env.ShaguTweaks.ModernClassColors = { WARLOCK = { r = .53, g = .53, b = .93 } }
  Emit("PLAYER_ENTERING_WORLD")
  assert(string.find(bars[1].texture, "BlizzardRetailBar", 1, true) and bars[1].color[3] == .93)
  assert(string.find(bars[2].texture, "ModernPowerManaClass", 1, true) and bars[2].color[1] == 1)
  env.ShaguTweaks_config.unitFrameClassColors = "health"
  Emit("UNIT_NAME_UPDATE", "focus")
  assert(bars[1].color[3] == .93)
  env.ShaguTweaks_config.unitFrameClassColors = "disabled"
  powerType, powerToken = 1, "RAGE"
  Emit("UNIT_DISPLAYPOWER", "focus")
  Emit("UNIT_NAME_UPDATE", "focus")
  assert(string.find(bars[1].texture, "BlizzardRetailBar", 1, true) and bars[1].color[2] == 1)
  assert(string.find(bars[2].texture, "ModernPowerRageTarget", 1, true) and bars[2].color[1] == 1)
  env.ShaguTweaks.ModernClassColors = nil
  Emit("PLAYER_ENTERING_WORLD")
  assert(bars[1].texture == defaultTexture and bars[2].texture == defaultTexture)
  env.Invoke(frame, "OnEnter")
  assert(env.GameTooltip.shown and env.GameTooltip.unit == "focus")
  env.Invoke(frame, "OnClick", nil, "LeftButton")
  assert(target == current)

  local function SightUpdate()
    if nativeEvents then env.Invoke(watcher, "OnEvent", "UNIT_VISIBILITY_CHANGED", current)
    else env.Invoke(frame, "OnUpdate", nil, .25) end
  end
  unitLevel = -1
  Emit("UNIT_LEVEL", "focus")
  visible = false
  SightUpdate()
  assert(frame.visible and not env.GameTooltip.shown and not bars[1].visible and not bars[2].visible and not skull.visible)
  assert(art.texts[1].text == "First focus" and art.texts[3].visible)
  visible = true
  SightUpdate()
  assert(bars[1].visible and bars[2].visible and not art.texts[3].visible and skull.visible)

  current = "Second focus"
  Emit("PLAYER_FOCUS_CHANGED")
  assert(art.texts[1].text == "Second focus")
  if nativeEvents then assert(watcher.guid == current) end
  moving = true
  env.Invoke(frame, "OnClick", nil, "RightButton")
  assert(current == "Second focus")
  moving = false
  env.Invoke(frame, "OnClick", nil, "RightButton")
  assert(not frame.visible and current == nil and target == "First focus")
  if nativeEvents then assert(not watcher.guid) end
end

CheckFocus(true)
print("Focus Frame: visibility, health and power, modern textures, theme, click targeting, and clear passed")
