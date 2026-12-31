if not C_EquipmentSet then
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function()
	DEFAULT_CHAT_FRAME:AddMessage(
	  "|cffff2020Why Can't I Hold All These Macro Icons?:|r ClassicAPI is not installed. "
	  .. "The addon will not function without it. Please install ClassicAPI and restart the game.")
  end)
  return
end

-- Icon data
local spellIconList = nil
local itemIconList  = nil
local iconList      = nil
local iconSearchText = ""
local iconFilterMode = "all"
local selectedIconPath = nil

local DIALOG_BACKDROP = {
	bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
}

local function BuildRawIconLists()
	if spellIconList then return end
	spellIconList = {}
	itemIconList  = {}
	local spells, items = {}, {}
	if GetLooseMacroIcons     then GetLooseMacroIcons(spells)     end
	if GetLooseMacroItemIcons then GetLooseMacroItemIcons(items)  end
	if GetMacroIcons          then GetMacroIcons(spells)          end
	if GetMacroItemIcons      then GetMacroItemIcons(items)       end
	local seen = {}
	for _, name in ipairs(spells) do
		local u = strupper(name)
		if not seen[u] then seen[u] = true
			spellIconList[table.getn(spellIconList) + 1] = "INTERFACE\\ICONS\\" .. u
		end
	end
	for _, name in ipairs(items) do
		local u = strupper(name)
		if not seen[u] then seen[u] = true
			itemIconList[table.getn(itemIconList) + 1] = "INTERFACE\\ICONS\\" .. u
		end
	end
end

local function BuildIconList()
	BuildRawIconLists()
	if iconList then return end
	local pool
	if iconFilterMode == "spells" then
		pool = spellIconList
	elseif iconFilterMode == "items" then
		pool = itemIconList
	else
		pool = {}
		for _, v in ipairs(spellIconList) do pool[table.getn(pool) + 1] = v end
		for _, v in ipairs(itemIconList)  do pool[table.getn(pool) + 1] = v end
	end
	local search = iconSearchText and strupper(iconSearchText) or ""
	if search == "" then
		iconList = pool
	else
		iconList = {}
		for _, v in ipairs(pool) do
			if strfind(strupper(v), search, 1, true) then
				iconList[table.getn(iconList) + 1] = v
			end
		end
	end
end

local function GetNumIcons()    BuildIconList(); return table.getn(iconList) end
local function GetIconByIndex(i) return iconList and iconList[i] end

-- Grid constants - exactly matching Equipment Manager
local ICON_GRID_COLS = 11
local ICON_GRID_ROWS = 9
local ICON_BTN_SIZE  = 34
local ICON_BTN_PAD   = 4

-- Popup frame
local popup = CreateFrame("Frame", "WCIHATMIPopupFrame", UIParent)
popup:SetFrameStrata("DIALOG")
popup:SetWidth(476)
popup:SetHeight(510)
popup:SetPoint("CENTER", UIParent, "CENTER")
popup:Hide()
popup:SetBackdrop(DIALOG_BACKDROP)
popup:EnableMouse(true)
popup:SetMovable(true)
popup:RegisterForDrag("LeftButton")
popup:SetScript("OnDragStart", function() this:StartMoving() end)
popup:SetScript("OnDragStop",  function() this:StopMovingOrSizing() end)

-- Title
local title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", popup, "TOP", 0, -14)
title:SetText("Choose a Macro Icon")

-- Close button
local closeBtn = CreateFrame("Button", "WCIHATMIPopupClose", popup, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", popup, "TOPRIGHT", 4, 4)
closeBtn:SetScript("OnClick", function() popup:Hide() end)

-- Name label and editbox
local nameLabel = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
nameLabel:SetPoint("TOPLEFT", popup, "TOPLEFT", 24, -36)
nameLabel:SetText(MACRO_POPUP_TEXT or "Enter Macro Name (Max 16 Characters):")

local editbox = CreateFrame("EditBox", "WCIHATMIPopupEditBox", popup, "InputBoxTemplate")
editbox:SetWidth(290)
editbox:SetHeight(22)
editbox:SetPoint("TOPLEFT", popup, "TOPLEFT", 24, -56)
editbox:SetAutoFocus(false)
editbox:SetMaxLetters(16)

-- Currently Selected label and preview
local selectedLabel = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
selectedLabel:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -21, -36)
selectedLabel:SetText("Currently Selected")
selectedLabel:SetTextColor(1, 0.82, 0)

local selectedPreview = CreateFrame("Button", "WCIHATMISelectedPreview", popup, "ActionButtonTemplate")
selectedPreview:SetWidth(44); selectedPreview:SetHeight(44)
selectedPreview:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -55, -54)
selectedPreview:EnableMouse(false)
selectedPreview:SetNormalTexture("")
local selectedPreviewIcon = _G["WCIHATMISelectedPreviewIcon"]

-- Choose an Icon label
local iconLabel = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
iconLabel:SetPoint("TOPLEFT", popup, "TOPLEFT", 24, -100)
iconLabel:SetText(MACRO_POPUP_CHOOSE_ICON or "Choose an Icon:")

-- Icon grid inset
local iconInset = CreateFrame("Frame", nil, popup)
iconInset:SetPoint("TOPLEFT",     popup, "TOPLEFT",     14, -118)
iconInset:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -14,  42)

-- Scroll frame
local iconScroll = CreateFrame("ScrollFrame", "WCIHATMIIconScroll", iconInset, "FauxScrollFrameTemplate")
iconScroll:SetPoint("TOPLEFT",     iconInset, "TOPLEFT",     6,   -6)
iconScroll:SetPoint("BOTTOMRIGHT", iconInset, "BOTTOMRIGHT", -22,  6)

-- Reposition scrollbar
local scrollbar = _G["WCIHATMIIconScrollScrollBar"]
if scrollbar then
	scrollbar:ClearAllPoints()
	scrollbar:SetPoint("TOPLEFT",    iconInset, "TOPRIGHT",    -18, -16)
	scrollbar:SetPoint("BOTTOMLEFT", iconInset, "BOTTOMRIGHT", -18,  16)
end

-- Search box
local searchBox = CreateFrame("EditBox", "WCIHATMISearchBox", popup, "InputBoxTemplate")
searchBox:SetWidth(120); searchBox:SetHeight(20)
searchBox:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 115, 15)
searchBox:SetAutoFocus(false)
searchBox:SetMaxLetters(32)

local searchIcon = searchBox:CreateTexture(nil, "OVERLAY")
searchIcon:SetTexture("Interface\\AddOns\\WhyCantIHoldAllTheseMacroIcons\\assets\\Search")
searchIcon:SetWidth(10); searchIcon:SetHeight(10)
searchIcon:SetPoint("LEFT", searchBox, "LEFT", 4, 0)
searchIcon:SetVertexColor(0.5, 0.5, 0.5, 1)

local searchPlaceholder = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
searchPlaceholder:SetPoint("LEFT", searchBox, "LEFT", 20, 0)
searchPlaceholder:SetText("Search")

local RefreshIconGrid  -- forward declare

local searchBoxFocused = false
searchBox:SetScript("OnTextChanged", function()
	iconSearchText = this:GetText()
	if iconSearchText ~= "" then
		searchPlaceholder:Hide(); searchIcon:Hide()
	elseif not searchBoxFocused then
		searchPlaceholder:Show(); searchIcon:Show()
	end
	iconList = nil
	iconScroll.offset = 0
	RefreshIconGrid()
end)
searchBox:SetScript("OnEditFocusGained", function()
	searchBoxFocused = true
	searchIcon:Hide()
	searchPlaceholder:Hide()
end)
searchBox:SetScript("OnEditFocusLost", function()
	searchBoxFocused = false
	if this:GetText() == "" then
		searchIcon:Show()
		searchPlaceholder:Show()
	end
end)
searchBox:SetScript("OnEscapePressed", function() this:ClearFocus() end)

-- Filter dropdown
local filterModes  = { "all", "spells", "items" }
local filterLabels = {
	all    = ICON_FILTER_ALL    or "All Icons",
	spells = ICON_FILTER_SPELL  or "Spells",
	items  = ICON_FILTER_ITEM   or "Items",
}

local function SetFilterMode(mode)
	iconFilterMode = mode
	iconList       = nil
	iconScroll.offset = 0
	RefreshIconGrid()
end

local filterDropdown = CreateFrame("Frame", "WCIHATMIFilterDropdown", popup, "UIDropDownMenuTemplate")
filterDropdown:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -93, 7)
UIDropDownMenu_SetWidth(80, filterDropdown)
UIDropDownMenu_SetText(filterLabels[iconFilterMode], filterDropdown)
UIDropDownMenu_Initialize(filterDropdown, function()
	for _, mode in ipairs(filterModes) do
		local info = {}
		info.text    = filterLabels[mode]
		info.value   = mode
		info.checked = (iconFilterMode == mode)
		info.func    = function()
			SetFilterMode(this.value)
			UIDropDownMenu_SetText(filterLabels[this.value], filterDropdown)
		end
		UIDropDownMenu_AddButton(info)
	end
end)

-- Icon buttons
local iconButtons = {}
local iconBtnCount = 0
for r = 1, ICON_GRID_ROWS do
	for c = 1, ICON_GRID_COLS do
		local i = (r - 1) * ICON_GRID_COLS + c
		iconBtnCount = iconBtnCount + 1
		local bname = "WCIHATMIIconBtn" .. iconBtnCount
		local btn = CreateFrame("Button", bname, iconScroll, "ActionButtonTemplate")
		btn:SetWidth(ICON_BTN_SIZE); btn:SetHeight(ICON_BTN_SIZE)
		btn:SetPoint("TOPLEFT", iconScroll, "TOPLEFT",
			(c - 1) * (ICON_BTN_SIZE + ICON_BTN_PAD),
			-(r - 1) * (ICON_BTN_SIZE + ICON_BTN_PAD))
		btn.icon = _G[bname .. "Icon"]
		btn.selectedTex = btn:CreateTexture(nil, "OVERLAY")
		btn.selectedTex:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		btn.selectedTex:SetBlendMode("ADD")
		btn.selectedTex:SetAllPoints(btn)
		btn.selectedTex:Hide()
		btn.selectedBorder = btn:CreateTexture(nil, "OVERLAY")
		btn.selectedBorder:SetTexture("Interface\\Buttons\\UI-SlotFrame")
		btn.selectedBorder:SetAllPoints(btn)
		btn.selectedBorder:Hide()
		btn:SetScript("OnClick", function()
			if this.iconIndex then
				local path = GetIconByIndex(this.iconIndex)
				if path then selectedIconPath = path end
				RefreshIconGrid()
			end
		end)
		btn:SetScript("OnEnter", function()
			if not this.iconIndex then return end
			local path = GetIconByIndex(this.iconIndex)
			if type(path) == "string" then
				GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
				GameTooltip:SetText(string.gsub(path, "INTERFACE\\ICONS\\", ""), 1, 1, 1)
				GameTooltip:Show()
			end
		end)
		btn:SetScript("OnLeave", GameTooltip_Hide)
		iconButtons[i] = btn
	end
end

RefreshIconGrid = function()
	BuildIconList()
	local numIcons = GetNumIcons()
	local numRows  = math.ceil(numIcons / ICON_GRID_COLS)
	FauxScrollFrame_Update(iconScroll, numRows, ICON_GRID_ROWS, ICON_BTN_SIZE + ICON_BTN_PAD)
	iconScroll:Show()
	local offset = FauxScrollFrame_GetOffset(iconScroll)
	for i = 1, ICON_GRID_ROWS * ICON_GRID_COLS do
		local listIdx = i + offset * ICON_GRID_COLS
		local btn = iconButtons[i]
		if listIdx <= numIcons then
			btn:Show()
			btn.iconIndex = listIdx
			local path = GetIconByIndex(listIdx)
			btn.icon:SetTexture(path)
			if path == selectedIconPath then
				btn.selectedTex:Show(); btn.selectedBorder:Show()
			else
				btn.selectedTex:Hide(); btn.selectedBorder:Hide()
			end
		else
			btn:Hide()
			btn.iconIndex = nil
		end
	end
	if selectedPreviewIcon then selectedPreviewIcon:SetTexture(selectedIconPath) end
end

iconScroll:SetScript("OnVerticalScroll", function()
	FauxScrollFrame_OnVerticalScroll(ICON_BTN_SIZE + ICON_BTN_PAD, RefreshIconGrid)
end)

-- Okay button
local btnOkay = CreateFrame("Button", "WCIHATMIPopupOkay", popup, "UIPanelButtonTemplate")
btnOkay:SetWidth(80); btnOkay:SetHeight(22)
btnOkay:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 16, 14)
btnOkay:SetText(OKAY or "Okay")

-- Cancel button
local btnCancel = CreateFrame("Button", "WCIHATMIPopupCancel", popup, "UIPanelButtonTemplate")
btnCancel:SetWidth(80); btnCancel:SetHeight(22)
btnCancel:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -16, 14)
btnCancel:SetText(CANCEL or "Cancel")
btnCancel:SetScript("OnClick", function()
	PlaySound("gsTitleOptionOK")
	popup:Hide()
end)

editbox:SetScript("OnTextChanged", function()
	local txt = editbox:GetText()
	if txt and txt ~= "" then btnOkay:Enable() else btnOkay:Disable() end
end)

btnOkay:SetScript("OnClick", function()
	local name = editbox:GetText()
	if not name or name == "" then return end
	local iconForSave = string.gsub(selectedIconPath or "", "INTERFACE\\ICONS\\", "")
	if popup.mode == "new" then
		local idx = C_Macro.CreateMacro(name, iconForSave, nil, 1)
		if idx then
			if popup.superMacroMode and SuperMacroFrame then
				SuperMacroFrame_SelectMacro(idx)
			elseif MacroFrame_SelectMacro then
				MacroFrame_SelectMacro(idx)
			end
		end
	elseif popup.mode == "edit" then
		local selectedID = (popup.superMacroMode and SuperMacroFrame)
			and SuperMacroFrame.selectedMacro
			or (MacroFrame and MacroFrame.selectedMacro)
		if selectedID then
			C_Macro.EditMacro(selectedID, name, iconForSave, nil)
			if popup.superMacroMode and SuperMacroFrame then
				SuperMacroFrame_SelectMacro(selectedID)
			elseif MacroFrame_SelectMacro then
				MacroFrame_SelectMacro(selectedID)
			end
		end
	end
	PlaySound("gsTitleOptionOK")
	popup:Hide()
end)

popup:SetScript("OnHide", function()
	if popup.superMacroMode and SuperMacroFrame then
		popup.superMacroMode = nil
		if SuperMacroFrame_Update then SuperMacroFrame_Update() end
	elseif MacroNewButton then
		MacroNewButton:Enable()
		MacroEditButton:Enable()
		MacroDeleteButton:Enable()
		if popup.mode == "new" and MacroFrameText then
			MacroFrameText:Show()
			MacroFrameText:SetFocus()
		end
		if MacroFrame_Update then MacroFrame_Update() end
	end
end)

editbox:SetScript("OnEnterPressed", function()
	if btnOkay:IsEnabled() ~= 0 then btnOkay:GetScript("OnClick")() end
end)
editbox:SetScript("OnEscapePressed", function() this:ClearFocus() end)

local nameBoxFocused = false
editbox:SetScript("OnEditFocusGained", function() nameBoxFocused = true end)
editbox:SetScript("OnEditFocusLost",   function() nameBoxFocused = false end)

popup:SetScript("OnKeyDown", function()
	if arg1 == "ESCAPE" and not nameBoxFocused and not searchBoxFocused then
		popup:Hide()
	end
end)
popup:EnableKeyboard(true)

-- Wire up after Blizzard_MacroUI loads
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function()
	if event ~= "ADDON_LOADED" or arg1 ~= "Blizzard_MacroUI" then return end

	local function OpenPopup(mode)
		popup.mode = mode
		iconList = nil
		iconSearchText = ""
		searchBox:SetText("")
		searchPlaceholder:Show()
		searchIcon:Show()
		searchBox:ClearFocus()
		if mode == "new" then
			title:SetText("New Macro")
			editbox:SetText("")
			selectedIconPath = "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
		elseif mode == "edit" then
			title:SetText("Edit Macro")
			local name, icon = GetMacroInfo(MacroFrame.selectedMacro)
			editbox:SetText(name or "")
			selectedIconPath = icon or "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
		end
		btnOkay:Disable()
		if editbox:GetText() ~= "" then btnOkay:Enable() end
		iconScroll.offset = 0
		popup:ClearAllPoints()
		popup:SetPoint("TOPLEFT", MacroFrame, "TOPRIGHT", -40, -10)
		popup:Show()
		RefreshIconGrid()
		editbox:SetFocus()
		MacroNewButton:Disable()
		MacroEditButton:Disable()
		MacroDeleteButton:Disable()
	end

	MacroNewButton:SetScript("OnClick", function()
		if MacroFrame.textChanged and MacroFrame.selectedMacro then
			C_Macro.EditMacro(MacroFrame.selectedMacro, nil, nil, MacroFrameText:GetText())
		end
		MacroFrame.textChanged = nil
		MacroFrameText:Hide()
		MacroFrameSelectedMacroButtonIcon:SetTexture("")
		OpenPopup("new")
	end)

	MacroEditButton:SetScript("OnClick", function()
		if MacroFrame.textChanged then
			C_Macro.EditMacro(MacroFrame.selectedMacro, nil, nil, MacroFrameText:GetText())
		end
		MacroFrame.textChanged = nil
		OpenPopup("edit")
	end)

	loader:UnregisterEvent("ADDON_LOADED")
end)

-- SuperMacro compatibility
local function OpenPopupForSuperMacro(mode)
	local activeFrame = SuperMacroFrame or MacroFrame
	popup.superMacroMode = true
	popup.mode = mode
	iconList = nil
	iconSearchText = ""
	searchBox:SetText("")
	searchPlaceholder:Show()
	searchIcon:Show()
	searchBox:ClearFocus()
	if mode == "new" then
		title:SetText("New Macro")
		editbox:SetText("")
		selectedIconPath = "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
	elseif mode == "edit" then
		title:SetText("Edit Macro")
		local name, icon = GetMacroInfo(activeFrame.selectedMacro)
		editbox:SetText(name or "")
		selectedIconPath = icon or "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
	end
	btnOkay:Disable()
	if editbox:GetText() ~= "" then btnOkay:Enable() end
	iconScroll.offset = 0
	popup:ClearAllPoints()
	popup:SetPoint("TOPLEFT", activeFrame, "TOPRIGHT", -40, -10)
	popup:Show()
	RefreshIconGrid()
	editbox:SetFocus()
end

function SuperMacroNewAccountButton_OnClick()
	if SuperMacroFrame_SaveMacro then SuperMacroFrame_SaveMacro() end
	OpenPopupForSuperMacro("new")
end

function SuperMacroNewCharacterButton_OnClick()
	if SuperMacroFrame_SaveMacro then SuperMacroFrame_SaveMacro() end
	OpenPopupForSuperMacro("new")
end

function SuperMacroEditButton_OnClick()
	if SuperMacroFrame_SaveMacro then SuperMacroFrame_SaveMacro() end
	OpenPopupForSuperMacro("edit")
end

function SuperMacroNewSuperButton_OnClick()
	if SuperMacroFrame_SaveSuperMacro then
		SuperMacroFrame_SaveSuperMacro()
	end
	OpenPopupForSuperMacro("new")
end
-- pfUI skinning
if pfUI and pfUI.RegisterSkin then
	local PFUI_OFFSET_X = -32
	local PFUI_OFFSET_Y = -13

	pfUI:RegisterSkin("WhyCantIHoldAllTheseMacroIcons", function()
		local origShow = popup.Show
		popup.Show = function(self)
			if popup:IsShown() then return origShow(self) end
			popup:ClearAllPoints()
			local anchor = (SuperMacroFrame and SuperMacroFrame:IsShown()) and SuperMacroFrame or MacroFrame
			popup:SetPoint("TOPLEFT", anchor, "TOPRIGHT", PFUI_OFFSET_X, PFUI_OFFSET_Y)
			origShow(self)
		end
		StripTextures(popup)
		CreateBackdrop(popup, nil, nil, .75)
		CreateBackdropShadow(popup)

		SkinCloseButton(closeBtn, popup.backdrop)

		editbox:DisableDrawLayer("BACKGROUND")
		CreateBackdrop(editbox, nil, true)
		editbox:SetTextInsets(6, 6, 0, 0)

		searchBox:DisableDrawLayer("BACKGROUND")
		CreateBackdrop(searchBox, nil, true)
		searchBox:SetTextInsets(18, 6, 0, 0)
		local skinSearchIcon = searchBox:CreateTexture(nil, "OVERLAY")
		skinSearchIcon:SetTexture("Interface\\AddOns\\WhyCantIHoldAllTheseMacroIcons\\assets\\Search")
		skinSearchIcon:SetWidth(10); skinSearchIcon:SetHeight(10)
		skinSearchIcon:SetPoint("LEFT", searchBox, "LEFT", 4, 0)
		skinSearchIcon:SetVertexColor(0.5, 0.5, 0.5, 1)

		local origOnTextChanged = searchBox:GetScript("OnTextChanged")
		searchBox:SetScript("OnTextChanged", function()
			if this:GetText() ~= "" then
				skinSearchIcon:Hide()
			end
			if origOnTextChanged then origOnTextChanged() end
		end)

		local origOnFocusGained = searchBox:GetScript("OnEditFocusGained")
		searchBox:SetScript("OnEditFocusGained", function()
			skinSearchIcon:Hide()
			this:SetTextInsets(4, 6, 0, 0)
			if origOnFocusGained then origOnFocusGained() end
		end)

		local origOnFocusLost = searchBox:GetScript("OnEditFocusLost")
		searchBox:SetScript("OnEditFocusLost", function()
			if this:GetText() == "" then
				skinSearchIcon:Show()
				this:SetTextInsets(18, 6, 0, 0)
			end
			if origOnFocusLost then origOnFocusLost() end
		end)

		SkinDropDown(filterDropdown)

		local sb = _G["WCIHATMIIconScrollScrollBar"]
		if sb then SkinScrollbar(sb) end

		StripTextures(iconInset)
		CreateBackdrop(iconInset, nil, true)

		SkinButton(btnOkay)
		SkinButton(btnCancel)

		StripTextures(selectedPreview)
		CreateBackdrop(selectedPreview)

		for i = 1, ICON_GRID_ROWS * ICON_GRID_COLS do
			local btn = iconButtons[i]
			if btn then
				btn:SetNormalTexture("")
				btn:SetHighlightTexture("")
				btn:SetPushedTexture("")
				btn:SetDisabledTexture("")
				CreateBackdrop(btn)
				btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
				btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
				btn.icon:SetTexCoord(.08, .92, .08, .92)
			end
		end
	end)
end