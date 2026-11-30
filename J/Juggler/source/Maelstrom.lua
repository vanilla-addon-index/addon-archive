-- Play the original sprite sheets with 1.12 texture coordinates.
local M = {}
JugglerMaelstrom = M

local PATH = "Interface\\AddOns\\Juggler\\Textures\\MaelstromBolts"
local effect, texture, host
local enabled, stacks, previewStage, shownStage = true, 0, 0, 0
local whiteCore, startedAt = 3, 0
local tuning = {x=0, y=0, width=100, scale=100}
local size, gap, orientation

local function Report(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff59b6ff[Juggler]|r Maelstrom: " .. msg)
    end
end

local function UpdateTexture()
    local suffix = whiteCore > 0 and ("White" .. whiteCore) or ""
    texture:SetTexture(PATH .. shownStage .. suffix .. ".tga")
end

local function Animate()
    local elapsed = GetTime() - startedAt
    local cell = math.mod(math.floor(elapsed * 20), 24)
    local col, row = math.mod(cell, 4), math.floor(cell / 4)
    texture:SetTexCoord(col / 4, (col + 1) / 4, row / 8, (row + 1) / 8)
    local breath = (1 - math.cos(elapsed * math.pi / 0.28)) / 2
    texture:SetAlpha(shownStage == 4 and (0.23 + breath * 0.17) or (0.76 + breath * 0.24))
end

local function UpdateStage()
    if not effect then return end
    local stage = previewStage
    if stage == 0 then
        stage = stacks >= 5 and 5 or stacks == 4 and 4 or 0
    end
    if not enabled then stage = 0 end
    if stage == shownStage then return end
    shownStage = stage
    if stage == 0 then
        effect:Hide()
    else
        startedAt = GetTime()
        UpdateTexture()
        Animate()
        effect:Show()
    end
end

function M.Initialize(parent, on)
    host = parent
    enabled = on ~= false
    effect = CreateFrame("Frame", "JugglerMaelstromEffect", host)
    effect:SetFrameLevel(host:GetFrameLevel() + 12)
    effect:Hide()
    texture = effect:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints(effect)
    texture:SetBlendMode("ADD")
    effect:SetScript("OnUpdate", Animate)
    UpdateStage()
end

local function PlaceEffect()
    if not (effect and size) then return end
    local horizontal = orientation ~= "vertical"
    local span = size * 3 + gap * 2
    local scale = tuning.scale / 100
    local w = horizontal and math.max(96, span) or math.max(84, size * 1.35)
    local h = horizontal and math.max(28, size * 0.82) or math.max(38, size * 1.10)
    local top = horizontal and (size / 2) or (size * 1.5 + gap)
    effect:ClearAllPoints()
    effect:SetPoint("BOTTOM", host, "CENTER", tuning.x, top - 2 + tuning.y)
    effect:SetWidth(w * tuning.width / 100 * scale)
    effect:SetHeight(h * scale)
end

function M.UpdateLayout(orbSize, orbGap, direction)
    size, gap, orientation = orbSize, orbGap, direction
    PlaceEffect()
end

function M.SetTuning(x, y, width, scale)
    tuning.x = x
    tuning.y = y
    tuning.width = width
    tuning.scale = scale
    PlaceEffect()
end

function M.SetWhiteCore(level)
    whiteCore = level
    if shownStage > 0 then UpdateTexture() end
end

function M.SetEnabled(on)
    enabled = on ~= false
    UpdateStage()
end

function M.SetStacks(count)
    stacks = count
    UpdateStage()
end

function M.Test(stage)
    previewStage = stage
    UpdateStage()
    if not enabled and stage ~= 0 then
        Report("turn effects on with /jug maelstrom on to see the preview")
    elseif stage == 0 then
        Report("preview cleared")
    else
        Report(stage .. "-stack preview active. Use /jug maelstrom stop to clear.")
    end
end

function M.Status()
    Report("enabled=" .. tostring(enabled) .. ", aura stacks=" .. stacks ..
        ", preview stage=" .. previewStage)
end
