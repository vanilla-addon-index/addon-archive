PTUnitFrame = {}
PTUtil.SetEnvironment(PTUnitFrame)
PTUnitFrame.__index = PTUnitFrame
local _G = getfenv(0)
local PT = Puppeteer
local util = PTUtil
local colorize = util.Colorize
local GetColorPrefix = util.GetColorPrefix
local format = string.format
local floor = math.floor
local ceil = math.ceil
local compost = PTPool

PTUnitFrame.owningGroup = nil

PTUnitFrame.unit = nil
PTUnitFrame.isCustomUnit = false
PTUnitFrame.guidUnit = nil -- Used for custom units

PTUnitFrame.rootContainer = nil -- Contains the main container and the overlay
PTUnitFrame.overlayContainer = nil -- Contains elements that should not be affected by opacity
PTUnitFrame.container = nil -- Most elements are contained in this
PTUnitFrame.nameText = nil
PTUnitFrame.healthBar = nil
PTUnitFrame.incomingHealthBar = nil
PTUnitFrame.incomingDirectHealthBar = nil
PTUnitFrame.healthText = nil
PTUnitFrame.missingHealthText = nil
PTUnitFrame.incomingHealText = nil
PTUnitFrame.powerBar = nil
PTUnitFrame.powerText = nil
PTUnitFrame.roleIcon = nil
PTUnitFrame.button = nil
PTUnitFrame.auraPanel = nil
PTUnitFrame.scrollingDamageFrame = nil -- Unimplemented
PTUnitFrame.scrollingHealFrame = nil -- Unimplemented
PTUnitFrame.auraIconPool = {} -- array: {"frame", "icon", "stackText"}
PTUnitFrame.auraButtonPool = {}
PTUnitFrame.auraButtons = {}
PTUnitFrame.auraIcons = {} -- array: {"frame", "icon", "stackText", "button"}

PTUnitFrame.targetOutline = nil

PTUnitFrame.targeted = false

PTUnitFrame.flashTexture = nil -- {"frame", "texture"}
PTUnitFrame.flashTime = 0
PTUnitFrame.lastHealthPercent = 0

PTUnitFrame.incomingHealing = 0
PTUnitFrame.incomingDirectHealing = 0

PTUnitFrame.hovered = false
PTUnitFrame.pressed = false

PTUnitFrame.distanceText = nil
PTUnitFrame.lineOfSightIcon = nil -- map: {"frame", "icon"}

PTUnitFrame.inRange = true
PTUnitFrame.distance = 0
PTUnitFrame.inSight = true

PTUnitFrame.fakeStats = {} -- Used for displaying a fake party/raid

function PTUnitFrame:New(unit, isCustomUnit)
    local _, _, num = string.find(unit, "(%d+)$")
    local obj = setmetatable({unit = unit, isCustomUnit = isCustomUnit, auraIconPool = {}, auraButtonPool = {},
        auraButtons = {}, auraIcons = {}, fakeStats = PTUnitFrame.GenerateFakeStats(),
        unitNumber = num and tonumber(num) or false}, self)
    return obj
end

local fakeNames = {"Leeroyjenkins", "Realsigred", "Appledog", "Exdraclespy", "Dieghostt", "Olascoli", "Yaijin",
    "Geroya", "Artemyz", "Nomeon", "Orinnberry", "Hoppetosse", "Deathell", "Jackbob", "Luscita", "Healpiggies",
    "Pamara", "Merauder", "Onetwofree", "Biggly", "Drexx", "Grassguzzler", "Thebackup", "Steaktank", "Fshoo",
    "Bovinebill", "Rawtee", "Aylin", "Sneeziesnorf", "Dreak", "Jordin", "Evilkillers", "Xathas", "Linkado",
    "Smiteknight", "Rollnmbqs", "Viniss", "Rinnegon", "Elfdefense", "Foxtau", "Tombdeath", "Myhawk", "Numnumcat",
    "Laudead", "Esatto", "Boffin", "Tikomo", "Huddletree", "Butterboy", "Bolgrand", "Ginius", "Exulthiuss",
    "Xplol", "Wheeliebear", "Pimenton", "Meditating", "Qyroth", "Lazhar", "Rookon", "Eiris", "Padren",
    "Erazergus", "Scarlatina", "Holdrim", "Soulbane", "Debilitated", "Doorooid", "Palefire", "Tellarna",
    "Breathofwing", "Chillaf", "Hulena", "Hyperiann", "Bluebeam", "Daevana", "Adriena", "Aeywynn", "Bluaa",
    "Chadd", "Leutry", "Mouzer", "Qiner"}
function PTUnitFrame.GenerateFakeStats()

    local name = fakeNames[math.random(table.getn(fakeNames))]

    local class = util.GetRandomClass()

    local currentHealth
    local maxHealth = math.random(100, 5000)
    if math.random(10) > 3 then
        currentHealth = math.random(1, maxHealth)
    elseif math.random(8) == 1 then
        currentHealth = 0
    else
        currentHealth = maxHealth
    end

    local maxPower = math.random(100, 5000)
    if util.ClassPowerTypes[class] ~= "mana" then
        maxPower = 100
    end
    local currentPower = math.random(1, maxPower)

    local debuffType
    local trackedDebuffCount = table.getn(PuppeteerSettings.TrackedDebuffTypes)
    if trackedDebuffCount > 0 then
        if math.random(1, 10) == 1 then
            debuffType = PuppeteerSettings.TrackedDebuffTypes[math.random(trackedDebuffCount)]
        end
    end

    local raidMark
    if math.random(10) == 1 then
        raidMark = math.random(8)
    end

    local online = not (math.random(12) == 1)

    local fakeStats = {
        name = name,
        class = class,
        currentHealth = currentHealth,
        maxHealth = maxHealth,
        currentPower = currentPower,
        maxPower = maxPower,
        debuffType = debuffType,
        raidMark = raidMark,
        online = online}
    return fakeStats
end

function PTUnitFrame:GetUnit()
    return self.unit
end

function PTUnitFrame:GetResolvedUnit()
    return not self.isCustomUnit and self.unit or self.guidUnit
end

function PTUnitFrame:GetRootContainer()
    return self.rootContainer
end

function PTUnitFrame:GetContainer()
    return self.container
end

function PTUnitFrame:Show(skipRefresh)
    self.container:Show()
    self.rootContainer:Show()
    if not skipRefresh then self:UpdateAll() end
end

function PTUnitFrame:Hide()
    if not self:IsFake() then
        Puppeteer.CancelUnitRender(self)
        self.container:Hide()
        self.rootContainer:Hide()
    end
end

function PTUnitFrame:IsShown()
    return self.rootContainer:IsShown()
end

-- Whether the frame and its group are shown (ignoring UIParent, so a UI hidden with Alt+Z still counts).
-- Event updates skip inactive frames: showing the frame or its group runs UpdateAll, which catches up.
function PTUnitFrame:IsActive()
    if not self.rootContainer:IsShown() then
        return false
    end
    local group = self.owningGroup
    return group == nil or (group.container:IsShown() and true or false)
end

function PTUnitFrame:SetOwningGroup(group)
    self.owningGroup = group
    self:Initialize()
    self:GetRootContainer():SetParent(group:GetContainer())
end

function PTUnitFrame:RegisterClicks()
    local buttons = PTOptions.CastWhen == "Mouse Up" and util.GetUpButtons() or util.GetDownButtons()
    self.button:RegisterForClicks(unpack(buttons))
    for _, button in ipairs(self.auraButtons) do
        button:RegisterForClicks(unpack(buttons))
    end
end

function PTUnitFrame:UpdateAll()
    Puppeteer.CancelUnitRender(self)
    self.updatingAll = true
    self:UpdateIncomingHealing()
    self:UpdateAuras()
    self:UpdateHealth()
    self:UpdatePower()
    self:UpdateRange()
    self:UpdateSight()
    self:EvaluateTarget()
    self:UpdateOutline()
    self:UpdateRaidMark()
    self:UpdatePVP()
    self.updatingAll = nil
end

function PTUnitFrame:GetShowDistanceThreshold()
    local threshold = self:GetProfile().ShowDistanceThreshold
    return self:IsEnemy() and threshold.Hostile or threshold.Friendly
end

function PTUnitFrame:GetOutOfRangeThreshold()
    local threshold = self:GetProfile().OutOfRangeThreshold
    return self:IsEnemy() and threshold.Hostile or threshold.Friendly
end

function PTUnitFrame:UpdateRange()
    local wasInRange = self.inRange
    self.distance = self:GetCache():GetDistance()
    self.inRange = math.ceil(self.distance) < self:GetOutOfRangeThreshold()
    if wasInRange ~= self.inRange then
        self:UpdateOpacity()
    end

    self:UpdateRangeText()
end

function PTUnitFrame:UpdateSight()
    self.inSight = self:GetCache():IsInSight()
    local frame = self.lineOfSightIcon.frame
    if frame:IsShown() ~= self.inSight then
        local dist = math.ceil(self.distance)
        if not self.inSight and (dist < 80 or UnitIsUnit(self.unit, "target")) then
            frame:Show()
        else
            frame:Hide()
        end
    end
end

local CanClientGetPreciseDistance = util.CanClientGetPreciseDistance -- Read on use: ClassicAPI may provide it once options load
local RANGE_PREFIX_FAR = GetColorPrefix(0.75, 0.75, 0.75)
local RANGE_PREFIX_OUT = GetColorPrefix(1, 0.3, 0.3)
local RANGE_PREFIX_NEAR = GetColorPrefix(1, 0.6, 0)
function PTUnitFrame:UpdateRangeText()
    local dist = ceil(self.distance)
    local preciseDistance = CanClientGetPreciseDistance()
    local prefix
    if dist >= (preciseDistance and self:GetShowDistanceThreshold() or 28) and dist < 9999 then
        if dist > 80 then
            prefix = RANGE_PREFIX_FAR
        elseif dist >= self:GetOutOfRangeThreshold() then
            prefix = RANGE_PREFIX_OUT
        else
            prefix = RANGE_PREFIX_NEAR
        end
    end
    -- Skip rebuilding the text if what's displayed wouldn't change
    if self.lastRangeDist and prefix == self.lastRangePrefix and (not prefix or dist == self.lastRangeDist) then
        return
    end
    self.lastRangePrefix = prefix
    self.lastRangeDist = dist

    local text = ""
    if prefix then
        if preciseDistance then
            text = format("%s%.14g yd|r", prefix, dist)
        elseif dist < 28 then
            text = format("%s<%.14g yd|r", prefix, dist)
        else
            text = prefix.."28+ yd|r"
        end
    end
    self.distanceText:SetText(text)
end

function PTUnitFrame:UpdateOpacity()
    local profile = self:GetProfile()

    local alpha = 1
    if not self.inRange then
        alpha = alpha * (profile.OutOfRangeOpacity / 100)
    end
    if profile.AlertPercent < math.ceil((self:GetCurrentHealth() / self:GetMaxHealth()) * 100) and
            table.getn(self:GetAfflictedDebuffTypes()) == 0 then
        alpha = alpha * (profile.NotAlertedOpacity / 100)
    end
    self.container:SetAlpha(alpha)
end

-- Evaluate if the unit of this frame is the target and update the target outline if the state has changed
function PTUnitFrame:EvaluateTarget()
    if self.unit == "target" then -- "target" frames should not show a border since it's obvious they're the target
        return
    end
    local wasTargeted = self.targeted
    self.targeted = UnitIsUnit(self.unit, "target")
    if self.targeted ~= wasTargeted then
        self:UpdateOutline()
    end
end

function PTUnitFrame:UpdateOutline()
    local aggro = self:HasAggro()
    local targeted = self.targeted

    local r, g, b
    if aggro and targeted then
        r, g, b  = 1, 0.6, 0.5
    elseif aggro then
        r, g, b = 1, 0, 0
    elseif targeted then
        r, g, b = 1, 1, 0.85
    end

    self:SetOutlineColor(r, g, b)
end

function PTUnitFrame:SetOutlineColor(r, g, b)
    if r then
        self.targetOutline:Show()
        self.targetOutline:SetBackdropBorderColor(r, g, b, 0.75)
    else
        self.targetOutline:Hide()
    end
end

function PTUnitFrame:UpdateRaidMark()
    local unit = self:GetResolvedUnit()
    local fake = self:IsFake()
    if not unit and not fake then
        self.raidMarkIcon.frame:Hide()
        return
    end

    if unit == "target" and not UnitExists("target") then
        self.raidMarkIcon.frame:Hide()
        return
    end

    local markIndex
    if fake then
        markIndex = self.fakeStats.raidMark
    else
        markIndex = GetRaidTargetIndex(unit)
    end
    if not markIndex then
        self.raidMarkIcon.frame:Hide()
        return
    end
    SetRaidTargetIconTexture(self.raidMarkIcon.icon, markIndex)
    self.raidMarkIcon.frame:Show()
end

function PTUnitFrame:UpdatePVP()
    if UnitIsPVP(self.unit) and (not util.IsReallyInInstance() or not UnitIsVisible(self.unit)) then
        local faction = UnitFactionGroup(self.unit)
        if faction == "Alliance" then
            self.pvpIcon.icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Alliance")
        elseif faction == "Horde" then
            self.pvpIcon.icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Horde")
        else
            self.pvpIcon.icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-FFA")
        end
        self.pvpIcon.frame:Show()
    else
        self.pvpIcon.frame:Hide()
    end
end

function PTUnitFrame:Flash()
    local FLASH_TIME = 0.15
    local START_OPACITY = self:GetProfile().FlashOpacity / 100

    self.flashTime = FLASH_TIME
    local frame = self.flashTexture.frame
    frame:Show()
    frame:SetAlpha(START_OPACITY)

    frame.flashTime = FLASH_TIME
    frame.startOpacity = START_OPACITY

    if not frame:GetScript("OnUpdate") then
        frame:SetScript("OnUpdate", PTUnitFrame.Flash_OnUpdate)
    end
end

function PTUnitFrame.Flash_OnUpdate()
    local frame = this
    local self = frame.unitFrame
    local FLASH_TIME = frame.flashTime
    local START_OPACITY = frame.startOpacity
    self.flashTime = self.flashTime - arg1
    frame:SetAlpha(START_OPACITY - (((FLASH_TIME - self.flashTime) / FLASH_TIME) * START_OPACITY))

    if self.flashTime <= 0 then
        frame:Hide()
        frame:SetScript("OnUpdate", nil)
    end
end

-- If direct healing is nil, it will be assumed that all the incoming healing is direct healing
function PTUnitFrame:SetIncomingHealing(incomingHealing, incomingDirectHealing)
    incomingHealing = incomingHealing or 0
    incomingDirectHealing = incomingDirectHealing or incomingHealing
    if self.incomingHealing == incomingHealing and self.incomingDirectHealing == incomingDirectHealing then
        return
    end
    self.incomingHealing = incomingHealing
    self.incomingDirectHealing = incomingDirectHealing
    if not self.updatingAll then Puppeteer.QueueUnitRender(self, "health") end
end

function PTUnitFrame:UpdateIncomingHealing()
    if not PTOptions.UseHealPredictions then
        self:SetIncomingHealing(0)
        return
    end
    if PTHealPredict then
        local _, guid = UnitExists(self:GetUnit())
        self:SetIncomingHealing(PTHealPredict.GetIncomingHealing(guid))
    else
        local name = UnitName(self:GetUnit())
        self:SetIncomingHealing(Puppeteer.HealComm:getHeal(name))
    end
end

function PTUnitFrame:GetCurrentHealth()
    if self:IsFake() then
        if not self.fakeStats.online then
            return 0
        end
        return self.fakeStats.currentHealth
    end
    return UnitHealth(self.unit)
end

function PTUnitFrame:GetMaxHealth()
    if self:IsFake() then
        return self.fakeStats.maxHealth
    end
    return UnitHealthMax(self.unit)
end

function PTUnitFrame:GetCurrentPower()
    if self:IsFake() then
        return self.fakeStats.currentPower
    end
    return UnitMana(self.unit)
end

function PTUnitFrame:GetMaxPower()
    if self:IsFake() then
        return self.fakeStats.maxPower
    end
    return UnitManaMax(self.unit)
end

function PTUnitFrame:ShouldShowMissingHealth()
    local profile = self:GetProfile()
    local currentHealth = self:GetCurrentHealth()
    if currentHealth == 0 then
        return false
    end
    local missingHealth = self:GetMaxHealth() - currentHealth
    return (missingHealth > 0 or profile.AlwaysShowMissingHealth) and profile.MissingHealthDisplay ~= "Hidden"
                and (profile.ShowEnemyMissingHealth or not self:IsEnemy())
                and not UnitIsGhost(self.unit) and (UnitIsConnected(self.unit) or self:IsFake())
end

-- Used for custom colors in profiles.
-- Valid Colors:
-- "Class" - Uses the unit's class color
-- "Default" - Does not color the text
-- Array RGB - Colors the text as the RGB values
-- Returns the color code prefix for a profile text color, or nil if the text isn't colored
function PTUnitFrame:GetTextColorPrefix(color)
    if color == "Class" then
        local r, g, b = util.GetClassColor(self:GetColorClass())
        return GetColorPrefix(r, g, b)
    elseif type(color) == "table" then
        return GetColorPrefix(color[1], color[2], color[3])
    end
end

function PTUnitFrame:ColorizeText(inputText, color)
    if color == "Class" then
        local r, g, b = util.GetClassColor(self:GetColorClass())
        return colorize(inputText, r, g, b)
    elseif type(color) == "table" then
        return colorize(inputText, color)
    end
    return inputText
end

function PTUnitFrame:ApplyNumberColor(text, choice)
    if choice == "White" then
        text:SetTextColor(1, 1, 1)
    else
        text:SetTextColor(GameFontNormal:GetTextColor())
    end
end

local HOVER_PREFIX = GetColorPrefix(1, 1, 1)
local MISSING_HEALTH_FORMATS = {Plain = "-%.14g", Colored = "%s-%.14g|r",
    Inline = "%s (-%.14g)", InlineColored = "%s%s (-%.14g)|r"}
local MISSING_PERCENT_FORMATS = {Plain = "-%.14g%%", Colored = "%s-%.14g%%|r",
    Inline = "%s (-%.14g%%)", InlineColored = "%s%s (-%.14g%%)|r"}

function PTUnitFrame:UpdateResurrectionIcon(incoming)
    local icon = self.resurrectionIcon
    if incoming then
        if not icon:IsShown() then icon:Show() end
    elseif icon:IsShown() then
        icon:Hide()
    end
end

function PTUnitFrame:UpdateHealth()
    local fake = self:IsFake()
    if not UnitExists(self.unit) and not fake then
        self:UpdateResurrectionIcon(false)
        if self.isCustomUnit or self.unit == "target" then
            self.healthText:SetText(colorize(self.unit ~= "target" and "Too Far" or "", 0.7, 0.7, 0.7))
            self.missingHealthText:SetText("")
            self:SetHealthBarValue(0)
            self.powerBar:SetValue(0)
            self:UpdateOpacity()
            self:AdjustHealthPosition()
        end
        if self.unit == "target" then
            self.nameText:SetText("")
        end
        return
    end
    local profile = self:GetProfile()
    local unit = self.unit

    local fakeOnline = self.fakeStats.online
    self:ApplyNumberColor(self.healthText, profile.HealthNumbersColor)

    local currentHealth = self:GetCurrentHealth()
    local maxHealth = self:GetMaxHealth()

    local unitName = self:GetName()

    self:UpdateOpacity() -- May be changed further down

    if not UnitIsConnected(unit) and (not fake or not fakeOnline) then
        self:UpdateResurrectionIcon(false)
        self.nameText:SetText(self:ColorizeText(unitName, profile.NameText.Color))
        self.healthText:SetText(colorize("Offline", 0.7, 0.7, 0.7))
        self.missingHealthText:SetText("")
        self:SetHealthBarValue(0)
        self.powerBar:SetValue(0)
        self:UpdateOpacity()
        self:AdjustHealthPosition()
        return
    end

    local enemy = self:IsEnemy()

    -- Set Name and its colors
    local nameText
    if self:IsPlayer() or fake then
        local r, g, b
        if profile.ShowDebuffColorsOn == "Name" and not enemy then
            r, g, b = self:GetDebuffColor()
        end
        if r then
            nameText = colorize(unitName, r, g, b)
        else
            nameText = self:ColorizeText(unitName, profile.NameText.Color)
        end
    else -- Unit is not a player
        if enemy then
            nameText = colorize(unitName, 1, 0.3, 0.3)
        else -- Unit is not an enemy
            local r, g, b
            if profile.ShowDebuffColorsOn == "Name" then
                r, g, b = self:GetDebuffColor()
            end
            if r then
                nameText = colorize(unitName, r, g, b)
            else
                nameText = unitName
            end
        end
    end
    self.nameText:SetText(nameText)

    local healthText = self.healthText
    local missingHealthText = self.missingHealthText

    -- Set Health Status and reuse the resurrection check for the icon.
    local showResurrection
    if currentHealth <= 0 then -- Unit Dead
        local cache = self:GetCache()
        -- Check for Feign Death so the healer doesn't get alarmed
        local feign = cache:HasBuffIDOrName(5384, "Feign Death")
        showResurrection = not fake and not feign and not enemy and cache:IsBeingResurrected()

        healthText:SetText(feign and "Feign" or (showResurrection and "" or colorize("DEAD", 1, 0.3, 0.3)))
        missingHealthText:SetText("")
        self:SetHealthBarValue(0)
        self.powerBar:SetValue(0)
        if self.lastHealthPercent > 0 and not self:IsEnemy() then
            if not feign then
                self:Flash()
            end
            self.lastHealthPercent = 0
        end
    elseif UnitIsGhost(unit) then
        showResurrection = not fake and not enemy and self:GetCache():IsBeingResurrected()
        healthText:SetText(showResurrection and "" or colorize("Ghost", 1, 0.3, 0.3))
        missingHealthText:SetText("")
        self:SetHealthBarValue(0)
        self.powerBar:SetValue(0)
    else -- Unit Not Dead
        -- Each displayed string is built by a single format call, so no intermediate strings are created.
        -- A debuff color takes priority over the white hover highlight, as it did when the colors were nested.
        local prefix
        if profile.ShowDebuffColorsOn == "Health" then
            local r, g, b = self:GetDebuffColor()
            if r then
                prefix = GetColorPrefix(r, g, b)
            end
        end
        if not prefix and self.hovered then
            prefix = HOVER_PREFIX
        end

        local text = ""
        local missingText = ""
        local healthDisplay = profile.HealthDisplay
        if healthDisplay == "Health/Max Health" then
            if prefix then
                text = format("%s%.14g/%.14g|r", prefix, currentHealth, maxHealth)
            else
                text = format("%.14g/%.14g", currentHealth, maxHealth)
            end
        elseif healthDisplay == "Health" then
            if prefix then
                text = format("%s%.14g|r", prefix, currentHealth)
            else
                text = currentHealth
            end
        elseif healthDisplay == "% Health" then
            local percent = floor((currentHealth / maxHealth) * 100)
            if prefix then
                text = format("%s%.14g%%|r", prefix, percent)
            else
                text = format("%.14g%%", percent)
            end
        elseif prefix then
            text = prefix.."|r"
        end

        if self:ShouldShowMissingHealth() then
            local missingHealthDisplay = profile.MissingHealthDisplay
            local missingValue
            local formats
            if missingHealthDisplay == "-Health" then
                missingValue = floor(maxHealth - currentHealth)
                formats = MISSING_HEALTH_FORMATS
            elseif missingHealthDisplay == "-% Health" then
                missingValue = ceil((floor(maxHealth - currentHealth) / maxHealth) * 100)
                formats = MISSING_PERCENT_FORMATS
            end

            if missingValue then
                local missingPrefix = self:GetTextColorPrefix(profile.HealthTexts.Missing.Color)
                if profile.MissingHealthInline then
                    if text ~= "" then
                        if missingPrefix then
                            text = format(formats.InlineColored, text, missingPrefix, missingValue)
                        else
                            text = format(formats.Inline, text, missingValue)
                        end
                    end
                elseif missingPrefix then
                    missingText = format(formats.Colored, missingPrefix, missingValue)
                else
                    missingText = format(formats.Plain, missingValue)
                end
            end
        end

        healthText:SetText(text)
        missingHealthText:SetText(missingText)

        self:SetHealthBarValue(currentHealth / maxHealth)

        local healthPercent = (currentHealth / maxHealth) * 100
        if healthPercent < self.lastHealthPercent - profile.FlashThreshold and not self:IsEnemy() then
            self:Flash()
        end
        self.lastHealthPercent = healthPercent

        if self:GetCache():HasBuffIDOrName(27827, "Spirit of Redemption") then
            healthText:SetText(colorize("Spirit", 1, 0.3, 0.3))
        end
    end

    self:UpdateResurrectionIcon(showResurrection)
    self:UpdateOpacity()
    self:AdjustHealthPosition()
end

local greenToRedColors = {{1, 0, 0}, {1, 0.3, 0}, {1, 1, 0}, {0.6, 0.92, 0}, {0, 0.8, 0}}
function PTUnitFrame:SetHealthBarValue(value)
    local unit = self.unit
    local healthBar = self.healthBar
    local incomingHealthBar = self.incomingHealthBar
    local incomingDirectHealthBar = self.incomingDirectHealthBar
    local incomingHealText = self.incomingHealText
    local incomingHealing = self.incomingHealing
    local incomingDirectHealing = self.incomingDirectHealing
    local profile = self:GetProfile()
    local enemy = self:IsEnemy()

    healthBar:SetValue(value)

    local healthIncMaxRatio = 0
    local healthIncDirectMaxRatio = 0

    if incomingHealing > 0 then
        healthIncMaxRatio = value + (incomingHealing / self:GetMaxHealth())
        healthIncDirectMaxRatio = value + (incomingDirectHealing / self:GetMaxHealth())
        incomingHealthBar:SetValue(healthIncMaxRatio)
        incomingDirectHealthBar:SetValue(healthIncDirectMaxRatio)
        if profile.IncomingHealDisplay == "Overheal" then
            if healthIncMaxRatio > 1 then
                incomingHealText:SetText(format("+%.14g", ceil(self:GetCurrentHealth() + incomingHealing - self:GetMaxHealth())))
                local rgb = incomingDirectHealing > 0 and profile.IncomingHealText.Color or
                    profile.IncomingHealText.IndirectColor
                incomingHealText:SetTextColor(rgb[1], rgb[2], rgb[3])
            else
                incomingHealText:SetText("")
            end
        elseif profile.IncomingHealDisplay == "Heal" then
            incomingHealText:SetText(format("+%.14g", ceil(incomingHealing)))
            local rgb = incomingDirectHealing > 0 and profile.IncomingHealText.Color or
                    profile.IncomingHealText.IndirectColor
            incomingHealText:SetTextColor(rgb[1], rgb[2], rgb[3])
        else
            incomingHealText:SetText("")
        end
    else -- No incoming healing
        incomingHealthBar:SetValue(0)
        incomingDirectHealthBar:SetValue(0)
        incomingHealText:SetText("")
    end
    incomingHealthBar:SetAlpha(0.35)
    incomingDirectHealthBar:SetAlpha(0.4)

    local r, g, b

    if profile.ShowDebuffColorsOn == "Health Bar" then
        r, g, b = self:GetDebuffColor()
    end

    if UnitIsCharmed(unit) and enemy then
        r, g, b = 0.25, 0.25, 0.25
    end

    if r == nil then -- If there's no debuff color, proceed to normal colors
        local hbc = enemy and profile.EnemyHealthBarColor or profile.HealthBarColor
        if hbc == "Class" then
            local class = self:GetColorClass()
            if class == nil then
                class = self.fakeStats.class
            end
            r, g, b = util.GetClassColor(class, false, profile.HealthBarStyle == "Blizzard Modern")
        elseif hbc == "Green" then
            r, g, b = 0, 0.8, 0
        elseif hbc == "Green To Red" then
            r, g, b = util.InterpolateColorsNoTable(greenToRedColors, value)
        end

        if healthIncMaxRatio > 1 then
            local brightenFactor = math.min(((healthIncMaxRatio - 1) / 4) + 1, 1.25)
            r = math.min(r * brightenFactor, 1)
            g = math.min(g * brightenFactor, 1)
            b = math.min(b * brightenFactor, 1)
        end
    end
    healthBar:SetStatusBarColor(r, g, b)
    incomingHealthBar:SetStatusBarColor(0, 0.8, 0)
    incomingDirectHealthBar:SetStatusBarColor(0, 0.8, 0)

    local feign = self:GetCache():HasBuffIDOrName(5384, "Feign Death")
    local bg = healthBar.background
    if value == 0 and not feign then
        bg:SetTexture(0.5, 0.5, 0.5, 0.5)
    elseif value < 0.3 and not enemy and not feign then
        bg:SetTexture(1, 0.4, 0.4, 0.25)
    else
        bg:SetTexture(0.5, 0.5, 0.5, 0.25)
    end
end

-- Returns the r, g, b of the current dispellable debuff color, or nil if none
function PTUnitFrame:GetDebuffColor()
    local enemy = self:IsEnemy()
    if not enemy then -- Do not display debuff colors for enemies
        for _, trackedDebuffType in ipairs(PuppeteerSettings.TrackedDebuffTypes) do
            if self:GetTrackedDebuffTypes()[trackedDebuffType] then
                local debuffTypeColor = PuppeteerSettings.DebuffTypeColors[trackedDebuffType]
                return debuffTypeColor[1], debuffTypeColor[2], debuffTypeColor[3]
            end
        end
    end

    local fake = self:IsFake()
    if fake and self.fakeStats.debuffType then
        local debuffTypeColor = PuppeteerSettings.DebuffTypeColors[self.fakeStats.debuffType]
        return debuffTypeColor[1], debuffTypeColor[2], debuffTypeColor[3]
    end
end

function PTUnitFrame:UpdatePower()
    local profile = self:GetProfile()
    self:ApplyNumberColor(self.powerText, profile.PowerNumbersColor)
    local unit = self.unit
    local powerBar = self.powerBar
    local fake = self:IsFake()
    local class = fake and self.fakeStats.class or util.GetClass(unit)
    local currentPower = self:GetCurrentPower()
    local maxPower = self:GetMaxPower()

    if not UnitExists(self.unit) and not fake then
        powerBar:SetValue(0)
        powerBar.modernBackground:Hide()
        self.powerText:SetText("")
        return
    end

    local powerType = fake and util.ClassPowerTypes[class or "WARRIOR"] or util.GetPowerType(unit)
    local powerColor = util.PowerColors[powerType] or util.PowerColors.mana
    local modernTexture = profile.PowerBarStyle == "Blizzard Modern" and PT.GetModernPowerTexture(powerType, class)
    local texture = modernTexture or PT.BarStyles[profile.PowerBarStyle]
    if powerBar.currentPowerTexture ~= texture then
        powerBar:SetStatusBarTexture(texture)
        powerBar.currentPowerTexture = texture
    end

    powerBar:SetValue(maxPower > 0 and currentPower / maxPower or 0)
    if modernTexture then
        powerBar:SetStatusBarColor(1, 1, 1, 1)
        powerBar.modernBackground:Show()
    else
        powerBar:SetStatusBarColor(powerColor[1], powerColor[2], powerColor[3])
        powerBar.modernBackground:Hide()
    end
    local text = ""
    if profile.PowerDisplay == "Power" then
        text = currentPower
    elseif profile.PowerDisplay == "Power/Max Power" then
        text = format("%.14g/%.14g", currentPower, maxPower)
    elseif profile.PowerDisplay == "% Power" then
        if maxPower == 0 then
            maxPower = 1
        end
        text = format("%.14g%%", floor((currentPower / maxPower) * 100))
    end
    self.powerText:SetText(text)
end

AuraTooltip = CreateFrame("GameTooltip", "PTAuraTooltip", UIParent, "GameTooltipTemplate")

local AURA_DURATION_TEXT_FLASH_THRESHOLD = 5
local AURA_DURATION_TEXT_LOW_THRESHOLD = 30
-- A map of all seconds below the flash threshold to an array of colors to interpolate
local durationTextFlashColorsRange
do -- Built for every client, since ClassicAPI can enable timers after this file loads
    local flashColorsReset = {{1, 1, 0.75}, {1, 0.7, 0.55}, {1, 0.6, 0.6}}
    local flashColors = {{1, 1, 0.25}, {1, 0.6, 0.35}, {1, 0.4, 0.4}}

    local textFlashColors = {}
    for i = 0, AURA_DURATION_TEXT_FLASH_THRESHOLD + 1 do
        textFlashColors[i] = {}
        textFlashColors[i][1] = util.InterpolateColors(flashColors,
            (AURA_DURATION_TEXT_FLASH_THRESHOLD - i) / AURA_DURATION_TEXT_FLASH_THRESHOLD)
        textFlashColors[i][2] = util.InterpolateColors(flashColorsReset,
        (AURA_DURATION_TEXT_FLASH_THRESHOLD - i) / AURA_DURATION_TEXT_FLASH_THRESHOLD)
    end
    durationTextFlashColorsRange = {}
    for seconds, colors in pairs(textFlashColors) do
        durationTextFlashColorsRange[seconds] = {colors[2], colors[1]}
    end
end
-- Whole-second strings for the duration text, so a ticking timer doesn't convert a number every second
local secondsTexts = {}
for i = 0, 60 do
    secondsTexts[i] = tostring(i)
end

-- Aura timers drawn by ClassicAPI's native Cooldown frames. The sweep animates in the client; only the
-- duration text is updated here, by one shared driver instead of a script on every icon.
local nativeCooldownsUsable -- nil until the first try
local function CreateNativeCooldown(parent)
    if nativeCooldownsUsable == false or not util.IsClassicAPIActive("Cooldown") then
        return nil
    end
    local ok, cooldown = pcall(CreateFrame, "Cooldown", nil, parent, "CooldownFrameTemplate")
    if not ok or not cooldown or not cooldown.SetCooldown or not cooldown.SetDrawBling
            or not cooldown.SetHideCountdownNumbers or not cooldown.SetReverse then
        nativeCooldownsUsable = false
        if ok and cooldown then
            cooldown:Hide()
        end
        return nil
    end
    nativeCooldownsUsable = true
    cooldown.native = true
    cooldown:SetReverse(true) -- Aura icons darken as time runs out.
    cooldown:SetDrawBling(false) -- No flash each time an aura runs out
    cooldown:SetHideCountdownNumbers(true) -- Puppeteer draws its own text
    return cooldown
end

local activeAuraTimers = {} -- Key: aura component with a native cooldown | Value: true
local auraTimerDriver = CreateFrame("Frame", "PTAuraTimerDriver")

local function UpdateNativeTimerText(component, now)
    local duration = component.duration
    local durationText = component.durationText
    local secondsPrecise = duration.timerEnd - now
    if secondsPrecise <= 0 then
        durationText:SetSeconds(nil)
        activeAuraTimers[component] = nil
        return
    end
    local seconds = floor(secondsPrecise)
    if seconds <= (duration.displayAt or AURA_DURATION_TEXT_FLASH_THRESHOLD) then
        local changed = durationText.seconds ~= seconds
        if changed then
            durationText:SetSeconds(seconds)
        end
        if seconds <= AURA_DURATION_TEXT_FLASH_THRESHOLD then
            durationText:SetTextColor(
                util.InterpolateColorsNoTable(durationTextFlashColorsRange[seconds], secondsPrecise - seconds))
        elseif changed then
            if seconds <= AURA_DURATION_TEXT_LOW_THRESHOLD then
                durationText:SetTextColor(1, 1, 0.25)
            else
                durationText:SetTextColor(1, 1, 1)
            end
        end
    elseif durationText.seconds ~= nil then
        durationText:SetSeconds(nil)
    end
end

local function AuraTimerDriver_OnUpdate()
    local now = GetTime()
    for component in pairs(activeAuraTimers) do
        -- Hidden groups do not rebuild icons on aura events. Expire their timers
        -- too, so an old hidden entry cannot keep this driver alive forever.
        if component.duration.timerEnd <= now or component.frame:IsVisible() then
            UpdateNativeTimerText(component, now)
        end
    end
    if next(activeAuraTimers) == nil then
        auraTimerDriver:SetScript("OnUpdate", nil)
    end
end

local function StartNativeTimer(component)
    activeAuraTimers[component] = true
    if not auraTimerDriver:GetScript("OnUpdate") then
        auraTimerDriver:SetScript("OnUpdate", AuraTimerDriver_OnUpdate)
    end
    UpdateNativeTimerText(component, GetTime())
end

-- Hides an aura icon's timer sweep and text
local function ClearAuraTimer(component)
    activeAuraTimers[component] = nil
    component.durationText:SetSeconds(nil)
    CooldownFrame_SetTimer(component.duration, 0, 0, 0)
    component.hasTimer = nil
    component.timerStart = nil
    component.timerDuration = nil
end

-- "Nm" duration strings, cached so they aren't rebuilt every time a timer ticks
local minutesTexts = {}
function GetMinutesText(minutes)
    local text = minutesTexts[minutes]
    if not text then
        text = minutes.."m"
        minutesTexts[minutes] = text
    end
    return text
end

function PTUnitFrame:AllocateAura()
    local frame = CreateFrame("Frame", nil, self.auraPanel)
    frame.unitFrame = self

    local icon = frame:CreateTexture(nil, "ARTWORK")
    local border = frame:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
    border:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
    border:SetPoint("TOPLEFT", icon, "TOPLEFT", -0.5, 0.5)
    border:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0.5, -0.5)
    local stackText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    stackText:SetTextColor(1, 1, 1)

    -- Duration display, only used when SuperWoW or ClassicAPI provides aura times
    if util.HasAuraTimers() then
        local duration = CreateNativeCooldown(frame) or CreateFrame("Model", nil, frame, "CooldownFrameTemplate")
        duration.noCooldownCount = true
        duration:SetAlpha(0.8)
        local durationOverlayFrame = CreateFrame("Frame", nil, frame)
        durationOverlayFrame:SetFrameLevel(durationOverlayFrame:GetFrameLevel() + 1)
        local durationText = durationOverlayFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        durationText:SetPoint("BOTTOMLEFT", durationOverlayFrame, "BOTTOMLEFT", 0, 0)
        durationText.SetSeconds = function(self, seconds)
            self.seconds = seconds
            if seconds == nil then
                self:SetText("")
                return
            end
            self:SetText(seconds <= 60 and secondsTexts[seconds] or GetMinutesText(ceil(seconds / 60)))
            local fontSize = ceil(frame:GetHeight() * (seconds < 540 and (seconds < 10 and 0.6 or 0.45) or 0.35))
            if fontSize ~= self.fontSize then
                self.fontSize = fontSize
                self:SetFont("Fonts\\FRIZQT__.TTF", fontSize, "OUTLINE")
            end
        end
        duration.UpdateText = function()
            local seconds = duration.seconds
            local secondsPrecise = duration.secondsPrecise
            durationText:SetSeconds(seconds)
            if seconds <= AURA_DURATION_TEXT_FLASH_THRESHOLD then
                durationText:SetTextColor(
                    util.InterpolateColorsNoTable(durationTextFlashColorsRange[seconds],
                    secondsPrecise - seconds))
            elseif seconds <= AURA_DURATION_TEXT_LOW_THRESHOLD then
                durationText:SetTextColor(1, 1, 0.25)
            else
                durationText:SetTextColor(1, 1, 1)
            end
            duration:SetScript("OnUpdate", nil)
        end
        if duration.native then
            return {["frame"] = frame, ["icon"] = icon, ["border"] = border, ["stackText"] = stackText,
                ["overlay"] = durationOverlayFrame, ["durationText"] = durationText, ["duration"] = duration}
        end
        local SetSequenceTime = duration.SetSequenceTime
        local GetTime = GetTime
        duration:SetScript("OnUpdateModel", function()
            if duration.stopping == 0 then
                duration:SetAlpha(0.8)
                local time = GetTime()
                local progress = (time - duration.start) / duration.duration
                if progress < 1.0 then
                    SetSequenceTime(duration, 0, 1000 - (progress * 1000))
                    local secondsPrecise = duration.start - time + duration.duration
                    local seconds = math.floor(secondsPrecise)
                    if seconds <= (duration.displayAt or AURA_DURATION_TEXT_FLASH_THRESHOLD) then
                        if durationText.seconds ~= seconds or seconds <= AURA_DURATION_TEXT_FLASH_THRESHOLD then
                            -- You don't want to know why it's gotta be done like this..
                            -- (If you're insane and you do, it's because otherwise the text will disappear for one frame otherwise)
                            duration.seconds = seconds
                            duration.secondsPrecise = secondsPrecise
                            duration:SetScript("OnUpdate", duration.UpdateText)
                        end
                    elseif durationText.seconds ~= nil then
                        durationText:SetSeconds(nil)
                    end
                    return
                end
                durationText:SetSeconds(nil)
                SetSequenceTime(duration, 0, 0)
            end
        end)
        return {["frame"] = frame, ["icon"] = icon, ["border"] = border, ["stackText"] = stackText, ["overlay"] = durationOverlayFrame,
            ["durationText"] = durationText, ["duration"] = duration}
    end
    return {["frame"] = frame, ["icon"] = icon, ["border"] = border, ["stackText"] = stackText}
end

-- Get an icon from the available pool. Automatically inserts into the used pool.
function PTUnitFrame:GetUnusedAura()
    local aura
    if table.getn(self.auraIconPool) > 0 then
        aura = table.remove(self.auraIconPool, table.getn(self.auraIconPool))
    else
        aura = self:AllocateAura()
    end
    aura.frame:SetAlpha(aura.frame:GetParent():GetAlpha())
    aura.button = self:GetUnusedAuraButton()
    aura.button.AuraOwner = aura
    aura.button:Show()
    table.insert(self.auraIcons, aura)
    return aura
end

function PTUnitFrame:GetUnusedAuraButton()
    local button
    if table.getn(self.auraButtonPool) > 0 then
        button = table.remove(self.auraButtonPool, table.getn(self.auraButtonPool))
    else
        button = CreateFrame("Button", nil, self.button)
        button:RegisterForClicks(unpack(PTOptions.CastWhen == "Mouse Up" and util.GetUpButtons() or util.GetDownButtons()))
        button.unitFrame = self
        button:SetScript("OnClick", PTUnitFrame.AuraButton_OnClick)
        button:SetScript("OnMouseDown", PTUnitFrame.AuraButton_OnMouseDown)
        button:SetScript("OnMouseUp", PTUnitFrame.AuraButton_OnMouseUp)
        button:SetScript("OnEnter", PTUnitFrame.AuraButton_OnEnter)
        button:SetScript("OnLeave", PTUnitFrame.AuraButton_OnLeave)
        table.insert(self.auraButtons, button)
    end
    return button
end

function PTUnitFrame.AuraButton_OnClick()
    local ufButton = this.unitFrame.button
    if MouseIsOver(ufButton) then
        ufButton:GetScript("OnClick")()
    end
end

function PTUnitFrame.AuraButton_OnMouseDown()
    local ufButton = this.unitFrame.button
    if MouseIsOver(ufButton) then
        this:ClearAllPoints()
        this:SetAllPoints(ufButton)
        this.IsHeld = true
        ufButton:GetScript("OnMouseDown")()
    end
end

function PTUnitFrame.AuraButton_OnMouseUp()
    this:ClearAllPoints()
    this.IsHeld = nil
    if this.AuraOwner then
        this:SetAllPoints(this.AuraOwner.frame)
    else
        local this = this
        PTUtil.RunLater(function()
            this:Hide()

            table.insert(this.unitFrame.auraButtonPool, this)
        end)
    end
    this.unitFrame.button:GetScript("OnMouseUp")()
end

function PTUnitFrame.AuraButton_OnEnter()
    local ufButton = this.unitFrame.button
    if this.AuraOwner then
        this.unitFrame:ApplyAuraTooltip(this.AuraOwner.frame)
    end
    if MouseIsOver(ufButton) then
        ufButton:GetScript("OnEnter")()
    end
end

function PTUnitFrame.AuraButton_OnLeave()
    AuraTooltip:Hide()
    this.unitFrame.button:GetScript("OnLeave")()
end

function PTUnitFrame:ReleaseAuras()
    if table.getn(self.auraIcons) == 0 then
        return
    end
    -- Release all icons back to the icon pool
    for _, aura in ipairs(self.auraIcons) do
        local frame = aura.frame
        frame:Hide()
        frame:ClearAllPoints()

        local icon = aura.icon
        icon:ClearAllPoints()

        local stackText = aura.stackText
        stackText:ClearAllPoints()
        stackText:SetText("")

        local button = aura.button
        aura.button = nil
        button.AuraOwner = nil
        if not button.IsHeld then -- Don't release button if the user is currently holding it
            button:ClearAllPoints()
            button:Hide()
            table.insert(self.auraButtonPool, button)
        end

        if aura.duration then
            ClearAuraTimer(aura)
        end

        table.insert(self.auraIconPool, aura)
    end
    self.auraIcons = compost:Erase(self.auraIcons)
end

do
    local trackedBuffs = PuppeteerSettings.TrackedBuffs
    function PTUnitFrame.BuffSorter(a, b)
        return trackedBuffs[a.name] < trackedBuffs[b.name]
    end
end

do
    local trackedDebuffs = PuppeteerSettings.TrackedDebuffs
    function PTUnitFrame.DebuffSorter(a, b)
        return trackedDebuffs[a.name] < trackedDebuffs[b.name]
    end
end
local enemyDebuffSorter = function(a, b)
    if a.time and not b.time then
        return true
    end
    if not a.time and b.time then
        return false
    end
    if not a.time and not b.time then
        return a.name > b.name
    end
    -- ClassicAPI times have no owner when the cast wasn't seen
    local aMine = a.time.owner ~= nil and UnitIsUnit(a.time.owner, "player")
    local bMine = b.time.owner ~= nil and UnitIsUnit(b.time.owner, "player")
    if aMine and not bMine then
        return true
    end
    if not aMine and bMine then
        return false
    end
    return (a.time.startTime + a.time.duration) < (b.time.startTime + b.time.duration)
end
function PTUnitFrame:UpdateAuras()
    Puppeteer.StartTiming("UFUpdateAuras")
    local profile = self:GetProfile()
    local unit = self.unit
    local enemy = self:IsEnemy()

    self:ReleaseAuras()

    if profile.AuraTracker.Height < 1 then
        return
    end

    local cache = self:GetCache()

    if cache.HasImportantDebuff then
        if not self.highlightBorder then
            self.highlightBorder = PTGuiLib.Get("puppeteer_highlight_border")
            self.highlightBorder:AttachToUnitFrame(self)
        end
    else
        if self.highlightBorder then
            self.highlightBorder:Dispose()
            self.highlightBorder = nil
        end
    end

    local trackedBuffs = PuppeteerSettings.TrackedBuffs

    local buffs = compost:GetTable() -- Buffs that are tracked because of matching name
    for name, array in pairs(cache.BuffsMap) do
        if trackedBuffs[name] or enemy then
            util.AppendArrayElements(buffs, array)
        end
    end

    if not enemy then
        table.sort(buffs, self.BuffSorter)
    end


    local trackedDebuffs = PuppeteerSettings.TrackedDebuffs
    local trackedDebuffTypes = PuppeteerSettings.TrackedDebuffTypesSet

    local debuffs = compost:GetTable() -- Debuffs that are tracked because of matching name, later combined with typed debuffs
    local typedDebuffs = compost:GetTable() -- Debuffs that are tracked because it's a tracked type (like "Magic" or "Disease")
    for name, array in pairs(cache.DebuffsMap) do
        if trackedDebuffs[name] or enemy then
            util.AppendArrayElements(debuffs, array)
        else
            -- Check if debuff is a tracked type
            for _, debuff in ipairs(array) do
                if trackedDebuffTypes[debuff.type] then
                    table.insert(typedDebuffs, debuff)
                end
            end
        end
    end

    if not enemy then
        table.sort(debuffs, self.DebuffSorter)
        util.AppendArrayElements(debuffs, typedDebuffs)
    elseif util.HasAuraTimers() then
        table.sort(debuffs, enemyDebuffSorter)
    end

    local auraTrackerProps = profile.AuraTracker
    local width = auraTrackerProps.Width == "Anchor" and auraTrackerProps:GetAnchorComponent(self):GetWidth() or auraTrackerProps.Width
    local auraSize = auraTrackerProps.Height
    local origSize = auraSize
    local spacing = profile.TrackedAurasSpacing
    local origSpacing = spacing
    local auraCount = table.getn(buffs) + table.getn(debuffs)

    -- If there's not enough space, shrink until all auras fit
    while ((auraSize * auraCount) + (spacing * (auraCount - 1)) > width) and auraSize >= 1 do
        auraSize = auraSize - 1
        spacing = (auraSize / origSize) * origSpacing
    end

    local xOffset = 0
    local yOffset = profile.TrackedAurasAlignment == "TOP" and 0 or origSize - auraSize
    for _, buff in ipairs(buffs) do
        local aura = self:GetUnusedAura()
        self:CreateAura(aura, buff, xOffset, -yOffset, "Buff", auraSize)
        xOffset = xOffset + auraSize + spacing
    end
    xOffset = 0
    for _, debuff in ipairs(debuffs) do
        local aura = self:GetUnusedAura()
        self:CreateAura(aura, debuff, xOffset, -yOffset, "Debuff", auraSize)
        xOffset = xOffset - auraSize - spacing
    end
    compost:Reclaim(buffs)
    compost:Reclaim(debuffs)
    compost:Reclaim(typedDebuffs)
    Puppeteer.EndTiming("UFUpdateAuras")
end

-- The client can already add a localized timer to its aura tooltip. Ignore
-- the digits when comparing so rounding differences still count as one timer.
local function AuraTooltipHasTime(tooltip)
    local tooltipName = tooltip:GetName()
    local secondLabel = string.gsub(string.format(SPELL_TIME_REMAINING_SEC, 1), "%d+", "")
    local secondsLabel = string.gsub(string.format(SPELL_TIME_REMAINING_SEC_P1, 2), "%d+", "")
    local minutesLabel = string.gsub(string.format(SPELL_TIME_REMAINING_MIN_P1, 2), "%d+", "")
    for i = 2, tooltip:NumLines() do
        local fontString = _G[tooltipName.."TextLeft"..i]
        local text = fontString and fontString:GetText()
        if text then
            local label = string.gsub(text, "%d+", "")
            if label == secondLabel or label == secondsLabel or label == minutesLabel then
                return true
            end
        end
    end
    return false
end

function PTUnitFrame:ApplyAuraTooltip(auraFrame)
    local index = auraFrame.auraIndex
    local type = auraFrame.auraType
    local auraData = auraFrame.auraData

    local tooltip = AuraTooltip
    local cache = self:GetCache()
    tooltip:SetOwner(auraFrame, "ANCHOR_BOTTOMLEFT")
    local unit = self:GetResolvedUnit()
    if auraData then
        if auraData.filter and tooltip.SetUnitAura then
            -- ClassicAPI auras are indexed in C_UnitAuras order, read from the cache's unit
            tooltip:SetUnitAura(cache.Unit or unit, index, auraData.filter)
        elseif type == "Buff" then
            tooltip:SetUnitBuff(unit, index)
        else
            tooltip:SetUnitDebuff(unit, index)
        end
        local auraTime = auraData.time
        if auraTime then
            local seconds = math.floor(auraTime.startTime - GetTime() + auraTime.duration)
            local time
            local format
            if seconds < 60 then
                time = seconds
                if time == 1 then
                    format = SPELL_TIME_REMAINING_SEC
                else
                    format = SPELL_TIME_REMAINING_SEC_P1
                end
            else
                time = math.ceil(seconds / 60)
                format = SPELL_TIME_REMAINING_MIN_P1
            end
            local timeText = string.format(format, time)
            local caster = auraTime.ownerName and seconds > -10 and "Caster: "..auraTime.ownerName
            if AuraTooltipHasTime(tooltip) then
                if caster then tooltip:AddLine(caster) end
            elseif caster then
                tooltip:AddDoubleLine(timeText, caster)
            else
                tooltip:AddLine(timeText)
            end
        end
        tooltip:Show()
    else
        Puppeteer.print(colorize("Hovered over phantom aura!", 1, 0.3, 0.3))
        Puppeteer.print("Unit: "..self:GetUnit())
        Puppeteer.print("Aura: "..index.." ("..type..")")
        local lastIndex = 0
        for i = 1, 33 do
            local aura = (type == "Buff" and cache.Buffs or cache.Debuffs)[i]
            if not aura then
                lastIndex = i - 1
                break
            end
        end
        Puppeteer.print("Final index: "..lastIndex)
    end
end

local debuffTypeBorderColors = {
    ["Magic"] = {0.2, 0.6, 1.0},
    ["Curse"] = {0.6, 0.0, 1.0},
    ["Disease"] = {0.6, 0.4, 0},
    ["Poison"] = {0.0, 0.6, 0},
    ["Other"] = {1, 0, 0}
}
local selfBorderedBuffs = util.ToSet({
    "Renew",
    "Greater Heal",
    "Rejuvenation",
    "Regrowth",
    "Blessing of Sacrifice", "Hand of Sacrifice"
})
function PTUnitFrame:CreateAura(component, aura, xOffset, yOffset, type, size)
    local frame = component.frame
    frame:SetWidth(size)
    frame:SetHeight(size)
    frame:SetPoint(type == "Buff" and "TOPLEFT" or "TOPRIGHT", xOffset, yOffset)
    frame:Show()
    frame.unitFrame = self
    frame.aura = component
    frame.auraData = aura
    frame.auraIndex = aura.index
    frame.auraType = type
    -- Layout is established only for new/rebuilt icons.
    component.xOffset = xOffset
    component.yOffset = yOffset
    component.auraKind = type
    component.size = size

    local icon = component.icon
    icon:SetAllPoints(frame)
    icon:SetTexture(aura.texture)

    local button = component.button
    button:SetAllPoints(frame)

    local durationUI = component.duration
    if durationUI then
        local overlay = component.overlay
        overlay:SetAllPoints()

        durationUI:SetAllPoints()
        if not durationUI.native then
            durationUI:SetScale(size * 0.0275)
        end
    end

    component.stackText:SetPoint("CENTER", frame, "CENTER", 0, 0)
    self:RefreshAuraContent(component, aura, true)
end

-- No icon sizing, anchoring or texture work on refresh-only aura changes.
function PTUnitFrame:RefreshAuraContent(component, aura, force)
    local stacks = aura.stacks
    local size = component.size
    local type = component.auraKind
    local durationUI = component.duration
    local stackText = component.stackText
    if force or component.stacks ~= stacks then
        if stacks > 1 then
            local fontSize = math.ceil(size * (stacks < 10 and 0.75 or 0.6))
            if force or component.stackFontSize ~= fontSize then
                stackText:SetFont("Fonts\\FRIZQT__.TTF", fontSize)
                component.stackFontSize = fontSize
            end
            stackText:SetText(stacks)
        else
            stackText:SetText("")
        end
        component.stacks = stacks
    end

    -- ClassicAPI times have no owner when the cast wasn't seen
    local castByPlayer = aura.time ~= nil and aura.time.owner ~= nil and UnitIsUnit(aura.time.owner, "player")
    if type == "Buff" then
        if selfBorderedBuffs[aura.name] and castByPlayer then
            local border = component.border
            border:Show()
            border:SetVertexColor(1, 1, 0)
        else
            component.border:Hide()
        end
    else
        local border = component.border
        border:Show()
        local color = debuffTypeBorderColors[aura.type] or debuffTypeBorderColors["Other"]
        if castByPlayer and self:IsEnemy() then
            border:SetVertexColor(1, 1, 0)
        else
            border:SetVertexColor(color[1], color[2], color[3])
        end
    end

    if not durationUI then
        return
    end
    local auraTime = aura.time
    if auraTime and auraTime.endTime - GetTime() > -4 then -- Don't display duration if the predicted time has lapsed
        local startTime = auraTime.startTime
        local duration = auraTime.duration

        local timerChanged = force or not component.hasTimer or component.timerStart ~= startTime
            or component.timerDuration ~= duration
        if timerChanged then
            CooldownFrame_SetTimer(durationUI, startTime, duration, 1)
        end
        component.hasTimer = true
        component.timerStart = startTime
        component.timerDuration = duration

        if duration < 60 then
            durationUI.displayAt = PTOptions.ShowAuraTimesAt.Short
        elseif duration <= 60 * 2 then
            durationUI.displayAt = PTOptions.ShowAuraTimesAt.Medium
        else
            durationUI.displayAt = PTOptions.ShowAuraTimesAt.Long
        end

        -- To prevent having a frame where the duration is not updated
        if timerChanged then
            component.durationText:SetSeconds(nil)
            if durationUI.native then
                durationUI.timerEnd = startTime + duration
                StartNativeTimer(component)
            else
                util.CallWithThis(durationUI, durationUI:GetScript("OnUpdateModel"))
            end
        end
    elseif component.hasTimer then -- A refreshed aura that lost its time
        ClearAuraTimer(component)
    end
end

-- Updates the shown aura icons in place, for auras that were only refreshed (new duration or stack count).
-- The aura list itself must be unchanged; otherwise use UpdateAuras.
function PTUnitFrame:RefreshAuras(changed, sortChanged)
    local cache = self:GetCache()
    if not changed then
        changed, sortChanged = cache.UpdatedAuras, cache.AuraSortChanged
    end
    if sortChanged and self:IsEnemy() then
        -- Enemy debuff order depends on ownership and expiration, unlike friendly
        -- priority ordering. Rebuild only when one of those keys changed.
        self:UpdateAuras()
        return
    end
    for _, component in ipairs(self.auraIcons) do
        local aura = component.frame.auraData
        if aura and component.size and changed[aura] then
            self:RefreshAuraContent(component, aura)
        end
    end
end

-- "Tooltip Behavior" option. Default leaves the game's mouseover tooltip alone, which only shows for units
-- near enough to be loaded. Always shows the unit's tooltip directly, which also works for far away
-- party/raid members. Never hides the game tooltip while a unit frame is hovered.
local hoveringUnitFrame = false
local unitTooltipShown = false
local tooltipSuppressionInstalled = false
local function InstallTooltipSuppression()
    if tooltipSuppressionInstalled then
        return
    end
    tooltipSuppressionInstalled = true
    local originalOnShow = GameTooltip:GetScript("OnShow")
    GameTooltip:SetScript("OnShow", function()
        if originalOnShow then
            originalOnShow(this)
        end
        if hoveringUnitFrame and PTOptions.TooltipBehavior == "Never" then
            GameTooltip:Hide()
        end
    end)
end

local function ShowUnitTooltip(ui)
    local behavior = PTOptions.TooltipBehavior
    if behavior == "Always" then
        local unit = ui:GetResolvedUnit()
        if unit and UnitExists(unit) then
            GameTooltip_SetDefaultAnchor(GameTooltip, ui.button)
            GameTooltip:SetUnit(unit)
            GameTooltip:Show()
            unitTooltipShown = true
        end
    elseif behavior == "Never" then
        hoveringUnitFrame = true
        InstallTooltipSuppression()
        GameTooltip:Hide()
    end
end

local function HideUnitTooltip()
    hoveringUnitFrame = false
    if unitTooltipShown then
        unitTooltipShown = false
        GameTooltip:Hide()
    end
end

function PTUnitFrame:Initialize()
    local unit = self.unit

    local profile = self:GetProfile()

    -- Container Elements

    local rootContainer = CreateFrame("Frame", "PTUnitFrame_"..unit, UIParent)
    self.rootContainer = rootContainer
    rootContainer:SetPoint("CENTER", 0, 0)

    local container = CreateFrame("Frame", "$parentContainer", rootContainer)
    self.container = container
    container:SetAllPoints(rootContainer)

    local overlayContainer = CreateFrame("Frame", "$parentOverlayContainer", rootContainer)
    self.overlayContainer = overlayContainer
    overlayContainer:SetFrameLevel(container:GetFrameLevel() + 5)
    overlayContainer:SetAllPoints(rootContainer)

    local resurrectionIcon = overlayContainer:CreateTexture(nil, "OVERLAY")
    resurrectionIcon:SetTexture(util.GetAssetsPath().."textures\\resurrection.tga")
    resurrectionIcon:Hide()
    self.resurrectionIcon = resurrectionIcon

    -- Distance Text

    local distanceText = overlayContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.distanceText = distanceText
    distanceText:SetAlpha(profile.RangeText:GetAlpha())

    local losFrame = CreateFrame("Frame", nil, container)
    losFrame:SetFrameLevel(container:GetFrameLevel() + 3)
    local losIcon = losFrame:CreateTexture(nil, "OVERLAY")
    self.lineOfSightIcon = {frame = losFrame, icon = losIcon}
    losIcon:SetTexture("Interface\\Icons\\Spell_nature_sleep")
    losIcon:SetAlpha(profile.LineOfSightIcon:GetAlpha())
    losFrame:Hide()

    -- Role Icon

    local roleFrame = CreateFrame("Frame", nil, container)
    roleFrame:SetFrameLevel(container:GetFrameLevel() + 3)
    local roleIcon = roleFrame:CreateTexture(nil, "OVERLAY")
    self.roleIcon = {frame = roleFrame, icon = roleIcon}
    roleIcon:SetAlpha(profile.RoleIcon:GetAlpha())
    roleFrame:Hide()

    -- Raid Mark Icon

    local raidMarkFrame = CreateFrame("Frame", nil, container)
    raidMarkFrame:SetFrameLevel(container:GetFrameLevel() + 3)
    local raidMarkIcon = raidMarkFrame:CreateTexture(nil, "OVERLAY")
    self.raidMarkIcon = {frame = raidMarkFrame, icon = raidMarkIcon}
    raidMarkIcon:SetAlpha(profile.RaidMarkIcon:GetAlpha())
    raidMarkIcon:SetTexture("Interface\\TARGETINGFRAME\\UI-RaidTargetingIcons")
    raidMarkFrame:Hide()

    -- PVP Icon

    local pvpFrame = CreateFrame("Frame", nil, container)
    pvpFrame:SetFrameLevel(container:GetFrameLevel() + 4)
    local pvpIcon = pvpFrame:CreateTexture(nil, "OVERLAY")
    self.pvpIcon = {frame = pvpFrame, icon = pvpIcon}
    pvpIcon:SetAlpha(profile.PVPIcon:GetAlpha())
    pvpIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Alliance")
    pvpIcon:SetTexCoord(3 / 64, 39 / 64, 2 / 64, 38 / 64)
    pvpFrame:Hide()

    -- Health Bar Element

    local healthBar = CreateFrame("StatusBar", "$parentHealthBar", container)
    self.healthBar = healthBar
    healthBar:SetStatusBarTexture(PT.BarStyles[profile.HealthBarStyle])
    healthBar:SetMinMaxValues(0, 1)

    local incomingHealthBar = CreateFrame("StatusBar", "$parentIncomingHealthBar", container)
    self.incomingHealthBar = incomingHealthBar
    incomingHealthBar:SetStatusBarTexture(PT.BarStyles[profile.HealthBarStyle])
    incomingHealthBar:SetMinMaxValues(0, 1)
    incomingHealthBar:SetFrameLevel(healthBar:GetFrameLevel() - 1)

    local incomingDirectHealthBar = CreateFrame("StatusBar", "$parentIncomingDirectHealthBar", container)
    self.incomingDirectHealthBar = incomingDirectHealthBar
    incomingDirectHealthBar:SetStatusBarTexture(PT.BarStyles[profile.HealthBarStyle])
    incomingDirectHealthBar:SetMinMaxValues(0, 1)
    incomingDirectHealthBar:SetFrameLevel(healthBar:GetFrameLevel() - 1)

    -- Name Element

    local name = healthBar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    self.nameText = name
    name:SetAlpha(profile.NameText:GetAlpha())

    local bg = container:CreateTexture(nil, "BACKGROUND")
    healthBar.background = bg
    bg:SetAllPoints(healthBar)
    bg:SetTexture(0.5, 0.5, 0.5, 0.25)

    -- Incoming Text
    local incomingHealText = overlayContainer:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    self.incomingHealText = incomingHealText

    -- Missing Health Text

    local missingHealthText = healthBar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    self.missingHealthText = missingHealthText
    missingHealthText:SetAlpha(profile.HealthTexts.Missing:GetAlpha())

    -- Power Bar Element

    local powerBar = CreateFrame("StatusBar", "$parentPowerStatusBar", container)
    self.powerBar = powerBar
    powerBar:SetStatusBarTexture(PT.BarStyles[profile.PowerBarStyle])
    powerBar:SetMinMaxValues(0, 1)
    powerBar:SetValue(1)
    powerBar:SetStatusBarColor(0, 0, 1)
    powerBar:SetBackdrop({bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background"})
    local modernBackground = powerBar:CreateTexture(nil, "BACKGROUND")
    modernBackground:SetAllPoints(powerBar)
    modernBackground:SetTexture(0, 0, 0, 1)
    modernBackground:Hide()
    powerBar.modernBackground = modernBackground
    local powerText = powerBar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    self.powerText = powerText
    powerText:SetAlpha(profile.PowerText:GetAlpha())

    -- Button Element

    local button = CreateFrame("Button", "$parentButton", healthBar, "UIPanelButtonTemplate")
    self.button = button
    local healthText = button:GetFontString()
    self.healthText = healthText
    healthText:ClearAllPoints()


    healthText = healthBar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    self.healthText = healthText

    self:RegisterClicks()
    button:SetScript("OnClick", function()
        local buttonType = arg1
        -- Clicks that move the frame group never cast
        if self.suppressClick then
            self.suppressClick = nil
            return
        end
        if self:IsFrameDragClick(buttonType) then
            return
        end
        PT.UnitFrame_OnClick(buttonType, unit, self)
    end)
    button:SetScript("OnMouseDown", function()
        local buttonType = arg1
        self.suppressClick = nil
        if self:IsFrameDragClick(buttonType) then
            -- Hand the drag to the group container, which handles locking, moving all frames and saving positions
            self.frameDragging = true
            if PTOptions.CastWhen == "Mouse Up" then
                self.suppressClick = true -- The click comes after the release, even if the keys were let go first
            end
            util.CallWithThis(self.owningGroup:GetContainer(), self.owningGroup:GetContainer():GetScript("OnMouseDown"))
            return
        end
        PT.CurrentlyHeldButton = buttonType
        PT.ReapplySpellsTooltip()
        self.pressed = true
        self:AdjustHealthPosition()
    end)
    button:SetScript("OnMouseUp", function()
        if self.frameDragging then
            self.frameDragging = nil
            util.CallWithThis(self.owningGroup:GetContainer(), self.owningGroup:GetContainer():GetScript("OnMouseUp"))
            return
        end
        PT.CurrentlyHeldButton = nil
        PT.ReapplySpellsTooltip()
        self.pressed = false
        self:AdjustHealthPosition()
    end)
    button:SetScript("OnEnter", function()
        local attachTooltipTo
        if PTOptions.SpellsTooltip.AttachTo == "Frame" then
            attachTooltipTo = self.rootContainer
        elseif PTOptions.SpellsTooltip.AttachTo == "Group" then
            attachTooltipTo = self.owningGroup:GetContainer()
        elseif PTOptions.SpellsTooltip.AttachTo == "Screen" then
            attachTooltipTo = UIParent
        else
            attachTooltipTo = self.button
        end
        PT.ApplySpellsTooltip(attachTooltipTo, unit, self.button)
        self.hovered = true
        self:UpdateHealth()
        if PTOptions.SetMouseover and util.IsSuperWowPresent() then
            SetMouseoverUnit(self:GetResolvedUnit())
        end
        ShowUnitTooltip(self)
        PT.Mouseover = self:GetUnit()
        PT.MouseoverFrame = self
        PT.RefreshArrowUpdater()
        PT.ApplyOverrideBindings()
    end)
    button:SetScript("OnLeave", function()
        HideUnitTooltip()
        PT.HideSpellsTooltip()
        self.hovered = false
        self:UpdateHealth()
        if PTOptions.SetMouseover and util.IsSuperWowPresent() then
            SetMouseoverUnit(nil)
        end
        PT.Mouseover = nil
        PT.MouseoverFrame = nil
        PT.RefreshArrowUpdater()
        if PT.CurrentlyHeldButton and not util.GetAllButtonsSet()[PT.CurrentlyHeldButton] then
            self.pressed = false
            self:AdjustHealthPosition()
            PT.CurrentlyHeldButton = nil
            PT.ReapplySpellsTooltip()
        end
        PT.RemoveOverrideBindings()
    end)
    button:EnableMouse(true)

    button:SetNormalTexture(nil)
    button:SetHighlightTexture(nil)
    button:SetPushedTexture(nil)

    -- Buff Panel Element

    local buffPanel = CreateFrame("Frame", "$parentBuffPanel", container)
    self.auraPanel = buffPanel
    buffPanel:SetFrameLevel(container:GetFrameLevel() + 2)

    local targetOutline = CreateFrame("Frame", "$parentTargetOutline", rootContainer)
    self.targetOutline = targetOutline
    targetOutline:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = profile.TargetOutline.Thickness})
    targetOutline:SetFrameLevel(container:GetFrameLevel() + 10)
    targetOutline:Hide()

    local flashFrame = CreateFrame("Frame", "$parentFlash", container)
    flashFrame:SetFrameLevel(container:GetFrameLevel() + 9)
    flashFrame.unitFrame = self
    local flashTexture = flashFrame:CreateTexture(nil, "OVERLAY")
    self.flashTexture = {frame = flashFrame, texture = flashTexture}
    flashTexture:SetTexture(1, 1, 1)
    flashFrame:Hide()

    self:SetHealthBarValue(0)
    self:SizeElements()
end

function PTUnitFrame:SizeElements()
    local profile = self:GetProfile()
    local width = profile.Width
    local healthBarHeight = profile.HealthBarHeight
    local powerBarHeight = profile.PowerBarHeight

    local rootContainer = self.rootContainer
    rootContainer:SetWidth(width)

    local overlayContainer = self.overlayContainer
    overlayContainer:SetWidth(width)

    local container = self.container
    container:SetWidth(width)

    local healthBar = self.healthBar
    healthBar:SetWidth(width)
    healthBar:SetHeight(healthBarHeight)
    healthBar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -profile.PaddingTop)

    local incomingHealthBar = self.incomingHealthBar
    incomingHealthBar:SetWidth(width)
    incomingHealthBar:SetHeight(healthBarHeight)
    incomingHealthBar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -profile.PaddingTop)

    local directIncomingHealthBar = self.incomingDirectHealthBar
    directIncomingHealthBar:SetWidth(width)
    directIncomingHealthBar:SetHeight(healthBarHeight)
    directIncomingHealthBar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -profile.PaddingTop)

    local powerBar = self.powerBar
    powerBar:SetWidth(width)
    powerBar:SetHeight(powerBarHeight)
    powerBar:SetPoint("TOPLEFT", healthBar, "BOTTOMLEFT", 0, 0)

    local button = self.button
    button:SetWidth(healthBar:GetWidth())
    button:SetHeight(healthBar:GetHeight() + powerBar:GetHeight())
    button:SetPoint("TOP", 0, 0)

    local name = self.nameText
    self:UpdateComponent(name, profile.NameText)

    self:AdjustHealthPosition()

    local resurrectionIcon = self.resurrectionIcon
    local resurrectionSize = math.min(20, healthBarHeight, width)
    resurrectionIcon:SetWidth(resurrectionSize)
    resurrectionIcon:SetHeight(resurrectionSize)
    resurrectionIcon:SetPoint("CENTER", healthBar, "CENTER", 0, 0)

    local powerText = self.powerText
    self:UpdateComponent(powerText, profile.PowerText)

    local incomingHealText = self.incomingHealText
    self:UpdateComponent(incomingHealText, profile.IncomingHealText)

    local distanceText = self.distanceText
    self:UpdateComponent(distanceText, profile.RangeText)

    local losFrame = self.lineOfSightIcon.frame
    self:UpdateComponent(self.lineOfSightIcon.frame, profile.LineOfSightIcon)

    local losIcon = self.lineOfSightIcon.icon
    losIcon:SetAllPoints(losFrame)

    local roleFrame = self.roleIcon.frame
    self:UpdateComponent(roleFrame, profile.RoleIcon)

    local roleIcon = self.roleIcon.icon
    roleIcon:SetAllPoints(roleFrame)

    local raidMarkFrame = self.raidMarkIcon.frame
    self:UpdateComponent(raidMarkFrame, profile.RaidMarkIcon)

    local raidMarkIcon = self.raidMarkIcon.icon
    raidMarkIcon:SetAllPoints(raidMarkFrame)

    local pvpFrame = self.pvpIcon.frame
    self:UpdateComponent(pvpFrame, profile.PVPIcon)

    local pvpIcon = self.pvpIcon.icon
    pvpIcon:SetAllPoints(pvpFrame)

    local auraPanel = self.auraPanel
    self:UpdateComponent(auraPanel, profile.AuraTracker)

    self:UpdateComponent(self.targetOutline, profile.TargetOutline)

    self:UpdateComponent(self.flashTexture.frame, profile.Flash)
    self.flashTexture.texture:SetAllPoints(self.flashTexture.frame)

    rootContainer:SetHeight(self:GetHeight())
    overlayContainer:SetHeight(self:GetHeight())
    container:SetHeight(self:GetHeight())
end

function PTUnitFrame:AdjustHealthPosition()
    local profile = self:GetProfile()

    local healthTexts = profile.HealthTexts
    local healthTextProps = (self:ShouldShowMissingHealth() and not profile.MissingHealthInline) and
        healthTexts.WithMissing or healthTexts.Normal
    local missingHealthTextProps = healthTexts.Missing

    local xOffset, yOffset
    if self.pressed then
        xOffset, yOffset = 1, -1
    end
    self:UpdateComponent(self.healthText, healthTextProps, xOffset, yOffset)
    self:UpdateComponent(self.missingHealthText, missingHealthTextProps, xOffset, yOffset)
end

local alignmentAnchorMap = {
    ["LEFT"] = {
        ["TOP"] = "TOPLEFT",
        ["CENTER"] = "LEFT",
        ["BOTTOM"] = "BOTTOMLEFT",
    },
    ["CENTER"] = {
        ["TOP"] = "TOP",
        ["CENTER"] = "CENTER",
        ["BOTTOM"] = "BOTTOM",
    },
    ["RIGHT"] = {
        ["TOP"] = "TOPRIGHT",
        ["CENTER"] = "RIGHT",
        ["BOTTOM"] = "BOTTOMRIGHT",
    }
}
function PTUnitFrame:UpdateComponent(component, props, xOffset, yOffset)
    xOffset = xOffset or 0
    yOffset = yOffset or 0

    local anchor = props:GetAnchorComponent(self)

    component:ClearAllPoints()
    if component.SetFont then -- Must be a FontString
        component:SetWidth(math.min(props:GetMaxWidth(), anchor:GetWidth()))
        component:SetHeight(props.FontSize * 1.25)
        component:SetFont("Fonts\\FRIZQT__.TTF", props.FontSize, props.Outline and "OUTLINE" or nil)
        if props.Outline then
            component:SetShadowOffset(0, 0)
        end
        component:SetJustifyH(props.AlignmentH)
        component:SetJustifyV(props.AlignmentV)
    else
        component:SetWidth(props:GetWidth(self))
        component:SetHeight(props:GetHeight(self))
    end
    local alignment = alignmentAnchorMap[props.AlignmentH][props.AlignmentV]
    component:SetPoint(alignment, anchor, alignment, props:GetOffsetX() + xOffset, props:GetOffsetY() + yOffset)
end

function PTUnitFrame:GetCache()
    return PTUnit.Get(self.unit)
end

function PTUnitFrame:GetAfflictedDebuffTypes()
    return self:GetCache().AfflictedDebuffTypes
end

function PTUnitFrame:GetTrackedDebuffTypes()
    return self:GetCache().TrackedDebuffTypes
end

function PTUnitFrame:GetWidth()
    return self:GetProfile().Width
end

function PTUnitFrame:GetHeight()
    return self:GetProfile():GetHeight()
end

function PTUnitFrame:GetName()
    if self:IsFake() then
        return self.fakeStats.name
    end
    return UnitName(self.unit)
end

function PTUnitFrame:GetClass()
    if self:IsFake() then
        return self.fakeStats.class
    end
    return util.GetClass(self.unit)
end

-- Key: Pet unit | Value: The unit that owns it. Built once so looking up an owner creates no strings.
local petOwners = {["pet"] = "player"}
for i = 1, 4 do
    petOwners["partypet"..i] = "party"..i
end
for i = 1, 40 do
    petOwners["raidpet"..i] = "raid"..i
end

-- The class used for "Class" colors. With the PetOwnerClassColors option, pets take their owner's class
-- (a hunter's pet is colored like a hunter), falling back to the pet's own class if the owner is unknown.
function PTUnitFrame:GetColorClass()
    if self:IsFake() then
        return self.fakeStats.class
    end
    local unit = self.unit
    local owner = petOwners[unit]
    if owner and PTOptions.PetOwnerClassColors then
        local ownerClass = util.GetClass(owner)
        if ownerClass then
            return ownerClass
        end
    end
    return util.GetClass(unit)
end

function PTUnitFrame:IsPlayer()
    return UnitIsPlayer(self.unit)
end

function PTUnitFrame:IsEnemy()
    return UnitCanAttack("player", self.unit)
end

function PTUnitFrame:IsFake()
    if not Puppeteer.TestUI or UnitExists(self.unit) then
        return false
    end
    -- The unit's trailing number is extracted once when the frame is created
    local num = self.unitNumber
    if num and num > Puppeteer.TestUICount then
        return false
    end
    return true
end

function PTUnitFrame:GetRole()
    return Puppeteer.GetUnitAssignedRole(self:GetUnit())
end

function PTUnitFrame:HasAggro()
    local unit = self:GetUnit()
    if self.isCustomUnit then
        if not self.guidUnit then
            return false
        end
        unit = PTUnitProxy.ResolveCustomUnit(self.guidUnit)
        if not unit then
            return false
        end
    end
    return Puppeteer.Banzai:GetUnitAggroByUnitId(unit)
end

local roleTexturesPath = PTUtil.GetAssetsPath().."textures\\roles\\"
local roleTextures = {
    ["Tank"] = roleTexturesPath.."Tank",
    ["Healer"] = roleTexturesPath.."Healer",
    ["Damage"] = roleTexturesPath.."Damage"
}
function PTUnitFrame:UpdateRole()
    local role = self:GetRole()
    self.roleIcon.icon:SetTexture(roleTextures[role])
    if role then
        self.roleIcon.frame:Show()
    else
        self.roleIcon.frame:Hide()
    end
end

-- With the group's title hidden there is nothing to grab, so Shift+Ctrl+Alt + left-drag on a unit frame moves the
-- group instead (unless the group is locked)
function PTUnitFrame:IsFrameDragClick(buttonType)
    if buttonType ~= "LeftButton" or not (IsShiftKeyDown() and IsControlKeyDown() and IsAltKeyDown()) then
        return false
    end
    local groupName = self.owningGroup.name
    return PuppeteerSettings.IsTitleHidden(groupName) and not PuppeteerSettings.IsFrameLocked(groupName)
end

function PTUnitFrame:GetProfile()
    return self.owningGroup:GetProfile()
end


-- Out of Range Arrow
local deadArrowDistance = 30
local arrow = PTGuiLib.Get("puppeteer_arrow")
arrow:SetGradientColors({{1, 0, 0}, {1, 1, 0}, {0, 1, 0}})
arrow:SetSize(28, 21)
arrow:Hide()
local function PTArrowUpdater_OnUpdate()
    local unit = Puppeteer.Mouseover
    local unitFrame = Puppeteer.MouseoverFrame
    if not unit or not unitFrame or not UnitExists(unit) then
        arrow:Hide()
        return
    end
    local enemy = UnitCanAttack(unit, "player")
    local distance = PTUnit.Get(unit):GetDistance()
    local threshold = unitFrame:GetOutOfRangeThreshold() - 1
    if distance <= (enemy and -1 or (UnitIsDead(unit) and deadArrowDistance or threshold)) then
        arrow:Hide()
        return
    end

    local resolvedUnit = unitFrame:GetResolvedUnit()
    local cameraAngle = resolvedUnit and util.GetCameraFacingAngle(resolvedUnit)
    if not cameraAngle then
        arrow:Hide()
        return
    end
    if enemy and distance <= threshold then
        local facingAngle = util.GetFacingAngle(resolvedUnit)
        if not facingAngle or facingAngle < math.pi * 0.5 or facingAngle > math.pi * 1.5 then
            arrow:Hide()
            return
        end
    end

    local overlay = unitFrame.overlayContainer
    if arrow:GetParent() ~= overlay then
        arrow:SetParent(overlay)
        arrow:SetPoint("CENTER", unitFrame.button, "CENTER")
        arrow:SetFrameLevel(overlay:GetFrameLevel() + 50)
    end
    arrow:SetDirection(cameraAngle)
    arrow:Show()
end
local updater = CreateFrame("Frame", "PTArrowUpdater")
local arrowEnabled = false

function Puppeteer.RefreshArrowUpdater()
    local active = arrowEnabled and Puppeteer.Mouseover and Puppeteer.MouseoverFrame
    updater:SetScript("OnUpdate", active and PTArrowUpdater_OnUpdate or nil)
    if not active then arrow:Hide() end
end

function Puppeteer.SetOutOfRangeArrowEnabled(enabled)
    arrowEnabled = enabled and util.EnabledModFeatures["Friendly Position"]
    Puppeteer.RefreshArrowUpdater()
    arrow:Hide()
end
