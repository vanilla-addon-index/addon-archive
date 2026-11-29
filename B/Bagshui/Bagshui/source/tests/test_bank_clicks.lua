-- Run with Lua 5.0 from the addon root. Exercises the real click handler.
local now, calls, refreshes = 0, 0, 0
local world = { [0]={}, [-1]={} }
local function noop() end
local function no() return false end
Bagshui = { prototypes={Inventory={},InventoryUi={}}, components={},
  AddComponent=function(self,fn) fn() end }
GetTime=function() return now end
CursorHasItem=no
IsAltKeyDown=no; IsControlKeyDown=no; IsShiftKeyDown=no; IsAddOnLoaded=no
GetContainerNumSlots=function() return 2 end
GetContainerItemLink=function(b,s) return world[b][s] and world[b][s].key end
GetContainerItemInfo=function(b,s)
  local item=world[b][s]
  if item then return "texture",item.count,item.locked end
end
ContainerFrameItemButton_OnClick=function(button)
  assert(button=="RightButton")
  calls=calls+1
end
assert(loadfile("Components/Inventory.Ui.ItemButton.lua"))()
local Inventory=Bagshui.prototypes.Inventory
local function inventory(bag)
  return setmetatable({containerIds={bag},inventory={[bag]={}},settings={},online=true,
    ui={IsFrameVisible=no},IsItemClickActionAllowed=no,
    ClearItemPendingSale=noop,ItemButton_OnLeave=noop,
    QueueUpdate=function() refreshes=refreshes+1 end,
  },{__index=Inventory})
end
local bags,bank=inventory(0),inventory(-1)
Bagshui.components.Bags=bags; Bagshui.components.Bank=bank; bank.atBank=true
local A,B="item:1:0:0:0","item:2:0:0:0"
local function put(bag,slot,key,count,locked)
  world[bag][slot]=key and {key=key,count=count,locked=locked} or nil
end
local function click(inv,bag,slot,key)
  inv.inventory[bag][slot]={bagNum=bag,slotNum=slot,itemString=key}
  local button={bagshuiData={bagNum=bag,slotNum=slot,getIdProxy={}}}
  this=button
  inv:ItemButton_OnClick("RightButton")
  assert(this==button,"global this not restored")
end
put(0,1,A,4,0); put(0,2,B,1)
click(bags,0,1,A); assert(calls==1)
for i=1,100 do now=now+0.001; click(bags,0,2,B) end
assert(calls==1,"rapid clicks escaped guard before lock update")
now=0.5; click(bags,0,2,B); assert(calls==1,"unconfirmed transfer overlapped")
put(0,1,nil); put(-1,1,A,4,1)
click(bags,0,2,B); assert(calls==1,"locked destination ignored")
world[-1][1].locked=0
click(bank,-1,1,A); assert(calls==2,"shared guard did not recover across windows")
now=1; put(-1,1,nil); put(0,1,A,4)
click(bags,0,2,A); assert(calls==2,"stale displayed identity used")
click(bags,0,2,B); assert(calls==3)
-- Failed/full-bank request expires; it is never automatically resent.
now=2; click(bags,0,2,B); assert(calls==3)
now=4.1; assert(calls==3)
click(bags,0,2,B); assert(calls==4)
now=8; Bagshui.activeMoveBatch=bags
click(bags,0,2,B); assert(calls==4)
Bagshui.activeMoveBatch=nil; Bagshui.activeBagSwap=bank
click(bags,0,2,B); assert(calls==4)
Bagshui.activeBagSwap=nil
-- Normal right-click behavior outside the bank is not throttled.
bank.atBank=false
click(bags,0,2,B); click(bags,0,2,B); assert(calls==6)
assert(refreshes>0)
print("PASS: actual bank click handler, rapid bursts, delayed updates, live locks, stale slots, both directions, failed transfers, busy queues, non-bank clicks")
