-- Optional argument: previous ui.lua on stdin for an identical workload.
for _,file in ipairs({"filter.lua","utils.lua","ui.lua","classicapi.lua"}) do assert(loadfile(file)) end
local function read(path)
	local file=assert(io.open(path,"r"))
	local src=file:read("*a"); file:close()
	return src
end
local function section(src,a,b)
	local i=assert(string.find(src,a,1,true))
	local j=assert(string.find(src,b,i,true))
	return string.sub(src,i,j-1)
end
local src=read("ui.lua")
local baseline=arg and arg[1]=="baseline"
if baseline then src=io.read("*a") end
local now,writes,reads,meta,signal=0,0,0,0,nil
local hp,target,mark=500,"mob1",1
local function record() writes=writes+1 end
local function widget()
	return {SetValue=record,SetText=record,SetMinMaxValues=record,SetStatusBarColor=record,
		SetBackdropBorderColor=record,Show=record,Hide=record,SetTexture=record,SetDesaturated=record}
end
local handlers={}
signal=function() for i=1,table.getn(handlers) do handlers[i]() end end
function CreateFrame()
	return {RegisterEvent=function() end,SetScript=function(_,_,fn) table.insert(handlers,fn) end}
end
local raid,party=0,0
function GetNumRaidMembers() return raid end
function GetNumPartyMembers() return party end
function GetTime() return now end
function GetLocale() return "enUS" end
function UnitName(g) meta=meta+1; return g end
function UnitHealth() reads=reads+1; return hp end
function UnitHealthMax() return 1000 end
function UnitIsUnit(_,g) return g==target end
function UnitClassification() return "elite" end
function UnitAffectingCombat() return true end
function GetRaidTargetIndex(g) if g=="mob1" then return mark end end
SetRaidTargetIconTexture=record
Cursive={db={profile={}},filter={alive=function() return true end}}
utils={GetUnitColor=function() return "",1,0,0 end,UnitRGB=function() return 1,0,0 end}
ui={}
assert(loadstring(section(src,"local function UpdateEliteDragon","ui.BarClick = function()")))()
local rows={}
local function tick(bar)
	this=bar
	ui.BarUpdate(bar,now)
end
now=10
for i=1,20 do
	local bar={guid="mob"..i,healthBar=widget(),hpText=widget(),nameText=widget(),
		icon=widget(),target_left=widget(),eliteDragon=widget()}
	bar.healthBar.border=widget()
	rows[i]=bar
	tick(bar)
end
writes,reads,meta=0,0,0
for i=1,100 do
	now=now+.051
	for _,bar in ipairs(rows) do tick(bar) end
end
print(string.format("20 rows x 100 ticks: %d UI writes, %d HP reads, %d name reads",writes,reads,meta))
if not baseline then
	assert(writes==0 and reads==2000 and meta<=400)
	hp=400; tick(rows[1]); assert(writes==2)
	target="mob2"; mark=8; signal()
	tick(rows[1]); assert(rows[1].mark==8 and not rows[1].target)
	rows[1].guid="mob2"; tick(rows[1])
	assert(rows[1].target and not rows[1].mark and rows[1].lastName=="mob2")
	local row=rows[1]
	local actual=35
	function GetUnitField(guid,key)
		assert(guid==row.guid and key=="health")
		return actual
	end
	DoesItDieVanilla={predictDamage=function(guid,current)
		local amount=guid=="mob2" and 35 or 0
		if current then return amount,amount>=current end
		return amount,nil
	end}
	row.dotDamage={SetText=function(self,value) record(); self.value=value end}
	row.dotSkull={Show=function(self) record(); self.visible=true end,
		Hide=function(self) record(); self.visible=false end}
	row.healthBar.GetWidth=function() return 100 end
	row.dotShade={ClearAllPoints=record,SetPoint=function(self,side,parent,edge,x) self.left=x end,
		SetWidth=function(self,w) self.width=w end,Show=row.dotSkull.Show,Hide=row.dotSkull.Hide}
	row.dotShade.edge={Show=function(self) self.visible=true end,Hide=function(self) self.visible=false end}
	tick(row)
	assert(row.dotDamage.value==35 and row.dotSkull.visible)
	assert(row.dotShade.visible and row.dotShade.left==0 and row.dotShade.width==40 and not row.dotShade.edge.visible)
	writes=0; tick(row); assert(writes==0)
	actual=70; tick(row)
	assert(not row.dotSkull.visible and row.dotShade.left==20 and row.dotShade.width==20 and row.dotShade.edge.visible)
	actual=nil; tick(row)
	assert(not row.dotShade.visible and not row.dotShade.edge.visible and not Cursive.IsDotLethal(row.guid) and row.dotDamage.value==35)
	actual=35; tick(row); assert(row.dotSkull.visible)
	assert(Cursive.IsDotLethal(row.guid))
	Cursive.db.profile.hidedotmarksraid=true
	party=4; signal(); tick(row)
	assert(row.dotSkull.visible and row.dotDamage.value==35)
	raid=10; signal(); tick(row)
	assert(not row.dotSkull.visible and row.dotDamage.value=="" and row.dotShade.visible and row.lastLethal)
	raid=0; Cursive.db.profile.hidedotmarksparty=true; signal(); tick(row)
	assert(not row.dotSkull.visible and row.dotDamage.value=="")
	party=0; signal(); tick(row)
	assert(row.dotSkull.visible and row.dotDamage.value==35)
	Cursive.db.profile.hidedotmarksraid,Cursive.db.profile.hidedotmarksparty=nil,nil
	Cursive.db.profile.hideshaderaid=true
	raid=10; signal(); tick(row)
	assert(not row.dotShade.visible and row.dotSkull.visible and row.dotDamage.value==35)
	raid=0; party=2; signal(); tick(row)
	assert(row.dotShade.visible)
	Cursive.db.profile.hideshadeparty=true; tick(row)
	assert(not row.dotShade.visible and row.lastLethal)
	party=0; signal(); tick(row)
	assert(row.dotShade.visible)
	Cursive.db.profile.hideshaderaid,Cursive.db.profile.hideshadeparty=nil,nil
	DoesItDieVanilla.dotBreakdownForUnit=function() return {{damage=25},{damage=10,provisional=true}},35 end
	assert(not Cursive.IsDotLethal(row.guid))
	DoesItDieVanilla.dotBreakdownForUnit=nil
	row.guid="mob3"; tick(row)
	assert(row.dotDamage.value=="" and not row.dotSkull.visible)
	row.dotSkull=nil; GetUnitField=nil; row.guid="mob2"; tick(row)
	assert(row.dotDamage.value==35)
	DoesItDieVanilla=nil
	local cleared=0
	function SetFlash(icon,speed) assert(icon and not speed); cleared=cleared+1 end
	local retired={renderPass=1,slotCount=1,shadowVulnIcon={},curse1={},IsShown=function() return true end,
		Hide=function(self) self.hidden=true end}
	ui.unitFrames={{retired}}; ui.renderPass=2
	local update=assert(loadstring(section(src,"local function UpdateVisibleRows","ui:SetAllPoints()").." return UpdateVisibleRows"))()
	update(now,true)
	assert(retired.hidden and cleared==2)
	local renders=0
	local snapshot={revision=1}
	function Cursive.AuraSnapshot() return snapshot end
	Cursive.curses={guids={},failures={}}
	Cursive.db.profile.maxrow=5
	function GetBarCords() return 0,0 end
	local row={guid="a",IsShown=function() return true end,SetPoint=record,ClearAllPoints=record}
	ui.unitFrames={{row}}
	function RenderAuras(bar,g,s)
		renders=renders+1
		bar.auraRevision,bar.sleepUntil=s.revision,now+.25
	end
	local display=assert(loadstring(section(src,"local function DisplayGuid","local function CheckForCleanup").." return DisplayGuid"))()
	local function render(guid)
		ui.col,ui.row,ui.numDisplayed=1,1,0
		display(guid)
	end
	render("a"); render("a"); assert(renders==1)
	snapshot.revision=2; render("a"); assert(renders==2)
	render("b"); assert(renders==3)
	Cursive.curses.failures.b={}; render("b"); assert(renders==3)
	Cursive.curses.failures.b=nil; now=now+.3; render("b"); assert(renders==4)
	SlashCmdList={}
	local log={}
	DEFAULT_CHAT_FRAME={AddMessage=function(_,s) table.insert(log,s) end}
	local cpu,mem=12,100
	function UpdateAddOnCPUUsage() end
	function UpdateAddOnMemoryUsage() end
	function GetAddOnCPUUsage() return cpu end
	function GetAddOnMemoryUsage() return mem end
	local bridge=read("classicapi.lua")
	assert(loadstring("local stats={scans=0,deltas=0}\n"..section(bridge,"if SlashCmdList then","SLASH_CURSIVEAURAS1").." end"))()
	SlashCmdList.CURSIVEPERF()
	now=now+10; cpu=32; mem=98
	SlashCmdList.CURSIVEPERF()
	assert(string.find(log[5],"2.000 ms/s",1,true) and string.find(log[6],"-2.0 KB",1,true))
	UpdateAddOnCPUUsage=nil; UpdateAddOnMemoryUsage=nil
	SlashCmdList.CURSIVEPERF()
	print("Aura wake-up and optional profiler tests passed")
	print("Health changes, target swaps, markers, recycled rows and flash cleanup passed")
end
