local f = assert(io.open('tests/test_stage1.lua', 'r'))
local source = f:read('*a'); f:close()
local boundary = assert(string.find(source, '-- Load the entire real cache module', 1, true))
local helpers = assert(loadstring(string.sub(source, 1, boundary - 1)..' return environment, loadIn, extract, run'))
local environment, loadIn, extract, run = helpers()
local env = environment(true)
env.time = function() return 20000000 end
env.GetRealmName = function() return 'realm' end
env.PTHealCache = {[123] = 90}
env.PTPlayerHealCache = {realm = {old = {lastSeen = 1}, legacy = {[123] = 42}, recent = {lastSeen = 19999999}}, other = {}}
for i = 1, 2010 do env.PTPlayerHealCache.other['healer'..i] = {lastSeen = 19000000 + i} end
loadIn('libs/HealPredict.lua', env)
local heal = env.PTHealPredict
heal.OnLoad()
assert(not heal.PlayerHealCache.old and heal.PlayerHealCache.legacy.lastSeen == env.time())
assert(heal.GetExpectedHeal('legacy', 123) == 42 and heal.GetExpectedHeal('old', 123) == 90)
local count = 0; for _ in pairs(env.PTPlayerHealCache.other) do count = count + 1 end
assert(count == 2000 and not env.PTPlayerHealCache.other.healer1 and env.PTPlayerHealCache.other.healer2010)
heal.PlayerHealCache.old = {lastSeen = 1}; heal.PrunePlayerHealCache(); assert(heal.PlayerHealCache.old)
env.PTUnit = {Get = function() return {} end}
heal.AddHot('target', 'caster', 3, 'Renew', 20)
heal.UpdateCacheHot('Renew', 20, 'target', 'Target', 'caster', 'Caster')
assert(heal.PlayerHealCache.Caster['3-HoT'] == 20 and heal.PlayerHealCache.Caster.lastSeen == env.time())
env.PTUnit.Get = function() return {HasHealingModifier = true} end
heal.UpdateCacheHot('Renew', 30, 'target', 'Target', 'caster', 'Caster')
assert(heal.PlayerHealCache.Caster['3-HoT'] == 20)
env.PTUnit.Get = function() return {} end
heal.LastCastedSpells.Caster = env.PTPool:AcquireHash('spellID',123,'target','target','expires',15)
heal.UpdateCache(100,'Caster')
assert(heal.PlayerHealCache.Caster[123] == 100 and heal.PlayerHealCache.Caster.lastSeen == env.time())
heal.LastCastedSpells.Caster = env.PTPool:AcquireHash('spellID',123,'target','target','expires',15)
env.now = 16; heal.UpdateCache(999,'Caster'); assert(not heal.LastCastedSpells.Caster and heal.PlayerHealCache.Caster[123] == 100)
heal.LastCastedSpells.stale = env.PTPool:AcquireHash('expires',30)
env.now = 26; env.frames.PTHealPredictCasts:GetScript('OnUpdate')()
assert(heal.LastCastedSpells.stale and env.frames.PTHealPredictCasts:GetScript('OnUpdate'))
env.now = 37; env.frames.PTHealPredictCasts:GetScript('OnUpdate')()
assert(not next(heal.LastCastedSpells) and not env.frames.PTHealPredictCasts:GetScript('OnUpdate'))
print('PASS: cache migration, age/count limits, once/session pruning, fallback, direct/equal HoT learning and stale learning expiry')

local arrowEnv = environment(true)
arrowEnv.Puppeteer = {}
arrowEnv.util = {EnabledModFeatures = {['Friendly Position'] = true}}
local arrow = {Hide = function() end}
arrowEnv.arrow = arrow; arrowEnv.PTArrowUpdater_OnUpdate = function() end
local file = assert(io.open('PTUnitFrame.lua','r')); local text = file:read('*a'); file:close()
local start = assert(string.find(text, 'local updater = CreateFrame("Frame", "PTArrowUpdater")',1,true))
run(string.sub(text,start),arrowEnv)
local pt = arrowEnv.Puppeteer
pt.SetOutOfRangeArrowEnabled(true); assert(not arrowEnv.frames.PTArrowUpdater:GetScript('OnUpdate'))
pt.Mouseover, pt.MouseoverFrame = 'party1', {}; pt.RefreshArrowUpdater(); assert(arrowEnv.frames.PTArrowUpdater:GetScript('OnUpdate'))
pt.Mouseover = nil; pt.RefreshArrowUpdater(); assert(not arrowEnv.frames.PTArrowUpdater:GetScript('OnUpdate'))
pt.Mouseover = 'party1'; pt.SetOutOfRangeArrowEnabled(false); assert(not arrowEnv.frames.PTArrowUpdater:GetScript('OnUpdate'))
print('PASS: arrow updater sleeps without hover and resumes on hover; disabled option stays idle')

for _, level in ipairs({1, 4}) do
 local e = environment(true)
 e.util = {SuperWoWFeatureLevel = level, SuperWoW_v1_4 = 4}
 e.GUIDCustomUnitMap = {}; e.UnitExists = function() return 1 end
 local updates = 0
 e.PTUnit = {Get = function() return {UpdateAuras = function() updates = updates + 1 end} end}
 e.UnitFrames = function() return function() end end
 run(extract('Puppeteer.lua','        local customUnitUpdater = CreateFrame', '    else\n        PTUnit.CreateCaches()'),e)
 local frame = e.frames.PTCustomUnitUpdater
 assert(not frame:GetScript('OnUpdate'))
 e.GUIDCustomUnitMap.guid = {'focus1'}; e.RefreshCustomUnitUpdater(); assert(frame:GetScript('OnUpdate'))
 e.now = 1; frame:GetScript('OnUpdate')(); assert(updates == 1)
 e.now = 2; frame:GetScript('OnUpdate')(); assert(updates == (level == 1 and 2 or 1))
 e.GUIDCustomUnitMap.guid = nil; e.RefreshCustomUnitUpdater(); assert(not frame:GetScript('OnUpdate'))
 e.GUIDCustomUnitMap.guid = {'focus1'}; e.RefreshCustomUnitUpdater(); e.now = 3; frame:GetScript('OnUpdate')()
 assert(updates == (level == 1 and 3 or 2))
end
print('PASS: custom-unit updater empty/start/stop/re-add lifecycle with legacy and modern SuperWoW')
-- Actual cast event creates a bounded learning record and keeps cleanup awake.
env.UnitIsPlayer = function() return true end
env.UnitName = function() return 'Caster' end
env.SpellInfo = function() return 'Heal' end
heal.RelevantGUIDs.caster = true
heal.AddIncomingCast('target','caster',123,100,2)
env.arg1, env.arg2, env.arg3, env.arg4, env.arg5 = 'caster','target','CAST',123,2
env.frames.PTHealPredictCasts:GetScript('OnEvent')()
assert(heal.LastCastedSpells.Caster.expires == env.now + 15)
assert(not heal.Casts.caster and env.frames.PTHealPredictCasts:GetScript('OnUpdate'))
env.now = env.now + 21; env.frames.PTHealPredictCasts:GetScript('OnUpdate')()
assert(not heal.LastCastedSpells.Caster and not env.frames.PTHealPredictCasts:GetScript('OnUpdate'))
-- Actual custom-unit setter notifies the lifecycle hook even with redraws skipped.
local e = environment(true)
e.CustomUnitsTypeMap = {focus1='focus'}; e.CustomUnitGUIDMap = {}; e.GUIDCustomUnitMap = {}
e.GetCurrentUnitOfType = function() end
e.compost = e.PTPool
e.PTGuidRoster = {SetUnitGuid = function() end}; e.PTUnit = {UpdateGuidCaches = function() end}
local calls = 0
e.Puppeteer.RefreshCustomUnitUpdater = function() calls = calls + 1 end
run(extract('libs/UnitProxy.lua', 'function SetCustomUnitGuid(', 'function ClearGuidUnitType('),e)
e.SetCustomUnitGuid('focus1','guid',true); assert(calls == 1 and e.GUIDCustomUnitMap.guid)
e.SetCustomUnitGuid('focus1',nil,true); assert(calls == 2 and not next(e.GUIDCustomUnitMap))
print('PASS: real cast event expiry/wakeup and custom-unit setter lifecycle notifications')
