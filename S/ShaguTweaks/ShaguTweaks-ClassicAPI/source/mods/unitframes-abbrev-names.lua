-- Adapted from TokensWorth/ShaguTweaks-mods (MIT, original copyright GryllsAddons).

local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
  title = T["Unit Frame Abbreviated Names"],
  description = T["Abbreviates long target and target-of-target names."],
  expansions = { ["vanilla"] = true, ["tbc"] = nil },
  category = T["Unit Frames"],
  enabled = nil,
})

module.enable = function(self)
  local maxLength = 15
  local cache = {}

  -- Lua 5.0 strings are byte-oriented. Continuation bytes belong to
  -- the preceding character, both for the length limit and the initial.
  local function TooLong(name)
    if string.len(name) <= maxLength then return false end
    local _, continuations = string.gsub(name, "[\128-\191]", "")
    return string.len(name) - continuations > maxLength
  end

  local function AbbrevWord(word)
    local _, last = string.find(word, "^.[\128-\191]*")
    return string.sub(word, 1, last) .. ". "
  end

  local function GetShortName(unit)
    local name = UnitName(unit)
    if not name then
      cache[unit] = nil
      return
    end

    local cached = cache[unit]
    if cached and cached.raw == name then
      return cached.short
    end

    local short = name

    if TooLong(short) then
      short = string.gsub(short, "^(%S+) ", AbbrevWord)
    end

    if TooLong(short) then
      short = string.gsub(short, "(%S+) ", AbbrevWord)
    end

    cache[unit] = {
      raw = name,
      short = short,
    }

    return short
  end

  local function GetNameText(frame)
    if not frame then return end
    if frame.name then return frame.name end

    if frame.GetName then
      local frameName = frame:GetName()
      if frameName then
        return _G[frameName .. "Name"]
      end
    end
  end

  local function UpdateFrame(frame, unit)
    local text = GetNameText(frame)
    local name = GetShortName(unit)
    if not text or not name then return end

    -- Avoid forcing a FontString update when the displayed value is already
    -- correct. This matters most for the 250 ms target-of-target fallback.
    if not text.GetText or text:GetText() ~= name then
      text:SetText(name)
    end
  end

  local function UpdateTarget()
    UpdateFrame(TargetFrame, "target")
  end

  local function UpdateTargetTarget()
    if TargetofTargetFrame then
      UpdateFrame(TargetofTargetFrame, "targettarget")
    end
  end

  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("PLAYER_TARGET_CHANGED")

  API.RegisterUnitEvent(events, "UNIT_TARGET", "target")
  events:RegisterEvent("UNIT_NAME_UPDATE")

  events:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_TARGET_CHANGED" then
      UpdateTarget()
      UpdateTargetTarget()
    elseif event == "UNIT_TARGET" then
      if arg1 == "target" then UpdateTargetTarget() end
    elseif event == "UNIT_NAME_UPDATE" then
      if arg1 == "target" then
        UpdateTarget()
      elseif arg1 == "targettarget" then
        UpdateTargetTarget()
      end
    end
  end)

  UpdateTarget()
  UpdateTargetTarget()
end
