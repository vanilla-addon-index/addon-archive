local f=assert(io.open('tests/test_stage1.lua','r')); local source=f:read('*a'); f:close()
local boundary=assert(string.find(source,'-- Load the entire real cache module',1,true))
local environment,loadIn,extract,run=assert(loadstring(string.sub(source,1,boundary-1)..' return environment, loadIn, extract, run'))()
local e=environment(false)
-- Deliberately offset parent; height is NOT its absolute top coordinate.
e.UIParent={GetEffectiveScale=function() return 0.8 end,GetHeight=function() return 900 end,
 GetLeft=function() return 40 end,GetBottom=function() return 70 end,GetTop=function() return 970 end}
local create=e.CreateFrame
e.CreateFrame=function(kind,name,parent)
 local frame=create(kind,name)
 function frame:SetMovable() end
 function frame:SetWidth(v) self.width=v end
 function frame:SetHeight(v) self.height=v end
 function frame:SetFrameStrata() end
 function frame:SetBackdrop() end
 function frame:SetBackdropBorderColor() end
 function frame:EnableMouse() end
 function frame:ClearAllPoints() end
 function frame:SetPoint(_,relative,point,x,y) self.relative=relative; self.relativePoint=point; self.x=x; self.y=y end
 function frame:GetLeft() return self.relative:GetLeft()+self.x end
 function frame:GetTop() return (self.relativePoint=='BOTTOMLEFT' and self.relative:GetBottom() or self.relative:GetTop())+self.y end
 function frame:Hide() self.shown=false; if self.scripts.OnHide then self.scripts.OnHide() end end
 function frame:Show() self.shown=true end
 function frame:StartMoving() self.moving=true end
 function frame:StopMovingOrSizing() self.moving=false end
 function frame:SetUserPlaced() end
 return frame
end
local locked={}; local modifier='None'
e.PuppeteerSettings={IsFrameLocked=function(name) return locked[name] end}
e.PTUtil.GetKeyModifier=function() return modifier end
e.PTOptions.FrameDrag={AltMoveKey='Shift',MoveAll=false}
local groups={}; e.Puppeteer.UnitFrameGroups=groups
local fractions={TOPLEFT={0,1},TOP={0.5,1},TOPRIGHT={1,1},LEFT={0,0.5},CENTER={0.5,0.5},RIGHT={1,0.5},BOTTOMLEFT={0,0},BOTTOM={0.5,0},BOTTOMRIGHT={1,0}}
local function group(name,scale,left,top,anchor,visible)
 local fraction=fractions[anchor]
 local frame={scale=scale,w=100,h=60,moves=0,anchor=anchor}
 frame.x=left-e.UIParent:GetLeft()/scale+fraction[1]*frame.w
 frame.y=top-e.UIParent:GetTop()/scale-(1-fraction[2])*frame.h
 function frame:GetEffectiveScale() return self.scale*0.8 end
 function frame:GetLeft() return e.UIParent:GetLeft()/self.scale+self.x-fraction[1]*self.w end
 function frame:GetTop() return e.UIParent:GetTop()/self.scale+self.y+(1-fraction[2])*self.h end
 function frame:GetWidth() return self.w end
 function frame:GetHeight() return self.h end
 function frame:IsVisible() return visible end
 function frame:GetPoint() return self.anchor,e.UIParent,'TOPLEFT',self.x,self.y end
 function frame:ClearAllPoints() end
 function frame:SetPoint(a,relative,point,x,y) self.moves=self.moves+1; assert(a==anchor and relative==e.UIParent and point=='TOPLEFT'); self.x=x; self.y=y end
 function frame:SetUserPlaced() end
 function frame:StartMoving() error('real frame moved during drag') end
 local g={name=name,GetContainer=function() return frame end}; groups[name]=g
 return g,frame
end
local a,af=group('a',1,100,800,'TOPLEFT',true)
local b,bf=group('b',2,200,300,'BOTTOMRIGHT',true)
local c,cf=group('c',1,50,400,'CENTER',true); locked.c=true
local d,df=group('d',1,50,400,'CENTER',false)
loadIn('core/FrameDrag.lua',e)
local p=e.Puppeteer; local mover=e.frames.PTFrameDragOutlineMover
local function shift(dx,dy) mover.x=mover.x+dx; mover.y=mover.y+dy end
local function checkDrop(g)
 local outline=g.dragOutlineRecord.outline
 local x,y=outline:GetLeft(),outline:GetTop()
 p.StopFrameDrag()
 local frame=g:GetContainer(); local scale=frame:GetEffectiveScale()/0.8
 assert(math.abs(frame:GetLeft()*scale-x)<0.00001 and math.abs(frame:GetTop()*scale-y)<0.00001)
end
p.StartFrameDrag(a); assert(mover.moving and af.moves==0 and bf.moves==0)
assert(mover:GetTop()==af:GetTop() and a.dragOutlineRecord.outline:GetTop()==af:GetTop())
shift(20,-30); checkDrop(a); assert(af:GetLeft()==120 and af:GetTop()==770 and bf.moves==0)
assert(not mover.shown and not af.isMoving)
p.StopFrameDrag(); assert(af.moves==1)
modifier='Shift'; p.StartFrameDrag(a); assert(b.dragOutlineRecord.outline.width==200)
shift(40,20); local bx,by=b.dragOutlineRecord.outline:GetLeft(),b.dragOutlineRecord.outline:GetTop()
p.FrameDragGroupHidden(b)
assert(af:GetLeft()==160 and af:GetTop()==790 and bf:GetLeft()*2==bx and bf:GetTop()*2==by)
assert(cf.moves==0 and df.moves==0 and not mover.moving)
locked.a=true; p.StartFrameDrag(a); assert(not mover.moving); locked.a=nil
p.StartFrameDrag(a); shift(10,10); mover:Hide(); assert(not af.isMoving and not mover.moving)
e.PTOptions.FrameDrag.MoveAll=true; modifier='Shift'; local before=bf.moves
p.StartFrameDrag(a); checkDrop(a); assert(bf.moves==before)
-- Every saved anchor, repeated drags, no-op drop, and mixed effective scales.
for anchor in pairs(fractions) do
 for _,scale in ipairs({0.7,1,1.5,2}) do
  local g,frame=group('test',scale,200,400,anchor,true)
  p.StartFrameDrag(g); checkDrop(g)
  for i=1,3 do p.StartFrameDrag(g); shift(17,-83); checkDrop(g) end
 end
end
print('PASS: preview/drop equality, offset parent, all nine anchors, repeated/no-op drags, mixed scales, single/bulk and hide cleanup')

-- Disposal reclaims the entry-owned timing table, not a borrowed timer alias.
do
 local e=environment(false); e.PTUnit={}; e.compost=e.PTPool
 e.ReleaseArrayMap=function() end; e.util={CompostReclaim=function() end}
 run(extract('libs/PTUnit.lua','function PTUnit:Dispose()', 'function PTUnit:UpdateAll()'),e)
 local owned={duration=10}; local borrowed={duration=20}
 local cache={BuffEntries={{classicTime=owned,time=borrowed}},DebuffEntries={{time=borrowed}}}
 e.PTUnit.Dispose(cache)
 assert(next(owned)==nil and borrowed.duration==20)
end
print('PASS: aura disposal reclaims owned classicTime and preserves borrowed timing data')

-- Regression: index 25 of 40 previously skipped all trailing enemy cleanup.
do
 local e=environment(true); local p=e.Puppeteer
 e.PTUtil.CanClientGetPreciseDistance=function() return false end
 p.CustomUnitsMap={enemy={}}; p.CustomUnitGUIDMap={}
 for i=1,40 do local unit='enemy'..i; p.CustomUnitsMap.enemy[i]=unit; p.CustomUnitGUIDMap[unit]=unit end
 local last=25
 e.UnitCanAttack=function() return true end
 e.UnitHealth=function(unit) return tonumber(string.sub(unit,6))<=last and 1 or 0 end
 e.UnitIsConnected=function() return true end; e.UnitExists=function() return true end
 e.UnitAffectingCombat=function() return true end
 p.RegisterCustomUnits=function() end
 p.SetCustomUnitGuid=function(unit,value) p.CustomUnitGUIDMap[unit]=value end
 loadIn('core/EnemyTracker.lua',e)
 p.SetEnemyTrackingEnabled(true); e.now=1; e.frames.PTEnemyUpdater:GetScript('OnUpdate')()
 assert(p.CustomUnitGUIDMap.enemy25 and not p.CustomUnitGUIDMap.enemy26 and not p.CustomUnitGUIDMap.enemy40)
 last=0; e.now=2; e.frames.PTEnemyUpdater:GetScript('OnUpdate')(); assert(not next(p.CustomUnitGUIDMap))
end
print('PASS: enemy trailing cleanup after slot 25 of 40 and after the final relevant unit disappears')

-- Real cast-icon methods share the native frame handler, clear only their own
-- registration, and handle zero-duration/zero-health inputs without NaNs.
do
 local e=environment(false)
 e.PTGuiComponent={Extend=function() return {} end}
 e.PTGuiLib={RegisterComponent=function() end}
 e.PTUtil.GetClass=function() return 'PRIEST' end
 e.PTUtil.GetClassColor=function() return 1,1,1 end
 e.PTUtil.ResurrectionSpellsSet={}
 e.PTUtil.KeyOf=function(t,v) for k,value in pairs(t) do if value==v then return k end end end
 e.Puppeteer.GetUnitAssignedRole=function() end
 e.Puppeteer.print=function() error('debug output with Debug disabled') end
 e.PTUnitProxy={UnitIsUnit=function() return false end,UnitExists=function() return false end}
 loadIn('gui/component/uf/CastIcon.lua',e)
 local noop=function() end
 local region=setmetatable({}, {__index=function() return noop end})
 local function icon()
  local h={SetAlpha=noop}; local i=setmetatable({icon=region,border=region,castOrder=region,overhealIndicator=region,progressOverlay=region,progressEdge=region,super={OnDispose=noop}}, {__index=e.PTCastIcon})
  function i:GetHandle() return h end
  function i:SetScript(_,fn,noSelf) assert(fn==nil or noSelf); h.update=fn end
  function i:SetParent() end
  function i:SetSize(size) assert(size==size and size==9) end
  function i:SetPoint() end
  function i:Update() self.updates=(self.updates or 0)+1 end
  return i,h
 end
 local a,ah=icon(); local b,bh=icon()
 local frame={owningGroup={units={}},overlayContainer={}}
 a:Start('Heal','texture',0,'caster',0,frame)
 b:Start('Heal','texture',2,'caster',0,frame)
 assert(ah.update==bh.update and a:GetProgress()==1)
 e.this=bh; bh.update(); assert(b.updates==1 and not a.updates)
 a:OnDispose(); assert(not ah.ptCastIcon and not ah.update)
 -- Disposing the older icon must not clear the newer caster registration.
 e.arg1='caster'; e.arg2=1000
 e.frames.PTPushbackTracker:GetScript('OnEvent')(); assert(b.endTime==3)
 e.now=10; b:End(true); assert(b.endTime==10.2 and b.state=='FADING')
 b:OnDispose(); assert(not bh.ptCastIcon)
end
print('PASS: shared cast-icon callback, guarded debug output, empty groups, zero duration, fade time and disposal ownership')

-- Exercise the real health renderer as a frame changes resurrection state.
do
    local e = environment(false)
    local exists, connected, ghost, incoming, feign, fake = true, true, false, false, false, false
    local health = 0
    local function noop() end
    e.PTUnitFrame = {}
    e.UnitExists = function() return exists end
    e.UnitIsConnected = function() return connected end
    e.UnitIsGhost = function() return ghost end
    e.colorize = function(s, r, g, b)
        if s == "DEAD" then assert(r == 1 and g == 0.3 and b == 0.3) end
        return s
    end
    local cache = {
        IsBeingResurrected = function() return incoming end,
        HasBuffIDOrName = function(_, id) return id == 5384 and feign end
    }
    local icon = {
        IsShown = function(self) return self.shown end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end
    }
    local label = {SetText = noop}
    local healthText = {SetText = function(self, value) self.value = value end}
    local profile = {NameText = {}, FlashThreshold = 100}
    local ui = setmetatable({
        unit = "target", fakeStats = {online = true}, lastHealthPercent = 0,
        resurrectionIcon = icon, healthText = healthText, missingHealthText = label, nameText = label,
        powerBar = {SetValue = noop}, GetProfile = function() return profile end,
        IsFake = function() return fake end, IsEnemy = function() return false end,
        IsPlayer = function() return true end, GetName = function() return "Target" end,
        GetCurrentHealth = function() return health end, GetMaxHealth = function() return 100 end,
        ColorizeText = function(_, s) return s end, GetCache = function() return cache end,
        ApplyNumberColor = noop, UpdateOpacity = noop, AdjustHealthPosition = noop,
        SetHealthBarValue = noop, ShouldShowMissingHealth = function() return false end
    }, {__index = e.PTUnitFrame})
    run(extract("PTUnitFrame.lua", "function PTUnitFrame:UpdateResurrectionIcon(", "local greenToRedColors"), e)
    ui:UpdateHealth(); assert(not icon:IsShown() and healthText.value == "DEAD")
    incoming = true; ui:UpdateHealth(); assert(icon:IsShown() and healthText.value == "")
    incoming = false; ui:UpdateHealth(); assert(not icon:IsShown() and healthText.value == "DEAD")
    incoming = true; ui:UpdateHealth(); assert(icon:IsShown())
    health = 100; ui:UpdateHealth(); assert(not icon:IsShown())
    ghost = true; ui:UpdateHealth(); assert(icon:IsShown() and healthText.value == "")
    exists = false; ui:UpdateHealth(); assert(not icon:IsShown())
    exists = true; ui:UpdateHealth(); assert(icon:IsShown())
    connected = false; ui:UpdateHealth(); assert(not icon:IsShown())
    connected, ghost, health = true, false, 0
    feign = true; ui:UpdateHealth(); assert(not icon:IsShown())
    feign, fake = false, true
    ui:UpdateHealth(); assert(not icon:IsShown())
end
print("PASS: resurrection icon follows the health renderer across cast, revival, ghost, missing, offline, feign and test states")

-- The position provider can briefly give only one coordinate during roster changes.
do
    local e = environment(true)
    local targetZ, playerZ, cameraY = 12, 0, 5
    local fallbackZ
    local enemy = false
    local distance = 50
    e.VanillaUtils = true
    e.modulo = math.mod
    e.GetPlayerFacing = function() return -math.pi end
    e.SuperWoW = true
    e.UnitXP = function(operation, unit)
        if operation == "cameraPosition" then return 0, cameraY end
        if unit == "player" then return 0, playerZ end
        assert(unit == "resolved-guid")
        return 10, targetZ
    end
    e.UnitPosition = function(unit)
        if unit == "player" then return nil end
        assert(unit == "resolved-guid")
        return 10, fallbackZ
    end
    run(extract("libs/Util.lua", "function GetUnitPosition(", "-- Returns whether unit is in sight"), e)
    run(extract("libs/Util.lua", "function GetUnitDirection(", "function CanClientGetAuraIDs()"), e)
    e.util = e
    e.EnabledModFeatures = {["Friendly Position"] = true}
    e.UnitExists = function() return true end
    e.UnitIsDead = function() return false end
    e.UnitCanAttack = function() return enemy end
    local cache = {GetDistance = function() return distance end}
    e.PTUnit = {Get = function() return cache end}
    local arrow = {
        SetGradientColors = function() end, SetSize = function() end,
        SetPoint = function() end, SetFrameLevel = function() end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        GetParent = function(self) return self.parent end,
        SetParent = function(self, parent) self.parent = parent end,
        SetDirection = function(self, angle)
            assert(type(angle) == "number")
            self.direction = angle
        end
    }
    e.PTGuiLib = {Get = function() return arrow end}
    local file = assert(io.open("PTUnitFrame.lua", "r"))
    local source = file:read("*a")
    file:close()
    run(string.sub(source, assert(string.find(source, "-- Out of Range Arrow", 1, true))), e)
    e.Puppeteer.Mouseover = "focus1"
    e.Puppeteer.MouseoverFrame = {
        GetOutOfRangeThreshold = function() return 30 end,
        GetResolvedUnit = function() return "resolved-guid" end,
        overlayContainer = {GetFrameLevel = function() return 1 end}
    }
    e.Puppeteer.SetOutOfRangeArrowEnabled(true)
    local update = e.frames.PTArrowUpdater:GetScript("OnUpdate")
    update(); assert(arrow.shown)
    local cameraDirection = arrow.direction
    targetZ, fallbackZ = nil, 12
    update(); assert(arrow.shown and arrow.direction == cameraDirection)
    fallbackZ = nil; update(); assert(not arrow.shown)
    targetZ, playerZ = 12, nil; update(); assert(not arrow.shown)
    playerZ, cameraY = 0, nil
    update(); assert(arrow.shown and arrow.direction == e.GetFacingAngle("resolved-guid"))
    assert(arrow.direction ~= cameraDirection)
    cameraY = 5; update(); assert(arrow.shown)
    enemy, distance = true, 20
    update(); assert(arrow.shown)
    e.GetPlayerFacing = function() return nil end
    update(); assert(not arrow.shown)
end
print("PASS: range arrow uses SuperWoW and player-facing fallbacks and hides when positions are unavailable")

-- A delayed login scan catches player aura data that arrives after the roster refresh.
do
    local e = environment(false)
    local p = e.Puppeteer
    local scans, redraws = 0, 0
    local enabled = true
    e.PTOptions.DisablePartyFrames = {}
    e.PTUtil.IsClassicAPIActive = function(feature) return enabled and feature == "AuraSlots" end
    e.PTUtil.MarkSpellCostCacheDirty = function() end
    p.CheckGroup = function() end
    p.PromptHealersMateImport = function() end
    p.ReapplySpellsTooltip = function() end
    local playerFrame = {IsActive = function() return true end}
    p.UnitFrames = function(unit)
        assert(unit == "player")
        local pending = playerFrame
        return function()
            local frame = pending
            pending = nil
            return frame
        end
    end
    p.QueueUnitRender = function(frame, kind)
        assert(frame == playerFrame and kind == "aura")
        redraws = redraws + 1
    end
    local cache = {UpdateAuras = function() scans = scans + 1 end}
    e.PTUnit = {Get = function(unit) assert(unit == "player"); return cache end}
    loadIn("core/EventHandler.lua", e)
    local enterWorld = e.frames.PTEventHandler_PLAYER_ENTERING_WORLD:GetScript("OnEvent")
    local driver = e.frames.PTPlayerAuraRefresh
    enterWorld()
    local update = assert(driver:GetScript("OnUpdate"))
    e.now = 0.25; update(); assert(scans == 0)
    e.now = 0.5; update(); assert(scans == 1 and redraws == 1 and not driver:GetScript("OnUpdate"))
    enabled = false
    enterWorld(); assert(not driver:GetScript("OnUpdate"))
end

-- Keep the engine's localized countdown, with a fallback and caster credit.
do
    local e = environment(false)
    e._G = e
    e.PTUnitFrame = {}
    e.SPELL_TIME_REMAINING_SEC = "%d second remaining"
    e.SPELL_TIME_REMAINING_SEC_P1 = "%d seconds remaining"
    e.SPELL_TIME_REMAINING_MIN_P1 = "%d minutes remaining"
    local nativeTime = "11 minutes remaining"
    local lines
    e.AuraTooltip = {
        GetName = function() return "TestAuraTooltip" end,
        SetOwner = function() end,
        SetUnitAura = function() lines = {"Arcane Intellect", nativeTime} end,
        NumLines = function() return table.getn(lines) end,
        AddLine = function(_, text) table.insert(lines, text) end,
        AddDoubleLine = function(_, left, right) table.insert(lines, left.." | "..right) end,
        Show = function() end
    }
    e.TestAuraTooltipTextLeft2 = {GetText = function() return lines[2] end}
    local ui = {
        GetCache = function() return {Unit = "player"} end,
        GetResolvedUnit = function() return "player" end
    }
    local timing = {startTime = 0, duration = 720, ownerName = "Cacata"}
    local aura = {auraIndex = 1, auraData = {filter = "HELPFUL", time = timing}}
    run(extract("PTUnitFrame.lua", "local function AuraTooltipHasTime(", "local debuffTypeBorderColors"), e)
    e.PTUnitFrame.ApplyAuraTooltip(ui, aura)
    assert(table.getn(lines) == 3 and lines[2] == nativeTime and lines[3] == "Caster: Cacata")
    timing.ownerName = nil
    e.PTUnitFrame.ApplyAuraTooltip(ui, aura)
    assert(table.getn(lines) == 2 and lines[2] == nativeTime)
    nativeTime = nil
    e.PTUnitFrame.ApplyAuraTooltip(ui, aura)
    assert(table.getn(lines) == 2 and lines[2] == "12 minutes remaining")
end
print("PASS: login aura refresh and a single remaining-time line with or without the native tooltip timer")
