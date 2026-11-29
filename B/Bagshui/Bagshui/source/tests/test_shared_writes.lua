-- Run from the repository root with Lua 5.0.
local now, writes, failWrite = 0, 0, false
local pending = {}
getn = table.getn
time = function() return now end
ReadCustomFile = function() return "" end
WriteCustomFile = function()
  if failWrite then error("simulated write failure") end
  writes = writes + 1
end
CreateFrame = function()
  return { SetScript = function(self, name, callback) self[name] = callback end }
end
BS_DATA_VERSION = 1
BS_INVENTORY_TYPE = { Bags = "Bags" }
BsUtil = {
  LowercaseFirstLetter = function(s) return string.lower(string.sub(s, 1, 1)) .. string.sub(s, 2) end,
}
Bagshui = {
  environment = {}, components = {}, currentCharacterId = "Tester-Realm",
  currentCharacterData = { info = { name = "Tester", realm = "Realm", money = 1 } },
  AddComponent = function(self, callback) callback() end,
  AddConstants = function(self, constants) for k, v in pairs(constants) do _G[k] = v end end,
  RegisterEvent = function() end,
  PrintDebug = function() end,
  QueueClassCallback = function(self, object, callback, delay, noReset)
    if not pending[callback] or not noReset then
      pending[callback] = { object = object, at = now + delay }
    end
  end,
}
assert(loadfile("Components/Catalog.lua"))()
local catalog = Bagshui.components.Catalog
catalog.JoinSharedRoster = function() end
local function drain()
  local passes = 0
  while catalog.sharedWriteJob do
    passes = passes + 1
    assert(passes < 100, "staged write failed to finish")
    this = catalog.sharedWriteFrame
    this.OnUpdate()
  end
end
local function advance(seconds)
  now = now + seconds
  local entry = pending[catalog.WriteSharedCharacter]
  if entry and entry.at <= now then
    pending[catalog.WriteSharedCharacter] = nil
    catalog:WriteSharedCharacter()
  end
end
local function change(money)
  Bagshui.currentCharacterData.info.money = money
  catalog.sharedDirty = true
end

catalog:WriteSharedCharacter()
drain()
assert(writes == 1)
advance(10)
change(2)
catalog:WriteSharedCharacter()
assert(pending[catalog.WriteSharedCharacter].at == 60)
advance(49)
assert(writes == 1)
advance(1)
drain()
assert(writes == 2, "final change was not flushed while idle")

advance(60)
change(3)
catalog:WriteSharedCharacter()
this = catalog.sharedWriteFrame
this.OnUpdate() -- Capture info before a second change.
change(4)
drain()
assert(pending[catalog.WriteSharedCharacter], "change during write lost")
advance(60)
drain()
assert(string.find(catalog.lastSharedBody, '%["money"%]=4'))

advance(60)
change(5)
failWrite = true
catalog:WriteSharedCharacter()
drain()
assert(catalog.sharedDirty and pending[catalog.WriteSharedCharacter])
failWrite = false
advance(60)
drain()
assert(not catalog.sharedDirty)
assert(string.find(catalog.lastSharedBody, '%["money"%]=5'))

advance(60)
change(6)
catalog:WriteSharedCharacter()
assert(catalog.sharedWriteJob and not catalog.sharedDirty)
catalog:WriteSharedCharacter(true)
assert(not catalog.sharedWriteJob)
assert(string.find(catalog.lastSharedBody, '%["money"%]=6'), "logout skipped active write")
local before = writes
catalog:WriteSharedCharacter(true)
assert(writes == before, "clean snapshot unnecessarily rewritten")
WriteCustomFile = nil
change(7)
catalog:WriteSharedCharacter()
assert(writes == before, "sharing ran without file API")
print("PASS: shared write scheduling, changes during write, failure retry, logout, clean/disabled sharing")
