-- Lua 5.0; actual movement code with simulated slots, time and server replies.
local now, world, tasks, packets, calls, results, progress, rejectAt, raiseAt
local function noop() end
local function clear(t) for k in pairs(t) do t[k] = nil end; table.setn(t, 0) end
L = setmetatable({}, { __index = function(t, k) return k end })
BS_ITEM_STOCK_STATE = { NO_CHANGE = "", DOWN = "down" }
BsUtil = { TableClear = clear, TableCopyFlat = function(a,b) clear(b); for i,v in ipairs(a) do table.insert(b,v) end end }
BsItemInfo = { IsContainer = function(self,item) return item.isBag or item.type == "Container" end }
Bagshui = {
  prototypes = { Ui = { New = function() return {} end } }, components = { Bank = { atBank = true } },
  AddComponent = function(self, f) f() end,
  AddConstants = function(self, t) for k,v in pairs(t) do _G[k] = v end end,
  ShowAndLogErrorMessage = noop, ShowErrorMessage = noop,
  QueueClassCallback = function(self, owner, callback, delay, noReset, a,b,c,d)
    if not noReset or not tasks[callback] then
      tasks[callback] = { owner = owner, at = now + delay, a=a,b=b,c=c,d=d }
    end
  end,
}
GetTime = function() return now end
GetContainerNumSlots = function(bag) return world[bag] and 10 or 0 end
ContainerIDToInventoryID = function(bag) return bag end
local bagLinks
GetInventoryItemLink = function(unit, bag) return bagLinks[bag] end
GetContainerItemLink = function(bag, slot) return world[bag] and world[bag][slot] and world[bag][slot].key end
GetContainerItemInfo = function(bag, slot)
  local item = world[bag] and world[bag][slot]
  if item then return "texture", item.count, item.locked end
end
GetItemInfo = function() return "item", nil, nil, nil, nil, nil, 20 end
C_Container = { MoveItem = function(sb,ss,tb,ts,count)
  calls = calls + 1
  if calls == raiseAt then error("native failure") end
  if calls == rejectAt then return false end
  table.insert(packets, { sb=sb,ss=ss,tb=tb,ts=ts,count=count })
  return true
end }
assert(loadfile("Components/Inventory.lua"))()
assert(loadfile("Components/Inventory.Actions.lua"))()
local Inventory = Bagshui.prototypes.Inventory
IsInventoryItemLocked=function() return nil end
ClearCursor=function() end
Bagshui.components.Bank.QueueUpdate=noop
local A, B = "item:1:0:0:0", "item:2:0:0:0"
local function reset()
  now, calls, progress = 0, 0, 0
  world, tasks, packets, results = { [0]={}, [1]={}, [-1]={} }, {}, {}, {}
  bagLinks = { [1] = "item:100:0:0:0" }
  rejectAt, raiseAt = nil, nil
  Bagshui.activeMoveBatch, Bagshui.activeBagSwap = nil, nil
  Bagshui.components.Bank.atBank = true
  return setmetatable({ queuedMoveSources={}, queuedMoveTargets={}, queuedMoveCounts={},
    tempMoveTargets={}, QueueUpdate=noop, UpdateCache=noop, UpdateWindow=noop,
    GetBagFamily=function() return 0 end,
    UpdateSwapBagProgress=noop,
  }, { __index=Inventory })
end
local function put(bag, slot, key, count, locked)
  world[bag][slot] = key and {key=key,count=count,locked=locked} or nil
end
local function ref(bag,slot)
  local item = world[bag][slot]
  return { bagNum=bag,slotNum=slot,itemString=item and item.key,
    count=item and item.count or 0,maxStackCount=20,name="item",bagshuiStockState="" }
end
local function start(inv)
  inv:MoveItems(function(ok) table.insert(results, ok and "ok" or "failed") end,
    function(n) progress=n end)
end
local function advance(seconds)
  local stop = now + seconds
  while now < stop do
    now = now + 0.05
    local ready, pendingTask
    for callback, task in pairs(tasks) do
      if task.at <= now then
        ready, pendingTask = callback, task
        break
      end
    end
    if ready then
      tasks[ready] = nil
      ready(pendingTask.owner,pendingTask.a,pendingTask.b,pendingTask.c,pendingTask.d)
    end
  end
end
local function deliver()
  for _, op in ipairs(packets) do
    local source, target = world[op.sb][op.ss], world[op.tb][op.ts]
    local key = source.key
    local count = math.max(1,source.count) - op.count
    put(op.sb,op.ss,count>0 and key or nil,count)
    put(op.tb,op.ts,key,(target and target.count or 0)+op.count)
  end
  clear(packets)
end

local inv = reset()
put(0,1,A,5); put(0,3,B,2)
local first = ref(0,1)
inv:QueueMove(first,ref(0,2)); inv:QueueMove(ref(0,3),ref(0,4))
start(inv)
assert(calls==2 and progress==0 and table.getn(results)==0, "independent moves not batched")
first.bagNum,first.slotNum = 1,9 -- Cache record mutation must not alter frozen coordinates.
inv:OnEvent("BAG_UPDATE_DELAYED")
advance(0.2)
assert(progress==0 and calls==2 and table.getn(results)==0, "unrelated event confirmed/resubmitted moves")
deliver(); advance(0.2)
assert(results[1]=="ok" and progress==2 and not Bagshui.activeMoveBatch)
advance(1); assert(table.getn(results)==1, "completion repeated")

inv=reset(); put(0,1,A,5)
inv:QueueMove(ref(0,1),ref(0,2),2); inv:QueueMove(ref(0,1),ref(0,3),3)
start(inv); assert(calls==1)
deliver(); advance(0.2); assert(calls==2 and progress==1)
deliver(); advance(0.2); assert(results[1]=="ok" and world[0][2].count==2 and world[0][3].count==3)

inv=reset(); put(0,1,A,-5)
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
assert(packets[1].count==1); deliver(); advance(0.2); assert(results[1]=="ok")

inv=reset(); put(0,1,A,3); rejectAt=1
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
assert(results[1]=="failed" and progress==0 and calls==1)
inv=reset(); put(0,1,A,3); raiseAt=1
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
assert(results[1]=="failed" and not Bagshui.activeMoveBatch)

inv=reset(); put(0,1,A,3)
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
advance(3.2); assert(results[1]=="failed" and calls==1, "unacknowledged send retried or hung")

inv=reset(); put(0,1,A,3,1)
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
advance(0.2); assert(calls==0)
world[0][1].locked=nil; advance(0.2); assert(calls==1)
deliver(); advance(0.2); assert(results[1]=="ok")
inv=reset(); put(0,1,A,3,1)
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
advance(3.2); assert(results[1]=="failed" and calls==0)

inv=reset(); put(0,1,A,5)
inv:QueueMove(ref(0,1),ref(0,2),2); inv:QueueMove(ref(0,1),ref(0,3),3)
start(inv); deliver(); put(0,3,B,1); advance(0.2)
assert(results[1]=="failed" and calls==1, "changed destination received a dependent move")

inv=reset(); put(0,1,A,5); put(0,2,A,19)
inv:QueueMove(ref(0,1),ref(0,2),2); start(inv)
assert(results[1]=="failed" and calls==0, "overfull plan sent")

inv=reset(); put(-1,1,A,2)
inv:QueueMove(ref(-1,1),ref(0,2)); start(inv)
Bagshui.components.Bank.atBank=false; advance(0.2)
assert(results[1]=="failed" and calls==1, "bank closure not cancelled")

inv=reset(); put(1,1,A,2)
inv:QueueMove(ref(1,1),ref(0,2)); start(inv)
bagLinks[1]="item:101:0:0:0"; advance(0.2)
assert(results[1]=="failed", "bag replacement was not detected")

inv=reset(); put(0,1,A,2); put(0,3,B,2); rejectAt=2
inv:QueueMove(ref(0,1),ref(0,2)); inv:QueueMove(ref(0,3),ref(0,4)); start(inv)
assert(table.getn(results)==0, "callback fired before earlier sent move settled")
deliver(); advance(0.2); assert(results[1]=="failed" and progress==1)

-- Real Restack modifies cached counts while planning. Live counts must win.
inv=reset(); put(0,1,A,15); put(0,2,A,12); put(0,3,A,8)
inv.inventory={ [0]={ref(0,1),ref(0,2),ref(0,3)} }
for _,item in ipairs(inv.inventory[0]) do item.id=1 end
inv.partialStacks={ [1]=3 }; inv.multiplePartialStacks=true
inv:Restack(true)
assert(calls==1); deliver(); advance(0.2); deliver(); advance(0.2)
assert(not inv.moveBatch_active and world[0][1].count==20 and world[0][2].count==15 and not world[0][3])

-- A timed-out empty phase must never attempt to equip or refill.
inv=reset(); Bagshui.activeBagSwap=inv
inv.swapBag_itemString="item:200:0:0:0"; inv.swapBag_emptyWaits=12
inv.swapBag_oldItemString=bagLinks[1]
local bag={bagNum=0,slotNum=1,itemString=inv.swapBag_itemString,isBag=true}
inv.ContainerIsEmpty=function() return false end
inv.EquipBag=function() error("equipped nonempty bag") end
inv:SwapBag(bag,1,2)
assert(not Bagshui.activeBagSwap)

-- A source-only server update must not acknowledge the destination.
inv=reset(); put(0,1,A,3)
inv:QueueMove(ref(0,1),ref(0,2)); start(inv)
put(0,1,nil,0); advance(0.2)
assert(progress==0 and table.getn(results)==0 and calls==1)
put(0,2,A,3); advance(0.2); assert(results[1]=="ok")

-- Validate frozen refill sources before specialty filtering or capacity pruning.
inv=reset(); put(0,1,A,3)
local frozen=ref(0,1); frozen.expectedMoveCount=3
inv.inventory={ [1]={} }
put(0,1,B,3)
inv:FillBag(1,{frozen},function(ok) assert(ok==false); table.insert(results,"failed") end)
assert(results[1]=="failed" and calls==0)

-- Cursor success does not mean the equipped bag is visible yet.
inv=reset(); Bagshui.activeBagSwap=inv
inv.swapBag_itemString="item:200:0:0:0"
inv.swapBag_oldItemString=bagLinks[1]
put(0,1,inv.swapBag_itemString,1)
local newBag=ref(0,1); newBag.isBag=true
inv.ContainerIsEmpty=function() return true end
inv.EquipBag=function(self,item,bagNum,done) done(true) end
local filled=false
inv.FillBag=function(self,bagNum,items,done) filled=true; done(true) end
inv:SwapBag(newBag,1,2); advance(0.3)
assert(not filled and Bagshui.activeBagSwap==inv)
bagLinks[1]=inv.swapBag_itemString
advance(0.4); assert(filled and not Bagshui.activeBagSwap)

-- Another equipped bag appearing between phases must not be overwritten.
inv=reset(); Bagshui.activeBagSwap=inv
inv.swapBag_oldItemString="item:999:0:0:0"
inv.ContainerIsEmpty=function() return true end
inv.EquipBag=function() error("overwrote a changed bag") end
inv:SwapBag(newBag,1,2); assert(not Bagshui.activeBagSwap)
print("PASS: batches, dependencies, charged items, rejected/error sends, timeout, locks, changed slots/bags, bank closure, partial failure, real Restack, swap timeout")

-- Native swaps send a single equip action, with no content evacuation/refill.
local function nativeInventory()
  local instance=reset()
  instance.settings={serverNativeBagSwap=true}
  instance.EmptyBag=function() error("native path evacuated contents") end
  instance.FillBag=function() error("native path refilled contents") end
  return instance
end
local NEW="item:200:0:0:0"
inv=nativeInventory(); put(0,1,NEW,1); put(1,1,A,7)
local source=ref(0,1); source.type="Container"
local equippedCalls=0
inv.EquipBag=function(self,item,bag,done)
  equippedCalls=equippedCalls+1
  put(item.bagNum,item.slotNum,bagLinks[bag],1)
  bagLinks[bag]=NEW
  done(true)
end
inv:SwapBag(source,1)
assert(equippedCalls==1 and calls==0,"external replacement used move packets")
advance(0.3)
assert(not inv.nativeBagSwap and not Bagshui.activeBagSwap and world[1][1].count==7)

inv=nativeInventory(); put(1,1,NEW,1); put(1,2,A,9)
source=ref(1,1); source.type="Container"
equippedCalls=0
inv.EquipBag=function(self,item,bag,done)
  equippedCalls=equippedCalls+1
  assert(item.bagNum~=bag)
  put(item.bagNum,item.slotNum,bagLinks[bag],1); bagLinks[bag]=NEW; done(true)
end
inv:SwapBag(source,1)
assert(calls==1 and equippedCalls==0 and packets[1].ss==1)
deliver(); advance(0.4)
assert(equippedCalls==1 and calls==1 and not inv.nativeBagSwap and world[1][2].count==9)

-- No external space: no requests and no old-method fallback.
inv=nativeInventory(); put(1,1,NEW,1)
for _,bag in ipairs({0,-1}) do for slot=1,10 do put(bag,slot,A,1) end end
source=ref(1,1); source.type="Container"
inv.EquipBag=function() error("equipped inner bag without moving it") end
inv:SwapBag(source,1); assert(calls==0 and not inv.nativeBagSwap)

-- Unconfirmed or rejected equip attempts stop, never replay.
inv=nativeInventory(); put(0,1,NEW,1)
source=ref(0,1); source.type="Container"
equippedCalls=0
inv.EquipBag=function(self,item,bag,done) equippedCalls=equippedCalls+1; done(true) end
inv:SwapBag(source,1); inv:SwapBag(source,1)
advance(3.3); assert(equippedCalls==1 and not inv.nativeBagSwap and calls==0)
inv=nativeInventory(); put(0,1,NEW,1)
source=ref(0,1); source.type="Container"
inv.EquipBag=function(self,item,bag,done) done(false) end
inv:SwapBag(source,1); assert(not inv.nativeBagSwap and calls==0)

-- Bank closure during equip confirmation cancels; late callbacks are ignored.
inv=nativeInventory(); bagLinks[5]="item:100:0:0:0"; put(0,1,NEW,1)
source=ref(0,1); source.type="Container"
local late
inv.EquipBag=function(self,item,bag,done) late=done end
inv:SwapBag(source,5); Bagshui.components.Bank.atBank=false
advance(0.2); assert(not inv.nativeBagSwap)
late(true); assert(not inv.nativeBagSwap)
print("PASS: native single-equip swap, one-item inside-bag relocation, no-space/rejection/timeout, repeated clicks, bank closure and stale callback")
