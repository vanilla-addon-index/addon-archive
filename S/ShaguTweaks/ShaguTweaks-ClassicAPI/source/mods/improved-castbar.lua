local T = ShaguTweaks.T

local module = ShaguTweaks:register({
    title = T["Improved Castbar"],
    description = T["Adds a spell icon and remaining cast time to the cast bar."],
    expansions = { ["vanilla"] = true },
    category = T["Interface"],
    enabled = nil,
})

module.enable = function(self)
    local _G = ShaguTweaks.GetGlobalEnv()
    local API = ShaguTweaks.API

    local classicEvents = {
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_DELAYED",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_CHANNEL_UPDATE",
    }

    local castbar = CreateFrame("FRAME", "STImprovedCastbar", CastingBarFrame)
    castbar:Hide()

    castbar.texture = CreateFrame("Frame", nil, castbar)
    castbar.texture.icon = castbar.texture:CreateTexture(nil, "BACKGROUND")
    castbar.texture.icon:SetPoint("CENTER", 0, 0)
    ShaguTweaks.PlaceCastbarIcon(castbar.texture, castbar.texture.icon, CastingBarFrame, 28, 10)
    castbar.texture:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 12,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })

    local edge = ShaguTweaks.UIBorder
    if edge then
        castbar.texture:SetBackdropBorderColor(edge.r, edge.g, edge.b, edge.a or 1)
    end

    castbar.spellText = castbar:CreateFontString(nil, "OVERLAY", "GameFontWhite")
    ShaguTweaks.PlaceCastbarText(castbar.spellText, CastingBarFrame, 3)
    local font, size, opts = castbar.spellText:GetFont()
    castbar.spellText:SetFont(font, size, "THINOUTLINE")

    local tooltip = ShaguTweaks.UsesTooltipBorder()
    castbar.timerText = castbar:CreateFontString(nil, "OVERLAY", "GameFontWhite")
    castbar.timerText:SetPoint("LEFT", CastingBarFrame, "RIGHT", tooltip and 8 or 14, tooltip and 0 or 3)
    castbar.timerText:SetFont(font, size, "THINOUTLINE")

    CastingBarText:Hide()

    local function QueryPlayerCast()
        local cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill = API.GetCastInfo("player")
        if cast then
            return cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill, false
        end

        local channel
        channel, nameSubtext, text, texture, startTime, endTime, isTradeSkill = API.GetChannelInfo("player")
        if channel then
            return channel, nameSubtext, text, texture, startTime, endTime, isTradeSkill, true
        end
    end

    local timerFormat = "%.1f"..T["s"]
    local formatter = _G.C_StringUtil.CreateNumericRuleFormatter()
    formatter:AddBreakpoint({ threshold = 0, format = timerFormat })
    castbar.timerBinding = _G.C_DurationUtil.CreateDurationTextBinding()
    castbar.timerBinding:SetFontString(castbar.timerText)
    castbar.timerBinding:SetFormatter(formatter)
    castbar.timerBinding:SetExpiredText(string.format(timerFormat, 0))
    ShaguTweaks.HookScript(CastingBarFrame, "OnHide", function()
        castbar.timerBinding:Disable()
        castbar:Hide()
    end)
    local function RefreshCast()
        local cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill, isChannel = QueryPlayerCast()

        if not cast or not startTime or not endTime or endTime <= startTime then
            -- Preserve Blizzard's normal fade-out: keep our last icon/text
            -- attached until the native castbar has finished fading.
            castbar.startTime = nil
            castbar.endTime = nil
            castbar.timerBinding:Disable()
            if CastingBarFrame:GetAlpha() == 0 then
                castbar:Hide()
            end
            return
        end

        castbar.startTime = startTime / 1000
        castbar.endTime = endTime / 1000
        castbar.spellText:SetText(cast)

        if texture then
            castbar.texture.icon:SetTexture(texture)
            castbar.texture.icon:Show()
        else
            castbar.texture.icon:Hide()
        end

        castbar:Show()
        local duration
        duration, castbar.fallbackDuration = API.GetCastDuration("player", isChannel,
            castbar.startTime, castbar.endTime, castbar.fallbackDuration)
        castbar.timerBinding:SetDuration(duration)
        castbar.timerBinding:Enable()
    end

    ShaguTweaks.HookScript(CastingBarFrame, "OnShow", RefreshCast)

    local events = CreateFrame("Frame", nil, UIParent)
    events:RegisterEvent("PLAYER_ENTERING_WORLD")

    for index = 1, table.getn(classicEvents) do
        API.RegisterUnitEvent(events, classicEvents[index], "player")
    end

    events:SetScript("OnEvent", function()
        if event == "PLAYER_ENTERING_WORLD" then
            RefreshCast()
            return
        end

        if arg1 ~= "player" then return end
        RefreshCast()
    end)
end
