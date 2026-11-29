-- Lua 5.0: actual pending-data scheduler, event dispatch and update barrier.
local function noop() end
L = setmetatable({}, {__index=function(t,k) return k end})
local tasks, queued, scans, draws = {},0,0,0
Bagshui={prototypes={Ui={New=function() return {} end}},components={},
  AddComponent=function(self,f) f() end,
  AddConstants=function(self,t) for k,v in pairs(t) do _G[k]=v end end,
  QueueClassCallback=function(self,owner,fn,delay,noReset)
    if not noReset or not tasks[fn] then tasks[fn]={owner=owner,delay=delay} end
  end}
assert(loadfile("Components/Inventory.lua"))()
assert(loadfile("Components/Inventory.Cache.lua"))()
assert(loadfile("Components/Inventory.Layout.lua"))()
local inv=setmetatable({QueueUpdate=function() queued=queued+1 end}, {__index=Bagshui.prototypes.Inventory})
inv:WaitForItemInfo("item:123:0:0:0")
assert(inv.cacheUpdateIncomplete and inv.pendingItemInfo[123] and tasks[inv.RetryPendingItemInfo].delay==0.25)
inv:OnEvent("GET_ITEM_INFO_RECEIVED",456,1); assert(queued==0)
inv:OnEvent("GET_ITEM_INFO_RECEIVED",123,0); assert(queued==0)
inv:OnEvent("GET_ITEM_INFO_RECEIVED","123",1); assert(queued==1 and inv.forceCacheUpdate)
for attempt=2,5 do
  local task=tasks[inv.RetryPendingItemInfo]; tasks[inv.RetryPendingItemInfo]=nil
  inv:RetryPendingItemInfo()
  inv:WaitForItemInfo("item:123:0:0:0")
  assert(tasks[inv.RetryPendingItemInfo].delay==0.25*(2^(attempt-1)))
end
tasks[inv.RetryPendingItemInfo]=nil
inv:WaitForItemInfo("item:123:0:0:0"); assert(not tasks[inv.RetryPendingItemInfo],"unbounded timer retry")
local oldQueued=queued
inv:OnEvent("GET_ITEM_INFO_RECEIVED",123,1); assert(queued==oldQueued+1,"late ready event lost after timer budget")
inv.cacheUpdateIncomplete=false
oldQueued=queued; inv:RetryPendingItemInfo(); assert(queued==oldQueued,"stale timer refreshed completed scan")
-- A failed cache pass must not flow into layout/categorization, even with an
-- explicit redraw pending. A later complete pass can render again.
inv.Visible=function() return true end
inv.IsDragInProgress=function() return false end
inv.UpdateOnlineStatus=function(self) self.online=true end
inv.UpdateCache=function(self) scans=scans+1; self.cacheUpdateIncomplete=true; return false end
inv.ValidateLayout=function() draws=draws+1 end
inv.windowUpdateNeeded=true
inv:Update(); assert(scans==1 and draws==0 and not inv.windowUpdateBlocked and inv.windowUpdateNeeded)
inv.UpdateCache=function(self) self.cacheUpdateIncomplete=false end
inv.ManageDryRun=noop; inv.UpdateLayoutLookupTables=noop; inv.CategorizeAndSort=noop
inv.UpdateItemSlotColors=noop; inv.FindSpecialItems=noop; inv.UpdateWindow=noop
inv.UpdateBagBar=noop; inv.UpdateToolbar=noop
inv:Update(); assert(draws==1)
print("PASS: pending-ID events, bounded fallback, late success, stale callbacks, incomplete-cache render barrier and recovery")
