-- Run from the Outfitter directory with Lua 5.0.
local function noop() end
local function frame()
	return setmetatable({CreateFontString = frame}, {__index = function() return noop end})
end

local scheduled = {}
local ace = {
	ScheduleEvent = function(self, name, callback, delay) scheduled[name] = {callback, delay} end,
	CancelScheduledEvent = function(self, name) scheduled[name] = nil end,
}
AceLibrary = setmetatable({HasInstance = function() return true end}, {
	__call = function() return ace end,
})
CreateFrame = frame
GetAddOnMetadata = function() return "Outfitter" end
TEXT = function(value) return value end
StaticPopupDialogs = {}
UnitName = function() return "Target" end
strfind = string.find
getglobal = function(name) return _G[name] end

dofile("OutfitterStrings.lua")
dofile("OutfitterClientMods.lua")
dofile("Outfitter.lua")

local originalClicks = 0
PaperDollItemSlotButton_OnClick = function(button, ignoreModifiers)
	assert(button == "LeftButton" and ignoreModifiers == true)
	originalClicks = originalClicks + 1
end

local opened, closed = 0, 0
local openQuickSlots = OutfitterQuickSlots_Open
OutfitterQuickSlots_Open = function(slot)
	assert(slot == "HeadSlot")
	opened = opened + 1
end
OutfitterQuickSlots_Close = function() closed = closed + 1 end
OutfitterQuickSlots = {IsVisible = function() return false end}
CharacterHeadSlot = {GetID = function() return 1 end}
GetInventoryItemLink = function() return nil end
CursorHasItem = function() return true end
Outfitter_HookPaperDollFrame()

-- Bag buttons share the template. Their ID can also overlap equipment IDs.
this = {GetID = function() return 20 end}
PaperDollItemSlotButton_OnClick("LeftButton", true)
this = {GetID = function() return 1 end}
PaperDollItemSlotButton_OnClick("LeftButton", true)
assert(originalClicks == 2 and opened == 0 and closed == 0)
this = CharacterHeadSlot
PaperDollItemSlotButton_OnClick("LeftButton", true)
assert(originalClicks == 3 and opened == 1)
openQuickSlots(nil)
openQuickSlots("Bag0Slot")

local texture = "Interface\\Icons\\Spell_Test"
UnitBuff = function() return texture, 1 end
Outfitter_DetectClientMods()
local icon, id, name = Outfitter_GetPlayerBuffInfo(1)
assert(icon == texture and id == nil and name == nil)

SUPERWOW_VERSION = "test"
UnitBuff = function() return texture, 1, 111 end
Outfitter_DetectClientMods()
icon, id = Outfitter_GetPlayerBuffInfo(1)
assert(icon == texture and id == 111)
SUPERWOW_VERSION = nil
UnitBuff = function() return texture, 1 end

CLASSIC_API_VERSION = 12006
GetInventoryItemID = function(unit, slot) if slot == 1 then return 123 end end
C_UnitAuras = {
	UnitBuff = function()
		return "Test buff", texture, 1, nil, nil, nil, nil, nil, nil, 456
	end,
	GetAuraDataByIndex = function() error("positional path should be preferred") end,
}
Outfitter_DetectClientMods()
icon, id, name = Outfitter_GetPlayerBuffInfo(1)
assert(icon == texture and id == 456 and name == "Test buff")

C_UnitAuras.UnitBuff = nil
C_UnitAuras.GetAuraDataByIndex = function()
	return {icon = texture, spellId = 789, name = "Legacy buff"}
end
Outfitter_DetectClientMods()
icon, id, name = Outfitter_GetPlayerBuffInfo(1)
assert(icon == texture and id == 789 and name == "Legacy buff")
C_UnitAuras.GetAuraDataByIndex = function()
	return {icon = "Different texture", spellId = 789, name = "Different buff"}
end
Outfitter_DetectClientMods()
icon, id = Outfitter_GetPlayerBuffInfo(1)
assert(icon == texture and id == nil)

GetInventorySlotInfo = function(slot) return slot == "HeadSlot" and 1 or 2 end
GetInventoryItemTexture = function() return nil end
GetItemInfo = function(code) if code == 123 then return "Test item" end end
local _, readable, unreadable = Outfitter_ReadInventorySignature()
assert(readable == 0 and unreadable == 1)
local itemLink = "|cff1eff00|Hitem:123:0:-23:0|h[Test item]|h|r"
GetInventoryItemLink = function(unit, slot) if slot == 1 then return itemLink end end
local _, readable, unreadable = Outfitter_ReadInventorySignature()
assert(readable == 1 and unreadable == 0)
assert(Outfitter_GetItemInfoFromLink(itemLink).SubCode == -23)

local finished = false
Outfitter_InventoryVerifiedNow = function(recordDifferences)
	assert(recordDifferences)
	finished = true
end
GetInventoryItemLink = function() return nil end
Outfitter_BeginInventoryVerification()
for i = 1, 60 do scheduled.OutfitterVerifyInventory[1]() end
assert(not finished and scheduled.OutfitterVerifyInventory[2] == 2)
GetInventoryItemLink = function(unit, slot) if slot == 1 then return itemLink end end
scheduled.OutfitterVerifyInventory[1]()
assert(not finished)
scheduled.OutfitterVerifyInventory[1]()
assert(finished)
OutfitterFrame = {}
Outfitter_PlayerLeavingWorld()
assert(scheduled.OutfitterVerifyInventory == nil)

-- Reload the addon to start these tests outside the loading screen.
dofile("Outfitter.lua")

local function setUpvalue(func, name, value)
	local index = 1
	while debug.getupvalue(func, index) do
		if debug.getupvalue(func, index) == name then
			debug.setupvalue(func, index, value)
			return
		end
		index = index + 1
	end
	error("Missing upvalue " .. name)
end

setUpvalue(Outfitter_UpdateEquippedItems, "gOutfitter_InventoryVerified", true)
setUpvalue(Outfitter_UpdateEquippedItems, "gOutfitter_EquippedNeedsUpdate", true)
local heldItem, spellTargeting = true, false
CursorHasItem = function() return heldItem end
SpellIsTargeting = function() return spellTargeting end
local retries, swaps = 0, 0
OutfitterTimer_AdjustTimer = function() retries = retries + 1 end
GetTime = function() return 10 end
OutfitterItemList_GetEquippableItems = function() return {} end
Outfitter_GetCompiledOutfit = function() return {Items = {}} end
Outfitter_BuildEquipmentChangeList = function() return {} end
Outfitter_GetEmptyBagSlotList = function() return {} end
Outfitter_ExecuteEquipmentChangeList = function() swaps = swaps + 1 end
Outfitter_UpdateEquippedItems()
heldItem, spellTargeting = false, true
Outfitter_UpdateEquippedItems()
assert(retries == 2 and swaps == 0)
spellTargeting = false
Outfitter_UpdateEquippedItems()
assert(swaps == 1)

local target, level, creature, dead = "beast", 60, "Beast", false
local states, transactions = {}, 0
Outfitter_cCreatureBeast, Outfitter_cCritter = "Beast", "Critter"
Outfitter_GetUnitIdentity = function() return target end
UnitIsDead = function() return dead end
UnitLevel = function() return level end
UnitCreatureType = function() return creature end
UnitClassification = function() return "normal" end
gBossTrashNames = {}
Outfitter_BeginEquipmentUpdate = function() transactions = transactions + 1 end
Outfitter_EndEquipmentUpdate = function() transactions = transactions - 1 end
Outfitter_SetSpecialOutfitEnabled = function(outfit, enabled)
	assert(transactions == 1)
	states[outfit] = enabled
end
Outfitter_TargetChangedDelayedEvent()
assert(states.Trash and states.BeastTrash and not states.Boss)
target, level, creature = "boss", -1, "Beast"
Outfitter_TargetChangedDelayedEvent()
assert(states.Boss and states.Lvl63 and not states.Trash and not states.BeastTrash)
target, level, creature = "critter", 1, "Critter"
Outfitter_TargetChangedDelayedEvent()
assert(states.Trash and states.Critter and not states.Boss and not states.Lvl63)
dead = true
Outfitter_TargetChangedDelayedEvent()
assert(not states.Trash and not states.Critter and transactions == 0)

print("Outfitter regression tests passed")
