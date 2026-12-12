--
-- LevelRange :: Main Lua File
-- Copyright (c) 2006 Philip Hughes (Bull3t)
--
-- Shows the zone level range on the World Map.
--
-- Thanks to Dhask for allowing the use of his FlightMap.
--
-- An unlimited license to use, reproduce and copy this work is granted, on
-- the condition that the licensee accepts all responsibility and liability
-- for any damage that may arise from the use of this AddOn.
--
--------------------------------------------------------------------------------------------------
-- Global Variables
--------------------------------------------------------------------------------------------------

-- Version Number
LEVELRANGE_VERSION  = "2.4.0";

-- Player Info
playerName = UnitName("player");
realmName  = GetRealmName();

-- Default Variables
LevelRangeSettings              = {};
DEFAULT_LEVELRANGE_SHOW         = true;
DEFAULT_LEVELRANGE_SHOWINSTANCE = true;
DEFAULT_LEVELRANGE_SHOWRAIDS    = true;
DEFAULT_LEVELRANGE_SHOWPVP      = true;
DEFAULT_LEVELRANGE_SHOWFISHING  = true;
DEFAULT_LEVELRANGE_SHOWSURVIVAL = true;

-- Realm|PlayerName
LEVELRANGE_REALMPLAYERNAME = realmName .. "|" .. playerName

-- Slash Commands
LEVELRANGE_SLASH1 = "lr"
LEVELRANGE_SLASH2 = "levelrange"

-- Faction Types
local lTYPE_HORDE       = LEVELRANGE_HORDE;
local lTYPE_ALLIANCE    = LEVELRANGE_ALLIANCE;
local lTYPE_CONTESTED   = LEVELRANGE_CONTESTED;

-- Level Ranges
LEVELRANGE_RANGES = {
    [LEVELRANGE_ELWYNN]                 = { 1, 10, lTYPE_ALLIANCE},
    [LEVELRANGE_DUNMOROGH]              = { 1, 10, lTYPE_ALLIANCE},
    [LEVELRANGE_TIRISFAL]               = { 1, 10, lTYPE_HORDE},
    [LEVELRANGE_LOCHMODAN]              = {10, 20, lTYPE_ALLIANCE},
    [LEVELRANGE_SILVERPINE]             = {10, 20, lTYPE_HORDE},
    [LEVELRANGE_WESTFALL]               = {10, 20, lTYPE_ALLIANCE},
    [LEVELRANGE_REDRIDGE]               = {15, 25, lTYPE_CONTESTED},
    [LEVELRANGE_DUSKWOOD]               = {18, 30, lTYPE_CONTESTED},
    [LEVELRANGE_HILLSBRAD]              = {20, 30, lTYPE_CONTESTED},
    [LEVELRANGE_WETLANDS]               = {20, 30, lTYPE_CONTESTED},
    [LEVELRANGE_ALTERAC]                = {30, 40, lTYPE_CONTESTED},
    [LEVELRANGE_ARATHI]                 = {30, 40, lTYPE_CONTESTED},
    [LEVELRANGE_STRANGLETHORN]          = {30, 45, lTYPE_CONTESTED},
    [LEVELRANGE_BADLANDS]               = {35, 45, lTYPE_CONTESTED},
    [LEVELRANGE_SORROWS]                = {35, 45, lTYPE_CONTESTED},
    [LEVELRANGE_HINTERLANDS]            = {40, 50, lTYPE_CONTESTED},
    [LEVELRANGE_SEARINGGORGE]           = {43, 50, lTYPE_CONTESTED},
    [LEVELRANGE_BLASTEDLANDS]           = {45, 55, lTYPE_CONTESTED},
    [LEVELRANGE_BURNINGSTEPPE]          = {50, 58, lTYPE_CONTESTED},
    [LEVELRANGE_WESTERNPLAGUE]          = {51, 58, lTYPE_CONTESTED},
    [LEVELRANGE_EASTERNPLAGUE]          = {53, 60, lTYPE_CONTESTED},
    [LEVELRANGE_DEADWINDPASS]           = {55, 60, lTYPE_CONTESTED},

    [LEVELRANGE_DUROTAR]                = { 1, 10, lTYPE_HORDE},
    [LEVELRANGE_MULGORE]                = { 1, 10, lTYPE_HORDE},
    [LEVELRANGE_DARKSHORE]              = {10, 20, lTYPE_ALLIANCE},
    [LEVELRANGE_BARRENS]                = {10, 25, lTYPE_HORDE},
    [LEVELRANGE_STONETALON]             = {15, 27, lTYPE_CONTESTED},
    [LEVELRANGE_ASHENVALE]              = {18, 30, lTYPE_CONTESTED},
    [LEVELRANGE_1KNEEDLES]              = {25, 35, lTYPE_CONTESTED},
    [LEVELRANGE_DESOLACE]               = {30, 40, lTYPE_CONTESTED},
    [LEVELRANGE_DUSTWALLOW]             = {35, 45, lTYPE_CONTESTED},
    [LEVELRANGE_FERALAS]                = {40, 50, lTYPE_CONTESTED},
    [LEVELRANGE_TANARIS]                = {40, 50, lTYPE_CONTESTED},
    [LEVELRANGE_AZSHARA]                = {45, 55, lTYPE_CONTESTED},
    [LEVELRANGE_FELWOOD]                = {48, 55, lTYPE_CONTESTED},
    [LEVELRANGE_UNGOROCRATER]           = {48, 55, lTYPE_CONTESTED},
    [LEVELRANGE_SILITHUS]               = {55, 60, lTYPE_CONTESTED},
    [LEVELRANGE_WINTERSPRING]           = {55, 60, lTYPE_CONTESTED},

    [LEVELRANGE_MOONGLADE]              = { 1, 60, lTYPE_CONTESTED},
    [LEVELRANGE_TELDRASSIL]             = { 1, 10, lTYPE_ALLIANCE},

    -- Octo WoW Zones
    [LEVELRANGE_THALASSIANHIGHLANDS]    = { 1, 10, lTYPE_ALLIANCE},
    [LEVELRANGE_BLACKSTONEISLAND]       = { 1, 10, lTYPE_HORDE},
    [LEVELRANGE_GILNEAS]                = {39, 46, lTYPE_CONTESTED},
    [LEVELRANGE_GILLIJIM]               = {48, 53, lTYPE_CONTESTED},
    [LEVELRANGE_LAPIDIS]                = {48, 53, lTYPE_CONTESTED},
    [LEVELRANGE_TELABIM]                = {54, 60, lTYPE_CONTESTED},
    [LEVELRANGE_SCARLETENCLAVE]         = {55, 60, lTYPE_CONTESTED},
    [LEVELRANGE_HYJAL]                  = {58, 60, lTYPE_CONTESTED},
    -- added in patch 1.18
    [LEVELRANGE_GRIMREACHES]            = {33, 38, lTYPE_CONTESTED},
    [LEVELRANGE_NORTHWIND]              = {28, 34, lTYPE_CONTESTED},
    [LEVELRANGE_BALOR]                  = {29, 34, lTYPE_CONTESTED},
    -- added in patch 1.18.1
    [LEVELRANGE_MOONWHISPERCOAST]       = {50, 56, lTYPE_CONTESTED},
};

-- Minimum effective fishing skill. Sources and zone limitations:
-- https://octowow.st/git/EduanGaming/LevelRange-Octo/src/commit/98c2b087c46efc363f357f191f5695b4daf7b20c/Docs/FISHING_SOURCES.md
LEVELRANGE_FISHING = {
    [LEVELRANGE_ELWYNN]             = {1},
    [LEVELRANGE_DUNMOROGH]          = {1},
    [LEVELRANGE_TIRISFAL]           = {1},
    [LEVELRANGE_LOCHMODAN]          = {1},
    [LEVELRANGE_SILVERPINE]         = {1},
    [LEVELRANGE_WESTFALL]           = {1},
    [LEVELRANGE_REDRIDGE]           = {55},
    [LEVELRANGE_DUSKWOOD]           = {55},
    [LEVELRANGE_HILLSBRAD]          = {55},
    [LEVELRANGE_WETLANDS]           = {55},
    [LEVELRANGE_ALTERAC]            = {130},
    [LEVELRANGE_ARATHI]             = {130},
    [LEVELRANGE_STRANGLETHORN]      = {130},
    [LEVELRANGE_SORROWS]            = {130},
    [LEVELRANGE_HINTERLANDS]        = {205},
    [LEVELRANGE_BURNINGSTEPPE]      = {330},
    [LEVELRANGE_WESTERNPLAGUE]      = {205},
    [LEVELRANGE_EASTERNPLAGUE]      = {330},
    [LEVELRANGE_DEADWINDPASS]       = {330},

    [LEVELRANGE_DUROTAR]            = {1},
    [LEVELRANGE_MULGORE]            = {1},
    [LEVELRANGE_DARKSHORE]          = {1},
    [LEVELRANGE_BARRENS]            = {1},
    [LEVELRANGE_STONETALON]         = {55},
    [LEVELRANGE_ASHENVALE]          = {55},
    [LEVELRANGE_1KNEEDLES]          = {130},
    [LEVELRANGE_DESOLACE]           = {130},
    [LEVELRANGE_DUSTWALLOW]         = {130},
    [LEVELRANGE_FERALAS]            = {205},
    [LEVELRANGE_TANARIS]            = {205},
    [LEVELRANGE_AZSHARA]            = {205},
    [LEVELRANGE_FELWOOD]            = {205},
    [LEVELRANGE_UNGOROCRATER]       = {205},
    [LEVELRANGE_SILITHUS]           = {330},
    [LEVELRANGE_WINTERSPRING]       = {330},
    [LEVELRANGE_MOONGLADE]          = {205},
    [LEVELRANGE_TELDRASSIL]         = {1},

    -- Published by an OctoWoW developer, August 2026.
    [LEVELRANGE_GILLIJIM]           = {205},
    [LEVELRANGE_LAPIDIS]            = {205},
    [LEVELRANGE_TELABIM]            = {330},
    [LEVELRANGE_GRIMREACHES]        = {130},
    [LEVELRANGE_NORTHWIND]          = {130},
    [LEVELRANGE_BALOR]              = {130},
    [LEVELRANGE_MOONWHISPERCOAST]   = {330},
};

-- Lowest Survival skill among the tree types recorded in each zone.
-- Wood and Seeds Gather data: https://octowow.st/git/stealthzi/WoodAndSeedsGather
local woodcuttingRequirements = {
    [LEVELRANGE_ELWYNN]                 = 5,
    [LEVELRANGE_DUNMOROGH]              = 5,
    [LEVELRANGE_TIRISFAL]               = 5,
    [LEVELRANGE_LOCHMODAN]              = 5,
    [LEVELRANGE_SILVERPINE]             = 5,
    [LEVELRANGE_WESTFALL]               = 5,
    [LEVELRANGE_REDRIDGE]               = 5,
    [LEVELRANGE_DUSKWOOD]               = 5,
    [LEVELRANGE_HILLSBRAD]              = 125,
    [LEVELRANGE_WETLANDS]               = 5,
    [LEVELRANGE_ALTERAC]                = 5,
    [LEVELRANGE_ARATHI]                 = 125,
    [LEVELRANGE_STRANGLETHORN]          = 175,
    [LEVELRANGE_BADLANDS]               = 175,
    [LEVELRANGE_SORROWS]                = 175,
    [LEVELRANGE_HINTERLANDS]            = 175,
    [LEVELRANGE_SEARINGGORGE]           = 5,
    [LEVELRANGE_BLASTEDLANDS]           = 250,
    [LEVELRANGE_BURNINGSTEPPE]          = 250,
    [LEVELRANGE_WESTERNPLAGUE]          = 5,
    [LEVELRANGE_EASTERNPLAGUE]          = 250,
    [LEVELRANGE_DEADWINDPASS]           = 250,
    [LEVELRANGE_DUROTAR]                = 5,
    [LEVELRANGE_MULGORE]                = 5,
    [LEVELRANGE_DARKSHORE]              = 5,
    [LEVELRANGE_BARRENS]                = 5,
    [LEVELRANGE_STONETALON]             = 125,
    [LEVELRANGE_ASHENVALE]              = 125,
    [LEVELRANGE_1KNEEDLES]              = 125,
    [LEVELRANGE_DESOLACE]               = 125,
    [LEVELRANGE_DUSTWALLOW]             = 175,
    [LEVELRANGE_FERALAS]                = 125,
    [LEVELRANGE_TANARIS]                = 225,
    [LEVELRANGE_AZSHARA]                = 250,
    [LEVELRANGE_FELWOOD]                = 250,
    [LEVELRANGE_UNGOROCRATER]           = 225,
    [LEVELRANGE_SILITHUS]               = 250,
    [LEVELRANGE_WINTERSPRING]           = 250,
    [LEVELRANGE_TELDRASSIL]             = 5,
    [LEVELRANGE_THALASSIANHIGHLANDS]    = 5,
    [LEVELRANGE_BLACKSTONEISLAND]       = 5,
    [LEVELRANGE_GILNEAS]                = 175,
    [LEVELRANGE_GILLIJIM]               = 225,
    [LEVELRANGE_LAPIDIS]                = 225,
    [LEVELRANGE_TELABIM]                = 225,
    [LEVELRANGE_GRIMREACHES]            = 175,
    [LEVELRANGE_NORTHWIND]              = 125,
    [LEVELRANGE_BALOR]                  = 125,
    [LEVELRANGE_MOONWHISPERCOAST]       = 270,

    -- Hyjal is listed in the OctoWoW Survival Guide.
    -- https://octowow.st/forum/viewtopic.php?t=1686
    [LEVELRANGE_HYJAL]                  = 250,
};

-- Instances
LEVELRANGE_INSTANCES = {
    [LEVELRANGE_WESTFALL]           = {LEVELRANGE_DEADMINES, " (17-26)"},
    [LEVELRANGE_BARRENS]            = {LEVELRANGE_WAILINGCAVERNS, " (17-24)", LEVELRANGE_RAZORFENKRAUL, " (25-30)", LEVELRANGE_RAZORFENDOWNS, " (33-45)"},
    [LEVELRANGE_SILVERPINE]         = {LEVELRANGE_SHADOWFANGKEEP, " (22-30)"},

    [LEVELRANGE_TIRISFAL]           = {LEVELRANGE_SCARLETMONASTERY, " (34-45)"},
    [LEVELRANGE_BADLANDS]           = {LEVELRANGE_ULDAMAN, " (35-47)"},
    [LEVELRANGE_DESOLACE]           = {LEVELRANGE_MARAUDON, " (46-55)"},
    [LEVELRANGE_SORROWS]            = {LEVELRANGE_SUNKENTEMPLE, " (45-55)"},
    [LEVELRANGE_SEARINGGORGE]       = {LEVELRANGE_BLACKROCKDEPTH, " (52-60)", LEVELRANGE_BLACKROCKSPIRE, " (58-60)"},
    [LEVELRANGE_EASTERNPLAGUE]      = {LEVELRANGE_STRATHOLME, " (58-60)"},
    [LEVELRANGE_FERALAS]            = {LEVELRANGE_DIREMAUL, " (55-60)"},
    [LEVELRANGE_WESTERNPLAGUE]      = {LEVELRANGE_SCHOLOMANCE, " (57-60)"},
    [LEVELRANGE_DUROTAR]            = {LEVELRANGE_RAGEFIRECHASM, " (13-18)"},

    -- Octo WoW Dungeons
    [LEVELRANGE_ASHENVALE]          = {LEVELRANGE_BLACKFATHOMDEEPS, " (24-32)", LEVELRANGE_CRESCENTGROVE, " (32-38)"},
    [LEVELRANGE_GILNEAS]            = {LEVELRANGE_GILNEASCITY, " (43-49)"},
    [LEVELRANGE_BURNINGSTEPPE]      = {LEVELRANGE_HATEFORGEQUARRY, " (52-60)", LEVELRANGE_BLACKROCKDEPTH, " (52-60)", LEVELRANGE_BLACKROCKSPIRE, " (58-60)"},
    [LEVELRANGE_DEADWINDPASS]       = {LEVELRANGE_KARAZHANCRYPT, " (58 - 60)"},
    [LEVELRANGE_ELWYNN]             = {LEVELRANGE_STOCKADES, " (24-32)", LEVELRANGE_STORMWINDVAULT, " (60+)"},
    [LEVELRANGE_TANARIS]            = {LEVELRANGE_ZULFARRAK, " (44-54)", LEVELRANGE_COTBLACKMORASS, " (60+)"},
    -- added in patch 1.18
    [LEVELRANGE_BALOR]              = {LEVELRANGE_STORMWROUGHTRUINS, " (35-41)"},
    [LEVELRANGE_WETLANDS]           = {LEVELRANGE_DRAGONMAWRETREAT, " (27-33)"},
    -- added in patch 1.18.1
    [LEVELRANGE_1KNEEDLES]          = {LEVELRANGE_WINDHORNCANYONDUNGEON, " (26-30)"},
    [LEVELRANGE_DUNMOROGH]          = {LEVELRANGE_GNOMEREGAN, " (29-38)", LEVELRANGE_FROSTMANEHOLLOW, " (13-20)"},
};

-- Raids
LEVELRANGE_RAIDS = {
    [LEVELRANGE_EASTERNPLAGUE]      = {LEVELRANGE_NAXXRAMAS, " (60+)"},
    [LEVELRANGE_DUSTWALLOW]         = {LEVELRANGE_ONYXIASLAIR, " (60+)"},
    [LEVELRANGE_SILITHUS]           = {LEVELRANGE_RUINSAHNQIRAJ, " (60+)", LEVELRANGE_TEMPLEAHNQIRAJ, " (60+)"},
    [LEVELRANGE_STRANGLETHORN]      = {LEVELRANGE_ZULGURUB, " (60+)"},

    -- Octo WoW Raids
    [LEVELRANGE_HYJAL]              = {LEVELRANGE_EMERALDSANCTUM, " (60+)"},
    [LEVELRANGE_DEADWINDPASS]       = {LEVELRANGE_LOWERKARAZHANHALLS, " (60+)", LEVELRANGE_TOWEROFKARAZHAN, " (60+)"},
    [LEVELRANGE_BURNINGSTEPPE]     = {LEVELRANGE_BLACKWINGLAIR, " (60+)"},
    -- added in patch 1.18.1
    [LEVELRANGE_AZSHARA]            = {LEVELRANGE_TIMBERMAWHOLD, " (60+)"},
    [LEVELRANGE_MOONWHISPERCOAST]    = {LEVELRANGE_TIMBERMAWHOLD, " (60+)"},
};

-- Sub-zones
LEVELRANGE_SUBZONES = {
    [LEVELRANGE_ORGRIMMAR]          = LEVELRANGE_DUROTAR,
    [LEVELRANGE_THUNDERBLUFF]       = LEVELRANGE_MULGORE,
    [LEVELRANGE_UNDERCITY]          = LEVELRANGE_TIRISFAL,
    [LEVELRANGE_IRONFORGE]          = LEVELRANGE_DUNMOROGH,
    [LEVELRANGE_STORMWIND]          = LEVELRANGE_ELWYNN,
    [LEVELRANGE_DARNASSUS]          = LEVELRANGE_TELDRASSIL,

    -- Octo WoW Sub-zones
    [LEVELRANGE_ALAHTHALAS]         = LEVELRANGE_THALASSIANHIGHLANDS,
};

-- Colours
LEVELRANGE_COLORS = {
    Unknown     = { r = 0.8, g = 0.8, b = 0.8 },
    Hostile     = { r = 0.9, g = 0.2, b = 0.2 },
    Friendly    = { r = 0.2, g = 0.9, b = 0.2 },
    Contested   = { r = 0.8, g = 0.6, b = 0.4 },

    None        = { r = 1.0, g = 1.0, b = 1.0 },
    Levels      = { r = 0.8, g = 0.6, b = 0.0 },

    ON          = { r = 0.0, g = 1.0, b = 0.0 },
    OFF         = { r = 1.0, g = 0.0, b = 0.0 },
};

-- Options
LevelRange = {
    ["Opts"] = LEVELRANGE_DEFAULT_OPTS,
};


--------------------------------------------------------------------------------------------------
-- Map Drawing Functions
--------------------------------------------------------------------------------------------------

-- Update the tooltip for a zone
local function lUpdateTooltip(zoneName)

    -- Check Toggle
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showLevelRange == false) then
        LevelRangeTooltip:Hide();
        return;
    end

    -- No zone name, no tooltip!
    if not zoneName or zoneName == "" then
        LevelRangeTooltip:Hide();
        return;
    end

    -- Unused anchor point
    LevelRangeTooltip:SetOwner(this, "ANCHOR_LEFT");

    -- Determine colour and level range
    local title = LEVELRANGE_COLORS.Unknown;
    local normalcol = LEVELRANGE_COLORS.None;
    local levelscol = LEVELRANGE_COLORS.Levels;

    local levels = nil;
    local actualside = nil;
    local flevel = nil;

    if (LEVELRANGE_RANGES[zoneName]) then
        local _, faction = UnitFactionGroup("player");
        local min = LEVELRANGE_RANGES[zoneName][1];
        local max = LEVELRANGE_RANGES[zoneName][2];
        local side = LEVELRANGE_RANGES[zoneName][3];

        if (side == lTYPE_CONTESTED) then
            title = LEVELRANGE_COLORS.Contested;
            actualside = lTYPE_CONTESTED;
        else
            if (faction == side) then
                title = LEVELRANGE_COLORS.Friendly;
                actualside = LEVELRANGE_FRIENDLY;
            else
                title = LEVELRANGE_COLORS.Hostile;
                actualside = LEVELRANGE_HOSTILE;
            end
        end
        levels = string.format(LEVELRANGE_LEVELS, min, max);
    end

    -- Determine fishing level Requirement
    if (LEVELRANGE_FISHING[zoneName]) then
        local fmin = LEVELRANGE_FISHING[zoneName][1];
        flevel = string.format(LEVELRANGE_FLEVEL, fmin);
    end

    -- Start making the Tooltip

    -- Show the zone title and add level range if known
    LevelRangeTooltip:SetText(zoneName, normalcol.r, normalcol.g, normalcol.b);
    if levels then
        LevelRangeTooltip:AddLine(levels, levelscol.r, levelscol.g, levelscol.b);
    end

    -- Show fishing level requirement if desired
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showFishing == true) then
        if flevel then
            LevelRangeTooltip:AddLine(flevel, levelscol.r, levelscol.g, levelscol.b);
        end
    end

    local survival = woodcuttingRequirements[zoneName];
    if survival and LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showSurvival then
        LevelRangeTooltip:AddLine(string.format(LEVELRANGE_SURVIVAL_MINIMUM, survival), levelscol.r, levelscol.g, levelscol.b);
    end

    -- Show diplomacy if known and if wanted
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showPvP == true) then
        if actualside then
            LevelRangeTooltip:AddLine(actualside, title.r, title.g, title.b);
        end
    end

    -- Add instance info if wanted
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showInstances == true) then
        if (LEVELRANGE_INSTANCES[zoneName]) then
            LevelRangeTooltip:AddLine(" ");
            LevelRangeTooltip:AddLine(LEVELRANGE_INSTANCESTEXT);
            getInstanceLevels(zoneName, LevelRangeTooltip);
        end
    end
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showRaids == true) then
        if (LEVELRANGE_RAIDS[zoneName]) then
            LevelRangeTooltip:AddLine(" ");
            LevelRangeTooltip:AddLine(LEVELRANGE_RAIDSTEXT);
            getRaidLevels(zoneName, LevelRangeTooltip);
        end
    end

    -- This stuff seems to get reset each time
    -- LevelRangeTooltip:SetBackdropColor(0, 0, 0, 0.8);
    LevelRangeTooltip:SetBackdropBorderColor(1, 1, 1, 1);
    LevelRangeTooltip:ClearAllPoints();
    LevelRangeTooltip:SetPoint("BOTTOMLEFT", "WorldMapDetailFrame", "BOTTOMLEFT", 0, 0);

    -- Only show if there is level information
    if levels then
        LevelRangeTooltip:Show();
    else
        LevelRangeTooltip:Hide();
    end

    -- Now go ahead and put the tooltip into the right location
    LevelRangeTooltip:ClearAllPoints();
    LevelRangeTooltip:SetPoint("BOTTOMLEFT", WorldMapDetailFrame);

    if (FlightMapFrame) then
        LevelRangeTooltip:ClearAllPoints();
        LevelRangeTooltip:SetPoint("BOTTOMRIGHT", "WorldMapDetailFrame",
                "BOTTOMRIGHT", 0, 0);
    end

end

-- Last drawn info for tooltip
lLR_CurrentZone = nil;
lLR_CurrentArea = nil;
local lLR_OldUpdate = function() end;

-- Replacement function to draw all the extra goodies of LevelRange
function LevelRange_WorldMapButton_OnUpdate(arg1)
    lLR_OldUpdate(arg1);

    local areaNameRaw = WorldMapFrame.areaName or "";
    local _, _, areaNameTrimmed = string.find(areaNameRaw, "^%s*(.-)%s*$"); -- 2.0.7: Fixed code added in 2.0.6 to trim whitespace to deal with patch 1.18 bug for Northwind zone: In-game name contains trailing space 'Northwind '.
    local zoneNum = GetCurrentMapZone();

    -- Zone name equivalence map
    if LEVELRANGE_SUBZONES[areaNameTrimmed] then
        areaNameTrimmed = LEVELRANGE_SUBZONES[areaNameTrimmed];
    end

    -- Bail out if nothing has changed
    if zoneNum == lLR_CurrentZone and areaNameRaw == lLR_CurrentArea then
        return;
    else
      lLR_CurrentZone = zoneNum;
      lLR_CurrentArea = areaNameRaw;
    end

    -- Continent or zone map?
    if zoneNum == 0 then
        lUpdateTooltip(areaNameTrimmed);
    else
        lUpdateTooltip(nil);            -- hide it
    end
end


--------------------------------------------------------------------------------------------------
-- Print Message Functions
--------------------------------------------------------------------------------------------------

function printMSG(msg)
   DEFAULT_CHAT_FRAME:AddMessage("|CF4FFFF4FLevelRange|r: " .. msg, 1, 1, 1);
end

function printHELPMSG(msg)
   DEFAULT_CHAT_FRAME:AddMessage("|CF4FF4F4FLevelRange Help|r: " .. msg, 1, 1, 1);
end

function printOPTION(msg, status, r, g, b)
   DEFAULT_CHAT_FRAME:AddMessage("|CF4FFFF4F" .. msg .. ":|r " .. status, r or 1, g or 1, b or 1);
end


--------------------------------------------------------------------------------------------------
-- Slash Command Functions
--------------------------------------------------------------------------------------------------

-- Command
function LevelRange_GetCmd(msg)
    if msg then
        local a,b,c=strfind(msg, "(%S+)"); -- contiguous string of non-space characters
        if a then
            return c, strsub(msg, b+2);
        else
            return "";
        end
    end
end

local function setSurvivalShown(shown)
    LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showSurvival = shown;
    LevelRange.Opts.showSurvival = shown;
    getglobal("LevelRangeOptionsFrameOpt6"):SetChecked(shown);
    lLR_CurrentArea = nil;

    local status = shown and LEVELRANGE_ON or LEVELRANGE_OFF;
    local color = shown and LEVELRANGE_COLORS.ON or LEVELRANGE_COLORS.OFF;
    printOPTION(LEVELRANGE_OPTIONS[6].label, status, color.r, color.g, color.b);
end

-- Handler
function LevelRange_SlashHandler(msg)
    local Cmd, SubCmd = LevelRange_GetCmd(msg); -- call to above function
    if (Cmd == "help") then
        showHelp();

    elseif (Cmd == "list") then
        printInstances();

    -- Toggle LevelRange tooltip
    elseif (Cmd == "toggle") then
        toggleLevelRange();

    -- Toggle LevelRange showing instances
    elseif (Cmd == "instances") then
        toggleInstances();

    -- Toggle fishing level requirement on tooltip
    elseif (Cmd == "fishing") then
        toggleFishing();

    elseif (Cmd == "survival") then
        setSurvivalShown(not LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showSurvival);

    elseif (Cmd == "") then
        if (LevelRangeOptionsFrame:IsVisible()) then
            HideUIPanel(LevelRangeOptionsFrame);
        else
            ShowUIPanel(LevelRangeOptionsFrame);
        end

    -- Wrong command so show help
    else
        showHelp();
    end
end

function printInstances()
    return;
end

function showHelp()
    printHELPMSG(LEVELRANGE_HELP0);
    printHELPMSG(LEVELRANGE_HELP1);
    printHELPMSG(LEVELRANGE_HELP2);
    printHELPMSG(LEVELRANGE_HELP3);
    printHELPMSG(LEVELRANGE_HELP4);
    printHELPMSG(LEVELRANGE_HELP5);
    printHELPMSG(LEVELRANGE_HELP7);
end


--------------------------------------------------------------------------------------------------
-- Toggles
--------------------------------------------------------------------------------------------------

function toggleLevelRange()
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showLevelRange == false) then
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showLevelRange = true;
       printOPTION(LEVELRANGE_TOGGLESHOW, LEVELRANGE_ENABLED, LEVELRANGE_COLORS.ON.r, LEVELRANGE_COLORS.ON.g, LEVELRANGE_COLORS.ON.b);
    else
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showLevelRange = false;
       printOPTION(LEVELRANGE_TOGGLESHOW, LEVELRANGE_DISABLED, LEVELRANGE_COLORS.OFF.r, LEVELRANGE_COLORS.OFF.g, LEVELRANGE_COLORS.OFF.b);
    end
end

function toggleInstances()
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showInstances == false) then
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showInstances = true;
       printOPTION(LEVELRANGE_TOGGLEINSTANCES, LEVELRANGE_ON, LEVELRANGE_COLORS.ON.r, LEVELRANGE_COLORS.ON.g, LEVELRANGE_COLORS.ON.b);
    else
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showInstances = false;
       printOPTION(LEVELRANGE_TOGGLEINSTANCES, LEVELRANGE_OFF, LEVELRANGE_COLORS.OFF.r, LEVELRANGE_COLORS.OFF.g, LEVELRANGE_COLORS.OFF.b);
    end
end

function toggleRaids()
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showRaids == false) then
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showRaids = true;
       printOPTION(LEVELRANGE_TOGGLERAIDS, LEVELRANGE_ON, LEVELRANGE_COLORS.ON.r, LEVELRANGE_COLORS.ON.g, LEVELRANGE_COLORS.ON.b);
    else
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showRaids = false;
       printOPTION(LEVELRANGE_TOGGLERAIDS, LEVELRANGE_OFF, LEVELRANGE_COLORS.OFF.r, LEVELRANGE_COLORS.OFF.g, LEVELRANGE_COLORS.OFF.b);
    end
end

function togglePvP()
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showPvP == false) then
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showPvP = true;
       printOPTION(LEVELRANGE_TOGGLEPVP, LEVELRANGE_ON, LEVELRANGE_COLORS.ON.r, LEVELRANGE_COLORS.ON.g, LEVELRANGE_COLORS.ON.b);
    else
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showPvP = false;
       printOPTION(LEVELRANGE_TOGGLEPVP, LEVELRANGE_OFF, LEVELRANGE_COLORS.OFF.r, LEVELRANGE_COLORS.OFF.g, LEVELRANGE_COLORS.OFF.b);
    end
end

function toggleFishing()
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showFishing == false) then
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showFishing = true;
       printOPTION(LEVELRANGE_TOGGLEFISHING, LEVELRANGE_ON, LEVELRANGE_COLORS.ON.r, LEVELRANGE_COLORS.ON.g, LEVELRANGE_COLORS.ON.b);
    else
       LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showFishing = false;
       printOPTION(LEVELRANGE_TOGGLEFISHING, LEVELRANGE_OFF, LEVELRANGE_COLORS.OFF.r, LEVELRANGE_COLORS.OFF.g, LEVELRANGE_COLORS.OFF.b);
    end
end


--------------------------------------------------------------------------------------------------
-- Instance and Raid Information
--------------------------------------------------------------------------------------------------

function getInstanceLevels(zoneName, theTooltip)
    if (LEVELRANGE_INSTANCES[zoneName]) then
        if (LEVELRANGE_INSTANCES[zoneName][1]) then
            theTooltip:AddDoubleLine("|CFFcFcFcF" .. LEVELRANGE_INSTANCES[zoneName][1] .. "|r", "|CFFcFcFcF" .. LEVELRANGE_INSTANCES[zoneName][2] .. "|r");
        end
        if (LEVELRANGE_INSTANCES[zoneName][3]) then
            theTooltip:AddDoubleLine("|CFFcFcFcF" .. LEVELRANGE_INSTANCES[zoneName][3] .. "|r", "|CFFcFcFcF" .. LEVELRANGE_INSTANCES[zoneName][4] .. "|r");
        end
        if (LEVELRANGE_INSTANCES[zoneName][5]) then
            theTooltip:AddDoubleLine("|CFFcFcFcF" .. LEVELRANGE_INSTANCES[zoneName][5] .. "|r", "|CFFcFcFcF" .. LEVELRANGE_INSTANCES[zoneName][6] .. "|r");
        end
    end
end

function getRaidLevels(zoneName, theTooltip)
    if (LEVELRANGE_RAIDS[zoneName]) then
        if (LEVELRANGE_RAIDS[zoneName][1]) then
            theTooltip:AddDoubleLine("|CFFcFcFcF" .. LEVELRANGE_RAIDS[zoneName][1] .. "|r", "|CFFcFcFcF" .. LEVELRANGE_RAIDS[zoneName][2] .. "|r");
        end
        if (LEVELRANGE_RAIDS[zoneName][3]) then
            theTooltip:AddDoubleLine("|CFFcFcFcF" .. LEVELRANGE_RAIDS[zoneName][3] .. "|r", "|CFFcFcFcF" .. LEVELRANGE_RAIDS[zoneName][4] .. "|r");
        end
    end
end


--------------------------------------------------------------------------------------------------
-- Options Frame
--------------------------------------------------------------------------------------------------

local function LR_EnableCheckBox(button, checked)
    button:Enable();
    button:SetChecked(checked);
    local label = getglobal(button:GetName() .. "Text");
    if label then label:SetTextColor(1, 1, 1); end
end

local function LR_DisableCheckBox(button)
    button:Disable();
    local label = getglobal(button:GetName() .. "Text");
    if label then label:SetTextColor(0.5, 0.5, 0.5); end
end

-- OnShow of options frame
function LevelRangeOptionsFrame_OnShow()
    -- Set localised strings
    LevelRangeOptionsFrameClose:SetText(LEVELRANGE_OPTIONS_CLOSE);
    LevelRangeOptionsFrameTitle:SetText(LEVELRANGE_OPTIONS_TITLE);

    -- Set up options from localised data
    local base = "LevelRangeOptionsFrame"
    loadSettings();
    for optid, option in pairs(LEVELRANGE_OPTIONS) do
        local name = base .. "Opt" .. optid;
        local button = getglobal(name);
        local label = getglobal(name .. "Text");
        LR_EnableCheckBox(button, LevelRange.Opts[option.option]);

        -- Simple stuff
        label:SetText(option.label);
        button.tooltipText = option.tooltip;
        button.option = option.option;
        button.children = option.children or {};
    end

    for _, option in pairs(LEVELRANGE_OPTIONS) do
        -- Enable/disable any children
        for _, child in ipairs(option.children or {}) do
            local other = getglobal(base .. "Opt" .. child);
            if other then
                if LevelRange.Opts[option.option] then
                    LR_EnableCheckBox(other,
                        LevelRange.Opts[LEVELRANGE_OPTIONS[child].option]);
                else
                    LR_DisableCheckBox(other);
                end
            end
        end
    end
end

-- OnHide of options frame
function LevelRangeOptionsFrame_OnHide()
    return;
end

-- OnClick of options button
function LevelRangeOptionsCheckButton_OnClick()
    local checked = this:GetChecked() and true or false;

    if (this.option == "showLevelRange") then
        toggleLevelRange(this);
    elseif (this.option == "showInstances") then
        toggleInstances();
    elseif (this.option == "showRaids") then
        toggleRaids();
    elseif (this.option == "showPvP") then
        togglePvP();
    elseif (this.option == "showFishing") then
        toggleFishing();
    elseif (this.option == "showSurvival") then
        setSurvivalShown(checked);
    end

    LevelRange.Opts[this.option] = checked;
    lLR_CurrentArea = nil;

    local base = "LevelRangeOptionsFrame";
    for _, child in ipairs(this.children) do
        local other = getglobal(base .. "Opt" .. child);
        if other then
            if LevelRange.Opts[this.option] then
                LR_EnableCheckBox(other,
                    LevelRange.Opts[LEVELRANGE_OPTIONS[child].option]);
            else
                LR_DisableCheckBox(other);
            end
        end
    end
end

-- Load Settings
function loadSettings()
    local settings = LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME];
    for optid, option in pairs(LEVELRANGE_OPTIONS) do
        local checked = settings[option.option];
        if checked ~= nil then
            local button = getglobal("LevelRangeOptionsFrameOpt" .. optid);
            button:SetChecked(checked);
            LevelRange.Opts[option.option] = checked;
        end
    end
end


--------------------------------------------------------------------------------------------------
-- Initialize Functions
--------------------------------------------------------------------------------------------------

function LevelRange_OnLoad()
    -- Override the world map function
    lLR_OldUpdate = WorldMapButton_OnUpdate;
    WorldMapButton_OnUpdate = LevelRange_WorldMapButton_OnUpdate;

    -- Setup slash commands
    SlashCmdList["LEVELRANGE"] = LevelRange_SlashHandler;
    SLASH_LEVELRANGE1 = "/" .. LEVELRANGE_SLASH1;
    SLASH_LEVELRANGE2 = "/" .. LEVELRANGE_SLASH2;

    -- Reload UI Commands
    SlashCmdList["RELOADUI"] = ReloadUI;
    SLASH_RELOADUI1 = "/rui";
    SLASH_RELOADUI2 = "/reloadui";

    -- LevelRange is loaded
    printMSG(LEVELRANGE_LOADEDPREFIX .. LEVELRANGE_VERSION .. LEVELRANGE_LOADEDSUFFIX)
    this:RegisterEvent("ADDON_LOADED");
    this:RegisterEvent("VARIABLES_LOADED");
    this:RegisterEvent("PLAYER_ENTERING_WORLD");
end

function LevelRange_Initialize()
    -- Make sure LevelRangeSettings is ready
    if (not LevelRangeSettings) then
        LevelRangeSettings = { };
    end

    if (not LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME]) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME] = { };
    end


    -- LevelRange Toggle
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showLevelRange == nil) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showLevelRange = DEFAULT_LEVELRANGE_SHOW;
    end

    -- Instances Toggle
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showInstances == nil) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showInstances = DEFAULT_LEVELRANGE_SHOWINSTANCE;
    end

    -- Raids Toggle
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showRaids == nil) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showRaids = DEFAULT_LEVELRANGE_SHOWRAIDS;
    end

    -- PvP Toggle
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showPvP == nil) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showPvP = DEFAULT_LEVELRANGE_SHOWPVP;
    end

    -- fishing Toggle
    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showFishing == nil) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showFishing = DEFAULT_LEVELRANGE_SHOWFISHING;
    end

    if (LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showSurvival == nil) then
        LevelRangeSettings[LEVELRANGE_REALMPLAYERNAME].showSurvival = DEFAULT_LEVELRANGE_SHOWSURVIVAL;
    end

end

function LevelRange_OnEvent(event)
    if (event == "VARIABLES_LOADED") then
        LevelRange_Initialize();
    end
end
