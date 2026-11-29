-- Lua 5.0: run actual tracked-bar code with recording frames and native slots.
local now, geometry, writes, reads = 0,0,0,0
local function noop() end
local methods={}
function methods:SetScript(name,fn) self.scripts[name]=fn end
function methods:Show() self.visible=true end
function methods:Hide() self.visible=false end
function methods:SetWidth(v) geometry=geometry+1; self.width=v end
function methods:SetHeight(v) geometry=geometry+1; self.height=v end
function methods:SetPoint() geometry=geometry+1 end
function methods:ClearAllPoints() geometry=geometry+1 end
function methods:SetText(v) writes=writes+1; self.text=v end
function methods:SetTexture(v) writes=writes+1; self.texture=v end
function methods:SetVertexColor(v) writes=writes+1; self.shade=v end
for _,key in ipairs({"RegisterForClicks","RegisterEvent","SetTexCoord","SetBackdrop","SetBackdropBorderColor",
  "SetHighlightTexture","SetBlendMode","SetFrameStrata","SetMovable","EnableMouse","SetClampedToScreen"}) do methods[key]=noop end
local function widget() return setmetatable({scripts={}}, {__index=methods}) end
methods.CreateTexture=widget; methods.CreateFontString=widget; methods.GetHighlightTexture=widget
CreateFrame=function(kind,name) local f=widget(); _G[name]=f; return f end
GetTime=function() return now end
local count=5
GetContainerNumSlots=function(bag) return bag==0 and 2 or 0 end
GetContainerItemLink=function(bag,slot) reads=reads+1; return slot==1 and "item:1:0:0:0" or "item:2:0:0:0" end
GetContainerItemInfo=function(bag,slot) return "icon"..slot,slot==1 and count or -5 end
GetItemInfo=function() return nil end
Bagshui={components={},currentCharacterData={trackedItems={{id=1},{id=2},{id=3}}},
  environment={BsSettings={showTrackedItemBar=true,trackedItemBarSize=36}},
  AddComponent=function(self,fn) fn() end}
assert(loadfile("Components/TrackedItemBar.lua"))()
local bar=Bagshui.components.TrackedItemBar
local events=BagshuiTrackedItemBarEvents
assert(events.scripts.OnUpdate)
now=0.2; events.scripts.OnUpdate()
assert(not events.scripts.OnUpdate and bar.buttons[1].itemCount==5 and bar.buttons[2].itemCount==1)
assert(bar.buttons[3].count.text=="|cffff40400|r")
local oldGeometry,oldWrites=geometry,writes
bar:Update(); assert(geometry==oldGeometry and writes==oldWrites,"unchanged bar rewrote presentation")
count=9; bar:QueueUpdate(); bar:QueueUpdate()
now=0.4; events.scripts.OnUpdate()
assert(bar.buttons[1].itemCount==9 and geometry==oldGeometry and not events.scripts.OnUpdate)
bar:Update(48,true,"VERTICAL"); assert(geometry>oldGeometry)
oldGeometry=geometry; bar:Update(48,true,"VERTICAL"); assert(geometry==oldGeometry)
bar:Toggle(1); assert(bar.buttons[1].itemId==2 and bar.buttons[1].itemCount==1)
assert(bar.buttons[3].itemId==nil and not bar.buttons[3].visible)
bar:Toggle(4); assert(bar.buttons[3].itemId==4 and bar.buttons[3].visible)
Bagshui.environment.BsSettings.showTrackedItemBar=false
local oldReads=reads
bar:QueueUpdate(); now=1; events.scripts.OnUpdate()
assert(not events.scripts.OnUpdate and reads==oldReads and not BagshuiTrackedItemBar.visible)
Bagshui.environment.BsSettings.showTrackedItemBar=true
bar:QueueUpdate(); bar:Update()
assert(not events.scripts.OnUpdate and not bar.updatePending and BagshuiTrackedItemBar.visible)
event="GET_ITEM_INFO_RECEIVED"; arg1=999; arg2=1
events.scripts.OnEvent(); assert(not bar.updatePending)
arg1=2; events.scripts.OnEvent(); assert(bar.updatePending)
bar:Update(); event=nil
-- Empty membership also detaches the pending handler.
Bagshui.currentCharacterData.trackedItems={}
bar:QueueUpdate(); now=2; events.scripts.OnUpdate()
assert(not events.scripts.OnUpdate and not BagshuiTrackedItemBar.visible)
print("PASS: tracked counts/charges, unchanged presentation, size/orientation, membership reuse, idle detach, hide/show and empty bar")
