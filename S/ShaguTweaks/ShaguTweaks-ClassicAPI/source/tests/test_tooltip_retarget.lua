local root = (arg[1] or ".") .. "/"
local mock = dofile(root .. "tests/fixtures/module_mock.lua")

local function CheckRetarget(nativeGUIDEvent)
  local env = mock()
  local api = env.ShaguTweaks.API
  local tooltip = env.CreateFrame("GameTooltip", "GameTooltip")
  local bar = env.CreateFrame("StatusBar", "GameTooltipStatusBar")
  local watch
  local createFrame = env.CreateFrame
  env.CreateFrame = function(kind, name, parent)
    local frame = createFrame(kind, name, parent)
    frame.CreateFontString = createFrame
    if not name then
      watch = frame
      frame.RegisterGUIDEvent = nativeGUIDEvent and function(self, event, guid)
        self.guidEvent, self.guid = event, guid
      end or false
      frame.UnregisterGUIDEvent = nativeGUIDEvent and function(self, event)
        assert(self.guidEvent == event)
        self.guidEvent, self.guid = nil, nil
      end or false
    end
    return frame
  end
  bar.CreateTexture, bar.CreateFontString = createFrame, createFrame
  bar.GetValue = function() return 100 end
  bar.GetMinMaxValues = function() return 0, 100 end
  env.ShaguTweaks.hooksecurefunc = function() end
  env.ShaguTweaks.round = math.floor
  env.ShaguTweaks.Abbreviate = tostring
  env.gsub, env.ceil = string.gsub, math.ceil
  env.C_EventUtils = { IsEventValid = function(event) return event == "UNIT_TARGET" end }

  local guid, target = "A", "First Target"
  api.tooltipsetunit, api.eventutils = true, true
  api.UnitGUID = function(unit) if unit == "mouseover" then return guid end end
  api.UnitTokenFromGUID = function(id) if id == guid then return "mouseover" end end
  api.GetTooltipUnitGUID = function() return tooltip.guid end
  env.UnitExists = function(unit) return unit == "mouseovertarget" and target ~= nil end
  env.UnitName = function(unit) if unit == "mouseover" then return "NPC" else return target end end
  env.UnitPVPName = env.UnitName
  env.UnitClass = function() end
  env.GetGuildInfo = function() end
  env.UnitIsPlayer = function() return false end
  env.UnitReaction = function() return 5 end
  env.UnitReactionColor = { [5] = { r = 0, g = 1, b = 0 } }

  tooltip.HookScript = tooltip.SetScript
  bar.HookScript = bar.SetScript
  tooltip.IsShown = tooltip.IsVisible
  tooltip.GetUnit = function(self) return "NPC", self.unit end
  tooltip.NumLines = function(self) return self.numLines end
  tooltip.AddLine = function(self, text)
    self.numLines = self.numLines + 1
    createFrame("FontString", "GameTooltipTextLeft" .. self.numLines):SetText(text)
  end
  tooltip.SetUnit = function(self, unit)
    self.scripts.OnTooltipCleared()
    self.builds = (self.builds or 0) + 1
    self.unit, self.guid, self.numLines = unit, api.UnitGUID(unit), 0
    self:AddLine("NPC")
    self.scripts.OnTooltipSetUnit()
  end

  env.Load(root .. "mods/tooltip-details.lua")
  env.module:enable()
  tooltip:SetUnit("mouseover")
  assert(env.GameTooltipTextLeft2.text == "First Target")
  if nativeGUIDEvent then
    assert(watch.guidEvent == "UNIT_TARGET" and watch.guid == "A")
  else
    assert(watch.events.UNIT_TARGET)
    env.Invoke(watch, "OnEvent", "UNIT_TARGET", "party1")
    assert(not watch.visible)
  end
  local function RetargetEvent()
    env.Invoke(watch, "OnEvent", "UNIT_TARGET", nativeGUIDEvent and watch.guid or "mouseover")
  end
  target = "Second Target"
  RetargetEvent()
  RetargetEvent()
  assert(watch.visible and tooltip.builds == 1)
  env.Invoke(watch, "OnUpdate")
  assert(tooltip.builds == 2 and tooltip.numLines == 2 and env.GameTooltipTextLeft2.text == "Second Target")
  target = nil
  RetargetEvent()
  env.Invoke(watch, "OnUpdate")
  assert(tooltip.builds == 3 and tooltip.numLines == 1)

  RetargetEvent()
  guid = "B"
  env.Invoke(watch, "OnUpdate")
  assert(tooltip.builds == 3)
  tooltip:SetUnit("mouseover")
  RetargetEvent()
  tooltip.scripts.OnHide()
  assert(not watch.visible and not watch.events.UNIT_TARGET and not watch.guidEvent)
  tooltip:SetUnit("mouseover")
  tooltip.scripts.OnTooltipCleared()
  assert(not watch.visible and not watch.events.UNIT_TARGET and not watch.guidEvent)
end

CheckRetarget(true)
CheckRetarget(false)
print("Tooltip retarget: GUID and legacy events, coalescing, target removal, and teardown passed")
