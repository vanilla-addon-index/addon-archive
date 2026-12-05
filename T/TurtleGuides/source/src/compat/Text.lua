-- removes color, hyperlink, and texture markup from text
local TG = _G.TurtleGuides

function TG.stripCodes(s)
  if not s then
    return ""
  end
  s = string.gsub(s, "|cRXP_%w+_", "")
  s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", "")
  s = string.gsub(s, "|r", "")
  s = string.gsub(s, "|H.-|h(.-)|h", "%1")
  s = string.gsub(s, "|T.-|t", "")
  return s
end

function TG.cleanRxpColors(s)
  if not s then
    return ""
  end
  s = string.gsub(s, "|cRXP_FRIENDLY_", "|cff00ff00")
  s = string.gsub(s, "|cRXP_ENEMY_", "|cffff0000")
  s = string.gsub(s, "|cRXP_WARN_", "|cffffff00")
  s = string.gsub(s, "|cRXP_LOG_", "|cff00ccff")
  local ui = _G.TurtleGuides and _G.TurtleGuides.UI
  local itemHex = (ui and ui.Theme and ui.Theme.hex and ui.Theme.hex.item) or "ffffd100"
  s = string.gsub(s, "|cRXP_ITEM_", "|c" .. itemHex)
  s = string.gsub(s, "|cRXP_LOOT_", "|c" .. itemHex)
  s = string.gsub(s, "|cRXP_%w+_", "")
  s = string.gsub(s, "|T.-|t", "")
  return s
end
