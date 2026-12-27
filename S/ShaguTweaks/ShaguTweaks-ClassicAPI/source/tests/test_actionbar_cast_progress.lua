local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local api = env.ShaguTweaks.API
api.casts, api.durationtimers, api.actioninfo, api.eventutils = true, true, true, true
env.C_EventUtils = { IsEventValid = function() return true end }
env.Enum = { StatusBarInterpolation = { Immediate = 0 }, StatusBarTimerDirection = { ElapsedTime = 1 } }
api.RegisterUnitEvent = function(frame, event) frame:RegisterEvent(event) end
local id, duration = 42, {}
api.GetCastInfo = function() return "Bolt", nil, nil, nil, 1000, 3000, nil, nil, nil, id end
api.GetChannelInfo = function() return "Drain", nil, nil, nil, 1000, 3000, nil, nil, id end
api.GetCastDuration = function(_, _, first, last) assert(first == 1 and last == 3); return duration end
env.ActionButton_GetPagedID = function(button) return button.slot end
api.GetActionInfo = function(slot) return "spell", slot end
local native = env.CreateFrame("Button", "ActionButton1")
native.slot = 42
env.CreateFrame("Texture", "ActionButton1Icon")
local extra = env.CreateFrame("Button")
extra.stExtraActionButton, extra.actionKind, extra.actionID = true, "spell", 42
extra.icon = env.CreateFrame("Texture")
env.ShaguTweaks.ForEachExtraActionButton = function(fn) fn(extra) end
env.Load(root .. "mods/actionbar-cast-progress.lua")
env.module:enable()
local listener = env.module.listener
env.Invoke(listener, "OnEvent", "UNIT_SPELLCAST_START", "target")
assert(table.getn(env.frames) == 5)
env.Invoke(listener, "OnEvent", "UNIT_SPELLCAST_START", "player")
local nativeOverlay, extraOverlay = env.frames[6], env.frames[7]
assert(nativeOverlay.parent == native and extraOverlay.parent == extra)
assert(nativeOverlay:IsVisible() and extraOverlay:IsVisible())
extra.actionID = 43
env.ShaguTweaks.UpdateExtraActionCastProgress(extra)
assert(not extraOverlay:IsVisible())
env.Invoke(listener, "OnEvent", "UNIT_SPELLCAST_INTERRUPTED", "player")
assert(not nativeOverlay:IsVisible())
env.Invoke(listener, "OnEvent", "UNIT_SPELLCAST_CHANNEL_START", "player")
assert(nativeOverlay:IsVisible() and not extraOverlay:IsVisible())
env.Invoke(listener, "OnEvent", "UNIT_SPELLCAST_STOP", "player")
assert(nativeOverlay:IsVisible())
env.Invoke(listener, "OnEvent", "UNIT_SPELLCAST_CHANNEL_STOP", "player")
assert(not nativeOverlay:IsVisible())
