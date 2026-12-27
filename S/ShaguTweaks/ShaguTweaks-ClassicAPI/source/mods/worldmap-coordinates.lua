local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
  title = T["World Map Coordinates"],
  description = T["Adds coordinates to the bottom of the World Map."],
  expansions = { ["vanilla"] = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = true,
})

module.enable = function(self)
  local delay = CreateFrame("Frame")
  delay:RegisterEvent("PLAYER_ENTERING_WORLD")
  delay:SetScript("OnEvent", function()
    -- do not load if other map addon is loaded
    if Cartographer then return end
    if METAMAP_TITLE then return end

    -- coordinates
    if not WorldMapButton.coords then
      -- These helper frames are only accessed through WorldMapButton fields and
      -- never need global names. The old code gave both frames the exact same
      -- global name, which can collide in Vanilla's global frame registry.
      WorldMapButton.coords = CreateFrame("Frame", nil, WorldMapFrame)
      WorldMapButton.coords.text = WorldMapButton.coords:CreateFontString(nil, "OVERLAY")
      WorldMapButton.coords.text:SetFontObject(GameFontWhite)
      WorldMapButton.coords.text:SetTextColor(1, 1, 1)
      WorldMapButton.coords.text:SetJustifyH("RIGHT")

      WorldMapButton.player = CreateFrame("Frame", nil, WorldMapFrame)
      WorldMapButton.player.text = WorldMapButton.player:CreateFontString(nil, "OVERLAY")
      WorldMapButton.player.text:SetFontObject(GameFontWhite)
      WorldMapButton.player.text:SetTextColor(1, 1, 1)
      WorldMapButton.player.text:SetJustifyH("RIGHT")

      local cursorLabel, playerLabel = WorldMapButton.coords.text, WorldMapButton.player.text
      local function PositionFooterText()
        local left, right = WorldMapFrameTexture9, WorldMapFrameTexture12
        local y = 16
        if WORLDMAP_WINDOWED == 1 then
          left, right = WorldMapFrameMinimizedTexture2, WorldMapFrameMinimizedTexture5
          y = 19
        end
        -- The footer artwork stays fixed when Magnify scrolls the map canvas.
        cursorLabel:ClearAllPoints()
        playerLabel:ClearAllPoints()
        if Gatherer_WorldMapDisplay then
          cursorLabel:SetPoint("LEFT", Gatherer_WorldMapDisplay, "RIGHT", 3, 0)
        else
          cursorLabel:SetPoint("LEFT", left or WorldMapFrame, "BOTTOMLEFT", 12, y)
        end
        playerLabel:SetPoint("RIGHT", right or WorldMapFrame, "BOTTOMRIGHT", -12, y)
      end
      ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", PositionFooterText)
      ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", PositionFooterText)
      PositionFooterText()

      local canMouseOver = API and API.regionmouseover
      local cursorFormat = "|cffffcc00" .. T["Cursor"] .. ": |r%.1f / %.1f"
      local playerFormat = "|cffffcc00" .. T["Player"] .. ": |r%.1f / %.1f"
      local cursorNA = "|cffffcc00" .. T["Cursor"] .. ": |r" .. T["N/A"]
      local playerNA = "|cffffcc00" .. T["Player"] .. ": |r" .. T["N/A"]

      local function UpdateLabel(label, x, y, format, unavailable)
        if label.coordsInitialized and x == label.lastX and y == label.lastY then return end
        label.coordsInitialized = true
        label.lastX, label.lastY = x, y
        local text = x and string.format(format, x * 100, y * 100) or unavailable
        if text ~= label.lastText then
          label.lastText = text
          label:SetText(text)
        end
      end

      WorldMapButton.coords:SetScript("OnUpdate", function()
        -- Coordinates do not need a full render-frame refresh. 10 Hz keeps the
        -- display responsive while avoiding repeated map/cursor queries and
        -- string formatting on every frame while the world map is open.
        this.elapsed = (this.elapsed or 0) + arg1
        if this.elapsed < .1 then return end
        this.elapsed = 0

        local x, y
        if canMouseOver and API.IsMouseOver(WorldMapButton.zoomViewport or WorldMapButton) then
          x, y = API.GetWorldMapCursorPosition(WorldMapButton)
        end
        UpdateLabel(cursorLabel, x, y, cursorFormat, cursorNA)

        local px, py = GetPlayerMapPosition("player")
        if not px or not py or px <= 0 or py <= 0 then px, py = nil, nil end
        UpdateLabel(playerLabel, px, py, playerFormat, playerNA)
      end)
    end
  end)
end
