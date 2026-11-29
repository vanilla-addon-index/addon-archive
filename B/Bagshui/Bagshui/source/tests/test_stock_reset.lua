-- Run from the repository root with Lua 5.0. Native UI and cache reads are mocked.
local function noop() end
local function clear(t) for k in pairs(t) do t[k] = nil end end
Bagshui = {
  prototypes = { Inventory = {} },
  characters = {},
  sharedCharacters = {},
  AddComponent = function(self, fn) fn() end,
}
BsUtil = { TableClear = clear }
BS_ITEM_STOCK_STATE = { NEW = "New", NO_CHANGE = "" }
assert(loadfile("Components/Inventory.Actions.lua"))()
assert(loadfile("Components/Inventory.Layout.lua"))()
local Inventory = Bagshui.prototypes.Inventory

local function fixture(visible, online)
  local item = { bagshuiDate = 42, bagshuiStockState = BS_ITEM_STOCK_STATE.NEW }
  local inventory = setmetatable({
    inventory = { [0] = { item } },
    hasChanges = true,
    highlightChanges = true,
    shadowStockState = { old = BS_ITEM_STOCK_STATE.NEW },
    shadowBagshuiDate = { old = 42 },
    shown = visible,
    Visible = function(self) return self.shown end,
    IsDragInProgress = function() return false end,
    UpdateOnlineStatus = function(self) self.online = online end,
    UpdateCache = function(self)
      if self.online and self.cacheUpdateNeeded then
        assert(item.bagshuiStockState == BS_ITEM_STOCK_STATE.NO_CHANGE, "update saw stale item state")
        assert(not self.shadowStockState.old and not self.shadowBagshuiDate.old, "update saw stale shadows")
        self.cacheUpdateNeeded = false
      end
    end,
    ValidateLayout = noop,
    ManageDryRun = noop,
    UpdateLayoutLookupTables = noop,
    FindSpecialItems = noop,
    UpdateWindow = function(self)
      self.redraws = (self.redraws or 0) + 1
      local docked = self.dockedInventory or self.dockedToInventory
      self.toolbarEnabled = self.hasChanges or (docked and docked.hasChanges)
      self.windowUpdateNeeded = false
    end,
    UpdateBagBar = noop,
    UpdateToolbar = noop,
  }, { __index = Inventory })
  return inventory, item
end

local function check(fromDocked, dockedVisible, online)
  local bags, bagItem = fixture(true, online)
  local keyring, keyItem = fixture(dockedVisible, online)
  bags.dockedInventory, keyring.dockedToInventory = keyring, bags
  local source = fromDocked and keyring or bags
  source:ResetStockState()
  assert(keyItem.bagshuiStockState == BS_ITEM_STOCK_STATE.NO_CHANGE, "Keyring stock badge remained")
  assert(bagItem.bagshuiStockState == BS_ITEM_STOCK_STATE.NO_CHANGE, "Bags stock badge remained")
  assert(bagItem.bagshuiDate == 0 and keyItem.bagshuiDate == 0)
  for _, inv in ipairs({ bags, keyring }) do
    assert(not inv.hasChanges and not inv.highlightChanges)
    assert(not next(inv.shadowStockState) and not next(inv.shadowBagshuiDate))
  end
  assert(bags.redraws == 1 and not bags.toolbarEnabled)
  if dockedVisible then
    assert(keyring.redraws == 1)
  else
    assert(keyring.redraws == nil and keyring.windowUpdateNeeded)
    keyring.shown = true
    keyring:Update()
    assert(keyring.redraws == 1 and not keyring.toolbarEnabled)
  end
end

check(false, true, true)
check(false, false, true)
check(false, false, false)
check(true, true, true)
check(true, true, false)
local standalone, item = fixture(true, true)
standalone:ResetStockState()
assert(item.bagshuiDate == 0 and standalone.redraws == 1)
local function checkMixedCharacters(useSharedCharacter)
  -- Closing Keyring calls SetCharacter(currentCharacterId) while Bags can
  -- remain open on another character.
  local bags, altItem = fixture(true, false)
  local keyring, currentKey = fixture(false, true)
  bags.activeCharacterId, keyring.activeCharacterId = "Alt", "Current"
  bags.dockedInventory, keyring.dockedToInventory = keyring, bags
  keyring.inventoryTypeSavedVars = "keyring"
  local altKey = { bagshuiDate = 42, bagshuiStockState = BS_ITEM_STOCK_STATE.NEW }
  local characters = useSharedCharacter and Bagshui.sharedCharacters or Bagshui.characters
  characters.Alt = { keyring = { inventory = { [-2] = { altKey } } } }
  bags:ResetStockState()
  assert(altItem.bagshuiDate == 0)
  assert(altKey.bagshuiDate == 0 and altKey.bagshuiStockState == BS_ITEM_STOCK_STATE.NO_CHANGE)
  assert(currentKey.bagshuiDate == 42 and currentKey.bagshuiStockState == BS_ITEM_STOCK_STATE.NEW,
    "Reset from Alt Bags incorrectly cleared the logged-in character's Keyring")
  assert(keyring.hasChanges and keyring.highlightChanges and keyring.shadowBagshuiDate.old == 42)
  assert(keyring.shadowStockState.old == BS_ITEM_STOCK_STATE.NEW and not keyring.windowUpdateNeeded)
  characters.Alt = nil
end

checkMixedCharacters(false)
checkMixedCharacters(true)
print("PASS: standalone, docked, hidden, offline and cross-character stock resets")
