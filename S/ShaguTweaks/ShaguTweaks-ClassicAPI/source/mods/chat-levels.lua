local T = ShaguTweaks.T
local rgbhex = ShaguTweaks.rgbhex
local GetPlayerCache = ShaguTweaks.GetPlayerCache

local module = ShaguTweaks:register({
    title = T["Chat Levels"],
    description = T["Shows player levels in chat."],
    expansions = { ["vanilla"] = true },
    category = T["Chat & Social"],
    enabled = nil,
})

module.enable = function(self)
  local events = CreateFrame("Frame", nil, UIParent)
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:SetScript("OnEvent", function()
    if this.loaded then return end
    this.loaded = true

    local playerdb = GetPlayerCache()

    local function GetLevelSuffix(name, original, nextPosition)
      local data = playerdb and playerdb[name]
      local level = data and tonumber(data.level)
      if not level or level <= 0
        or string.find(string.sub(original, nextPosition, nextPosition + 16), "^ |c%x%x%x%x%x%x%x%x%d+|r") then
        return
      end
      return " " .. rgbhex(GetDifficultyColor(level)) .. level .. "|r"
    end

    ShaguTweaks.SetChatPlayerLinkLevel(GetLevelSuffix)
  end)
end
