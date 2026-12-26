-- Manual-only Fear Ward helper. No event handler or ticker dispatches a cast.
local PC = PriestCompanion
local M = {}
PC.Modules.FearWardAssistant = M
local frame = CreateFrame("Frame")
local settings = { windowScale=0, enabled=false, locked=false, raidOnly=false, groupOnly=false, combatOnly=false, x=125, y=-180 }
local loaded, preferredGUID, spellSlot, spellName = false, nil, nil, "Fear Ward"
local listeners, cooldownBuffer = {}, {}
local elapsed, lastClick = 0, nil
local inCombat = false
local function Truth(v) return v == true or v == 1 end
local function Notify() for _,fn in ipairs(listeners) do fn() end end
local function Save()
    if loaded then PriestCompanionCharDB.fearWardAssistant=settings end
end
local function GUID(unit)
    local fn=UnitGUID or GetUnitGUID
    if type(fn) ~= "function" then return end
    local ok,id=pcall(fn,unit)
    if ok and type(id)=="string" then
        id=string.gsub(string.gsub(string.lower(id),"^0x",""),"^0+","")
        if id~="" then return id end
    end
end
local function ScanSpell()
    spellSlot=nil
    if type(GetSpellName) ~= "function" then return end
    if type(GetSpellInfo)=="function" then
        local ok,name=pcall(GetSpellInfo,6346)
        if ok and type(name)=="string" then spellName=name end
    elseif type(C_Spell)=="table" and type(C_Spell.GetSpellInfo)=="function" then
        local ok,info=pcall(C_Spell.GetSpellInfo,6346)
        if ok and type(info)=="table" and info.name then spellName=info.name end
    end
    for i=1,1024 do
        local name=GetSpellName(i,BOOKTYPE_SPELL or "spell")
        if not name then break end
        if name==spellName or name=="Fear Ward" then spellSlot=i;spellName=name;return end
    end
end
local function Resolve()
    if not settings.targetName then return end
    local units={"player","target"}
    local raid=GetNumRaidMembers()
    local count=raid>0 and raid or GetNumPartyMembers()
    local prefix=raid>0 and "raid" or "party"
    for i=1,count do table.insert(units,prefix..i) end
    for _,unit in ipairs(units) do
        if UnitExists(unit) and UnitName(unit)==settings.targetName
        and (not UnitIsPlayer or Truth(UnitIsPlayer(unit))) then
            local guid=GUID(unit)
            if not preferredGUID or guid==preferredGUID then
                if guid then preferredGUID=guid end
                return unit
            end
        end
    end
end
local function Friendly(unit)
    return unit and UnitExists(unit) and (not UnitIsPlayer or Truth(UnitIsPlayer(unit)))
        and type(UnitCanAssist)=="function" and Truth(UnitCanAssist("player",unit))
end
local function Cooldown()
    if type(C_Spell)=="table" and type(C_Spell.GetSpellCooldown)=="function" then
        local ok,info=pcall(C_Spell.GetSpellCooldown,6346,cooldownBuffer)
        if ok and type(info)=="table" and type(info.startTime)=="number" and type(info.duration)=="number" then
            return info.startTime,info.duration,info.isEnabled,info.modRate or 1
        end
    end
    if spellSlot and type(GetSpellCooldown)=="function" then
        local start,duration,enabled=GetSpellCooldown(spellSlot,BOOKTYPE_SPELL or "spell")
        return start,duration,enabled,1
    end
end
-- Instance map IDs are language-independent. Names cover Vanilla clients
-- without the extended instance ID return; an instance gate excludes outdoors.
function M.ShouldShow()
    if not settings.enabled then return false end
    if settings.groupOnly and GetNumRaidMembers()==0 and GetNumPartyMembers()==0 then return false end
    if settings.combatOnly and not inCombat then return false end
    if not settings.raidOnly then return true end
    local name,kind,mapID
    if type(GetInstanceInfo)=="function" then
        local ok,n,k,_,_,_,_,_,id=pcall(GetInstanceInfo)
        if ok then name,kind,mapID=n,k,tonumber(id) end
    end
    if type(IsInInstance)=="function" then
        local ok,inside=pcall(IsInInstance)
        if not ok or not Truth(inside) then return false end
    elseif kind~="raid" then return false end
    if mapID and mapID>0 then return mapID==309 or mapID==249 or mapID==533 end
    if not name and type(GetRealZoneText)=="function" then name=GetRealZoneText() end
    if not name and type(GetZoneText)=="function" then name=GetZoneText() end
    return name=="Zul'Gurub" or name=="Zul’Gurub" or name=="Naxxramas"
        or (type(name)=="string" and string.find(string.lower(name),"onyxia",1,true)~=nil)
end
function M.GetState(onSelf)
    local state={ enabled=settings.enabled, name=onSelf and UnitName("player") or settings.targetName, spellName=spellName, known=spellSlot~=nil }
    if not settings.enabled then state.reason="Disabled";return state end
    if not spellSlot then state.reason="Fear Ward not learned";return state end
    local unit=onSelf and "player" or Resolve()
    state.unit=unit
    if not unit then state.reason=settings.targetName and "Preferred target unavailable" or "Choose a preferred target";return state end
    if not Friendly(unit) then state.reason="Target must be a friendly player";return state end
    if UnitIsDeadOrGhost("player") or UnitIsDeadOrGhost(unit) then state.reason="Player or target is dead";return state end
    if UnitIsConnected and not Truth(UnitIsConnected(unit)) then state.reason="Target offline";return state end
    if UnitOnTaxi and UnitOnTaxi("player") then state.reason="Player on taxi";return state end
    state.hasWard=PC.Modules.Announcer.HasFearWard(unit)
    local start,duration,enabled,rate=Cooldown()
    state.cooldownStart,state.cooldownDuration,state.modRate=start,duration,rate
    state.cooldownRemaining=(type(start)=="number" and type(duration)=="number" and start>0) and math.max(0,start+duration-GetTime()) or 0
    if state.hasWard then state.reason="Fear Ward active";return state end
    if UnitIsVisible and not Truth(UnitIsVisible(unit)) then state.reason="Target not visible";return state end
    local rangeKnown=false
    if type(C_Spell)=="table" and type(C_Spell.IsSpellInRange)=="function" then
        local ok,inRange=pcall(C_Spell.IsSpellInRange,6346,unit)
        if ok and (inRange==false or inRange==0) then state.reason="Out of range";return state end
        rangeKnown=ok and Truth(inRange)
    end
    if not rangeKnown and type(IsSpellInRange)=="function" then
        local ok,inRange=pcall(IsSpellInRange,spellName,unit)
        if ok and (inRange==false or inRange==0) then state.reason="Out of range";return state end
    end
    if type(UnitInLineOfSight)=="function" then
        local ok,los=pcall(UnitInLineOfSight,unit)
        if ok and los==false then state.reason="Line of sight blocked";return state end
    end
    if start==nil or duration==nil then state.reason="Cooldown unavailable";return state end
    if enabled==false or enabled==0 then state.reason="Spell unavailable";return state end
    if state.cooldownRemaining>0 then state.reason="Cooldown";return state end
    if type(C_Spell)=="table" and type(C_Spell.IsSpellUsable)=="function" then
        local ok,usable,noMana=pcall(C_Spell.IsSpellUsable,6346)
        if ok and Truth(noMana) then state.reason="Not enough mana";return state end
        if ok and (usable==false or usable==0) then state.reason="Spell unavailable";return state end
    elseif type(IsUsableSpell)=="function" then
        local ok,usable,noMana=pcall(IsUsableSpell,spellName)
        if ok and Truth(noMana) then state.reason="Not enough mana";return state end
        if ok and (usable==false or usable==0) then state.reason="Spell unavailable";return state end
    end
    if type(C_Spell)=="table" and type(C_Spell.GetSpellPowerCost)=="function" and type(UnitMana)=="function" then
        local ok,costs=pcall(C_Spell.GetSpellPowerCost,6346)
        if ok and type(costs)=="table" then
            for _,cost in ipairs(costs) do
                if type(cost)=="table" and cost.type==0 and type(cost.cost)=="number" and cost.cost>UnitMana("player") then
                    state.reason="Not enough mana";return state
                end
            end
        end
    end
    state.ready=true;state.reason="Ready - click to cast"
    return state
end
function M.SetTarget(unit)
    if not settings.enabled or not Friendly(unit) then return false,"Select a friendly player first." end
    settings.targetName=UnitName(unit);preferredGUID=GUID(unit)
    Save();Notify();return true
end
function M.ClearTarget() settings.targetName=nil;preferredGUID=nil;Save();Notify() end
function M.Cast(onSelf)
    local state=M.GetState(onSelf == true)
    if not state.ready then return false,state.reason end
    if lastClick and GetTime()-lastClick<0.75 then return false,"Fear Ward just requested" end
    if SpellIsTargeting and SpellIsTargeting() then return false,"Finish the current spell targeting first" end
    -- Always protect an existing ward, independently of announcer preferences.
    if PC.Modules.Announcer.ShouldBlockFearWard(state.unit) or PC.Modules.Announcer.HasFearWard(state.unit) then
        return false,"Fear Ward already active"
    end
    local castGUID=GUID(state.unit)
    if type(C_Spell)=="table" and type(C_Spell.CastAtUnit)=="function" then
        local ok,started=pcall(C_Spell.CastAtUnit,6346,state.unit)
        if not ok or not Truth(started) then return false,"Fear Ward cast declined" end
    else
        if type(CastSpellByName)~="function" or type(TargetUnit)~="function"
        or type(ClearTarget)~="function" or type(TargetLastTarget)~="function" then
            return false,"Manual targeting API unavailable"
        end
        local previous=UnitExists("target")
        local same=previous and UnitName("target")==state.name
            and (not castGUID or GUID("target")==castGUID)
        if not same then
            local ok=pcall(TargetUnit,state.unit)
            if not ok then return false,"Unable to select preferred target" end
        end
        local valid=UnitName("target")==state.name and (not castGUID or GUID("target")==castGUID)
        local ok=false
        if valid then
            ok=pcall(CastSpellByName,spellName)
            if ok and SpellIsTargeting and SpellIsTargeting() then
                if type(SpellTargetUnit)=="function" then pcall(SpellTargetUnit,"target") end
                ok=not SpellIsTargeting()
                if not ok and SpellStopTargeting then SpellStopTargeting() end
            end
        end
        if not same then
            if previous then pcall(TargetLastTarget) else pcall(ClearTarget) end
        end
        if not ok then return false,"Unable to cast on preferred target" end
    end
    lastClick=GetTime();Notify()
    return true
end
local function UpdateTicker()
    frame:SetScript("OnUpdate",nil);elapsed=0
    if M.ShouldShow() then
        frame:SetScript("OnUpdate",function()
            elapsed=elapsed+(arg1 or 0)
            if elapsed>=0.2 then elapsed=0;Notify() end
        end)
    end
end
local function UpdateActivity()
    frame:UnregisterAllEvents();frame:SetScript("OnUpdate",nil);elapsed=0
    if not loaded then frame:RegisterEvent("VARIABLES_LOADED");return end
    if not settings.enabled then Notify();return end
    inCombat=type(UnitAffectingCombat)=="function" and Truth(UnitAffectingCombat("player")) or false
    local events={"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD","SPELLS_CHANGED","SPELL_UPDATE_COOLDOWN","PLAYER_TARGET_CHANGED",
        "PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE","PLAYER_AURAS_CHANGED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST",
        "ZONE_CHANGED_NEW_AREA","ZONE_CHANGED","ZONE_CHANGED_INDOORS"}
    for _,name in ipairs(events) do frame:RegisterEvent(name) end
    pcall(frame.RegisterEvent,frame,"UNIT_AURA")
    UpdateTicker()
    ScanSpell();Notify()
end
-- Seed once from the previously shared scale, then persist independently.
function M.GetWindowScale()
    local scale=tonumber(settings.windowScale)
    if not scale or scale~=scale or scale<0.4 or scale>1.2 then
        local prayer=PC.Modules.PrayerTracker
        scale=prayer and prayer.GetWindowScale(false) or 1
        if loaded then settings.windowScale=scale;Save() end
    end
    return scale
end
function M.SetWindowScale(raw)
    local value=tonumber(raw)
    if not value or value~=value then return false end
    settings.windowScale=math.floor(math.max(0.4,math.min(1.2,value))*20+0.5)/20
    Save();Notify();return true
end
function M.GetOption(key) return settings[key] end
function M.AddListener(fn) table.insert(listeners,fn) end
function M.SetOption(key,value)
    if key~="enabled" and key~="locked" and key~="raidOnly" and key~="groupOnly" and key~="combatOnly" then return end
    settings[key]=value and true or false;Save()
    if key=="enabled" then lastClick=nil;UpdateActivity()
    elseif key=="raidOnly" or key=="groupOnly" or key=="combatOnly" then UpdateTicker();Notify() else Notify() end
end
function M.SetPosition(x,y)
    if type(x)=="number" and type(y)=="number" and x==x and y==y and math.abs(x)<10000 and math.abs(y)<10000 then
        settings.x,settings.y=x,y;Save()
    end
end
function M.ResetPosition() settings.x,settings.y=125,-180;Save();Notify() end
frame:SetScript("OnEvent",function()
    if event=="VARIABLES_LOADED" then
        PriestCompanionCharDB=PriestCompanionCharDB or {}
        local saved=PriestCompanionCharDB.fearWardAssistant
        if type(saved)=="table" then
            for _,k in ipairs({"enabled","locked","raidOnly","groupOnly","combatOnly"}) do if type(saved[k])=="boolean" then settings[k]=saved[k] end end
            settings.windowScale=tonumber(saved.windowScale) or 0
            if type(saved.targetName)=="string" and saved.targetName~="" then settings.targetName=saved.targetName end
            M.SetPosition(tonumber(saved.x) or 125,tonumber(saved.y) or -180)
        end
        loaded=true;M.GetWindowScale();Save();UpdateActivity()
    elseif settings.enabled then
        if event=="PLAYER_REGEN_DISABLED" then inCombat=true
        elseif event=="PLAYER_REGEN_ENABLED" then inCombat=false
        elseif event=="PLAYER_ENTERING_WORLD" then
            inCombat=type(UnitAffectingCombat)=="function" and Truth(UnitAffectingCombat("player")) or false
        end
        if event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then ScanSpell() end
        if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA"
        or event=="ZONE_CHANGED" or event=="ZONE_CHANGED_INDOORS"
        or event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED"
        or event=="PARTY_MEMBERS_CHANGED" or event=="RAID_ROSTER_UPDATE" then UpdateTicker() end
        Notify()
    end
end)
UpdateActivity()
