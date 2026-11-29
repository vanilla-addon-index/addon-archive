-- Run from the repository root with Lua 5.0. Exercise the actual cache producer
-- and Catalog consumer, including mixed lock/content changes.
local queued, notifications, lastReason = 0, 0, nil
local liveCount, liveLocked, liveCharges = 2, nil, 0
local function noop() end
BS_CATALOG_LOCATIONS = { MONEY = "$$$" }
BS_ITEM_STOCK_STATE = { NO_CHANGE = "", NEW = "new", UP = "up", DOWN = "down" }
BS_ITEM_SKELETON = { locked = 0, readable = 0 }
BsUtil = {
  TableClear = function(t) for k in pairs(t) do t[k] = nil end; table.setn(t, 0) end,
  TrueTableSize = function(t) local n = 0; for k in pairs(t) do n = n + 1 end; return n end,
  TableCopy = function(source, target)
    for k in pairs(target) do target[k] = nil end
    for k, v in pairs(source) do target[k] = v end
  end,
}
BsGameInfo = { itemSubclasses = { Container = { Bag = "Bag" } } }
BsItemInfo = {
  GetUniqueItemId = function(item) return item.itemString end,
  Get = function() return true end,
  GetTooltip = noop,
}
time = function() return 100 end
ContainerIDToInventoryID = function(id) return id end
IsInventoryItemLocked = function() return nil end
GetContainerItemLink = function() return "item:1" end
GetContainerItemInfo = function() return "texture", liveCount, liveLocked end
C_Container = { GetContainerItemCharges = function() return liveCharges end }
Bagshui = {
  environment = {}, components = {}, prototypes = { Inventory = {} },
  AddComponent = function(self, callback) callback() end,
  AddConstants = function(self, values) for k, v in pairs(values) do _G[k] = v end end,
  RegisterEvent = noop,
  QueueClassCallback = noop,
  QueueEvent = function(self, event)
    assert(event == "BAGSHUI_CATALOG_SHOULD_UPDATE")
    queued = queued + 1
  end,
}
assert(loadfile("Components/Catalog.lua"))()
assert(loadfile("Components/Inventory.Cache.lua"))()
local catalog = Bagshui.components.Catalog
catalog.initialized = true
catalog.sharedDirty = false
Bagshui.RaiseEvent = function(self, event, returnStatus, reason)
  assert(event == "BAGSHUI_INVENTORY_CACHE_UPDATE" and returnStatus == nil)
  notifications = notifications + 1
  lastReason = reason
  catalog:OnEvent(event, reason)
end
local item = {
  itemLink = "item:1", itemString = "item:1", id = 1, bagNum = 0, slotNum = 1,
  count = 2, charges = 0, locked = 0, bagshuiGroupId = "group",
  bagshuiStockState = "", bagshuiDate = 0, maxStackCount = 20,
}
local inv = setmetatable({
  inventoryUpdateAllowed = true, online = true, containerIds = { 0 },
  inventory = { [0] = { item } },
  containers = { [0] = { name = "Backpack", type = "Backpack", numSlots = 1,
    texture = "bag", genericType = "Bag" } },
  primaryContainer = { id = 0, name = "Backpack", texture = "bag" },
  partialStacks = {}, emptyGenericContainerSlots = {}, pendingContainerChanges = {},
  preUpdateItemCounts = { ["item:1"] = 2 }, postUpdateItemCounts = {},
  shadowBagshuiDate = {}, shadowStockState = {}, lastUpdateLockedContainers = {},
  GetContainerNumSlots = function() return 1 end,
  InitializeEmptySlotStackTracking = noop, AddItemBagInfo = noop, PrintDebug = noop,
  FindSpecialtyBagMoves = function() return 0 end,
}, { __index = Bagshui.prototypes.Inventory })
local function scan()
  inv.cacheUpdateNeeded = true
  inv:UpdateCache()
end
liveLocked = 1
scan()
assert(item.locked == 1 and lastReason == "LOCK_ONLY" and notifications == 1)
assert(queued == 0 and not catalog.sharedDirty, "lock caused Catalog work")
liveLocked = nil
scan()
assert(item.locked == 0 and notifications == 2 and queued == 0)

liveCount, liveLocked = 3, 1
scan()
assert(item.count == 3 and lastReason == nil and catalog.sharedDirty and queued == 1,
  "mixed content/lock change was suppressed")
liveLocked = nil
scan()
assert(queued == 1 and catalog.sharedDirty, "lock disturbed pending content update")

catalog.sharedDirty = false
liveCharges = 5
scan()
assert(lastReason == nil and catalog.sharedDirty and queued == 2, "charge change was suppressed")
catalog.sharedDirty = false
catalog:OnEvent("BAGSHUI_INVENTORY_CACHE_UPDATE")
assert(catalog.sharedDirty and queued == 3, "legacy event without a reason was suppressed")
print("PASS: cache lock/unlock notifications, content changes, pending update preservation, charges, legacy event")

-- A dirty-bag scan must still rebuild inventory-wide totals and Restack state.
local second = {}
for k,v in pairs(item) do second[k]=v end
second.bagNum=1; second.count=5; second.locked=0; second.charges=0
inv.containerIds={0,1}; inv.inventory[1]={second}
inv.containers[1]={name="Bag",type="Bag",numSlots=1,texture="bag",genericType="Bag"}
GetBagName=function() return "Bag" end
GetInventoryItemLink=function() return "item:100" end
GetItemInfo=function() return nil,nil,nil,nil,nil,"Bag",nil,nil,"bag" end
local reads={[0]=0,[1]=0}
GetContainerItemLink=function(bag) reads[bag]=reads[bag]+1; return "item:1" end
GetContainerItemInfo=function(bag) return "texture",bag==0 and liveCount or 5, nil end
C_Container.GetContainerItemCharges=function() return 0 end
BsItemInfo.GetUniqueItemId=function(self,it) return it.itemString .. ":" .. it.bagNum end
inv.preUpdateItemCounts["item:1"]=8
liveCount=4
inv.dirtyCacheBags={[0]=true}
scan()
assert(reads[0]==1 and reads[1]==0,"untouched bag was read natively")
assert(inv.preUpdateItemCounts["item:1"]==9 and inv.partialStacks[1]==2 and inv.multiplePartialStacks,
  "selective scan lost untouched totals or partial stacks")
assert(inv.containers[1].slotsFilled==1 and inv.cacheContentOnly)
assert(not next(inv.dirtyCacheBags),"dirty bags not consumed")
inv.dirtyCacheBags[0]=true; inv.dirtyCacheBags[1]=true
scan(); assert(reads[0]==2 and reads[1]==1,"coalesced bag omitted")
inv.dirtyCacheBags[0]=true; inv.forceCacheUpdate=true
scan(); assert(reads[1]==2 and not inv.cacheContentOnly,"forced scan stayed selective")
inv.dirtyCacheBags[0]=true; inv.cacheScanAll=true
scan(); assert(reads[1]==3,"generic invalidation lost")
-- A missing item-info reply preserves dirty state and forces a complete retry.
liveCount=6; inv.dirtyCacheBags[0]=true
BsItemInfo.Get=function() return false end
local beforeFailureNotifications=notifications
scan(); assert(inv.cacheScanAll and inv.dirtyCacheBags[0] and inv.cacheUpdateNeeded)
assert(inv.cacheUpdateIncomplete and inv.pendingItemInfo[1] and notifications==beforeFailureNotifications,
  "failed pass was published or not registered for retry")
BsItemInfo.Get=function() return true end
scan(); assert(reads[1]==4 and not inv.cacheScanAll)
assert(not inv.cacheUpdateIncomplete and not next(inv.pendingItemInfo) and notifications==beforeFailureNotifications+1,
  "recovered cache was not published")
assert(inv.preUpdateItemCounts["item:1"]==11,"retry retained partial aggregate")
local empty={bagNum=1,slotNum=2,emptySlot=1,count=0,charges=0,locked=0,
  bagshuiGroupId="group",bagshuiStockState="",bagshuiDate=0,id=0,maxStackCount=0}
inv.inventory[1][2]=empty; inv.containers[1].numSlots=2
inv.GetContainerNumSlots=function(self,bag) return bag==1 and 2 or 1 end
inv.dirtyCacheBags[0]=true
scan()
assert(reads[1]==4 and inv.emptyGenericContainerSlots[1]==empty,
  "untouched empty slot missing from swap storage")
print("PASS: dirty-bag native reads, coalesced scans, whole-inventory aggregates, forced scans and failed-info retry")
