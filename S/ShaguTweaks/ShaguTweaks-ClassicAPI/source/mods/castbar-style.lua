local T = ShaguTweaks.T

ShaguTweaks:register({
  title = T["Castbar/Swing Timer Style"],
  description = T["Choose the border of your cast bar, Enemy Castbars, the Swing Timer and the Wand Timer. Classic is the default cast bar border, Tooltip is the thin border that tooltips have."],
  expansions = { ["vanilla"] = true },
  category = T["Interface"],
  sortAfter = T["Error Messages"],
  key = "castbarStyle",
  labels = { T["Classic"], T["Tooltip"] },
  values = { "classic", "tooltip" },
  default = "classic",
})

ShaguTweaks.UsesTooltipBorder = function()
  return ShaguTweaks_config and ShaguTweaks_config.castbarStyle == "tooltip" or false
end

ShaguTweaks.StyleCastbar = function(bar)
  if ShaguTweaks.UsesTooltipBorder() then
    bar.sparkY = 0
    bar.rim = CreateFrame("Frame", nil, bar)
    bar.rim:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
    bar.rim:SetPoint("TOPLEFT", bar, "TOPLEFT", -3, 3)
    bar.rim:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 3, -3)
    bar.rim:SetBackdrop({
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 8, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    return
  end

  local factor = bar:GetWidth() / 195
  bar.sparkY = 2 * factor
  bar.border = bar:CreateTexture(nil, "OVERLAY")
  bar.border:SetTexture("Interface\\CastingBar\\UI-CastingBar-Border")
  bar.border:SetWidth(256 * factor)
  bar.border:SetHeight(64 * factor)
  bar.border:SetPoint("TOP", bar, "TOP", 0, 28 * factor)
end

ShaguTweaks.CreateCastbarSpark = function(bar)
  local size = ShaguTweaks.UsesTooltipBorder() and bar:GetHeight() * 2 or bar:GetWidth() * 32 / 195
  local spark = bar:CreateTexture(nil, "OVERLAY")
  spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  spark:SetBlendMode("ADD")
  spark:SetWidth(size)
  spark:SetHeight(size)
  return spark
end

ShaguTweaks.PlaceCastbarText = function(text, bar, classicY)
  text:ClearAllPoints()
  text:SetPoint("CENTER", bar, "CENTER", 0, ShaguTweaks.UsesTooltipBorder() and 0 or classicY)
end

ShaguTweaks.PlaceCastbarIcon = function(icon, texture, bar, classicSize, classicGap)
  local tooltip = ShaguTweaks.UsesTooltipBorder()
  local size = tooltip and math.floor(bar:GetHeight() + 10.5) or classicSize
  icon:ClearAllPoints()
  icon:SetPoint("RIGHT", bar, "LEFT", tooltip and -2 or -classicGap, tooltip and 0 or 2)
  icon:SetWidth(size)
  icon:SetHeight(size)
  texture:SetWidth(size - 4)
  texture:SetHeight(size - 4)
end

ShaguTweaks.ThemeCastbar = function(bar, icon)
  local tint, edge = ShaguTweaks.UIBorderOverride or ShaguTweaks.UITint, ShaguTweaks.UIBorder
  if bar.border then
    if ShaguTweaks.UIBorderOverride and bar.border.SetDesaturated then bar.border:SetDesaturated(true) end
    bar.border:SetVertexColor(tint and tint.r or 1, tint and tint.g or 1,
      tint and tint.b or 1, tint and tint.a or 1)
  end
  local r, g, b, a = edge and edge.r or 1, edge and edge.g or 1, edge and edge.b or 1, edge and edge.a or 1
  if bar.rim then bar.rim:SetBackdropBorderColor(r, g, b, a) end
  if icon then icon:SetBackdropBorderColor(r, g, b, a) end
end
