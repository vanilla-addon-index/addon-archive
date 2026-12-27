local root = (arg[1] or ".") .. "/"
local mock = dofile(root .. "tests/fixtures/module_mock.lua")

local function CheckBatch()
  local env = mock()
  local api = env.ShaguTweaks.API
  local bagReads, equipmentReads = {}, 0
  api.eventutils = true
  env.C_EventUtils = { IsEventValid = function(event) return event == "BAG_UPDATE_DELAYED" end }
  env.MAX_CONTAINER_ITEMS = 1
  env.ShaguTweaks.HookAddonOrVariable = function() end
  api.GetContainerItemID = function(id) bagReads[id] = (bagReads[id] or 0) + 1 end
  api.GetInventoryItemID = function() equipmentReads = equipmentReads + 1 end
  env.TempEnchant1 = env.CreateFrame("Button", "TempEnchant1")
  env.TempEnchant2 = env.CreateFrame("Button", "TempEnchant2")
  env.TempEnchant1.id, env.TempEnchant2.id = 16, 17
  for i = 1, 3 do
    local name = "ContainerFrame" .. i
    local frame = env.CreateFrame("Frame", name)
    frame.id, frame.IsShown = i - 1, frame.IsVisible
    local button = env.CreateFrame("Button", name .. "Item1", frame)
    button.id, button.IsShown = 1, button.IsVisible
    env.CreateFrame("Button", "CharacterBag" .. (i - 1) .. "Slot")
  end
  env.Load(root .. "mods/item-colors.lua")
  env.ShaguTweaks.ItemRarityEngine:Install()
  local bags
  for _, frame in ipairs(env.frames) do if frame.events.BAG_UPDATE then bags = frame end end
  assert(bags and bags.events.BAG_UPDATE_DELAYED)
  bagReads, equipmentReads = {}, 0
  env.Invoke(bags, "OnEvent", "BAG_UPDATE", 0)
  env.Invoke(bags, "OnEvent", "BAG_UPDATE", 0)
  env.Invoke(bags, "OnEvent", "BAG_UPDATE", 2)
  assert(not next(bagReads))
  env.Invoke(bags, "OnEvent", "BAG_UPDATE_DELAYED")
  assert(bagReads[0] == 1 and bagReads[1] == nil and bagReads[2] == 1 and equipmentReads == 3)
  env.Invoke(bags, "OnEvent", "BAG_UPDATE_DELAYED")
  assert(equipmentReads == 3)
end

CheckBatch()
print("Item rarity: bag bursts batch once, preserve dirty bag identity, and refresh equipped bags once")

local env = mock()
local api = env.ShaguTweaks.API
local purchasedSlots, bankReads = 3, 0
local equipped = { [63] = 101, [64] = 102 }
env.GetNumBankSlots = function() return purchasedSlots end
env.BankButtonIDToInvSlotID = function(buttonID, isBag)
  assert(isBag == 1 and buttonID >= 1 and buttonID <= purchasedSlots)
  return 62 + buttonID
end
local qualities = { [101] = 3, [102] = 1, [103] = 2, [104] = 4 }
api.GetInventoryItemID = function(unit, slot)
  assert(unit == "player")
  if slot == 16 or slot == 17 then return end
  assert(slot >= 63 and slot <= 62 + purchasedSlots)
  bankReads = bankReads + 1
  return equipped[slot]
end
api.GetContainerItemID = function(bag, slot)
  assert(bag == -1 and slot == 1)
  return 103
end
api.GetItemQualityByID = function(itemID) return qualities[itemID] end
api.GetItemInfoInstant = function() end
env.GetItemQualityColor = function(quality) return quality / 10, .5, 1 - quality / 10 end
env.ShaguTweaks.HookAddonOrVariable = function() end
env.ShaguTweaks.AddBorder = function(button)
  if not rawget(button, "ShaguTweaks_border") then
    button.ShaguTweaks_border = {
      SetBackdropBorderColor = function(self, red, green, blue, alpha)
        self.red, self.alpha = red, alpha
      end,
    }
  end
  return button.ShaguTweaks_border
end

local parent = env.CreateFrame("Frame", "BankFrame")
parent.IsShown = parent.IsVisible
parent:Hide()
local function BankButton(name, buttonID)
  local button = env.CreateFrame("Button", name, parent)
  button.id = buttonID
  button.ShaguTweaks_border = false
  button.GetInventorySlot = function()
    return env.BankButtonIDToInvSlotID(env.this:GetID(), env.this.isBag)
  end
  return button
end
local first = BankButton("BankFrameBag1", 1)
local second = BankButton("BankFrameBag2", 2)
local empty = BankButton("BankFrameBag3", 3)
local unpurchased = BankButton("BankFrameBag4", 4)
local cell = BankButton("BankFrameItem1", 1)
env.TempEnchant1 = env.CreateFrame("Button", "TempEnchant1")
env.TempEnchant2 = env.CreateFrame("Button", "TempEnchant2")
env.TempEnchant1.id, env.TempEnchant2.id = 16, 17
env.Load(root .. "mods/item-colors.lua")
local engine = env.ShaguTweaks.ItemRarityEngine
engine.borders = true
engine:Install()

local bank
for _, frame in ipairs(env.frames) do
  if frame.parent == parent and frame.events.PLAYERBANKBAGSLOTS_CHANGED then bank = frame end
end
assert(bank and bank.events.PLAYERBANKSLOTS_CHANGED and not first.ShaguTweaks_border)
env.Invoke(bank, "OnEvent", "PLAYERBANKSLOTS_CHANGED")
assert(bankReads == 0 and not cell.ShaguTweaks_border)
parent:Show()
env.Invoke(bank, "OnShow")
assert(bankReads == 3 and not unpurchased.ShaguTweaks_border)
assert(first.ShaguTweaks_border.red == .3 and first.ShaguTweaks_border.stPreserveRarityColor)
assert(second.ShaguTweaks_border.red == .1 and cell.ShaguTweaks_border.red == .2)
assert(not empty.ShaguTweaks_border)

equipped[63], equipped[64], equipped[65] = 104, nil, 101
env.Invoke(bank, "OnEvent", "PLAYERBANKBAGSLOTS_CHANGED")
assert(first.ShaguTweaks_border.red == .4 and first.ShaguTweaks_border.alpha == 1)
assert(second.ShaguTweaks_border.alpha == 0 and empty.ShaguTweaks_border.red == .3)
purchasedSlots, equipped[66] = 4, 104
env.Invoke(bank, "OnEvent", "PLAYERBANKBAGSLOTS_CHANGED")
assert(unpurchased.ShaguTweaks_border.red == .4 and bankReads == 10)
print("Item rarity: bank bag borders refresh on replacement, removal, and unlock, and skip closed banks")
