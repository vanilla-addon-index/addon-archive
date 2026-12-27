local T = ShaguTweaks.T
local DEFAULT_LUA_ERRORS = "chat"

ShaguTweaks.errorOptions = {
  {
    key = "errorMessages", title = T["Error Messages"], category = T["Interface"],
    description = T["Choose how many lines of gameplay error messages are shown."],
    labels = { T["All Lines"], T["Single Line"], T["Hide"] },
    values = { "all", "single", "hide" }, default = "all",
  },
  {
    key = "luaErrors", title = T["Lua Errors"], category = T["General"],
    description = T["Send addon errors to the error window or BugSack, print them in chat, or hide them."],
    labels = { T["Print to Chat"], T["Error Window or BugSack"], T["Hide Errors"] },
    values = { "chat", "window", "hide" }, default = DEFAULT_LUA_ERRORS,
  },
}

local originalHeight, hiddenGameplayErrors
local previousHandler, activeHandler

local function IgnoreError() end

local function PrintError(message)
  DEFAULT_CHAT_FRAME:AddMessage("|cffff0000" .. tostring(message or "nil") .. "|r")
end

local function RouteLuaErrors(mode)
  local current = geterrorhandler()
  local replacement = mode == "chat" and PrintError or mode == "hide" and IgnoreError or nil
  if not replacement then
    if activeHandler and current == activeHandler then seterrorhandler(previousHandler) end
    previousHandler, activeHandler = nil, nil
    return
  end
  if current == replacement then return end
  -- The window and BugSack are selected through the client's error dispatcher.
  -- Redirect for Chat and Hide while preserving the provider for Window mode.
  if not activeHandler or current ~= activeHandler then previousHandler = current end
  activeHandler = replacement
  seterrorhandler(replacement)
end

function ShaguTweaks.ApplyErrorSettings(config)
  local smaller, hidden = T["Smaller Error Frame"], T["Hide Errors"]
  if config.errorMessages == nil and config[smaller] == 1 then config.errorMessages = "single" end
  if config.luaErrors == nil and config[hidden] == 1 then config.luaErrors = "hide" end
  config[smaller], config[hidden] = nil, nil

  local frame, mode = UIErrorsFrame, config.errorMessages
  if frame then
    originalHeight = originalHeight or frame:GetHeight()
    local height = mode == "single" and 25 or originalHeight
    if frame:GetHeight() ~= height then frame:SetHeight(height) end
    if mode == "hide" then
      frame:UnregisterEvent("UI_ERROR_MESSAGE")
      hiddenGameplayErrors = true
    elseif mode == "all" or mode == "single" or hiddenGameplayErrors then
      frame:RegisterEvent("UI_ERROR_MESSAGE")
      hiddenGameplayErrors = nil
    end
  end
  RouteLuaErrors(config.luaErrors or DEFAULT_LUA_ERRORS)
end
