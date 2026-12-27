local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
env.NUM_CHAT_WINDOWS = 2
env.UISpecialFrames = {}
env.SlashCmdList = {}
local clock = 0
env.time = function() return clock end
env.date = function(_, at) return string.format("12:%02d:%02d", math.floor(at / 60), math.mod(at, 60)) end
env.GameTooltip = { SetOwner = function() end, SetText = function() end, Show = function() end, Hide = function() end }
local shown = {}
local function chat(id)
  local f = { id = id, AddMessage = function(self, msg) shown[id] = msg end }
  function f:GetID() return self.id end
  return f
end
env.ChatFrame1, env.ChatFrame2 = chat(1), chat(2)
env.SELECTED_CHAT_FRAME = env.ChatFrame2
local create = env.CreateFrame
env.CreateFrame = function(kind, name, parent)
  local f = create(kind, name, parent)
  f.visible = false
  f.CreateFontString = function() return create("FontString") end
  f.CreateTexture = function() return create("Texture") end
  f.GetHighlightTexture = function() return create("Texture") end
  f.GetWidth = function() return 32 end
  f.GetFrameLevel = function() return 1 end
  f.GetVerticalScrollRange = function() return 0 end
  return f
end
env.ChatFrame1UpButton = env.CreateFrame("Button", "ChatFrame1UpButton")
env.ChatFrame1UpButton.GetPushedTexture = env.ChatFrame1UpButton.GetNormalTexture
env.Load(root .. "mods/chat-copy.lua")
assert(not env.module.unavailable or not env.module.unavailable())
assert(env.module.Plain("|cffff0000Hi|r |Hitem:1:0:0:0|h[Sword]|h ||") == "Hi [Sword] |")
env.module:enable()
env.ChatFrame1:AddMessage("|cff00ff00hello|r")
env.ChatFrame1:AddMessage("[01:02:03] already stamped")
env.ChatFrame2:AddMessage("whisper")
assert(shown[1] == "[01:02:03] already stamped" and shown[2] == "whisper") -- original passes through
clock = 59
env.Invoke(env.module.button, "OnClick")
assert(env.module.window:IsVisible())
assert(env.module.edit.text == "[12:00:00] whisper")  -- selected frame's history
env.Invoke(env.module.button, "OnClick")
assert(not env.module.window:IsVisible())
env.SELECTED_CHAT_FRAME = env.ChatFrame1
env.Invoke(env.module.button, "OnClick")
assert(env.module.edit.text == "[12:00:00] hello\n[01:02:03] already stamped")
local function Reopen()
  env.SlashCmdList["SHAGUCHATCOPY"]()
  assert(not env.module.window:IsVisible())
  env.SlashCmdList["SHAGUCHATCOPY"]()
  local lines = {}
  for line in string.gfind(env.module.edit.text, "[^\n]+") do table.insert(lines, line) end
  return lines
end
for i = 1, 498 do env.ChatFrame1:AddMessage("line " .. i) end
local lines = Reopen()
assert(table.getn(lines) == 500 and lines[1] == "[12:00:00] hello" and lines[500] == "[12:00:59] line 498")
clock = 61
for i = 499, 600 do env.ChatFrame1:AddMessage("line " .. i) end
lines = Reopen()
assert(table.getn(lines) == 500 and lines[1] == "[12:00:59] line 101" and lines[500] == "[12:01:01] line 600")
assert(env.module.window:IsVisible() and env.SLASH_SHAGUCHATCOPY1 == "/chatcopy")
local bordered
env.ShaguTweaks.UIBorder = { r = .2, g = .4, b = .6 }
env.ShaguTweaks.AddBorder = function(frame, inset, color) bordered = { frame, inset, color }; return { SetBackdropBorderColor = function() end } end
env.module.ApplyPalette()
assert(bordered[1] == env.module.button and bordered[3].b == .6)
print("Chat Copy passed")
