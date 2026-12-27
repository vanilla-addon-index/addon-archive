local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T

local function GetAutocomplete()
  local api = _G.C_AutoComplete
  local flags = _G.Enum and _G.Enum.AutoCompleteEntryFlag
  local box = _G.ChatFrameEditBox
  if api and type(api.GetAutoCompleteResults) == "function" and flags and box
    and type(box.GetCursorPosition) == "function" and type(box.SetCursorPosition) == "function" then
    return api, flags, box
  end
end

local module = ShaguTweaks:register({
  title = T["Name Suggestions"],
  description = T["Suggests player names in supported chat commands using ClassicAPI's Name Suggestions settings."],
  expansions = { vanilla = true },
  category = T["Chat & Social"],
  enabled = false,
  unavailable = function()
    if not GetAutocomplete() then return T["Requires ClassicAPI name autocomplete."] end
  end,
})

module.enable = function(self)
  if self.panel then return end
  local api, flags, box = GetAutocomplete()
  if not api then return end

  local commands = {}
  local function AddCommand(key, include, first, second)
    commands[first] = include
    if second then commands[second] = include end
    local index = 1
    while _G["SLASH_" .. key .. index] do
      commands[string.lower(_G["SLASH_" .. key .. index])] = include
      index = index + 1
    end
  end

  AddCommand("WHISPER", flags.Online, "/w", "/whisper")
  commands["/tell"] = flags.Online
  commands["/t"] = flags.Online
  AddCommand("INVITE", flags.Online, "/invite", "/inv")
  AddCommand("UNINVITE", flags.InGroup, "/uninvite", "/kick")
  AddCommand("GUILD_PROMOTE", flags.InGuild, "/gpromote")
  AddCommand("GUILD_DEMOTE", flags.InGuild, "/gdemote")
  AddCommand("GUILD_UNINVITE", flags.InGuild, "/gremove")

  local count, rowHeight = 5, 20
  local panel = CreateFrame("Frame", nil, box)
  self.panel = panel
  panel:SetFrameStrata("DIALOG")
  panel:SetWidth(180)
  panel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  panel:SetBackdropColor(.06, .06, .06, .95)
  local border = ShaguTweaks.UIBorder
  if border then panel:SetBackdropBorderColor(border.r, border.g, border.b, 1) end
  panel:Hide()

  local rows, input, nameStart, nameEnd = {}
  local accepting
  local function Accept()
    if arg1 ~= "LeftButton" then return end
    if not this.suggestion or box:GetText() ~= input then panel:Hide(); return end
    local prefix = string.sub(input, 1, nameStart - 1) .. this.suggestion
    local suffix = string.sub(input, nameEnd + 1)
    if suffix == "" then suffix = " " end
    accepting = true
    box:SetText(prefix .. suffix)
    box:SetCursorPosition(string.len(prefix) + 1)
    accepting = nil
    panel:Hide()
  end

  for index = 1, count do
    local row = CreateFrame("Button", nil, panel)
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 5, -4 - (index - 1) * rowHeight)
    row:SetPoint("RIGHT", panel, "RIGHT", -5, 0)
    row:SetHeight(rowHeight)
    local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("LEFT", row, "LEFT", 6, 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row:SetScript("OnMouseDown", Accept)
    row.label = label
    rows[index] = row
  end

  local function Refresh()
    if accepting or not box:IsVisible() then panel:Hide(); return end
    input = box:GetText() or ""
    local _, prefixEnd, command = string.find(input, "^%s*(/%S+)%s+")
    local include = command and commands[string.lower(command)]
    local cursor = box:GetCursorPosition()
    if not include then panel:Hide(); return end
    local first, last = string.find(input, "^%S+", prefixEnd + 1)
    if not first or cursor < first or cursor > last then panel:Hide(); return end

    nameStart, nameEnd = first, last
    local name = string.sub(input, first, last)
    local beforeCursor = string.sub(input, first, cursor)
    local _, continuation = string.gsub(beforeCursor, "[\128-\191]", "")
    local matches = api.GetAutoCompleteResults(name, count, string.len(beforeCursor) - continuation, false, include, 0)
    local found = matches and table.getn(matches) or 0
    if found == 0 then panel:Hide(); return end

    for index, row in ipairs(rows) do
      local match = matches[index]
      row.suggestion = match and match.name
      if match then row.label:SetText(match.name); row:Show()
      else row:Hide() end
    end
    panel:SetHeight(found * rowHeight + 8)
    panel:ClearAllPoints()
    local bottom = box:GetBottom()
    if bottom and bottom > found * rowHeight + 12 then
      panel:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
    else
      panel:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 0, 2)
    end
    panel:Show()
  end

  ShaguTweaks.HookScript(box, "OnTextChanged", Refresh)
  ShaguTweaks.HookScript(box, "OnHide", function() panel:Hide() end)
  if box.HasScript and box:HasScript("OnCursorChanged") then
    ShaguTweaks.HookScript(box, "OnCursorChanged", Refresh)
  end
end
