local T = ShaguTweaks.T
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
  title = T["Minimap Clean"],
  description = T["Hides minimap addon buttons and the Addon Button Panel when the cursor leaves their area."],
  expansions = { ["vanilla"] = true },
  category = T["Minimap & World Map"],
  section = T["Minimap"],
  enabled = false,
})

-- Frames and textures that belong to the minimap itself or should stay visible.
local ignoreList = {
  "MiniMapTrackingFrame",
  "MiniMapMeetingStoneFrame",
  "MiniMapMailFrame",
  "MiniMapPing",
  "MinimapBackdrop",
  "MinimapZoomIn",
  "MinimapZoomOut",
  "BookOfTracksFrame",
  "GatherNote",
  "FishingExtravaganzaMini",
  "MiniNotePOI",
  "RecipeRadarMinimapIcon",
  "FWGMinimapPOI",
  "MBB_MinimapButtonFrame",
  "QuestieNote",
  "MetaMap",
  "LootLinkMinimapButton",
  "TimeManagerClockButton",
  "pfMiniMapPin",
  "Clock",
  "Timer",
  "GameTimeFrame",
  "MinimapToggleButton",
  "ShaguTweaksAddonPanelButton",
  "TWMinimapShopFrame",
  "LFT_Minimap",
  "LFTMinimapButton",
}

local function ShouldIgnore(name)
  if not name then return true end
  for i = 1, table.getn(ignoreList) do
    if string.find(name, ignoreList[i], 1, true) then
      return true
    end
  end
  return false
end

-- Vanilla 1.12 can throw an error when GetScript() is queried with a script
-- type that the frame object doesn't support (AtlasCFMButtonFrame is one
-- example). pcall keeps detection harmless for every frame type.
local function GetScriptSafe(frame, script)
  if not frame or type(frame.GetScript) ~= "function" then return nil end

  local ok, handler = pcall(frame.GetScript, frame, script)
  if ok then return handler end
  return nil
end

local function IsAddonButton(child)
  if not child or not child.GetName then return false end

  local name = child:GetName()
  if ShouldIgnore(name) then return false end

  local hasClick = GetScriptSafe(child, "OnClick")
  local hasMouseUp = GetScriptSafe(child, "OnMouseUp")
  local hasMouseDown = GetScriptSafe(child, "OnMouseDown")

  -- Sometimes the clickable button is nested in a child of the main frame.
  if not (hasClick or hasMouseUp or hasMouseDown) and child.GetChildren then
    local subchildren = { child:GetChildren() }
    for i = 1, table.getn(subchildren) do
      if GetScriptSafe(subchildren[i], "OnClick") then
        return true
      end
    end
  end

  return hasClick or hasMouseUp or hasMouseDown
end

ShaguTweaks.IsMinimapAddonButton = IsAddonButton

local buttonCache = {}
local cachedChildren
local cachedChildCount = -1
local nextAudit = 0

function ShaguTweaks.InvalidateMinimapButtonCache()
  cachedChildCount = -1
end

local function RefreshButtonCache(force)
  local count = Minimap:GetNumChildren()
  local now = GetTime()
  if count == cachedChildCount and not force and now < nextAudit then return end
  nextAudit = now + 10
  local children = { Minimap:GetChildren() }
  if count == cachedChildCount and cachedChildren then
    local same = true
    for i = 1, count do
      if children[i] ~= cachedChildren[i] then same = false; break end
    end
    if same then return end
  end

  cachedChildCount, cachedChildren = count, children
  for i = table.getn(buttonCache), 1, -1 do buttonCache[i] = nil end
  for i = 1, count do
    if IsAddonButton(children[i]) then table.insert(buttonCache, children[i]) end
  end
  return true
end

local function SetButtonsAlpha(alpha)
  for i = 1, table.getn(buttonCache) do
    local button = buttonCache[i]
    if button and button.SetAlpha then
      button:SetAlpha(alpha)
    end
  end

  -- The drawer and both menus inherit the launcher's visibility. Hide the
  -- frame so its collected buttons cannot receive clicks while invisible.
  local launcher = ShaguTweaksAddonPanelButton
  if launcher then
    if alpha > 0 then launcher:Show() else launcher:Hide() end
  end
end

local function IsPanelHovered(frame)
  return frame and frame:IsVisible() and API.IsMouseOver(frame)
end

module.enable = function(self)
  self.isShown = true
  self.leaveTime = nil
  self.elapsed = 0

  local HIDE_DELAY = 3
  local THROTTLE = 0.1
  local MARGIN = 30

  -- ClassicAPI's native Region:IsMouseOver handles cursor scaling and frame
  -- bounds directly.

  self.frame = self.frame or CreateFrame("Frame")

  -- Addons can replace a child without changing the final child count.
  self.frame:RegisterEvent("ADDON_LOADED")
  self.frame:SetScript("OnEvent", ShaguTweaks.InvalidateMinimapButtonCache)
  RefreshButtonCache(true)
  SetButtonsAlpha(1)

  self.frame:SetScript("OnUpdate", function()
    self.elapsed = self.elapsed + arg1
    if self.elapsed < THROTTLE then return end
    self.elapsed = 0

    local wasShown = self.isShown

    local isOver = API.IsMouseOver(Minimap, MARGIN, -MARGIN, -MARGIN, MARGIN)
      or (self.isShown and (IsPanelHovered(ShaguTweaksAddonPanelButton)
        or IsPanelHovered(ShaguTweaksAddonButtonDrawer)
        or IsPanelHovered(ShaguTweaksAddonButtonSettings)
        or IsPanelHovered(ShaguTweaksAddonButtonOptions)))

    if isOver then
      self.leaveTime = nil
      if not self.isShown then
        self.isShown = true
      end
    elseif self.isShown then
      local now = GetTime()
      if not self.leaveTime then
        self.leaveTime = now
      elseif now - self.leaveTime >= HIDE_DELAY then
        self.isShown = false
        self.leaveTime = nil
      end
    end

    local changed = wasShown ~= self.isShown
    if RefreshButtonCache(changed) or changed then
      SetButtonsAlpha(self.isShown and 1 or 0)
    end
  end)
end

module.disable = function(self)
  if self.frame then
    self.frame:SetScript("OnUpdate", nil)
    self.frame:UnregisterEvent("ADDON_LOADED")
  end

  -- Restore all detected addon buttons when the module is disabled.
  cachedChildCount = -1
  RefreshButtonCache(true)
  SetButtonsAlpha(1)
end
