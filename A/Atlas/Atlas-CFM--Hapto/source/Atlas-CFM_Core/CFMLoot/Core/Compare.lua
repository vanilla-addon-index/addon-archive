---
--- Compare.lua - native shift-to-compare for Atlas-CFM's own item tooltips
---
--- Atlas shows items in its own GameTooltips (AtlasCFMLootTooltip and
--- AtlasCFMLootTooltip2), fed with bare "item:ID:0:0:0" strings. Recent
--- ClassicAPI builds no longer compare those tooltips on their own, and
--- handing the bare string to pfUI's eqcompare hook does not produce a
--- comparison either. This module does what pfUI does for bag items, but
--- for Atlas's tooltips: it resolves a full item link and calls ClassicAPI's
--- ShoppingTooltip:SetHyperlinkCompareItem() directly.
---
--- Comparison shows while Shift is held, and toggles live when Shift is
--- pressed or released over an item (MODIFIER_STATE_CHANGED).
---
--- When the player picked a standalone provider (EquipCompare, EQCompare or
--- ShaguTweaks) through the "Use EquipCompare" option, that provider keeps
--- the job and this module stays out of the way.
---
--- @compatible World of Warcraft 1.12 (Lua 5.0) with ClassicAPI
---

AtlasCFM = AtlasCFM or {}
AtlasCFM.Compare = AtlasCFM.Compare or {}

local Compare = AtlasCFM.Compare
local attached = {}

-- Runs fn(self, a1..a4) after tooltip[method], keeping the original returns.
local function PostHook(tooltip, method, fn)
    if type(tooltip[method]) ~= "function" then return end
    if hooksecurefunc and pcall(hooksecurefunc, tooltip, method, fn) then
        return
    end
    local orig = tooltip[method]
    tooltip[method] = function(self, a1, a2, a3, a4)
        local r1, r2, r3 = orig(self, a1, a2, a3, a4)
        fn(self, a1, a2, a3, a4)
        return r1, r2, r3
    end
end

local function HookScriptCompat(frame, script, fn)
    if frame.HookScript then
        frame:HookScript(script, fn)
        return
    end
    local orig = frame:GetScript(script)
    frame:SetScript(script, function()
        if orig then orig() end
        fn()
    end)
end

local function ShiftDown()
    return IsShiftKeyDown() and true or false
end

--- True when a standalone comparison addon was chosen in Atlas's options and
--- should handle Atlas tooltips instead of this module.
local function ExternalProviderActive()
    if not AtlasCFMOptions or AtlasCFMOptions.LootEquipCompare ~= true then
        return false
    end
    local integ = AtlasCFM.Integrations
    if integ and integ.HasPfUIEquipCompare and integ.HasPfUIEquipCompare() then
        -- pfUI is the chosen provider; this module stands in for its hook.
        return false
    end
    return IsAddOnLoaded("EquipCompare") or IsAddOnLoaded("EQCompare") or
        (integ and integ.HasShaguTweaks and integ.HasShaguTweaks()) or false
end

--- Turns "item:ID[:...]" (or a full link) into a full colored item link,
--- which is what SetHyperlinkCompareItem expects.
local function ResolveItemLink(raw)
    if type(raw) ~= "string" then return nil end
    if string.find(raw, "|Hitem:", 1, true) then return raw end

    local _, _, itemString = string.find(raw, "^(item:[%-%d:]+)")
    if not itemString then return nil end
    local _, _, itemID = string.find(itemString, "^item:(%d+)")
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then return nil end

    -- Pad to the 1.12 four-field item string.
    local _, fields = string.gsub(itemString, ":", ":")
    while fields < 4 do
        itemString = itemString .. ":0"
        fields = fields + 1
    end

    local name, link2, quality = GetItemInfo(itemID)
    if type(link2) == "string" and string.find(link2, "|Hitem:", 1, true) then
        return link2
    end
    if not name then
        -- Not cached yet: the bare string is the best we can do.
        return itemString
    end

    local r, g, b = 1, 1, 1
    if quality and GetItemQualityColor then
        r, g, b = GetItemQualityColor(quality)
    end
    return string.format("|cff%02x%02x%02x|H%s|h[%s]|h|r",
        math.floor((r or 1) * 255 + 0.5), math.floor((g or 1) * 255 + 0.5),
        math.floor((b or 1) * 255 + 0.5), itemString, name)
end

local function HideCompare(tooltip)
    if tooltip and tooltip.atlascfmCompareShown then
        tooltip.atlascfmCompareShown = nil
        if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
        if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
    end
end

-- Mirrors pfUI's eqcompare ShowCompareItem placement.
local function ShowCompare(tooltip)
    local st1, st2 = ShoppingTooltip1, ShoppingTooltip2
    if not st1 or not st2 or not st1.SetHyperlinkCompareItem then return end
    if not tooltip:IsShown() then return end

    local link = ResolveItemLink(tooltip.atlascfmCompareLink)
    if not link then return end

    local backdrop = st1.GetBackdrop and st1:GetBackdrop()
    local GAP = 6 + ((type(backdrop) == "table" and backdrop.edgeSize) or 0)

    local item1 = st1:SetHyperlinkCompareItem(link, 1, 1, tooltip) and true
    local item2 = st2:SetHyperlinkCompareItem(link, 2, 1, tooltip) and true
    if not item1 then
        HideCompare(tooltip)
        st1:Hide()
        st2:Hide()
        return
    end

    local leftPos = tooltip:GetLeft() or 0
    local rightPos = tooltip:GetRight() or 0
    local side = (GetScreenWidth() - rightPos < leftPos) and "left" or "right"

    -- Slide the source tooltip when the comparison would leave the screen.
    if tooltip.GetAnchorType and tooltip.SetAnchorType then
        local anchorType = tooltip:GetAnchorType()
        if anchorType and anchorType ~= "ANCHOR_PRESERVE" and anchorType ~= "ANCHOR_NONE" then
            local totalWidth = st1:GetWidth() + (item2 and st2:GetWidth() or 0)
            if side == "left" and totalWidth > leftPos then
                tooltip:SetAnchorType(anchorType, totalWidth - leftPos, 0)
            elseif side == "right" and rightPos + totalWidth > GetScreenWidth() then
                tooltip:SetAnchorType(anchorType, -((rightPos + totalWidth) - GetScreenWidth()), 0)
            end
        end
    end

    st1:SetOwner(tooltip, "ANCHOR_NONE")
    st1:ClearAllPoints()
    if side == "left" then
        st1:SetPoint("TOPRIGHT", tooltip, "TOPLEFT", -GAP, -10)
    else
        st1:SetPoint("TOPLEFT", tooltip, "TOPRIGHT", GAP, -10)
    end
    st1:SetHyperlinkCompareItem(link, 1, 1, tooltip)
    st1:Show()

    if item2 then
        st2:SetOwner(st1, "ANCHOR_NONE")
        st2:ClearAllPoints()
        if side == "left" then
            st2:SetPoint("TOPRIGHT", st1, "TOPLEFT", -GAP, 0)
        else
            st2:SetPoint("TOPLEFT", st1, "TOPRIGHT", GAP, 0)
        end
        st2:SetHyperlinkCompareItem(link, 2, 1, tooltip)
        st2:Show()
    else
        st2:Hide()
    end

    tooltip.atlascfmCompareShown = true
end

local function Refresh(tooltip)
    if tooltip.atlascfmCompareLink and ShiftDown() and not ExternalProviderActive() then
        ShowCompare(tooltip)
    else
        HideCompare(tooltip)
    end
end

--- Adds shift-compare to one of Atlas's item tooltips. Idempotent.
--- @param tooltip table GameTooltip frame
function Compare.Attach(tooltip)
    if not tooltip or attached[tooltip] then return end
    attached[tooltip] = true

    -- New content starts with SetOwner/ClearLines; only SetHyperlink with an
    -- item string marks the tooltip as showing a comparable item.
    local function forget(self)
        HideCompare(self)
        self.atlascfmCompareLink = nil
    end
    PostHook(tooltip, "SetOwner", forget)
    PostHook(tooltip, "ClearLines", forget)
    PostHook(tooltip, "SetHyperlink", function(self, link)
        if type(link) == "string" and string.find(link, "item:", 1, true) then
            self.atlascfmCompareLink = link
        else
            self.atlascfmCompareLink = nil
        end
    end)

    -- Atlas finishes every item tooltip with :Show() after adding its extra
    -- lines, so the final size is known here.
    PostHook(tooltip, "Show", Refresh)

    HookScriptCompat(tooltip, "OnHide", function()
        forget(tooltip)
    end)
end

-- Shift pressed/released while hovering: toggle the comparison at once.
local modifierFrame = CreateFrame("Frame")
pcall(modifierFrame.RegisterEvent, modifierFrame, "MODIFIER_STATE_CHANGED")
modifierFrame:SetScript("OnEvent", function()
    if arg1 and arg1 ~= "LSHIFT" and arg1 ~= "RSHIFT" then return end
    for tooltip in pairs(attached) do
        if tooltip:IsShown() then
            Refresh(tooltip)
        end
    end
end)
