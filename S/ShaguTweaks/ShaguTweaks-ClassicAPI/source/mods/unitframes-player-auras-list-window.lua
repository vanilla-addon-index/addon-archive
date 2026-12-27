local T = ShaguTweaks.T

local PlayerAuras = ShaguTweaks.PlayerAuras
local lists = PlayerAuras.lists
local NAME = "ShaguTweaksAutoCancelList"
local VISIBLE_ROWS, ROW_HEIGHT = 10, 24
local WIDTH, HEIGHT = 340, 390

local window, scroll, input, add, empty
local rows, names = {}, {}

local function UpdateRows()
  local offset = FauxScrollFrame_GetOffset(scroll)
  for index, row in ipairs(rows) do
    local name = names[offset + index]
    row.name = name
    if name then
      row.label:SetText(name)
      row:Show()
    else
      row:Hide()
    end
  end
end

local function Refresh()
  if not window or not window:IsShown() then return end
  names = lists.CancelledNames()
  local count = table.getn(names)
  if count == 0 then empty:Show() else empty:Hide() end
  FauxScrollFrame_Update(scroll, count, VISIBLE_ROWS, ROW_HEIGHT)
  UpdateRows()
end
lists.OnCancelledChanged = Refresh

local function AddInput()
  lists.SetCancelled(input:GetText(), true)
  input:SetText("")
end

local function UpdateAddButton()
  if string.find(input:GetText(), "%S") then add:Enable() else add:Disable() end
end

local function RemoveRow()
  lists.SetCancelled(this:GetParent().name, false)
end

local function CreateRow(index)
  local row = CreateFrame("Frame", nil, window)
  row:SetWidth(WIDTH - 72)
  row:SetHeight(ROW_HEIGHT)
  row:SetPoint("TOPLEFT", window, "TOPLEFT", 24, -44 - (index - 1) * ROW_HEIGHT)
  row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  row.remove:SetWidth(76)
  row.remove:SetHeight(20)
  row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.remove:SetText(T["Remove"])
  row.remove:SetScript("OnClick", RemoveRow)
  row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.label:SetWidth(WIDTH - 156)
  row.label:SetHeight(ROW_HEIGHT)
  row.label:SetJustifyH("LEFT")
  rows[index] = row
end

local function UpdateButton()
  if AdvancedSettingsGUI then AdvancedSettingsGUI:UpdateOptionAvailability() end
end

local function CreateWindow()
  window = CreateFrame("Frame", NAME, UIParent)
  window:Hide()
  window:SetFrameStrata("FULLSCREEN_DIALOG")
  window:SetWidth(WIDTH)
  window:SetHeight(HEIGHT)
  window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  window:SetClampedToScreen(true)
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
  table.insert(UISpecialFrames, NAME)

  local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", window, "TOP", 0, -18)
  title:SetText(T["Auto-Cancel List"])
  local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -8, -8)

  scroll = CreateFrame("ScrollFrame", NAME .. "Scroll", window, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 24, -44)
  scroll:SetWidth(WIDTH - 72)
  scroll:SetHeight(VISIBLE_ROWS * ROW_HEIGHT)
  scroll:SetScript("OnVerticalScroll", function()
    FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, UpdateRows)
  end)
  for index = 1, VISIBLE_ROWS do CreateRow(index) end

  empty = window:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  empty:SetPoint("TOP", window, "TOP", 0, -140)
  empty:SetText(T["No buffs on the list."])

  input = CreateFrame("EditBox", NAME .. "Input", window, "InputBoxTemplate")
  input:SetAutoFocus(false)
  input:SetMaxLetters(64)
  input:SetWidth(200)
  input:SetHeight(20)
  input:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 30, 50)
  input:SetScript("OnTextChanged", UpdateAddButton)
  input:SetScript("OnEnterPressed", AddInput)
  input:SetScript("OnEscapePressed", function() this:ClearFocus() end)
  add = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
  add:SetWidth(76)
  add:SetHeight(22)
  add:SetPoint("LEFT", input, "RIGHT", 8, 0)
  add:SetText(T["Add"])
  add:SetScript("OnClick", AddInput)
  UpdateAddButton()

  local hint = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOM", window, "BOTTOM", 0, 24)
  hint:SetWidth(WIDTH - 48)
  hint:SetText(T["Type a buff's exact name, or Ctrl+right-click the buff."])

  if ShaguTweaks.DarkenFrame then ShaguTweaks.DarkenFrame(window) end
  window:SetScript("OnShow", function()
    local edge, tint = ShaguTweaks.UIBorder, ShaguTweaks.UITint
    if edge then window:SetBackdropBorderColor(edge.r, edge.g, edge.b, 1) end
    if tint then window:SetBackdropColor(tint.r, tint.g, tint.b, tint.a or .9) end
    Refresh()
    UpdateButton()
  end)
  window:SetScript("OnHide", function()
    this:StopMovingOrSizing()
    input:ClearFocus()
    UpdateButton()
  end)
end

local function IsOpen()
  return window and window:IsShown()
end

local function SetOpen(open)
  if open then
    PlayerAuras.Create()
    if not window then CreateWindow() end
    window:Show()
  elseif window then
    window:Hide()
  end
end

ShaguTweaks:register({
  title = T["Player Buffs Auto-Cancel List"],
  description = T["Opens the list of buffs that Auto-Cancel removes. Add a buff by name or remove one from the list."],
  expansions = { ["vanilla"] = true },
  category = PlayerAuras.title,
  section = T["Auto-Cancel"],
  sortAfter = T["Player Buffs Auto-Cancel"],
  unavailable = ShaguTweaks.mods[PlayerAuras.title].unavailable,
  state = {
    get = IsOpen,
    set = SetOpen,
    start = T["Show List"],
    stop = T["Hide List"],
  },
})
