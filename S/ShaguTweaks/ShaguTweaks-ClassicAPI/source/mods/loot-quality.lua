-- Adapted from TokensWorth/ShaguTweaks-mods (MIT, original copyright GryllsAddons).

local T = ShaguTweaks.T
local _G = ShaguTweaks.GetGlobalEnv()

local module = ShaguTweaks:register({
  title = T["Loot Quality"],
  description = T["Colors the loot frame using the highest item quality in the current loot window."],
  expansions = { ["vanilla"] = true, ["tbc"] = nil },
  category = T["Loot & Items"],
  enabled = nil,
})

local MIN_QUALITY = 2 -- uncommon / green

local function FindLootTitle(frame, text)
  local regions = { frame:GetRegions() }

  for i = 1, table.getn(regions) do
    local region = regions[i]
    -- Some Vanilla/Turtle regions expose GetText without being FontStrings.
    -- Only keep a region that can actually be recolored.
    if region
      and type(region.GetText) == "function"
      and type(region.SetTextColor) == "function"
      and region:GetText() == text then
      return region
    end
  end
end

-- The classic RollFor skin uses 512px artwork slices. Copy only its outer
-- trim so the skull artwork, title backdrop and window interior keep their colors.
local headerTrim = {
  { 65, 9, 512, 14 },
  { 501, 14, 512, 73 },
  { 8, 60, 19, 73 },
  -- The ring's center is transparent. Narrow the lower bands where the
  -- ring meets the opaque background in the atlas.
  { 0, 0, 66, 12 },
  { 0, 12, 66, 23 },
  { 0, 23, 69, 36 },
  { 0, 36, 66, 44 },
  { 0, 44, 63, 50 },
  { 8, 50, 59, 55 },
  { 12, 55, 54, 59 },
  { 19, 59, 49, 63 },
}
local rowTrim = { { 8, 261, 19, 304 }, { 501, 261, 512, 304 } }
local footerTrim = { { 7, 503, 512, 512 } }

local function HighlightRollForArt(frame, trim, color)
  if not frame then return end
  for _, region in ipairs({ frame:GetRegions() }) do
    if not region.stLootQualityHighlight and region:GetObjectType() == "Texture" then
      local path = region:GetTexture()
      if type(path) == "string" and string.find(string.lower(path), "rollfor\\assets\\og-loot-frame", 1, true) then
        local overlays = region.stLootQualityOverlays
        if color then
          overlays = overlays or {}
          region.stLootQualityOverlays = overlays
          local left, top, _, bottom, right = region:GetTexCoord()
          if right > left and bottom > top then
            local width = region:GetWidth() / (right - left)
            local height = region:GetHeight() / (bottom - top)
            for index, rect in ipairs(trim) do
              local x0, y0 = math.max(left, rect[1] / 512), math.max(top, rect[2] / 512)
              local x1, y1 = math.min(right, rect[3] / 512), math.min(bottom, rect[4] / 512)
              local overlay = overlays[index]
              if x0 < x1 and y0 < y1 then
                if not overlay then
                  overlay = frame:CreateTexture(nil, "BORDER")
                  overlay.stLootQualityHighlight = true
                  overlay:SetTexture(path)
                  overlays[index] = overlay
                end
                overlay:ClearAllPoints()
                overlay:SetPoint("TOPLEFT", region, "TOPLEFT", (x0 - left) * width, (top - y0) * height)
                overlay:SetPoint("BOTTOMRIGHT", region, "TOPLEFT", (x1 - left) * width, (top - y1) * height)
                overlay:SetTexCoord(x0, x1, y0, y1)
                overlay:SetVertexColor(color.r, color.g, color.b, 1)
                overlay:Show()
              elseif overlay then
                overlay:Hide()
              end
            end
          end
        elseif overlays then
          for _, overlay in pairs(overlays) do overlay:Hide() end
        end
      end
    end
  end
end

module.enable = function(self)
  if not self.border then
    self.border = LootFrame:CreateTexture(nil, "OVERLAY")
    self.border:SetTexture("Interface\\LootFrame\\UI-LootPanel")
    self.border:SetPoint("TOPLEFT", LootFrame, "TOPLEFT", -4, 3)
    self.border:SetPoint("BOTTOMRIGHT", LootFrame, "BOTTOMRIGHT", 5, -3)
    self.border:SetDrawLayer("ARTWORK")

    self.highlight = LootFrame:CreateTexture(nil, "OVERLAY")
    self.highlight:SetTexture("Interface\\LootFrame\\UI-LootPanel")
    self.highlight:SetAllPoints(self.border)
    self.highlight:SetDrawLayer("ARTWORK")
    self.highlight:SetBlendMode("ADD")
  end

  self.titleRegion = self.titleRegion or FindLootTitle(LootFrame, ITEMS)

  if self.titleRegion
    and not self.titleColor
    and type(self.titleRegion.GetTextColor) == "function" then
    local r, g, b, a = self.titleRegion:GetTextColor()
    self.titleColor = { r or 1, g or .82, b or 0, a or 1 }
  end

  local function RestoreTitle()
    if not self.titleRegion or type(self.titleRegion.SetTextColor) ~= "function" then return end

    local color = self.titleColor
    if color then
      self.titleRegion:SetTextColor(color[1], color[2], color[3], color[4])
    else
      self.titleRegion:SetTextColor(1, .82, 0)
    end
  end

  local rollForColor, rollForQueued
  local function RefreshRollFor()
    rollForQueued = nil
    local header, body = _G.RollForLootFrameHeader, _G.RollForLootFrame
    if not header or not body then return end
    local color = rollForColor
    HighlightRollForArt(header, headerTrim, color)
    HighlightRollForArt(_G.RollForLootFrameFooter, footerTrim, color)
    for _, row in ipairs({ body:GetChildren() }) do
      HighlightRollForArt(row, rowTrim, row:IsShown() and color or nil)
    end
    local title = FindLootTitle(header, "Items")
    if not title then return end
    if color then
      if not title.stLootQualityColor then title.stLootQualityColor = { title:GetTextColor() } end
      title:SetTextColor(color.r, color.g, color.b)
    elseif title.stLootQualityColor then
      title:SetTextColor(unpack(title.stLootQualityColor))
      title.stLootQualityColor = nil
    end
  end

  local function QueueRollForRefresh()
    if not rollForColor or rollForQueued then return end
    rollForQueued = true
    -- RollFor sets the body height before it finishes arranging the footer.
    ShaguTweaks.QueueFunction(RefreshRollFor)
  end
  self.QueueRollForRefresh = QueueRollForRefresh

  local function UpdateRollFor(color)
    rollForColor = color
    local body = _G.RollForLootFrame
    if not body then return end
    if not body.stLootQualityRefresh and type(body.SetHeight) == "function" then
      body.stLootQualityRefresh = true
      ShaguTweaks.hooksecurefunc(body, "SetHeight", function()
        if self.QueueRollForRefresh then self.QueueRollForRefresh() end
      end)
    end
    if color then QueueRollForRefresh() else RefreshRollFor() end
  end

  local function ResetVisuals()
    self.border:Hide()
    self.highlight:Hide()
    RestoreTitle()
    UpdateRollFor(nil)
  end

  local function UpdateQuality()
    local highestQuality = 0
    local count = GetNumLootItems() or 0

    for i = 1, count do
      if LootSlotIsItem(i) then
        local _, _, _, quality = GetLootSlotInfo(i)
        quality = tonumber(quality) or 0
        if quality > highestQuality then
          highestQuality = quality
        end
      end
    end

    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[highestQuality]
    if highestQuality < MIN_QUALITY or not color then
      ResetVisuals()
      return
    end

    -- Common (white) items get the Dark or Bronze border color instead
    -- of white; every other quality keeps its color.
    local r, g, b = color.r, color.g, color.b
    local edge = ShaguTweaks.UIBorder
    if edge and r > .9 and g > .9 and b > .9 then r, g, b = edge.r, edge.g, edge.b end

    self.border:SetVertexColor(r, g, b)
    self.highlight:SetVertexColor(r, g, b)
    self.border:Show()
    self.highlight:Show()

    if self.titleRegion and type(self.titleRegion.SetTextColor) == "function" then
      self.titleRegion:SetTextColor(color.r, color.g, color.b)
    end
    UpdateRollFor(color)
  end

  self.ResetVisuals = ResetVisuals
  self.events = self.events or CreateFrame("Frame")
  self.events:UnregisterAllEvents()
  self.events:RegisterEvent("LOOT_OPENED")
  self.events:RegisterEvent("LOOT_SLOT_CLEARED")
  self.events:RegisterEvent("LOOT_CLOSED")

  self.events:SetScript("OnEvent", function()
    if event == "LOOT_CLOSED" then
      ResetVisuals()
    else
      UpdateQuality()
    end
  end)

  ResetVisuals()
end

module.disable = function(self)
  self.QueueRollForRefresh = nil
  if self.events then
    self.events:UnregisterAllEvents()
  end

  if self.ResetVisuals then
    self.ResetVisuals()
  end
end
