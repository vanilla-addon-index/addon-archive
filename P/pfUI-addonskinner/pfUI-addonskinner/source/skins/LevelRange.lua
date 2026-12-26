local function RegisterLevelRangeSkin(addon)
  pfUI.addonskinner:RegisterSkin(addon, function()
    if LevelRangeTooltip and pfUI.api and pfUI.api.CreateBackdrop and pfUI_config and pfUI_config.tooltip and pfUI_config.tooltip.alpha then
      pfUI.api.CreateBackdrop(LevelRangeTooltip, nil, nil, tonumber(pfUI_config.tooltip.alpha))
    end
    pfUI.addonskinner:UnregisterSkin(addon)
  end)
end

RegisterLevelRangeSkin("LevelRange")
RegisterLevelRangeSkin("LevelRange-Turtle")
RegisterLevelRangeSkin("LevelRange-Octo")
