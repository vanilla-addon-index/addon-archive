local T = ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Gryphons"],
  description = T["Choose the default action bar gryphons, the Dragonflight artwork, or hide them."],
  expansions = { ["vanilla"] = true, ["tbc"] = false },
  maintainer = "@shagu (GitHub)",
  category = T["Action Bar"],
  config = {
    ["dragonfly.gryphon"] = "retail",
  },
  enabled = true,
  key = "gryphonStyle",
  labels = { T["Default"], T["Dragonflight"], T["Hidden"] },
  values = { "default", "dragonflight", "hidden" },
  default = "default",
})

module.enable = function(self)
  local style = ShaguTweaks_config.gryphonStyle
  if style == "hidden" then
    MainMenuBarLeftEndCap:Hide()
    MainMenuBarRightEndCap:Hide()
    return
  end
  if style ~= "dragonflight" then return end

  local gryphon = CreateFrame("Frame", nil, MainMenuBarArtFrame)
  gryphon:SetFrameStrata("HIGH")
  gryphon:RegisterEvent("PLAYER_ENTERING_WORLD")
  gryphon:SetScript("OnEvent", function()
    local artwork = "df-gryphon-beta"
    if self.config["dragonfly.gryphon"] == "retail" then
      local faction = UnitFactionGroup("player")
      if faction == "Horde" then artwork = "df-wyvern"
      elseif faction == "Alliance" then artwork = "df-gryphon" end
    end
    local texture = "Interface\\AddOns\\ShaguTweaks\\img\\" .. artwork
    MainMenuBarLeftEndCap:SetTexture(texture)
    MainMenuBarRightEndCap:SetTexture(texture)

    -- move gryphons above action buttons
    MainMenuBarLeftEndCap:SetParent(this)
    MainMenuBarRightEndCap:SetParent(this)
  end)
end
