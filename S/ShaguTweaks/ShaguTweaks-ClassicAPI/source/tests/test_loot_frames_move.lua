local root = (arg[1] or ".") .. "/"
local Mock = dofile(root .. "tests/fixtures/module_mock.lua")

local function CheckLayout(improved, saved)
  local env = Mock()
  local create = env.CreateFrame
  local function Geometry(frame, width, height, scale)
    frame.width, frame.height, frame.scale = width, height, scale
    frame.SetWidth = function(self, value) self.width = value end
    frame.SetHeight = function(self, value) self.height = value end
    frame.GetWidth = function(self) return self.width end
    frame.GetHeight = function(self) return self.height end
    frame.GetEffectiveScale = function(self) return self.scale end
    frame.SetPoint = function(self, ...) self.point = arg end
    frame.GetNumPoints = function(self) return self.point and 1 or 0 end
    frame.GetPoint = function(self) return unpack(self.point) end
    frame.IsShown = frame.IsVisible
    frame.GetLeft = function(self)
      local point = self.point
      return point and (point[2]:GetLeft() * point[2].scale / self.scale + point[4]) or 0
    end
    frame.GetBottom = function(self)
      local point = self.point
      return point and (point[2]:GetBottom() * point[2].scale / self.scale + point[5]) or 0
    end
    frame.CreateFontString = function() return create("FontString") end
    return frame
  end
  env.CreateFrame = function(kind, name, parent) return Geometry(create(kind, name, parent), 0, 0, 1) end
  env.UIParent = Geometry(create("Frame", "UIParent"), 1000, 700, 1)
  local frames = {}
  local layout = improved and "improved" or "default"
  local height, width, spacing = 84, 243, 99
  if improved then
    height, width, spacing = 24, 350, 35
    env.ShaguTweaks.roll = { frames = frames }
  end
  for i=1,4 do
    local frame = Geometry(create("Frame", "GroupLootFrame" .. i, env.UIParent), width, height, .8)
    frames[i] = frame
    if i == 1 then
      frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 80)
    else
      frame:SetPoint("BOTTOMLEFT", frames[1], "BOTTOMLEFT", 0, (i - 1) * spacing)
    end
    if improved then
      frame.backdrop = Geometry(create("Frame"), 270, 20, .8)
      -- Stale client dimensions on both a hidden and an active roll must not affect the guide.
      local iconBorder = Geometry(create("Frame"), 20, 20, .8)
      iconBorder:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -34, -7)
      frame.icon = { backdrop = iconBorder }
      frame.iconOutline = { size = 34.4, left = -34, bottom = -5.2 }
    end
  end

  local held = false
  env.ShaguTweaks.API.modifierkeys = true
  env.ShaguTweaks.API.AreMoveModifiersDown = function() return held end
  env.ShaguTweaks_config = { LootRollPositions = saved or {} }
  env.Load(root .. "mods/loot-frames-move.lua")
  assert(not env.module)
  env.ShaguTweaks.EnableLootFrameMover()
  local events = env.frames[table.getn(env.frames)]
  env.Invoke(events, "OnEvent", "PLAYER_ENTERING_WORLD")
  local first = frames[1]
  if saved then assert(first:GetLeft() == saved[layout].x / .8) end
  local initial = table.getn(env.frames)
  held = true
  env.Invoke(events, "OnEvent", "MODIFIER_STATE_CHANGED")
  local mover = env.frames[initial + 1]
  local bars = {}
  for i = initial + 2, table.getn(env.frames) do
    local region = env.frames[i]
    if region.parent == mover then table.insert(bars, region) end
  end
  local a, b, c, d = unpack(bars)
  local function Near(x, y) assert(math.abs(x - y) < .001) end
  assert(mover:IsShown() and a.parent == mover and d.parent == mover)
  Near(b:GetBottom() - a:GetBottom(), spacing * .8)
  Near(c:GetBottom() - b:GetBottom(), spacing * .8)
  Near(d:GetBottom() - c:GetBottom(), spacing * .8)
  Near(a:GetWidth(), width * .8)
  Near(a:GetHeight(), height * .8)
  Near(a:GetLeft() + a:GetWidth(), (first:GetLeft() + width) * .8)
  Near(a:GetBottom(), first:GetBottom() * .8)
  if improved then
    assert(a.icon.parent == a and d.icon.parent == d)
    Near(a.icon:GetWidth(), 34.4 * .8)
    Near(a.icon:GetHeight(), 34.4 * .8)
    Near(a.icon:GetLeft(), mover:GetLeft())
    Near(a.icon:GetBottom(), mover:GetBottom())
    Near(a:GetLeft() - a.icon:GetLeft(), 34 * .8)
    Near(a:GetBottom() - a.icon:GetBottom(), 5.2 * .8)
    Near(d.icon:GetWidth(), a.icon:GetWidth())
    Near(d.icon:GetBottom() - a.icon:GetBottom(), 3 * spacing * .8)
  end
  env.Invoke(d.icon or d, "OnDragStart")
  mover:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 200, 150)
  held = false
  env.Invoke(events, "OnEvent", "MODIFIER_STATE_CHANGED")
  assert(not mover:IsShown())
  local position = env.ShaguTweaks_config.LootRollPositions[layout]
  assert(position)
  Near(first:GetLeft() * .8, position.x)
  Near(first:GetBottom() * .8, position.y)
  Near(frames[4]:GetBottom() - first:GetBottom(), 3 * spacing)
  held = true
  env.Invoke(events, "OnEvent", "MODIFIER_STATE_CHANGED")
  env.Invoke(a, "OnClick", nil, "RightButton")
  assert(env.ShaguTweaks_config.LootRollPositions[layout] == nil and first:GetLeft() == 100)
end

CheckLayout(false)
CheckLayout(true, { improved = { x = 120, y = 80 }, default = { x = 25, y = 50 } })
print("Movable Loot Frames: matching outlines, scaled dragging, saved positions and layout reset passed")

local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local held = false
env.ShaguTweaks.API.modifierstate = true
env.ShaguTweaks.API.AreMoveModifiersDown = function() return held end
env.ShaguTweaks.EnableLootFrameMover = function() end
env.GetScreenWidth = function() return 1024 end
local create = env.CreateFrame
env.CreateFrame = function(kind, name, parent)
  local frame = create(kind, name, parent)
  function frame:CreateTexture() return create("Texture", nil, self) end
  function frame:GetNumPoints() return 0 end
  function frame:SetPoint(point, relative)
    if point == "TOPLEFT" then self.leftAnchor = relative end
    if point == "BOTTOMRIGHT" then self.rightAnchor = relative end
  end
  return frame
end
env.UIParent = env.CreateFrame("Frame", "UIParent")
env.WorldFrame = env.CreateFrame("Frame", "WorldFrame")
env.MinimapCluster = env.CreateFrame("Frame", "MinimapCluster")
local clock = env.CreateFrame("Frame", "Clock")
env.MinimapClock = clock
local fps = env.CreateFrame("Frame", "ShaguTweaksMinimapFPS")
local latency = env.CreateFrame("Frame", "ShaguTweaksMinimapLatency")
function clock:StartMoving() self.moving = true end
function clock:StopMovingOrSizing() self.moving = false end
function clock:GetLeft() return 216 end
function clock:GetTop() return 380 end
env.Load(root .. "mods/move-unitframes.lua")
env.module:enable()
local events
for _, frame in ipairs(env.frames) do
  if frame.events.MODIFIER_STATE_CHANGED then events = frame end
end
assert(events and not env.ShaguTweaksClockMoveHandle)
held = true
env.Invoke(events, "OnEvent", "MODIFIER_STATE_CHANGED")
local handle = assert(env.ShaguTweaksClockMoveHandle)
assert(handle:IsVisible() and handle.leftAnchor == fps and handle.rightAnchor == latency)
env.Invoke(handle, "OnDragStart")
assert(clock.moving)
env.Invoke(handle, "OnDragStop")
assert(not clock.moving and env.ShaguTweaks_config.MoveUnitframes.Clock[1] == 216)
held = false
env.Invoke(events, "OnEvent", "MODIFIER_STATE_CHANGED")
assert(not handle:IsVisible() and not handle:GetScript("OnDragStart"))
fps:Hide()
latency:Hide()
held = true
env.Invoke(events, "OnEvent", "MODIFIER_STATE_CHANGED")
assert(not handle:IsVisible() and clock:GetScript("OnDragStart"))
print("Movable Interface: the clock and both performance readouts share one saved position")
