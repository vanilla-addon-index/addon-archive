import sys
from pathlib import Path
import xml.etree.ElementTree as ET
from lupa.lua51 import LuaRuntime

addon = Path(__file__).resolve().parents[1]
mock = Path(__file__).with_name("mock_wow.lua").read_text(encoding="utf-8-sig")
passed = 0
def run(name, setup, body):
    global passed
    lua = LuaRuntime()
    lua.execute(mock)
    lua.execute(setup)
    lua.execute((addon/"Settings.lua").read_text(encoding="utf-8-sig"))
    lua.execute((addon/"TargetFrameBuff.lua").read_text(encoding="utf-8-sig"))
    lua.execute("TargetFrameBuff_OnLoad(); LoadSettings()")
    lua.execute(body)
    passed += 1
    print("PASS", name)

run("batched scans, reordered icons/timers and fresh tooltip indices",
    'InstallAPI(true); auras.HELPFUL={Aura("A",1,30,130),Aura("B",1,40,140)}',
    '''
Tick()
assert(calls.index==0)
assert(TargetFrameBuff1Icon.texture=="A" and TargetFrameBuff1.timer.text=="30")
auras.HELPFUL={Aura("B",1,40,150),Aura("A",1,30,125)}
Tick()
assert(TargetFrameBuff1Icon.texture=="B" and TargetFrameBuff1.timer.text=="50")
assert(TargetFrameBuff2Icon.texture=="A" and TargetFrameBuff2.timer.text=="25")
this=TargetFrameBuff2; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==2 and GameTooltip.tooltip[3]=="HELPFUL")
auras.HELPFUL={Aura("C",1,50,160)}
Tick()
assert(TargetFrameBuff1Icon.texture=="C" and not TargetFrameBuff2:IsShown())
assert(not GameTooltip:IsShown())
''')
run("overflow debuff stacks, borders and cleanup on reuse", 'InstallAPI(true)', '''
auras.HELPFUL={Aura("Buff",3)}
for i=1,18 do auras.HARMFUL[i]=Aura("Debuff"..i,4,20,120,false,"Poison") end
Tick()
assert(TargetFrameBuff1.auraCount.text==3)
assert(TargetFrameBuff2Icon.texture=="Debuff17")
assert(TargetFrameBuff2.auraIndex==17 and TargetFrameBuff2.auraFilter=="HARMFUL")
assert(TargetFrameBuff2.auraCount.text==4 and TargetFrameBuff2.auraBorder.color[2]==1)
this=TargetFrameBuff2; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==17 and GameTooltip.tooltip[3]=="HARMFUL")
auras.HARMFUL={}; auras.HELPFUL={Aura("Buff"),Aura("Plain")}
Tick()
assert(not TargetFrameBuff2.auraCount:IsShown() and not TargetFrameBuff2.auraBorder:IsShown())
assert(not TargetFrameDebuff1:IsShown())
''')
run("removable buff highlight toggle", 'InstallAPI(true); auras.HELPFUL={Aura("Purge",1,30,130,true)}', '''
Tick(); assert(TargetFrameBuff1.auraBorder:IsShown())
SlashCmdList.TARGETFRAMEBUFF("highlight off"); Tick()
assert(not TargetFrameBuff1.auraBorder:IsShown())
SlashCmdList.TARGETFRAMEBUFF("highlight on"); Tick()
assert(TargetFrameBuff1.auraBorder:IsShown())
''')
run("sweep start, refresh, unchanged timer, disable, expiration and missing duration",
    'InstallAPI(true); auras.HELPFUL={Aura("A",1,30,130)}', '''
assert(not TargetFrameBuff1.cooldown)
SlashCmdList.TARGETFRAMEBUFF("sweeps on"); Tick()
local cd=TargetFrameBuff1.cooldown
assert(cd.start==100 and cd.duration==30 and cd.reverse==true and cd.edge==true)
local n=cd.calls; Tick(); assert(cd.calls==n)
auras.HELPFUL[1][6]=140; Tick(); assert(cd.start==110 and cd.calls==n+1)
SlashCmdList.TARGETFRAMEBUFF("sweeps off"); Tick(); assert(not cd:IsShown())
SlashCmdList.TARGETFRAMEBUFF("sweeps on"); Tick(); assert(cd:IsShown())
now=141; Tick(); assert(not cd:IsShown() and not TargetFrameBuff1.timer:IsShown())
auras.HELPFUL[1][5]=0; auras.HELPFUL[1][6]=0; Tick(); assert(not cd:IsShown())
''')
run("unknown timers, font size and warning settings", 'InstallAPI(true)', '''
auras.HELPFUL={Aura("A",1,0,0)}; Tick(); assert(not TargetFrameBuff1.timer:IsShown())
auras.HELPFUL={Aura("A",1,10,106)}; Tick()
assert(TargetFrameBuff1.timer.color[2]==1)
SlashCmdList.TARGETFRAMEBUFF("warning 10"); Tick()
assert(TargetFrameBuff1.timer.color[2]==.1)
SlashCmdList.TARGETFRAMEBUFF("size 14"); Tick()
assert(TargetFrameBuff1.timer.fontSize==14)
assert(TargetFrameBuff1.timer.font=="Fonts\\\\FRIZQT__.TTF")
SlashCmdList.TARGETFRAMEBUFF("timers off"); Tick(); assert(not TargetFrameBuff1.timer:IsShown())
SlashCmdList.TARGETFRAMEBUFF("timers on"); Tick(); assert(TargetFrameBuff1.timer:IsShown())
SlashCmdList.TARGETFRAMEBUFF("size 999"); assert(TargetFrameBuffDB.timerSize==14)
''')
run("older ClassicAPI and unsupported Cooldown fallback", '''
InstallAPI(false); noCooldown=true; auras.HELPFUL={Aura("Old",2,20,120)}
''', '''
SlashCmdList.TARGETFRAMEBUFF("sweeps on"); Tick()
assert(TargetFrameBuff1.noCooldown and TargetFrameBuff1.timer.text=="20")
assert(calls.index>0 and calls.slots==0)
auras.HELPFUL={Aura("Refreshed",1,30,140)}; Tick()
assert(TargetFrameBuff1Icon.texture=="Refreshed")
''')
run("native client fallback and settings persistence", '''
nativeBuffs={"Native"}; nativeDebuffs={{"Poison",3,"Poison"}}
TargetFrameBuffDB={timers=false,highlight=false,sweeps=false,timerSize=12,warning=7}
''', '''
Tick()
assert(TargetFrameBuff1Icon.texture=="Native")
assert(TargetFrameDebuff1Count.text==3)
assert(not TargetFrameBuff1.timer)
assert(TargetFrameBuffDB.timers==false and TargetFrameBuffDB.timerSize==12)
SlashCmdList.TARGETFRAMEBUFF("sweeps on"); Tick()
assert(not TargetFrameBuff1.cooldown)
''')
run("full 48-icon scan call budget and target clear", 'InstallAPI(true)', '''
for i=1,32 do auras.HELPFUL[i]=Aura("B"..i) end
for i=1,16 do auras.HARMFUL[i]=Aura("D"..i) end
calls={index=0,slots=0,bySlot=0}; Tick()
assert(calls.index==0 and calls.slots==2 and calls.bySlot==48)
assert(TargetFrameBuff32:IsShown() and TargetFrameDebuff16:IsShown())
auras={HELPFUL={},HARMFUL={}}; Tick()
assert(not TargetFrameBuff1:IsShown() and not TargetFrameDebuff16:IsShown())
''')
run("options panel controls, cancel and defaults", '''
InstallAPI(true)
InterfaceOptions_AddCategory=function(p) registered=p end
InterfaceOptionsFrame_OpenToCategory=function(p) p.refresh() end
''', '''
assert(registered.name=="TargetFrameBuff")
SlashCmdList.TARGETFRAMEBUFF("")
this=TargetFrameBuffOption3; this:SetChecked(true); this.scripts.OnClick()
assert(TargetFrameBuffDB.sweeps==true)
TargetFrameBuffSlider1:SetValue(13); assert(TargetFrameBuffDB.timerSize==13)
registered.cancel()
assert(TargetFrameBuffDB.sweeps==false and TargetFrameBuffDB.timerSize==9)
TargetFrameBuffDB.timerSize=15; registered.default(); assert(TargetFrameBuffDB.timerSize==9)
''')
run("corrupt saved settings recover", 'TargetFrameBuffDB={timerSize=999,warning=-1,timers="bad"}', '''
assert(TargetFrameBuffDB.timerSize==9 and TargetFrameBuffDB.warning==5 and TargetFrameBuffDB.timers==true)
''')
run("aura disappears just before hover and lower count overlay", 'InstallAPI(true); auras.HELPFUL={Aura("A")}; auras.HARMFUL={Aura("D",4)}', '''
Tick()
assert(TargetFrameDebuff1.auraCount.text==4)
assert(not TargetFrameDebuff1Count:IsShown())
auras.HELPFUL={}
this=TargetFrameBuff1; this.scripts.OnEnter()
assert(not GameTooltip:IsShown() and not TargetFrameBuff1.auraIndex)
''')
run("cached countdown avoids aura reads; silent recast fallback", 'InstallAPI(true); auras.HELPFUL={Aura("A",1,30,130)}', '''
calls={index=0,slots=0,bySlot=0}
now=101; TargetFrameBuff_OnUpdate(.2)
assert(calls.slots==0 and TargetFrameBuff1.timer.text=="29")
auras.HELPFUL[1][6]=150
TargetFrameBuff_OnUpdate(.2); assert(calls.slots==0)
TargetFrameBuff_OnUpdate(.1)
assert(calls.slots==2 and TargetFrameBuff1.timer.text=="49")
''')
run("unit event filtering and target change refresh", 'InstallAPI(true); auras.HELPFUL={Aura("A")}', '''
calls={index=0,slots=0,bySlot=0}
event="UNIT_AURA"; arg1="party1"; TargetFrameBuffFrame.scripts.OnEvent()
assert(calls.slots==0)
auras.HELPFUL={Aura("B")}; arg1="target"; TargetFrameBuffFrame.scripts.OnEvent()
TargetDebuffButton_Update(); assert(calls.slots==0); Frame()
assert(calls.slots==2 and TargetFrameBuff1Icon.texture=="B")
auras.HELPFUL={}; event="PLAYER_TARGET_CHANGED"; TargetFrameBuffFrame.scripts.OnEvent()
Frame()
assert(not TargetFrameBuff1:IsShown())
''')
run("idle countdown stops but fallback discovers new timing", 'InstallAPI(true); auras.HELPFUL={Aura("A",1,0,0)}', '''
local writes=0
TargetFrameBuff1.timer.SetText=function() writes=writes+1 end
calls={index=0,slots=0,bySlot=0}
TargetFrameBuff_OnUpdate(.2); TargetFrameBuff_OnUpdate(.2)
assert(writes==0 and calls.slots==0)
auras.HELPFUL[1][5]=30; auras.HELPFUL[1][6]=130
TargetFrameBuff_OnUpdate(.1)
assert(writes==1 and TargetFrameBuff1.timer:IsShown())
SlashCmdList.TARGETFRAMEBUFF("timers off")
writes=0; TargetFrameBuff_OnUpdate(.2)
assert(writes==0 and not TargetFrameBuff1.timer:IsShown())
''')
run("delta mode removes polling and refreshes timing/reordering", 'InstallAPI(true); C_UnitAuras.GetAuraDataByAuraInstanceID=function() end; auras.HELPFUL={Aura("A")}', '''
assert(TargetFrameBuffFrame.events.UNIT_AURA_DELTA)
calls={index=0,slots=0,bySlot=0}
for i=1,20 do TargetFrameBuff_OnUpdate(.2) end
assert(calls.slots==0)
auras.HELPFUL={Aura("B",3,60,160)}
event="UNIT_AURA_DELTA"; arg1="party1"; arg2={updatedAuraInstanceIDs={1}}
TargetFrameBuffFrame.scripts.OnEvent(); assert(calls.slots==0)
arg1="target"; TargetFrameBuffFrame.scripts.OnEvent()
Frame()
assert(calls.slots==2 and TargetFrameBuff1Icon.texture=="B" and TargetFrameBuff1.timer.text=="1m")
arg2.updatedAuraInstanceIDs[1]=999
now=101; TargetFrameBuff_OnUpdate(.2)
assert(TargetFrameBuff1.timer.text=="59" and calls.slots==2)
auras.HELPFUL={}; arg1="target"; arg2={isFullUpdate=true}; TargetFrameBuffFrame.scripts.OnEvent()
Frame()
assert(not TargetFrameBuff1:IsShown())
''')
run("delta mode refreshes target switches and spell/pet capability changes", 'InstallAPI(true); C_UnitAuras.GetAuraDataByAuraInstanceID=function() end', '''
auras.HELPFUL={Aura("A")}; event="PLAYER_TARGET_CHANGED"; TargetFrameBuffFrame.scripts.OnEvent()
Frame()
assert(TargetFrameBuff1Icon.texture=="A")
calls={index=0,slots=0,bySlot=0}; event="UNIT_AURA"; arg1="target"; TargetFrameBuffFrame.scripts.OnEvent()
assert(calls.slots==0)
event="SPELLS_CHANGED"; TargetFrameBuffFrame.scripts.OnEvent(); Frame(); assert(calls.slots==2)
event="UNIT_PET"; arg1="player"; TargetFrameBuffFrame.scripts.OnEvent(); Frame(); assert(calls.slots==4)
''')
run("modern sweeps suppress native numbers and bling, clear on removal", '''
InstallAPI(true); auras.HELPFUL={Aura("A")}
local baseCreate=CreateFrame
CreateFrame=function(kind,name,parent,template)
 local f=baseCreate(kind,name,parent,template)
 if kind=="Cooldown" then
  f.SetHideCountdownNumbers=function(self,v) self.hideNumbers=v end
  f.SetDrawBling=function(self,v) self.bling=v end
  f.Clear=function(self) self.cleared=true; self:Hide() end
 end
 return f
end
''', '''
SlashCmdList.TARGETFRAMEBUFF("sweeps on")
local cd=TargetFrameBuff1.cooldown
assert(cd.hideNumbers==true and cd.bling==false)
SlashCmdList.TARGETFRAMEBUFF("sweeps off"); assert(cd.cleared and not cd:IsShown())
SlashCmdList.TARGETFRAMEBUFF("sweeps on"); cd.cleared=false
auras.HELPFUL={}; Tick(); assert(cd.cleared and not cd:IsShown())
''')
run("ShaguTweaks Debuff Timer overlap warns once, only with ClassicAPI", 'InstallAPI(true); auras.HELPFUL={Aura("A")}', '''
Tick(); assert(#messages==0)
TargetFrameDebuff1.cd={readable={}}
Tick(); Tick()
local n=0
for _,m in ipairs(messages) do if string.find(m,"Debuff Timer",1,true) then n=n+1 end end
assert(n==1)
''')
run("no warning on the native path", 'nativeBuffs={"Native"}; nativeDebuffs={}', '''
TargetFrameDebuff1.cd={readable={}}
Tick(); Tick()
for _,m in ipairs(messages) do assert(not string.find(m,"Debuff Timer",1,true)) end
''')
run("test mode fills all 32 buffs and 16 debuffs, then restores real auras", 'InstallAPI(true); auras.HELPFUL={Aura("Real")}', '''
Tick(); assert(TargetFrameBuff1Icon.texture=="Real" and not TargetFrameBuff2:IsShown())
SlashCmdList.TARGETFRAMEBUFF("test")
assert(TargetFrameBuff_IsTest())
for i=1,32 do assert(_G["TargetFrameBuff"..i]:IsShown() and _G["TargetFrameBuff"..i].timer.text) end
for i=1,16 do assert(_G["TargetFrameDebuff"..i]:IsShown() and _G["TargetFrameDebuff"..i].timer.text) end
assert(TargetFrameBuff5.auraBorder:IsShown() and not TargetFrameBuff6.auraBorder:IsShown())
assert(TargetFrameBuff4.auraCount.text==6)
this=TargetFrameBuff3; this.scripts.OnEnter()
assert(GameTooltip.tooltip==nil)
now=now+500; Tick(); TargetFrameBuff_OnUpdate(1)
for i=1,32 do assert(_G["TargetFrameBuff"..i]:IsShown()) end
SlashCmdList.TARGETFRAMEBUFF("test")
assert(not TargetFrameBuff_IsTest())
assert(TargetFrameBuff1Icon.texture=="Real" and not TargetFrameBuff2:IsShown())
''')
run("test mode custom counts, clamping, native path and bad input", 'nativeBuffs={}; nativeDebuffs={}', '''
SlashCmdList.TARGETFRAMEBUFF("test 3 5")
assert(TargetFrameBuff3:IsShown() and not TargetFrameBuff4:IsShown())
assert(TargetFrameDebuff5:IsShown() and not TargetFrameDebuff6:IsShown())
SlashCmdList.TARGETFRAMEBUFF("test 40 99")
assert(TargetFrameBuff32:IsShown() and TargetFrameDebuff16:IsShown())
SlashCmdList.TARGETFRAMEBUFF("test banana")
assert(TargetFrameBuff_IsTest())
SlashCmdList.TARGETFRAMEBUFF("test off")
assert(not TargetFrameBuff_IsTest() and not TargetFrameBuff1:IsShown() and not TargetFrameDebuff1:IsShown())
''')
run("max buffs and debuffs limit display, no spill when lowered", 'InstallAPI(true)', '''
for i=1,20 do auras.HELPFUL[i]=Aura("Buff"..i) end
for i=1,18 do auras.HARMFUL[i]=Aura("Debuff"..i) end
Tick()
assert(TargetFrameBuff20:IsShown() and TargetFrameDebuff16:IsShown())
assert(TargetFrameBuff21Icon.texture=="Debuff17")
SlashCmdList.TARGETFRAMEBUFF("buffs 5"); SlashCmdList.TARGETFRAMEBUFF("debuffs 3")
assert(TargetFrameBuffDB.maxBuffs==5 and TargetFrameBuffDB.maxDebuffs==3)
assert(TargetFrameBuff5:IsShown() and not TargetFrameBuff6:IsShown())
assert(TargetFrameBuff5Icon.texture=="Buff5")
assert(TargetFrameDebuff3:IsShown() and not TargetFrameDebuff4:IsShown())
SlashCmdList.TARGETFRAMEBUFF("debuffs 0"); assert(not TargetFrameDebuff1:IsShown())
SlashCmdList.TARGETFRAMEBUFF("buffs 0"); assert(not TargetFrameBuff1:IsShown())
SlashCmdList.TARGETFRAMEBUFF("buffs 40"); assert(TargetFrameBuffDB.maxBuffs==0)
SlashCmdList.TARGETFRAMEBUFF("debuffs x"); assert(TargetFrameBuffDB.maxDebuffs==0)
SlashCmdList.TARGETFRAMEBUFF("reset")
assert(TargetFrameBuffDB.maxBuffs==32 and TargetFrameBuffDB.maxDebuffs==16)
assert(TargetFrameBuff21:IsShown() and TargetFrameBuff21Icon.texture=="Debuff17")
''')
run("limits on the native path, corrupt values and options sliders", '''
nativeBuffs={"A","B","C","D"}; nativeDebuffs={{"X",1,"Magic"},{"Y",1,"Magic"},{"Z",1,"Magic"}}
TargetFrameBuffDB={maxBuffs=-5,maxDebuffs=99}
InterfaceOptions_AddCategory=function(p) registered=p end
InterfaceOptionsFrame_OpenToCategory=function(p) p.refresh() end
''', '''
Tick()
assert(TargetFrameBuffDB.maxBuffs==32 and TargetFrameBuffDB.maxDebuffs==16)
assert(TargetFrameBuff4:IsShown() and TargetFrameDebuff3:IsShown())
TargetFrameBuffSlider3:SetValue(2); TargetFrameBuffSlider4:SetValue(1)
assert(TargetFrameBuffDB.maxBuffs==2 and TargetFrameBuffDB.maxDebuffs==1)
assert(TargetFrameBuff2:IsShown() and not TargetFrameBuff3:IsShown())
assert(TargetFrameDebuff1:IsShown() and not TargetFrameDebuff2:IsShown())
''')

run("stock hooks and aura deltas coalesce without reapplying anchors", '''
InstallAPI(true,true); auras.HARMFUL={InstanceAura(21,"DoT")}
''', '''
local button=TargetFrameDebuff1
button.SetPoint=function() error("unexpected anchor write") end
button.iconRegion.SetTexture=function() error("unexpected icon write") end
local countWrites, colorWrites=0,0
local setText=button.auraCount.SetText
button.auraCount.SetText=function(self,value) countWrites=countWrites+1; setText(self,value) end
button.timer.SetTextColor=function() colorWrites=colorWrites+1 end
calls={index=0,slots=0,bySlot=0,instances=0}
auras.HARMFUL[1][3]=4; auras.HARMFUL[1][6]=145
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={21}}
TargetDebuffButton_Update()
TargetFrameBuffFrame.scripts.OnEvent(); TargetFrameBuffFrame.scripts.OnEvent()
arg2.updatedAuraInstanceIDs[1]=99
TargetDebuffButton_Update()
assert(calls.slots==0 and calls.instances==0)
Frame(.2)
assert(calls.slots==0 and calls.bySlot==0 and calls.instances==1)
assert(button.auraCount.text==4 and button.timer.text=="45")
assert(countWrites==1 and colorWrites==0)
''')

run("separate update-only deltas refresh each changed ID once", '''
InstallAPI(true,true)
auras.HARMFUL={InstanceAura(1,"First"),InstanceAura(2,"Second"),InstanceAura(3,"Third")}
''', '''
calls={index=0,slots=0,bySlot=0,instances=0}
TargetFrameDebuff3.auraCount.SetText=function() error("unaffected stack written") end
auras.HARMFUL[1][3]=2; auras.HARMFUL[2][3]=3
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={1}}
TargetFrameBuffFrame.scripts.OnEvent()
arg2.updatedAuraInstanceIDs[1]=2; TargetFrameBuffFrame.scripts.OnEvent()
arg2.updatedAuraInstanceIDs[2]=1; TargetFrameBuffFrame.scripts.OnEvent()
Frame()
assert(calls.instances==2 and calls.slots==0)
assert(TargetFrameDebuff1.auraCount.text==2 and TargetFrameDebuff2.auraCount.text==3)
Frame()
assert(calls.instances==2 and calls.slots==0)
''')

run("instance tooltip keeps overflow identity and hides if the aura disappears", '''
InstallAPI(true,true)
for i=1,17 do auras.HARMFUL[i]=InstanceAura(100+i,"DoT"..i) end
''', '''
calls={index=0,slots=0,bySlot=0,instances=0}
this=TargetFrameBuff1; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==117 and GameTooltip.tooltip[3]=="HARMFUL")
assert(GameTooltip.tooltip[4]=="instance" and calls.slots==0 and calls.instances==1)
auras.HARMFUL[17]=nil
this.scripts.OnEnter()
assert(not GameTooltip:IsShown() and calls.slots==0)
Frame()
assert(calls.slots==2 and not TargetFrameBuff1:IsShown())
''')

run("retiming handles a gaining or losing duration without leaving the driver running", '''
InstallAPI(true,true); auras.HARMFUL={InstanceAura(1,"DoT",1,0,0)}
''', '''
local button=TargetFrameDebuff1
assert(not TargetFrameBuffFrame.scripts.OnUpdate)
SlashCmdList.TARGETFRAMEBUFF("sweeps on")
assert(not button.cooldown)
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={1}}
auras.HARMFUL[1][5]=10; auras.HARMFUL[1][6]=110
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(button.timer.text=="10" and button.cooldown:IsShown())
assert(TargetFrameBuffFrame.scripts.OnUpdate)
auras.HARMFUL[1][3]=3; auras.HARMFUL[1][5]=0; auras.HARMFUL[1][6]=0
arg1="target"; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(button.auraCount.text==3 and not button.timer:IsShown() and not button.cooldown:IsShown())
assert(not TargetFrameBuffFrame.scripts.OnUpdate)
auras.HARMFUL[1][5]=4; auras.HARMFUL[1][6]=104
arg1="target"; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(button.timer.color[2]==.1)
now=105; Frame(.2)
assert(not button.timer:IsShown() and not TargetFrameBuffFrame.scripts.OnUpdate)
''')

run("target clear and structural deltas supersede queued retiming", '''
InstallAPI(true,true); auras.HELPFUL={InstanceAura(1,"Old target"),InstanceAura(2,"Removed")}
''', '''
this=TargetFrameBuff1; this.scripts.OnEnter()
calls={index=0,slots=0,bySlot=0,instances=0}
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={1}}
TargetFrameBuffFrame.scripts.OnEvent()
auras.HELPFUL={InstanceAura(3,"New aura"),auras.HELPFUL[1]}
arg2={removedAuraInstanceIDs={2},addedAuraInstanceIDs={3}}
TargetFrameBuffFrame.scripts.OnEvent()
Frame()
assert(calls.slots==2 and calls.instances==0 and TargetFrameBuff1Icon.texture=="New aura")
event="PLAYER_TARGET_CHANGED"; auras.HELPFUL={}; TargetFrame:Hide()
TargetDebuffButton_Update(); TargetFrameBuffFrame.scripts.OnEvent()
assert(not GameTooltip:IsShown())
Frame()
assert(calls.slots==4 and not TargetFrameBuff1:IsShown())
assert(not TargetFrameBuffFrame.scripts.OnUpdate)
''')

run("sort changes and missing instance IDs keep the full-snapshot fallback", '''
InstallAPI(true,true); auras.HELPFUL={InstanceAura(1,"A"),InstanceAura(2,"B")}
''', '''
calls={index=0,slots=0,bySlot=0,instances=0}
local a,b=auras.HELPFUL[1],auras.HELPFUL[2]
a[7]="party1"; auras.HELPFUL={b,a}
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={1}}
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(calls.slots==2 and calls.instances==1 and TargetFrameBuff1Icon.texture=="B")
auras.HELPFUL[2]=Aura("Legacy aura")
arg1="target"; arg2={isFullUpdate=true}; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
arg1="target"; arg2={updatedAuraInstanceIDs={2}}; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(calls.slots==6 and calls.instances==1)
this=TargetFrameBuff2; this.scripts.OnEnter()
assert(calls.slots==8 and GameTooltip.tooltip[2]==2 and not GameTooltip.tooltip[4])
''')

run("zero limits skip both scans and an unavailable delta event keeps polling", '''
InstallAPI(true,true)
C_EventUtils={IsEventValid=function() return false end}
auras.HELPFUL={InstanceAura(1,"Buff")}
auras.HARMFUL={InstanceAura(2,"DoT")}
''', '''
assert(not TargetFrameBuffFrame.events.UNIT_AURA_DELTA)
assert(TargetFrameBuffFrame.events.UNIT_AURA and TargetFrameBuffFrame.scripts.OnUpdate)
SlashCmdList.TARGETFRAMEBUFF("buffs 0")
calls={index=0,slots=0,bySlot=0,instances=0}
SlashCmdList.TARGETFRAMEBUFF("debuffs 0")
assert(calls.slots==0 and calls.bySlot==0)
assert(not TargetFrameBuff1:IsShown() and not TargetFrameDebuff1:IsShown())
SlashCmdList.TARGETFRAMEBUFF("debuffs 1")
auras.HARMFUL[1][6]=140; Frame(.5)
assert(TargetFrameDebuff1.timer.text=="40")
''')
run("buff tooltip names the caster and refreshes without a second aura lookup", '''
InstallAPI(true,true); auras.HELPFUL={InstanceAura(41,"Renew")}
auras.HELPFUL[1][7]="party1"
UnitName=function(unit) return unit=="party1" and "Priest" or nil end
UnitNameFromGUID=function(guid) return guid=="0x123" and "Druid" or nil end
''', '''
calls={index=0,slots=0,bySlot=0,instances=0}
this=TargetFrameBuff1; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==41 and GameTooltip.lines[1]=="Caster: Priest")
assert(calls.instances==1 and calls.slots==0)
auras.HELPFUL[1][7]=nil; auras.HELPFUL[1].sourceGUID="0x123"
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={41}}
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(calls.instances==2 and calls.slots==0)
assert(GameTooltip.lines[1]=="Caster: Druid" and not GameTooltip.lines[2])
auras.HELPFUL[1].sourceGUID=nil
arg1="target"; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(calls.instances==3 and not GameTooltip.lines[1])
''')

run("older indexed buffs resolve a caster through the GUID fallback", '''
InstallAPI(true); auras.HELPFUL={Aura("Fortitude")}
auras.HELPFUL[1][7]="party1"
UNKNOWNOBJECT="Unknown"
UnitName=function() return UNKNOWNOBJECT end
UnitNameFromGUID=function(guid) return guid=="0x456" and "Priest" or nil end
C_UnitAuras.GetAuraDataByIndex=function(unit,index,filter)
 assert(unit=="target" and index==1 and filter=="HELPFUL")
 return {sourceGUID="0x456"}
end
''', '''
this=TargetFrameBuff1; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==1 and not GameTooltip.tooltip[4])
assert(GameTooltip.lines[1]=="Caster: Priest")
UnitNameFromGUID=nil
this.scripts.OnEnter()
assert(not GameTooltip.lines[1])
''')

run("debuff tooltips name the caster, including overflow debuffs, and test auras omit it", '''
InstallAPI(true,true)
for i=1,17 do auras.HARMFUL[i]=InstanceAura(i,"Curse"..i) end
auras.HARMFUL[17][7]="party1"
UnitName=function(unit) return unit=="party1" and "Warlock" or nil end
''', '''
this=TargetFrameBuff1; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==17 and GameTooltip.tooltip[3]=="HARMFUL")
assert(GameTooltip.lines[1]=="Caster: Warlock")
this=TargetFrameDebuff1; this.scripts.OnEnter()
assert(GameTooltip.tooltip[3]=="HARMFUL" and not GameTooltip.lines[1])
TargetFrameBuff_SetTest(true,1,0)
this=TargetFrameBuff1; this.scripts.OnEnter()
assert(GameTooltip.text=="Test buff 1" and not GameTooltip.lines[1])
''')
run("a debuff cast by the player names the player as caster", '''
InstallAPI(true,true)
auras.HARMFUL={InstanceAura(7,"Shadow Vulnerability",1,12,112)}
auras.HARMFUL[1][7]="player"
UnitName=function(unit) return unit=="player" and "Warlock" or nil end
''', '''
Tick()
this=TargetFrameDebuff1; this.scripts.OnEnter()
assert(GameTooltip.tooltip[3]=="HARMFUL" and GameTooltip.lines[1]=="Caster: Warlock")
''')
run("personal and pet debuffs stay full sized while other overlays shrink", '''
InstallAPI(true,true)
InterfaceOptions_AddCategory=function(p) registered=p end
auras.HELPFUL={InstanceAura(1,"Buff")}
auras.HARMFUL={InstanceAura(2,"Own"),InstanceAura(3,"Pet"),InstanceAura(4,"Other")}
auras.HARMFUL[2][7]="pet"; auras.HARMFUL[3][7]="party1"
''', '''
local other=TargetFrameDebuff3
local slotAnchor=other.point
assert(TargetFrameBuffDB.bigdebuffs==false and other.stockBorder.width==23)
local check=TargetFrameBuffOption4
registered.refresh()
TargetFrameBuffSlider6:SetValue(17)
this=check; this:SetChecked(true); this.scripts.OnClick()
assert(TargetFrameBuffDB.bigdebuffs and other.iconRegion.point[4]==-2)
assert(other.width==21 and other.height==21 and other.point==slotAnchor)
assert(other.stockBorder.width==19 and other.auraCount.point[4]==-1)
assert(not TargetFrameDebuff1.auraInset and not TargetFrameDebuff2.auraInset and not TargetFrameBuff1.auraInset)
SlashCmdList.TARGETFRAMEBUFF("sweeps on")
assert(other.cooldown.point[4]==-2)
registered.cancel()
assert(not TargetFrameBuffDB.bigdebuffs and not other.auraInset)
assert(other.stockBorder.width==23 and other.iconRegion.allPoints==other and other.cooldown.allPoints==other)
''')

run("overflow debuffs resize on attribution changes and reset when a buff reuses the slot", '''
InstallAPI(true,true); TargetFrameBuffDB={bigdebuffs=true,debuffSize=17}
for i=1,17 do auras.HARMFUL[i]=InstanceAura(i,"Debuff"..i) end
auras.HARMFUL[17][7]=nil
''', '''
local overflow=TargetFrameBuff1
assert(overflow.auraFilter=="HARMFUL" and overflow.auraInset==2 and overflow.auraBorder.width==19)
auras.HARMFUL[17][7]="pet"
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={17}}
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(not overflow.auraInset and overflow.auraBorder.width==23)
auras.HARMFUL[17][7]=nil; arg1="target"; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(overflow.auraInset==2)
auras.HELPFUL={InstanceAura(21,"Buff")}; auras.HARMFUL={}
arg1="target"; arg2={isFullUpdate=true}; TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(overflow.auraFilter=="HELPFUL" and not overflow.auraInset and overflow.iconRegion.allPoints==overflow)
''')

run("preview alternates sizes in the debuff rows and overflow", 'InstallAPI(true)', '''
SlashCmdList.TARGETFRAMEBUFF("debuffsize 17")
SlashCmdList.TARGETFRAMEBUFF("bigdebuffs on")
SlashCmdList.TARGETFRAMEBUFF("test 0 18")
assert(not TargetFrameDebuff1.auraInset and TargetFrameDebuff2.auraInset==2)
assert(not TargetFrameBuff1.auraInset and TargetFrameBuff2.auraInset==2)
''')

run("native debuffs retain their stock sizing with the option saved", '''
nativeDebuffs={{"Curse",1,"Curse"}}
TargetFrameBuffDB={bigdebuffs=true}
''', '''
assert(TargetFrameBuffDB.bigdebuffs and TargetFrameDebuff1:IsShown())
assert(TargetFrameDebuff1.width==21 and TargetFrameDebuff1.stockBorder.width==23)
assert(not TargetFrameDebuff1.auraInset)
''')
run("personal size slider and slash command update player and pet debuffs", '''
InstallAPI(true,true)
InterfaceOptions_AddCategory=function(p) registered=p end
TargetFrameBuffDB={bigdebuffs=true,ownDebuffSize="bad",debuffSize=17}
auras.HARMFUL={InstanceAura(1,"Own"),InstanceAura(2,"Other"),InstanceAura(3,"Pet")}
auras.HARMFUL[2][7]="party1"
auras.HARMFUL[3][7]="pet"
''', '''
local own=TargetFrameDebuff1
local other=TargetFrameDebuff2
local pet=TargetFrameDebuff3
local slider=TargetFrameBuffSlider5
assert(TargetFrameBuffDB.ownDebuffSize==21 and not own.auraInset and other.auraInset==2)
assert(slider.min==17 and slider.max==27)
SlashCmdList.TARGETFRAMEBUFF("sweeps on")
registered.refresh()
slider:SetValue(18)
assert(TargetFrameBuffDB.ownDebuffSize==18 and own.auraInset==1.5 and pet.auraInset==1.5)
assert(own.stockBorder.width==20 and own.cooldown.point[4]==-1.5)
assert(other.auraInset==2 and other.stockBorder.width==19)
SlashCmdList.TARGETFRAMEBUFF("owndebuffsize 16")
assert(TargetFrameBuffDB.ownDebuffSize==18)
registered.cancel()
assert(TargetFrameBuffDB.ownDebuffSize==21 and not own.auraInset)
SlashCmdList.TARGETFRAMEBUFF("owndebuffsize 17")
assert(own.auraInset==2 and other.auraInset==2)
SlashCmdList.TARGETFRAMEBUFF("bigdebuffs off")
assert(own.auraInset==2 and other.auraInset==2)
SlashCmdList.TARGETFRAMEBUFF("debuffsize 21")
slider:SetValue(19)
assert(TargetFrameBuffDB.ownDebuffSize==19 and not own.auraInset and not other.auraInset)
SlashCmdList.TARGETFRAMEBUFF("debuffsize 17")
SlashCmdList.TARGETFRAMEBUFF("bigdebuffs on")
assert(own.auraInset==1 and pet.auraInset==1 and other.auraInset==2)
SlashCmdList.TARGETFRAMEBUFF("reset")
assert(TargetFrameBuffDB.ownDebuffSize==21 and not own.auraInset and not other.auraInset)
''')
run("modifier drag moves each native aura group independently and saves offsets", '''
nativeBuffs={"First","Second"}
nativeDebuffs={{"Curse",1,"Curse"}}
TargetFrameBuffDB={buffOffsetX=12,buffOffsetY=-4}
ordinaryMouseUps=0
TargetFrameBuff2:SetScript("OnMouseUp",function() ordinaryMouseUps=ordinaryMouseUps+1 end)
local x,y=100,200
GetCursorPosition=function() return x,y end
IsControlKeyDown=function() return true end
IsShiftKeyDown=function() return true end
IsAltKeyDown=function() return false end
MoveCursor=function(a,b) x,y=a,b end
''', '''
local buff, debuff=TargetFrameBuff1,TargetFrameDebuff1
local grip=TargetFrameBuff2
assert(buff.point[2]==TargetFrame and buff.point[4]==17 and buff.point[5]==-14)
assert(debuff.point[4]==5 and debuff.point[5]==32)
assert(grip.dragButton=="LeftButton" and debuff.dragButton=="LeftButton")
this=grip; this.scripts.OnDragStart()
assert(not TargetFrameBuffFrame.scripts.OnUpdate)
arg1="RightButton"; this.scripts.OnMouseUp()
assert(ordinaryMouseUps==1 and buff.point[4]==17)
IsAltKeyDown=function() return true end
buff.scale=.5
this.scripts.OnDragStart()
MoveCursor(109,192); Frame()
assert(buff.point[4]==35 and buff.point[5]==-30)
assert(TargetFrameBuffDB.buffOffsetX==30 and TargetFrameBuffDB.buffOffsetY==-20)
assert(debuff.point[4]==5 and debuff.point[5]==32)
MoveCursor(110,190); this.scripts.OnDragStop()
assert(buff.point[4]==37 and buff.point[5]==-34 and not TargetFrameBuffFrame.scripts.OnUpdate)
this=debuff; this.scripts.OnDragStart()
MoveCursor(106,197); Frame()
assert(debuff.point[4]==1 and debuff.point[5]==39 and buff.point[4]==37)
arg1="RightButton"; this.scripts.OnMouseUp()
assert(debuff.point[4]==5 and debuff.point[5]==32 and buff.point[4]==37)
assert(not TargetFrameBuffFrame.scripts.OnUpdate)
this.scripts.OnDragStop()
assert(TargetFrameBuffDB.debuffOffsetX==0 and TargetFrameBuffDB.debuffOffsetY==0)
this=grip; arg1="RightButton"; this.scripts.OnMouseUp()
assert(buff.point[4]==5 and buff.point[5]==-10 and ordinaryMouseUps==1)
this.scripts.OnDragStart()
MoveCursor(108,199); Frame()
IsShiftKeyDown=function() return false end
Frame()
assert(not TargetFrameBuffFrame.scripts.OnUpdate)
SlashCmdList.TARGETFRAMEBUFF("size 11")
SlashCmdList.TARGETFRAMEBUFF("resetpositions")
assert(buff.point[4]==5 and buff.point[5]==-10 and debuff.point[4]==5 and debuff.point[5]==32)
assert(TargetFrameBuffDB.timerSize==11)
''')

run("dragging an overflow debuff moves the buff group and target changes end the drag", '''
InstallAPI(true,true)
for i=1,17 do auras.HARMFUL[i]=InstanceAura(i,"Debuff"..i,1,0,0) end
local x,y=100,200
GetCursorPosition=function() return x,y end
IsControlKeyDown=function() return true end
IsShiftKeyDown=function() return true end
IsAltKeyDown=function() return true end
MoveCursor=function(a,b) x,y=a,b end
''', '''
local buff=TargetFrameBuff1
assert(buff.auraFilter=="HARMFUL")
this=buff; this.scripts.OnDragStart()
MoveCursor(110,225); Frame()
local movedPoint=buff.point
assert(movedPoint[4]==15 and movedPoint[5]==15)
assert(TargetFrameDebuff1.point[4]==5 and TargetFrameDebuff1.point[5]==32)
event="PLAYER_TARGET_CHANGED"; TargetFrameBuffFrame.scripts.OnEvent()
MoveCursor(130,250); Frame()
assert(buff.point==movedPoint and not TargetFrameBuffFrame.scripts.OnUpdate)
''')
run("27 px personal debuffs grow the hover target and space occupied rows", '''
InstallAPI(true,true)
InterfaceOptions_AddCategory=function(p) registered=p end
for i=1,18 do auras.HARMFUL[i]=InstanceAura(i,"Debuff"..i) end
auras.HARMFUL[1][7]="party1"
for i=1,4 do auras.HELPFUL[i]=InstanceAura(100+i,"Buff"..i) end
''', '''
SlashCmdList.TARGETFRAMEBUFF("debuffsize 17")
SlashCmdList.TARGETFRAMEBUFF("bigdebuffs on")
SlashCmdList.TARGETFRAMEBUFF("sweeps on")
TargetFrameBuffSlider5:SetValue(27)
local own=TargetFrameDebuff2
local other=TargetFrameDebuff1
local overflow=TargetFrameBuff5
assert(TargetFrameBuffDB.ownDebuffSize==27 and own.width==27 and own.height==27)
assert(own.stockBorder.width==29 and own.cooldown.allPoints==own)
assert(other.width==21 and other.stockBorder.width==19)
assert(TargetFrameDebuff5.point[5]==-8 and TargetFrameDebuff9.point[5]==-8)
assert(overflow.width==27 and overflow.auraBorder.width==29)
assert(TargetFrameBuff6.point[5]==8)
SlashCmdList.TARGETFRAMEBUFF("owndebuffsize 28")
assert(TargetFrameBuffDB.ownDebuffSize==27)
SlashCmdList.TARGETFRAMEBUFF("owndebuffsize 21")
assert(own.width==21 and overflow.width==21)
assert(TargetFrameDebuff5.point[5]==-2 and TargetFrameBuff6.point[5]==2)
''')
run("default anchors, custom row lengths and spacing, then reset", "InstallAPI(true)", '''
local cmd=SlashCmdList.TARGETFRAMEBUFF
cmd("test 32 16")
local function checkGroup(prefix, total, starts, point, relative, y, across, vertical)
 local first=1
 for i=1,total do
  local button=_G[prefix..i]
  local p=button.point
  assert(button:IsShown())
  if i==1 then
   assert(p[1]==point and p[2]==TargetFrame and p[3]==relative and p[4]==5 and p[5]==y)
  elseif starts[i] then
   assert(p[1]==point and p[2]==_G[prefix..first] and p[3]==relative and p[4]==0 and p[5]==vertical)
   first=i
  else
   assert(p[1]=="LEFT" and p[2]==_G[prefix..(i-1)] and p[3]=="RIGHT" and p[4]==across and p[5]==0)
  end
 end
end
local function defaults()
 local db=TargetFrameBuffDB
 assert(db.buffsPerRow==0 and db.debuffsPerRow==0 and db.spacing==-1)
 assert(db.debuffSize==21 and db.ownBuffSize==21 and db.onlymine==false)
 checkGroup("TargetFrameBuff",32,{[6]=true,[17]=true,[28]=true},"BOTTOMLEFT","TOPLEFT",-10,3,2)
 checkGroup("TargetFrameDebuff",16,{[5]=true,[9]=true},"TOPLEFT","BOTTOMLEFT",32,3,-2)
end
defaults()
cmd("buffsperrow 8"); cmd("debuffsperrow 6"); cmd("spacing 5")
checkGroup("TargetFrameBuff",32,{[9]=true,[17]=true,[25]=true},"BOTTOMLEFT","TOPLEFT",-10,5,5)
checkGroup("TargetFrameDebuff",16,{[7]=true,[13]=true},"TOPLEFT","BOTTOMLEFT",32,5,-5)
local anchor=TargetFrameBuff9.point
Frame(1)
assert(TargetFrameBuff9.point==anchor)
cmd("buffsperrow 0"); cmd("debuffsperrow 0"); cmd("spacing -1")
defaults()
''')

run("filter before the display limit and keep the original tooltip index", '''
InstallAPI(false)
auras.HELPFUL={Aura("Buff")}; auras.HELPFUL[1][7]="party1"
auras.HARMFUL={Aura("Other"),Aura("Pet",3),Aura("Unknown"),Aura("Mine"),Aura("Extra")}
auras.HARMFUL[1][7]="party1"; auras.HARMFUL[2][7]="pet"; auras.HARMFUL[3][7]=nil
''', '''
local cmd=SlashCmdList.TARGETFRAMEBUFF
cmd("debuffs 2"); cmd("onlymine on")
assert(TargetFrameBuff1Icon.texture=="Buff" and not TargetFrameBuff2:IsShown())
assert(TargetFrameDebuff1Icon.texture=="Pet" and TargetFrameDebuff1.auraCount.text==3)
assert(TargetFrameDebuff2Icon.texture=="Mine" and not TargetFrameDebuff3:IsShown())
this=TargetFrameDebuff2; this.scripts.OnEnter()
assert(GameTooltip.tooltip[2]==4 and GameTooltip.tooltip[3]=="HARMFUL")
cmd("onlymine off")
assert(TargetFrameDebuff1Icon.texture=="Other" and GameTooltip.tooltip[2]==2)
''')

run("ownership deltas compact filtered debuffs and clear overflow", '''
InstallAPI(true,true)
TargetFrameBuffDB={onlymine=true,maxBuffs=1}
for i=1,19 do auras.HARMFUL[i]=InstanceAura(i,"D"..i) end
auras.HARMFUL[1][7]="party1"; auras.HARMFUL[17][7]="party1"
''', '''
assert(TargetFrameDebuff1.auraInstanceID==2 and TargetFrameDebuff16.auraInstanceID==18)
assert(TargetFrameBuff1.auraInstanceID==19)
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={2}}
auras.HARMFUL[2][7]=nil
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(TargetFrameDebuff16.auraInstanceID==19 and not TargetFrameBuff1:IsShown())
auras.HARMFUL[1][7]="pet"; arg1="target"; arg2={updatedAuraInstanceIDs={1}}
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(TargetFrameDebuff1.auraInstanceID==1 and TargetFrameBuff1.auraInstanceID==19)
''')

run("independent buff and debuff sizes follow the caster and largest icon", '''
InstallAPI(true,true)
auras.HELPFUL={InstanceAura(51,"Own"),InstanceAura(52,"Other"),InstanceAura(53,"Pet")}
auras.HELPFUL[2][7]="party1"; auras.HELPFUL[3][7]="pet"
for i=1,17 do auras.HARMFUL[i]=InstanceAura(i,"D"..i) end
auras.HARMFUL[2][7]="party1"; auras.HARMFUL[17][7]="party1"
''', '''
local cmd=SlashCmdList.TARGETFRAMEBUFF
cmd("bigdebuffs on")
assert(not TargetFrameDebuff1.auraInset and not TargetFrameDebuff2.auraInset)
cmd("sweeps on"); cmd("ownbuffsize 27"); cmd("debuffsize 24"); cmd("owndebuffsize 26")
local buff=TargetFrameBuff1
assert(buff.width==27 and buff.auraBorder.width==29 and buff.cooldown.allPoints==buff)
assert(not TargetFrameBuff2.auraInset and TargetFrameBuff3.width==27)
assert(TargetFrameDebuff1.width==26 and TargetFrameDebuff2.width==24 and TargetFrameDebuff5.point[5]==-7)
assert(TargetFrameBuff4.width==24 and TargetFrameBuff6.point[5]==8)
cmd("ownbuffsize 17")
assert(buff.width==21 and buff.auraBorder.width==19 and buff.cooldown.point[4]==-2)
assert(TargetFrameBuff6.point[5]==5)
auras.HELPFUL[1][7]="party1"
event="UNIT_AURA_DELTA"; arg1="target"; arg2={updatedAuraInstanceIDs={51}}
TargetFrameBuffFrame.scripts.OnEvent(); Frame()
assert(not buff.auraInset and buff.cooldown.allPoints==buff and buff.auraBorder.width==23)
''')

run("panel preview, cancel and native fallback without caster data", '''
InterfaceOptions_AddCategory=function(p) registered=p end
nativeBuffs={"Real"}; nativeDebuffs={{"A",2,"Magic"},{"B",1,"Poison"}}
TargetFrameBuffDB={spacing=0,debuffSize=23,ownBuffSize=25}
''', '''
registered.refresh()
TargetFrameBuffTestButton.scripts.OnClick()
TargetFrameBuffSlider6:SetValue(19); TargetFrameBuffSlider7:SetValue(26)
TargetFrameBuffSlider8:SetValue(1); TargetFrameBuffSlider9:SetValue(2)
TargetFrameBuffSlider10:SetValue(4)
this=TargetFrameBuffOption5; this:SetChecked(true); this.scripts.OnClick()
assert(TargetFrameBuff1.width==26 and not TargetFrameBuff2.auraInset and TargetFrameBuff2.point[5]==9)
assert(TargetFrameDebuff3.point[5]==-4 and TargetFrameDebuff1.stockBorder.width==21)
assert(TargetFrameDebuff8.id==15 and not TargetFrameDebuff9:IsShown())
registered.cancel()
assert(TargetFrameDebuff16:IsShown() and TargetFrameDebuff2.point[4]==0 and TargetFrameBuff1.width==25)
SlashCmdList.TARGETFRAMEBUFF("onlymine on")
SlashCmdList.TARGETFRAMEBUFF("test off")
assert(TargetFrameDebuff2:IsShown() and TargetFrameDebuff1.width==23 and TargetFrameBuff1.width==21)
registered.default()
assert(TargetFrameDebuff1.width==21 and TargetFrameDebuff2.point[4]==3)
''')

run("invalid layout settings recover and bad commands preserve a filtered preview", '''
InstallAPI(true)
TargetFrameBuffDB={debuffSize=0/0,ownBuffSize="large",buffsPerRow=-2,debuffsPerRow=17,spacing=99,onlymine=1}
''', '''
local cmd=SlashCmdList.TARGETFRAMEBUFF
cmd("test 6 5")
assert(TargetFrameBuff6.point[5]==2 and TargetFrameDebuff5.point[5]==-2)
assert(not TargetFrameBuff1.auraInset and not TargetFrameDebuff2.auraInset and not TargetFrameBuffDB.onlymine)
cmd("onlymine"); cmd("ownbuffsize 25.6"); cmd("debuffsize 18"); cmd("spacing 0")
cmd("onlymine maybe"); cmd("ownbuffsize 28"); cmd("debuffsize 16"); cmd("spacing -2")
assert(TargetFrameBuff1.width==26 and not TargetFrameBuff2.auraInset and TargetFrameBuff2.point[4]==0)
assert(TargetFrameDebuff3.auraIndex==5 and TargetFrameDebuff3.auraInset==1.5 and not TargetFrameDebuff4:IsShown())
cmd("reset")
assert(TargetFrameDebuff5:IsShown() and not TargetFrameDebuff3.auraInset and TargetFrameBuff1.width==21)
''')
ET.parse(addon/"TargetFrameBuff.xml")
print("PASS XML parsing")
print(f"{passed} Lua regression scenarios passed; XML parsed.")
