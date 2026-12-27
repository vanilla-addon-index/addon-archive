local T = ShaguTweaks.T

local Auras = {}
ShaguTweaks.Auras = Auras

local testTypes = { "Magic", "Curse", "Disease", "Poison" }
local testDurations = { 10, 18, 45, 90, 300, 900, 1800, 3600, 7200 }
local testIcons = {
  "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Nature_Regeneration",
  "Interface\\Icons\\Spell_Shadow_ShadowWordPain", "Interface\\Icons\\Spell_Fire_FlameBolt",
  "Interface\\Icons\\Spell_Frost_FrostArmor02", "Interface\\Icons\\Spell_Nature_Slow",
  "Interface\\Icons\\Ability_Rogue_Rupture", "Interface\\Icons\\Spell_Holy_PowerWordShield",
}

Auras.CreateOptions = function(category, prefix)
  return { category = category, prefix = prefix, toggles = {}, sliders = {} }
end

Auras.AddOptions = function(options, toggles, sliders)
  for _, toggle in ipairs(toggles) do
    table.insert(options.toggles, toggle)
    ShaguTweaks:register({
      title = toggle.title,
      description = toggle.description,
      expansions = { ["vanilla"] = true },
      category = options.category,
      section = toggle.section,
      sortAfter = toggle.sortAfter,
      requires = { options.category },
      enabled = toggle.enabled,
      enable = function() end,
    })
  end
  for _, slider in ipairs(sliders) do
    table.insert(options.sliders, slider)
    slider.key = options.prefix .. "." .. slider.field
    slider.label = slider.title
    ShaguTweaks:register({
      title = slider.title,
      description = slider.description,
      expansions = { ["vanilla"] = true },
      category = options.category,
      section = slider.section,
      sortOrder = table.getn(options.sliders),
      slider = slider,
      config = { [slider.key] = slider.default },
    })
  end
end

Auras.ReadNumber = function(slider, value)
  value = tonumber(value)
  if not value or value ~= value or value < slider.min or value > slider.max then return end
  return math.floor(value + .5)
end

Auras.ReadOptions = function(options, settings, config)
  local changed
  local function Store(field, value)
    if settings[field] ~= value then
      settings[field] = value
      changed = true
    end
  end
  for _, toggle in ipairs(options.toggles) do Store(toggle.field, config[toggle.title] == 1) end
  for _, slider in ipairs(options.sliders) do
    Store(slider.field, Auras.ReadNumber(slider, config.overwrites and config.overwrites[slider.key]) or slider.default)
  end
  return changed
end

Auras.FormatTime = function(remaining)
  if remaining >= 3600 then return math.ceil(remaining / 3600) .. "h" end
  if remaining >= 60 then return math.ceil(remaining / 60) .. "m" end
  return tostring(math.ceil(remaining))
end

Auras.AddCaster = function(aura)
  local caster = aura.sourceUnit and UnitName(aura.sourceUnit)
  if not caster or caster == "" or caster == UNKNOWNOBJECT then
    caster = aura.sourceGUID and UnitNameFromGUID(aura.sourceGUID)
  end
  if caster and caster ~= "" and caster ~= UNKNOWNOBJECT then
    GameTooltip:AddLine(T["Caster"] .. ": " .. caster, 1, .82, 0)
  end
end

Auras.GetTestIcon = function(index)
  return testIcons[math.mod(index, table.getn(testIcons)) + 1]
end

Auras.GetTestAura = function(index, harmful, start)
  local duration = testDurations[math.mod(index * 2, table.getn(testDurations)) + 1]
  local expiration = start + duration * (math.floor((GetTime() - start) / duration) + 1)
  return T["Test aura"], Auras.GetTestIcon(index), math.mod(index, 4) == 0 and math.mod(index, 7) + 2 or 1,
    harmful and testTypes[math.mod(index, 5) + 1] or nil, duration, expiration
end

Auras.CreateSweeps = function(Anchor, FollowDrag)
  local frames, sweeps = {}, {}
  local dragging

  local function OnUpdate()
    FollowDrag()
    this:GetParent():GetLeft()
    this:GetLeft()
  end

  local function Create(button)
    local sweep = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    sweep:SetFrameLevel(button:GetFrameLevel() + 1)
    sweep:SetReverse(true)
    sweep:SetDrawEdge(true)
    sweep:SetDrawBling(false)
    sweep:SetHideCountdownNumbers(true)
    Anchor(sweep, button)
    if dragging then sweep:SetScript("OnUpdate", OnUpdate) end
    table.insert(frames, sweep)
    button.sweep = sweep
    return sweep
  end

  sweeps.SetDragging = function(enabled)
    dragging = enabled
    for _, sweep in ipairs(frames) do sweep:SetScript("OnUpdate", enabled and OnUpdate or nil) end
  end

  sweeps.Clear = function(button)
    if not button.sweepExpiration then return end
    button.sweepExpiration = nil
    button.sweep:Clear()
  end

  sweeps.Update = function(button, duration, now)
    local expiration = button.expiration
    if not duration or duration <= 0 or expiration <= now then
      sweeps.Clear(button)
      return
    end
    if button.sweepExpiration == expiration and button.sweepDuration == duration then return end
    local sweep = button.sweep or Create(button)
    button.sweepExpiration, button.sweepDuration = expiration, duration
    local start = math.min(now, expiration - duration)
    sweep:SetCooldown(start, expiration - start)
  end

  return sweeps
end
