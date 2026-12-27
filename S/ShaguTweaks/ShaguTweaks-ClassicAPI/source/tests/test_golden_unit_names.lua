local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "mods/dark-ui-elements.lua"))
local source = file:read("*a")
file:close()
assert(loadstring(source))

local first = assert(string.find(source, "golden.enable =", 1, true))
local last = assert(string.find(source, "borderOption.enable =", first, true))
local tintApplied, titlesShaded = 0, 0
local env = setmetatable({
  T = setmetatable({}, { __index = function(_, key) return key end }),
  golden = { config = { ["goldmode.color"] = {}, ["goldmode.border"] = {}, ["goldmode.bar"] = {} } },
  ShaguTweaks = {},
  Apply = function() tintApplied = tintApplied + 1 end,
  ShadeTitleBars = function() titlesShaded = titlesShaded + 1 end,
  RestoreMailParchment = function() end,
}, { __index = getfenv(0) })
env._G = env
local function UnexpectedFrameAccess()
  error("Bronze touched the unit frame while applying title shades")
end
env.PlayerFrame = setmetatable({}, { __index = UnexpectedFrameAccess, __newindex = UnexpectedFrameAccess })
env.TargetFrame = setmetatable({}, { __index = UnexpectedFrameAccess, __newindex = UnexpectedFrameAccess })
local loadEnable = assert(loadstring(string.sub(source, first, last - 1)))
setfenv(loadEnable, env)
loadEnable()

for _, mode in ipairs({ "disabled", "player", "target", "both" }) do
  env.ShaguTweaks_config = { unitFrameBigHealth = mode }
  env.golden:enable()
end
env.ShaguTweaks_config = { ["Dark"] = 1 }
env.golden:enable()
assert(tintApplied == 4 and titlesShaded == 4)
print("Bronze: window titles are shaded and target and player names keep their own artwork")
