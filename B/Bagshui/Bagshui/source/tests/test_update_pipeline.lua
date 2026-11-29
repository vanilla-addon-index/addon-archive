-- Run from the repository root with Lua 5.0. Native UI/slot reads are mocked;
-- the actual open/close, update, dry-run, category and sort-cache code runs.
local now, evaluations, sorts = 100, 0, 0
local function noop() end
GetTime = function() return now end
PlaySound = noop
L = setmetatable({}, { __index = function(t, key) return key end })
BsUtil = {
  TableClear = function(t) for k in pairs(t) do t[k] = nil end; table.setn(t, 0) end,
  ObjectsEqual = function(a, b) return a == b end,
}
Bagshui = {
  prototypes = { Ui = { New = function() return {} end } }, components = {},
  currentCharacterId = "Player", characters = {}, sharedCharacters = {},
  AddComponent = function(self, callback) callback() end,
  AddConstants = function(self, values) for k, v in pairs(values) do _G[k] = v end end,
  QueueClassCallback = noop, PrintWarning = error,
}
BsCategories = {
  defaultCategory = "Default",
  Categorize = function(self, item)
    evaluations = evaluations + 1
    item.bagshuiCategoryId = "Default"
    item.bagshuiGroupId = "group"
  end,
  GetErrors = function() return "" end,
}
BsSortOrders = { SortGroup = function(self, items)
  sorts = sorts + 1
  table.sort(items, function(a, b) return a.count < b.count end)
end }
assert(loadfile("Components/Inventory.lua"))()
assert(loadfile("Components/Inventory.Layout.lua"))()
assert(loadfile("Components/Inventory.Ui.lua"))()
local Inventory = Bagshui.prototypes.Inventory

local function state()
  return { groups = { group = {} }, groupItems = { group = {} } }
end
local function newInventory()
  local current, proposed = state(), state()
  local inventory = setmetatable({
    settings = { disableAutomaticResort = false }, activeCharacterId = "Player",
    inventoryTypeSavedVars = "bags", containerIds = { 0 },
    containers = { [0] = { numSlots = 2 } },
    inventory = { [0] = {
      { itemString = "item:1", count = 2, bagNum = 0, slotNum = 1 },
      { itemString = "item:2", count = 1, bagNum = 0, slotNum = 2 },
    } },
    currentLayoutState = current, proposedLayoutState = proposed,
    groups = current.groups, groupItems = current.groupItems,
    categoriesToGroups = { Default = "group" }, activeGroups = { group = {} },
    fullCategorizeNeeded = true,
    Visible = function() return true end, IsDragInProgress = function(self) return self.dragging end,
    UpdateCache = function(self)
      self.cacheChanged = self.inputChanged
      self.cacheNeedsCategorize = self.inputChanged
      self.inputChanged = false
    end,
    ValidateLayout = noop,
    UpdateLayoutLookupTables = function(self)
      self.lookupTablesWereRebuilt = self.lookupTablesStale
      self.lookupTablesStale = false
    end,
    UpdateItemSlotColors = noop, FindSpecialItems = noop, UpdateBagBar = noop,
    UpdateToolbar = noop, NotifySkinOfPositionChange = noop,
    UpdateWindow = function(self) self.windowUpdateNeeded = false end,
    uiFrame = { StopMovingOrSizing = noop }, ReleaseDragOutline = noop,
    CloseMenusAndClearFocuses = noop, ClearEditModeCursor = noop,
    InitializeEmptySlotStackTracking = noop,
  }, { __index = Inventory })
  Bagshui.characters.Player = { bags = {
    inventory = inventory.inventory, containers = inventory.containers,
  } }
  return inventory
end

local inv = newInventory()
inv:UiFrame_OnShow()
assert(evaluations == 2 and sorts == 1 and not inv.dryRun)
assert(inv.groupItems.group[1].itemString == "item:2", "open did not commit sorted layout")
inv:UiFrame_OnHide()
assert(not inv.fullCategorizeNeeded, "closing unchanged character invalidated categories")
now = 110
inv:UiFrame_OnShow()
assert(evaluations == 2 and sorts == 1, "warm open reevaluated or resorted unchanged items")
assert(not inv.dryRun and not inv.applyResortOnOpen)

inv.inventory[0][1].count = 0
inv:UiFrame_OnShow()
assert(evaluations == 3 and sorts == 2, "changed slot did not refresh selectively")
assert(inv.groupItems.group[1].itemString == "item:1")
now = 161
inv:UiFrame_OnShow()
assert(evaluations == 5 and sorts == 3, "expired full category pass was skipped")

inv.forceResort = true -- Explicit Resort must still invalidate all categories.
inv:Update()
assert(evaluations == 7 and not inv.dryRun)
inv.lookupTablesStale = true
inv.windowUpdateNeeded = true
inv:Update()
assert(evaluations == 9, "changed layout failed to invalidate categories")

inv.settings.disableAutomaticResort = true
inv:UiFrame_OnShow()
assert(inv.dryRun and evaluations == 9, "automatic-resort setting ignored")
assert(inv.groupItems == inv.currentLayoutState.groupItems, "dry-run tables leaked")
inv.fullCategorizeNeeded = true -- Quest/gear/external dependency invalidation.
inv:UiFrame_OnShow()
assert(evaluations == 11 and inv.dryRun)

inv.settings.disableAutomaticResort = false
inv.dragging = true
inv:UiFrame_OnShow()
assert(inv.applyResortOnOpen and inv.updateDeferredByDrag)
inv.dragging = false
inv:RunUpdateDeferredByDrag()
inv:Update() -- Execute the queued callback (the test does not run the timer driver).
assert(not inv.applyResortOnOpen and not inv.dryRun)

Bagshui.characters.Alt = { bags = { inventory = {}, containers = {} } }
inv:SetCharacter("Alt")
assert(inv.fullCategorizeNeeded and inv.forceResort, "real character switch not invalidated")
print("PASS: cold/warm/expired opens, selective changes, explicit resort, layout invalidation, disabled auto-sort, deferred open, character switch")

inv=newInventory(); inv:UiFrame_OnShow()
local fullDraws, contentDraws=0,0
inv.UpdateWindow=function(self)
  if self.windowUpdateNeeded then fullDraws=fullDraws+1 end
  self.windowUpdateNeeded=false
end
local button={bagshuiData={item=inv.inventory[0][1],groupId="group"},IsVisible=function() return true end}
inv.ui={buttons={itemSlots={button}},AssignItemToItemButton=function(self,b,it,g)
  assert(b==button and it==inv.inventory[0][1] and g=="group")
  contentDraws=contentDraws+1
end}
inv.UpdateCache=function(self)
  self.cacheChanged=true; self.cacheNeedsCategorize=true
  self.cacheContentOnly=true; self.windowUpdateNeeded=true; self.resortNeeded=true
end
inv.inventory[0][1].count=7
inv:Update()
assert(contentDraws==1 and fullDraws==0 and inv.dryRun,"content update rebuilt geometry")
assert(inv.enableResortIcon,"changed sorting did not enable Resort")
inv.windowUpdateNeeded=true
inv:Update(); assert(fullDraws==1 and contentDraws==1,"explicit redraw suppressed")
inv.forceResort=true
inv:Update(); assert(fullDraws==2 and contentDraws==1,"forced sort suppressed")
inv.UpdateCache=function(self)
  self.cacheChanged=true; self.cacheNeedsCategorize=true
  self.cacheContentOnly=false; self.windowUpdateNeeded=true; self.resortNeeded=true
end
inv:Update(); assert(fullDraws==3,"identity/geometry fallback suppressed")

-- Real event dispatch accumulates bag IDs through delayed flushes.
inv.initialized=true; inv.myContainerIds={[0]=true,[1]=true}
inv.events={BAG_UPDATE_DELAYED=true}; inv.QueueUpdate=noop
inv:OnEvent("BAG_UPDATE",0); inv:OnEvent("BAG_UPDATE",1)
assert(inv.dirtyCacheBags[0] and inv.dirtyCacheBags[1] and inv.bagUpdatePending)
inv:OnEvent("BAG_UPDATE_DELAYED")
assert(inv.dirtyCacheBags[0] and inv.dirtyCacheBags[1] and not inv.bagUpdatePending)
inv:OnEvent("ITEM_LOCK_CHANGED")
assert(inv.cacheScanAll and inv.forceCacheUpdate,"ambiguous lock event not full-scan")
print("PASS: content redraw without geometry, forced/identity fallbacks, dirty-bag event coalescing, lock fallback")
