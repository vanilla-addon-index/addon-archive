local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Chat Copy"],
  description = T["Adds a button to the chat frame that opens the recent chat history in a window, ready to select and copy."],
  expansions = { ["vanilla"] = true, ["tbc"] = false },
  category = T["Chat & Social"],
  enabled = false,
})

local MAX_LINES = 500

-- Turn a chat line into plain text: no colors, textures, or link markup.
local function Plain(msg)
  msg = string.gsub(msg, "|c%x%x%x%x%x%x%x%x", "")
  msg = string.gsub(msg, "|r", "")
  msg = string.gsub(msg, "|T.-|t", "")
  msg = string.gsub(msg, "|H.-|h(.-)|h", "%1")
  msg = string.gsub(msg, "||", "|")
  return msg
end
module.Plain = Plain

module.enable = function(self)
  local history = {}

  local function Capture(frame, id)
    local lines = { text = {}, time = {}, next = 1 }
    history[id] = lines
    local original = frame.AddMessage
    frame.AddMessage = function(self, msg, a1, a2, a3, a4, a5)
      if msg then
        local slot = lines.next
        lines.text[slot], lines.time[slot] = msg, time()
        lines.next = math.mod(slot, MAX_LINES) + 1
      end
      return original(self, msg, a1, a2, a3, a4, a5)
    end
  end

  local function PlainLine(lines, slot)
    local text = Plain(tostring(lines.text[slot]))
    if string.find(text, "^[%[%(<]?%d%d?:%d%d") then return text end
    return "[" .. date("%H:%M:%S", lines.time[slot]) .. "] " .. text
  end

  local function PlainLines(lines)
    local out = {}
    local first = lines.text[lines.next] and lines.next or 1
    for i = first, table.getn(lines.text) do table.insert(out, PlainLine(lines, i)) end
    for i = 1, first - 1 do table.insert(out, PlainLine(lines, i)) end
    return out
  end

  for i = 1, NUM_CHAT_WINDOWS do
    local frame = _G["ChatFrame" .. i]
    if frame and not frame.ShaguTweaksCopyCapture then
      frame.ShaguTweaksCopyCapture = true
      Capture(frame, i)
    end
  end

  -- copy window
  local window = CreateFrame("Frame", "ShaguTweaksChatCopyFrame", UIParent)
  window:SetFrameStrata("DIALOG")
  window:SetWidth(640)
  window:SetHeight(420)
  window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  window:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 16, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
  })
  window:SetBackdropColor(0, 0, 0, .9)
  window:EnableMouse(true)
  window:SetMovable(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", function() this:StartMoving() end)
  window:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
  window:Hide()
  table.insert(UISpecialFrames, "ShaguTweaksChatCopyFrame")

  local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", window, "TOP", 0, -16)
  title:SetText(T["Copy Chat"])

  local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -8, -8)

  local scroll = CreateFrame("ScrollFrame", "ShaguTweaksChatCopyScroll", window, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 20, -40)
  scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -40, 20)

  local edit = CreateFrame("EditBox", "ShaguTweaksChatCopyEditBox", scroll)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetMaxLetters(0)
  edit:SetFontObject(ChatFontNormal or GameFontHighlight)
  edit:SetWidth(570)
  edit:SetScript("OnEscapePressed", function() window:Hide() end)
  edit:SetScript("OnTextChanged", function()
    scroll:UpdateScrollChildRect()
  end)
  scroll:SetScrollChild(edit)

  -- jump to the newest lines once the scroll range is known
  local settle = CreateFrame("Frame", nil, window)
  settle:Hide()
  settle:SetScript("OnUpdate", function()
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
    this:Hide()
  end)

  -- the window follows the UI palette like other framed windows
  window:SetScript("OnShow", function()
    local edge, tint = ShaguTweaks.UIBorder, ShaguTweaks.UITint
    if edge then window:SetBackdropBorderColor(edge.r, edge.g, edge.b, 1) end
    if tint then window:SetBackdropColor(tint.r, tint.g, tint.b, tint.a or .9) end
  end)

  local function Open(chatFrame)
    local id = chatFrame and chatFrame.GetID and chatFrame:GetID() or 1
    local lines = history[id] or history[1]
    edit:SetText(lines and table.concat(PlainLines(lines), "\n") or "")
    window:Show()
    settle:Show()
    edit:SetFocus()
    edit:HighlightText()
  end
  local function Toggle()
    if window:IsVisible() then
      window:Hide()
    else
      Open(SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME)
    end
  end

  -- 32x32 button on top of the chat button column, built from the stock
  -- scroll-up art with the copy glyph drawn over its arrow
  local up = ChatFrame1UpButton
  local button = CreateFrame("Button", "ChatFrameCopyButton", UIParent)
  button:SetWidth(32)
  button:SetHeight(32)
  button:SetFrameStrata("HIGH")
  button:SetPoint("BOTTOM", ChatFrameMenuButton or up, "TOP", 0, 0)
  button:SetNormalTexture(up:GetNormalTexture():GetTexture())
  button:SetPushedTexture(up:GetPushedTexture():GetTexture())
  button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")

  local overlay = CreateFrame("Frame", nil, button)
  overlay:SetAllPoints(button)
  overlay:SetFrameLevel(button:GetFrameLevel() + 1)
  local icon = overlay:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\AddOns\\ShaguTweaks\\img\\ChatCopyIcon")
  icon:SetWidth(32)
  icon:SetHeight(32)
  icon:SetPoint("CENTER", overlay, "CENTER", 0, 0)
  -- the overlay covers the button's own highlight, so it gets its own glow
  local glow = overlay:CreateTexture(nil, "OVERLAY")
  glow:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
  glow:SetBlendMode("ADD")
  glow:SetAllPoints(overlay)
  glow:Hide()

  button:SetScript("OnClick", Toggle)
  button:SetScript("OnMouseDown", function() icon:SetPoint("CENTER", overlay, "CENTER", 1, -1) end)
  button:SetScript("OnMouseUp", function() icon:SetPoint("CENTER", overlay, "CENTER", 0, 0) end)
  button:SetScript("OnEnter", function()
    icon:SetVertexColor(.6, .85, 1)
    glow:Show()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText(T["Copy Chat"])
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function()
    icon:SetVertexColor(1, 1, 1)
    glow:Hide()
    GameTooltip:Hide()
  end)

  -- Copy what Dark UI Elements did to the stock scroll-up button (art tint
  -- and border color). It styles frames after the modules load.
  local function ApplyPalette()
    local src = up:GetNormalTexture()
    local r, g, b, a = src:GetVertexColor()
    for _, tex in pairs({ button:GetNormalTexture(), button:GetPushedTexture() }) do
      if r then tex:SetVertexColor(r, g, b, a) end
      if src.IsDesaturated then tex:SetDesaturated(src:IsDesaturated()) end
    end
    local edge = ShaguTweaks.UIBorder
    local stock = up.ShaguTweaks_border
    if type(stock) == "table" then
      local br, bg, bb = stock:GetBackdropBorderColor()
      if br then edge = { r = br, g = bg, b = bb } end
    end
    if edge then
      ShaguTweaks.AddBorder(button, -2, edge):SetBackdropBorderColor(edge.r, edge.g, edge.b, 1)
    end
  end
  self.ApplyPalette = ApplyPalette

  local watcher = CreateFrame("Frame", nil, UIParent)
  watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
  watcher:SetScript("OnEvent", function()
    this:UnregisterAllEvents()
    this.wait = 0
  end)
  watcher:SetScript("OnUpdate", function()
    if not this.wait then return end
    this.wait = this.wait + arg1
    if this.wait > 1.5 then
      this.wait = nil
      this:Hide()
      ApplyPalette()
    end
  end)

  SLASH_SHAGUCHATCOPY1 = "/chatcopy"
  SlashCmdList["SHAGUCHATCOPY"] = Toggle
  self.button, self.window, self.edit = button, window, edit
end
