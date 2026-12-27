-- Shared mouseover actionbar helper.
-- Adapted from TokensWorth/ShaguTweaks-mods (MIT, original copyright GryllsAddons).

local _G = ShaguTweaks.GetGlobalEnv()

if not ShaguTweaks.CreateMouseoverActionBar then
  ShaguTweaks.CreateMouseoverActionBar = function(bar, visibilityFlag, first, last, toggleIndex)
    if not bar or not visibilityFlag then return end
    if bar.ShaguTweaksMouseoverController then return end

    local controller = CreateFrame("Frame", nil, UIParent)
    local hotspot = CreateFrame("Frame", nil, UIParent)

    controller.bar = bar
    controller.hotspot = hotspot
    controller.visibilityFlag = visibilityFlag
    controller.enabled = false
    controller.elapsed = 0
    controller.idle = 0

    bar.ShaguTweaksMouseoverController = controller

    -- One invisible reveal area replaces the original per-button overlays.
    if first and last then
      hotspot:SetPoint("TOPLEFT", first, "TOPLEFT")
      hotspot:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT")
    else
      hotspot:SetAllPoints(bar)
    end
    hotspot:SetFrameStrata("DIALOG")
    hotspot:EnableMouse(false)
    hotspot:Hide()
    local timers = _G.C_Timer
    local nativeHover = timers and type(timers.NewTimer) == "function"
      and type(hotspot.SetMouseClickEnabled) == "function"
      and type(hotspot.SetMouseMotionEnabled) == "function"
      and type(hotspot.SetPropagateMouseMotion) == "function"
    if nativeHover then
      -- Observe motion above the buttons and pass it on for their tooltips.
      hotspot.stActionBarMouseoverHotspot = true
      hotspot:SetMouseClickEnabled(false)
      hotspot:SetPropagateMouseMotion(true)
    end

    local function SetHotspotEnabled(enabled)
      if nativeHover then hotspot:SetMouseMotionEnabled(enabled)
      else hotspot:EnableMouse(enabled) end
    end

    local function ReadEnabled()
      local value = _G[visibilityFlag]
      if value == nil and toggleIndex and GetActionBarToggles then
        local _, _, right, right2 = GetActionBarToggles()
        if toggleIndex == 3 then value = right else value = right2 end
      end
      return value == true or value == 1 or value == "1"
    end

    local function CursorOverButtons()
      local api = ShaguTweaks.API
      if api and api.regionmouseover then return api.IsMouseOver(hotspot) end
      return MouseIsOver(hotspot)
    end

    local function HideForMouseover()
      controller.autoHidden = true
      bar:Hide()
    end

    local function StopWatching()
      if controller.hideTimer then
        controller.hideTimer:Cancel()
        controller.hideTimer = nil
      end
      controller:SetScript("OnUpdate", nil)
      controller.elapsed = 0
      controller.idle = 0
    end

    local function HideAfterDelay()
      controller.hideTimer = nil
      if not controller.enabled or not bar:IsShown() then return end
      -- The hotspot can retain its motion focus after a missed OnLeave.
      -- Read the cursor geometry before deciding whether the bar can hide.
      if CursorOverButtons() then
        controller.hideTimer = timers.NewTimer(2, HideAfterDelay)
      else
        HideForMouseover()
      end
    end

    local function ScheduleHide()
      StopWatching()
      if controller.enabled and bar:IsShown() then
        controller.hideTimer = timers.NewTimer(2, HideAfterDelay)
      end
    end

    local function StartWatching()
      if not controller.enabled or not bar:IsShown() then return end

      if nativeHover then
        ScheduleHide()
        return
      end
      SetHotspotEnabled(false)
      controller.elapsed = 0
      controller.idle = 0

      controller:SetScript("OnUpdate", function()
        this.elapsed = this.elapsed + (arg1 or 0)
        if this.elapsed < .10 then return end

        local step = this.elapsed
        this.elapsed = 0

        if not this.enabled then
          StopWatching()
          SetHotspotEnabled(false)
          hotspot:Hide()
          return
        end

        if not bar:IsShown() then
          StopWatching()
          hotspot:Show()
          SetHotspotEnabled(true)
          return
        end

        if CursorOverButtons() then
          this.idle = 0
          return
        end

        this.idle = this.idle + step
        if this.idle >= 2 then
          StopWatching()
          HideForMouseover()
        end
      end)
    end

    local function Sync()
      controller.enabled = ReadEnabled()

      if not controller.enabled then
        controller.autoHidden = nil
        StopWatching()
        SetHotspotEnabled(false)
        hotspot:Hide()
        return
      end

      hotspot:Show()
      if nativeHover then SetHotspotEnabled(true) end

      if bar:IsShown() and not controller.hideTimer and not controller:GetScript("OnUpdate") then
        StartWatching()
      elseif not bar:IsShown() then
        SetHotspotEnabled(true)
      end
    end

    hotspot:SetScript("OnEnter", function()
      if not controller.enabled then return end

      controller.autoHidden = nil
      if nativeHover then
        if bar:IsShown() then ScheduleHide() end
      else SetHotspotEnabled(false) end
      bar:Show()
      -- The bar's OnShow script starts the watcher. Avoid a second redundant
      -- StartWatching() call here.
    end)
    if nativeHover then hotspot:SetScript("OnLeave", ScheduleHide) end

    -- Keep existing scripts intact while observing native/UI-addon visibility
    -- changes. These wrappers are installed once per bar.
    local oldOnShow = bar:GetScript("OnShow")
    bar:SetScript("OnShow", function()
      if oldOnShow then oldOnShow() end
      if controller.enabled then
        -- Interface Options and layout updates can show a stock bar again.
        if controller.autoHidden and not CursorOverButtons() then bar:Hide()
        else
          controller.autoHidden = nil
          StartWatching()
        end
      end
    end)

    local oldOnHide = bar:GetScript("OnHide")
    bar:SetScript("OnHide", function()
      if oldOnHide then oldOnHide() end

      StopWatching()

      if controller.enabled then
        hotspot:Show()
        SetHotspotEnabled(true)
      else
        SetHotspotEnabled(false)
        hotspot:Hide()
      end
    end)

    controller:RegisterEvent("PLAYER_ENTERING_WORLD")
    controller:RegisterEvent("CVAR_UPDATE")
    controller:SetScript("OnEvent", Sync)
    if _G.MultiActionBar_Update then ShaguTweaks.hooksecurefunc("MultiActionBar_Update", Sync) end

    Sync()
  end
end
