local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Macro Tweaks"],
  description = T["Keeps executed macro commands out of chat history and supplies /focus and /clearfocus if their chat aliases are missing."],
  expansions = { ["vanilla"] = true, ["tbc"] = false },
  maintainer = "@shagu (GitHub)",
  category = T["Macro"],
  enabled = true,
})

module.enable = function(self)
  if self.installed then return end
  self.installed = true
  -- do not write executed macro commands into chat input history
  if not ChatFrameEditBox._AddHistoryLine then
    local userinput

    ChatFrameEditBox._AddHistoryLine = ChatFrameEditBox.AddHistoryLine
    ChatFrameEditBox.AddHistoryLine = function(self, text)
      if not userinput and text then
        if string.find(text, "^/run%s*") then return end
        if string.find(text, "^/script%s*") then return end
        if string.find(text, "^/cast%s*") then return end
        if string.find(text, "^/startattack%s*") then return end
        if string.find(text, "^/stopattack%s*") then return end
        if string.find(text, "^/focus%s*") then return end
        if string.find(text, "^/clearfocus%s*") then return end
      end
      ChatFrameEditBox._AddHistoryLine(self, text)
    end

    local OnEnter = ChatFrameEditBox:GetScript("OnEnterPressed")
    ChatFrameEditBox:SetScript("OnEnterPressed", function(a1,a2,a3,a4)
      userinput = true
      if OnEnter then OnEnter(a1,a2,a3,a4) end
      userinput = nil
    end)
  end

  -- A native handler can exist without a typed slash alias. Use distinct
  -- command IDs to avoid replacing ClassicAPI's handlers.
  local function IsSlashRegistered(command)
    command = string.lower(command)
    for key, value in pairs(_G) do
      if type(key) == "string"
        and string.find(key, "^SLASH_")
        and type(value) == "string"
        and string.lower(value) == command then
        return true
      end
    end
    return false
  end

  local function RegisterSlashAlias(id, command)
    if IsSlashRegistered(command) then return end
    _G["SLASH_" .. id .. "1"] = command
    -- Preserve native conditions and unit targeting for typed commands.
    _G.SlashCmdList[id] = function(msg)
      _G.RunMacroText(command .. " " .. (msg or ""))
    end
  end

  RegisterSlashAlias("SHAGUTWEAKS_FOCUS", "/focus")
  RegisterSlashAlias("SHAGUTWEAKS_CLEARFOCUS", "/clearfocus")
end
