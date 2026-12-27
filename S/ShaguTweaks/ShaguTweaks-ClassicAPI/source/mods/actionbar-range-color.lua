local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local hooksecurefunc = ShaguTweaks.hooksecurefunc
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
    title = T["Range Color"],
    description = T["Choose how native and extra action buttons look when out of range."],
    expansions = { ["vanilla"] = true },
    category = T["Action Bar"],
    enabled = true,
    key = "rangeColorMode",
    labels = { T["Disabled"], T["Faded"], T["Red"], T["Dark Red"] },
    values = { "disabled", "faded", "red", "dark-red" },
    default = "disabled",
})

local mode
local function PaintRange(button, icon, outOfRange, r, g, b)
    local overlay = button.shaguRangeOverlay
    if outOfRange and mode == "red" then
        if not overlay then
            overlay = button:CreateTexture(nil, "ARTWORK")
            overlay:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
            overlay:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
            overlay:SetTexture(1, .06, .04, .53)
            button.shaguRangeOverlay = overlay
        end
        overlay:Show()
    elseif overlay then overlay:Hide() end

    if outOfRange then
        if mode == "faded" then r, g, b = r * .55, g * .55, b * .55
        elseif mode == "dark-red" then r, g, b = .85, .18, .18 end
    end
    icon:SetVertexColor(r, g, b, 1)
end

-- Modern APIs return booleans; legacy range APIs return 1/0/nil.
-- In Lua, numeric zero is truthy, so normalize both contracts explicitly.
local function NormalizeRange(value)
    if value == true or value == 1 then return 1 end
    if value == false or value == 0 then return 0 end
end

local function CanTargetSpell(id)
    local spells = _G.C_Spell
    if not spells then return true end
    if spells.IsSpellHelpful and spells.IsSpellHelpful(id)
        and UnitCanAssist and not UnitCanAssist("player", "target") then return false end
    if spells.IsSpellHarmful and spells.IsSpellHarmful(id)
        and UnitCanAttack and not UnitCanAttack("player", "target") then return false end
    return true
end

local function GetResolvedRange(kind, id)
    if kind == "spell" and id and API.spellrange and API.IsSpellInRange then
        if CanTargetSpell(id) then return NormalizeRange(API.IsSpellInRange(id, "target")) end
    elseif kind == "item" and id and API.itemrange and API.IsItemInRange then
        return NormalizeRange(API.IsItemInRange(id, "target"))
    end
end

local function EnableNativeRange()
    local actionbar = _G.C_ActionBar
    local states, byButton, bySlot, ranges = {}, {}, {}, {}
    local function GetTint(slot, usability)
        -- Keep invalid-faction spells neutral, as the old module did.
        local outOfRange = ranges[slot] == 0
        if outOfRange then
            local kind, id = API.GetActionInfo(slot)
            outOfRange = kind ~= "spell" or CanTargetSpell(id)
        end
        local usable, noMana
        if usability then
            usable, noMana = usability.usable, usability.noMana
        else
            usable, noMana = IsUsableAction(slot)
        end
        if NormalizeRange(usable) == 1 then return outOfRange, 1, 1, 1 end
        if NormalizeRange(noMana) == 1 then return outOfRange, .5, .5, 1 end
        return outOfRange, .4, .4, .4
    end
    local function Paint(state, outOfRange, r, g, b)
        local button, icon = state.button, state.icon
        if not icon then return end
        PaintRange(button, icon, outOfRange, r, g, b)
    end
    local function PaintSlot(slot, usability)
        local subscribers = bySlot[slot]
        if not subscribers or not next(subscribers) then return end
        local outOfRange, r, g, b = GetTint(slot, usability)
        for state in pairs(subscribers) do Paint(state, outOfRange, r, g, b) end
    end
    local function Sync(state)
        local slot = state.button:IsVisible() and ActionButton_GetPagedID(state.button) or nil
        if slot and (slot < 1 or slot > 120) then slot = nil end
        if slot ~= state.slot then
            local old = state.slot
            state.slot = slot
            if old then
                local subscribers = bySlot[old]
                subscribers[state] = nil
                if not next(subscribers) then
                    ranges[old] = nil
                    actionbar.EnableActionRangeCheck(old, false)
                end
            end
            if slot then
                local subscribers = bySlot[slot] or {}
                local first = not next(subscribers)
                bySlot[slot] = subscribers
                subscribers[state] = true
                if first then actionbar.EnableActionRangeCheck(slot, true) end
            end
        end
        if slot then Paint(state, GetTint(slot))
        elseif state.button.shaguRangeOverlay then state.button.shaguRangeOverlay:Hide() end
    end
    local function ButtonChanged()
        local state = byButton[this]
        if state then Sync(state) end
    end
    local function AllChanged()
        for _, state in ipairs(states) do Sync(state) end
    end
    local listener = CreateFrame("Frame")
    listener:RegisterEvent("ACTION_RANGE_CHECK_UPDATE")
    if _G.C_EventUtils.IsEventValid("ACTION_USABLE_CHANGED") then
        listener:RegisterEvent("ACTION_USABLE_CHANGED")
    end
    listener:RegisterEvent("PLAYER_ENTERING_WORLD")
    listener:RegisterEvent("PLAYER_TARGET_CHANGED")
    listener:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
    listener:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
    listener:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    listener:SetScript("OnEvent", function()
        if event == "ACTION_RANGE_CHECK_UPDATE" then
            local subscribers = bySlot[arg1]
            if subscribers and next(subscribers) then
                ranges[arg1] = NormalizeRange(arg3) == 1 and NormalizeRange(arg2) or nil
                PaintSlot(arg1)
            end
        elseif event == "ACTION_USABLE_CHANGED" then
            -- ClassicAPI reuses this payload. Read it synchronously.
            if type(arg1) ~= "table" then return end
            for _, change in ipairs(arg1) do PaintSlot(change.slot, change) end
        else
            -- Unchanged native results do not fire again: retain their cached state.
            AllChanged()
        end
    end)
    for _, prefix in ipairs({"ActionButton", "BonusActionButton", "MultiBarBottomLeftButton",
        "MultiBarBottomRightButton", "MultiBarLeftButton", "MultiBarRightButton"}) do
        for i = 1, 12 do
            local button = _G[prefix .. i]
            if button then
                local state = {button = button, icon = _G[prefix .. i .. "Icon"]}
                byButton[button] = state
                table.insert(states, state)
                ShaguTweaks.HookScript(button, "OnShow", ButtonChanged)
                ShaguTweaks.HookScript(button, "OnHide", ButtonChanged)
            end
        end
    end
    hooksecurefunc("ActionButton_Update", ButtonChanged)
    hooksecurefunc("ActionButton_UpdateUsable", ButtonChanged)
    AllChanged()
end

module.enable = function(self)
    mode = ShaguTweaks_config.rangeColorMode
    if mode ~= "faded" and mode ~= "red" and mode ~= "dark-red" then return end
    ShaguTweaks.GetExtraActionRange = GetResolvedRange
    ShaguTweaks.PaintExtraActionRange = PaintRange
    EnableNativeRange()
end
