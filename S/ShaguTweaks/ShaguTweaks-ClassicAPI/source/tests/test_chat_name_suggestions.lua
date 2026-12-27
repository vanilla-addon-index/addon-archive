local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local box = env.CreateFrame("EditBox", "ChatFrameEditBox")
function box:GetCursorPosition() return self.cursor end
function box:SetCursorPosition(value) self.cursor = value end
function box:HasScript() return true end
local create = env.CreateFrame
env.CreateFrame = function(kind, name, parent)
  local frame = create(kind, name, parent)
  frame.CreateFontString = function() return create("FontString") end
  return frame
end
local query
env.Enum = { AutoCompleteEntryFlag = { Online = 32, InGroup = 1, InGuild = 2 } }
env.C_AutoComplete = { GetAutoCompleteResults = function(name, limit, cursor, full, include)
  query = { name, limit, cursor, full, include }
  return { { name = "Johnson" } }
end }
env.Load(root .. "mods/chat-name-suggestions.lua")
assert(not env.module.unavailable())
env.module:enable()
local panel, row = env.module.panel, env.frames[3]
box:SetText("/w Jo")
box:SetCursorPosition(5)
env.Invoke(box, "OnTextChanged")
assert(panel:IsVisible() and query[1] == "Jo" and query[3] == 2 and query[5] == 32)
env.Invoke(row, "OnMouseDown", nil, "LeftButton")
assert(box:GetText() == "/w Johnson " and box.cursor == 11 and not panel:IsVisible())
box:SetText("/gpromote John message")
box:SetCursorPosition(13)
env.Invoke(box, "OnCursorChanged")
assert(query[1] == "John" and query[3] == 3 and query[5] == 2)
env.Invoke(row, "OnMouseDown", nil, "LeftButton")
assert(box:GetText() == "/gpromote Johnson message")
box:SetText("/say Jo")
env.Invoke(box, "OnTextChanged")
assert(not panel:IsVisible())
