EXTVENDOR_VERSION    = "1.01"
EXTVENDOR_VERSION_ID = 10010
EXTVENDOR_ITEMS_PER_SUBPAGE = MERCHANT_ITEMS_PER_PAGE   -- 10
EXTVENDOR_SUBPAGES_PER_PAGE = 2
MERCHANT_ITEMS_PER_PAGE     = 20

EXTVENDOR_HOOKS            = {}
EXTVENDOR_DATA             = {}
EXTVENDOR_SELECTED_QUALITY = 0
EXTVENDOR_SPECIFIC_QUALITY = false

local L = LibStub("AceLocale-3.0"):GetLocale("ExtVendor", true)

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------

local function EV_Trim(s)
    return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

-- Scan item type/subtype directly from the merchant tooltip.
-- GetItemInfo relies on the client cache and returns nil for uncached items.
-- SetMerchantItem on a hidden tooltip always works and exposes the item type
-- line which we parse for armor subtype.
local EV_ScanTooltip = CreateFrame("GameTooltip", "EVScanTooltip", UIParent, "GameTooltipTemplate")
EV_ScanTooltip:SetOwner(UIParent, "ANCHOR_NONE")

local function EV_GetItemInfo(link)
    if not link then return nil end
    local _, _, itemId = string.find(link, "item:(%d+)")
    if not itemId then return nil end
    return GetItemInfo(tonumber(itemId))
end

local EV_RECIPE_LINE_PATTERN = nil
if ITEM_MIN_SKILL then
    local pat = ITEM_MIN_SKILL
    pat = string.gsub(pat, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    pat = string.gsub(pat, "%%%%s", ".-")
    pat = string.gsub(pat, "%%%%d", "%%d+")
    EV_RECIPE_LINE_PATTERN = "^"..pat.."$"
end

local function EV_GetMerchantItemType(index)
    EV_ScanTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    EV_ScanTooltip:ClearLines()
    EV_ScanTooltip:SetMerchantItem(index)
    local numLines = EV_ScanTooltip:NumLines()
    local itemType, itemSubType, itemEquipLoc, isRecipe = nil, nil, nil, false
    for i = 1, numLines do
        local left  = getglobal("EVScanTooltipTextLeft"..i)
        local right = getglobal("EVScanTooltipTextRight"..i)
        local lt = left  and left:IsShown()  and left:GetText()  or ""
        local rt = right and right:IsShown() and right:GetText() or ""
        if rt == L["ARMOR_CLOTH"] or rt == L["ARMOR_LEATHER"] or
           rt == L["ARMOR_MAIL"]  or rt == L["ARMOR_PLATE"] then
            itemType    = L["ARMOR"]
            itemSubType = rt
        end
        if lt == INVTYPE_CLOAK or lt == "Back" then
            itemEquipLoc = "INVTYPE_CLOAK"
        end
        if EV_RECIPE_LINE_PATTERN and lt ~= "" and string.find(lt, EV_RECIPE_LINE_PATTERN) then
            isRecipe = true
        end
    end
    return itemType, itemSubType, itemEquipLoc, isRecipe
end

local function EV_IsMerchantItemAlreadyKnown(index)
    EV_ScanTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    EV_ScanTooltip:ClearLines()
    EV_ScanTooltip:SetMerchantItem(index)
    local numLines = EV_ScanTooltip:NumLines()
    for i = 1, numLines do
        local left = getglobal("EVScanTooltipTextLeft"..i)
        if left and left:IsShown() then
            local txt = left:GetText()
            if txt and txt == ITEM_SPELL_KNOWN then
                return true
            end
        end
    end
    return false
end

local function EV_QualityHex(i)
    local r, g, b = GetItemQualityColor(i)
    return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
end

------------------------------------------------------------------------
-- OnLoad  (XML: ExtVendor_OnLoad(this))
------------------------------------------------------------------------
function ExtVendor_OnLoad(self)

    ExtVendor_RebuildMerchantFrame()
    ExtVendor_UpdateButtonPositions()

    MerchantFrame:EnableMouseWheel(true)
    MerchantFrame:SetScript("OnMouseWheel", function()
        if IsControlKeyDown() then return end
        if arg1 < 0 then
            if MerchantNextPageButton:IsShown() and MerchantNextPageButton:IsEnabled() then
                MerchantNextPageButton:Click()
            end
        elseif arg1 > 0 then
            if MerchantPrevPageButton:IsShown() and MerchantPrevPageButton:IsEnabled() then
                MerchantPrevPageButton:Click()
            end
        end
    end)

    EXTVENDOR_HOOKS["MerchantFrame_UpdateMerchantInfo"] = MerchantFrame_UpdateMerchantInfo
    MerchantFrame_UpdateMerchantInfo = ExtVendor_UpdateMerchantInfo

    EXTVENDOR_HOOKS["MerchantFrame_UpdateBuybackInfo"] = MerchantFrame_UpdateBuybackInfo
    MerchantFrame_UpdateBuybackInfo = ExtVendor_UpdateBuybackInfo

    EXTVENDOR_HOOKS["MerchantFrame_OnShow"] = MerchantFrame_OnShow
    MerchantFrame_OnShow = function()
        EXTVENDOR_HOOKS["MerchantFrame_OnShow"]()
        ExtVendor_OnMerchantShow()
    end

    EXTVENDOR_HOOKS["MerchantFrame_OnHide"] = MerchantFrame_OnHide
    MerchantFrame_OnHide = function()
        CloseDropDownMenus()
        EXTVENDOR_HOOKS["MerchantFrame_OnHide"]()
    end

    self:RegisterEvent("VARIABLES_LOADED")
end

function ExtVendor_OnMerchantShow()
    MerchantFrameSearchBox:SetText("")
end

------------------------------------------------------------------------
-- OnEvent  (XML: ExtVendor_OnEvent(this, event, arg1))
------------------------------------------------------------------------
function ExtVendor_OnEvent(self, event, a1)
    if event == "VARIABLES_LOADED" then
        ExtVendor_Setup()
    end
end

------------------------------------------------------------------------
-- Post-load setup
------------------------------------------------------------------------
function ExtVendor_Setup()
    if not EXTVENDOR_DATA then EXTVENDOR_DATA = {} end
    if not EXTVENDOR_DATA['config'] then EXTVENDOR_DATA['config'] = {} end
    local function def(k, v)
        if EXTVENDOR_DATA['config'][k] == nil then EXTVENDOR_DATA['config'][k] = v end
    end
    def("version",               EXTVENDOR_VERSION_ID)
    def("usable_items",          false)
    def("hide_filtered",         false)
    def("rarity_font",           true)
    def("rarity_font_quality",   1)
    def("armor_class_filter",    false)
    def("armor_class_cloth",     false)
    def("armor_class_leather",   false)
    def("armor_class_mail",      false)
    def("armor_class_plate",     false)
    def("armor_class_recipes",   false)
    def("armor_class_never_hide",false)
    def("selected_quality",      0)
    def("specific_quality",      false)
    EXTVENDOR_DATA['config']['version'] = EXTVENDOR_VERSION_ID

    -- Restore quality filter state from saved config
    EXTVENDOR_SELECTED_QUALITY = EXTVENDOR_DATA['config']['selected_quality']
    EXTVENDOR_SPECIFIC_QUALITY = EXTVENDOR_DATA['config']['specific_quality']
end

------------------------------------------------------------------------
-- Rebuild merchant frame: widen it, replace background textures,
-- create extra item buttons, reanchor UI elements.
-- Mirrors original ExtVendor_RebuildMerchantFrame() from 3.3.5a.
------------------------------------------------------------------------
function ExtVendor_RebuildMerchantFrame()

    MerchantFrame:SetWidth(715)

    -- Create item buttons 1-20
    for i = 1, MERCHANT_ITEMS_PER_PAGE do
        if not getglobal("MerchantItem"..i) then
            CreateFrame("Frame", "MerchantItem"..i, MerchantFrame, "MerchantItemTemplate")
        end
    end

    for _, region in pairs({ MerchantFrame:GetRegions() }) do
        if region:IsObjectType("Texture") and not region:GetName() then
            region:Hide()
        end
    end

    local tTL = MerchantFrame:CreateTexture("MerchantFrameBGTopLeft", "BORDER")
    tTL:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bg-top-left")
    tTL:SetWidth(256); tTL:SetHeight(256)
    tTL:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 0, 0)

    local tTM = MerchantFrame:CreateTexture("MerchantFrameBGTopMid", "BORDER")
    tTM:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bg-top-mid")
    tTM:SetWidth(256); tTM:SetHeight(256)
    tTM:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 256, 0)

    local tTR = MerchantFrame:CreateTexture("MerchantFrameBGTopRight", "BORDER")
    tTR:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bg-top-right")
    tTR:SetWidth(256); tTR:SetHeight(256)
    tTR:SetPoint("TOPRIGHT", MerchantFrame, "TOPRIGHT", 0, 0)

    local tBL = MerchantFrame:CreateTexture("MerchantFrameBGBottomLeft", "BORDER")
    tBL:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bg-bottom-left")
    tBL:SetWidth(256); tBL:SetHeight(256)
    tBL:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 0, -256)

    local tBM = MerchantFrame:CreateTexture("MerchantFrameBGBottomMid", "BORDER")
    tBM:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bg-bottom-mid")
    tBM:SetWidth(256); tBM:SetHeight(256)
    tBM:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 256, -256)

    local tBR = MerchantFrame:CreateTexture("MerchantFrameBGBottomRight", "BORDER")
    tBR:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bg-bottom-right")
    tBR:SetWidth(256); tBR:SetHeight(256)
    tBR:SetPoint("TOPRIGHT", MerchantFrame, "TOPRIGHT", 0, -256)

    -- Bottom border strip
    MerchantFrameBottomLeftBorder:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bottomborder")
    MerchantFrameBottomRightBorder:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\bottomborder")

    -- Reanchor buyback preview slot (below item 10, left column)
    MerchantBuyBackItem:ClearAllPoints()
    MerchantBuyBackItem:SetPoint("TOPLEFT", MerchantItem10, "BOTTOMLEFT", 0, -20)

    -- Reanchor paging buttons
    MerchantPrevPageButton:ClearAllPoints()
    MerchantPrevPageButton:SetPoint("CENTER", MerchantFrame, "BOTTOM", 20, 115)
    MerchantPageText:ClearAllPoints()
    MerchantPageText:SetPoint("BOTTOM", MerchantFrame, "BOTTOM", 150, 110)
    MerchantNextPageButton:ClearAllPoints()
    MerchantNextPageButton:SetPoint("CENTER", MerchantFrame, "BOTTOM", 280, 115)

    -- Buyback tab background replacement
    BuybackFrameTopLeft:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\buyback-topleft")
    BuybackFrameBotLeft:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\buyback-bottomleft")

    local bbTM = MerchantFrame:CreateTexture("BuybackFrameTopMid", "ARTWORK")
    bbTM:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\buyback-topmid")
    bbTM:SetWidth(256); bbTM:SetHeight(256)
    bbTM:SetPoint("TOPLEFT", BuybackFrameTopLeft, "TOPRIGHT", 0, 0)

    local bbBM = MerchantFrame:CreateTexture("BuybackFrameBotMid", "ARTWORK")
    bbBM:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\buyback-bottommid")
    bbBM:SetWidth(256); bbBM:SetHeight(128)
    bbBM:SetPoint("TOPLEFT", BuybackFrameBotLeft, "TOPRIGHT", 0, 0)

    BuybackFrameTopRight:ClearAllPoints()
    BuybackFrameTopRight:SetPoint("TOPLEFT", BuybackFrameTopMid, "TOPRIGHT", 0, 0)
    BuybackFrameTopRight:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\buyback-topright")
    BuybackFrameTopRight:SetWidth(256)

    BuybackFrameBotRight:ClearAllPoints()
    BuybackFrameBotRight:SetPoint("BOTTOMLEFT", BuybackFrameBotMid, "BOTTOMRIGHT", 0, 0)
    BuybackFrameBotRight:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\buyback-bottomright")
    BuybackFrameBotRight:SetWidth(256)

    local eb = CreateFrame("EditBox", "MerchantFrameSearchBox", MerchantFrame, "InputBoxTemplate")
    eb:SetWidth(200); eb:SetHeight(24)
    eb:SetPoint("TOPRIGHT", MerchantFrame, "TOPRIGHT", -50, -42)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetTextInsets(5, 0, 0, 0)
    eb:SetMaxLetters(30)
    eb:SetScript("OnTextChanged", ExtVendor_UpdateDisplay)
    eb:SetScript("OnEscapePressed", function() this:ClearFocus() end)

    local ph = CreateFrame("Frame", nil, eb)
    ph:SetAllPoints()
    ph:EnableMouse(true)
    ph:SetScript("OnMouseDown", function() eb:SetFocus() end)

    local phIcon = ph:CreateTexture(nil, "ARTWORK")
    phIcon:SetTexture("Interface\\AddOns\\ExtVendor\\textures\\Search")
    phIcon:SetWidth(10); phIcon:SetHeight(10)
    phIcon:SetPoint("LEFT", ph, "LEFT", 6, 0)
    phIcon:SetVertexColor(0.5, 0.5, 0.5)

    local phText = ph:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
    phText:SetPoint("LEFT", phIcon, "RIGHT", 4, 0)
    phText:SetText("Search")
    phText:SetTextColor(0.5, 0.5, 0.5)

    local ebFocused = false

    local function EV_UpdatePlaceholder()
        if ebFocused or (eb:GetText() and string.len(eb:GetText()) > 0) then
            ph:Hide()
        else
            ph:Show()
        end
    end

    eb:SetScript("OnEditFocusGained", function() ebFocused = true;  ph:Hide() end)
    eb:SetScript("OnEditFocusLost",   function() ebFocused = false; EV_UpdatePlaceholder() end)
    eb:SetScript("OnTextChanged", function()
        EV_UpdatePlaceholder()
        ExtVendor_UpdateDisplay()
    end)

    -- Filter button
    local fb = CreateFrame("Button", "MerchantFrameFilterButton", MerchantFrame, "UIPanelButtonTemplate")
    fb:SetText(FILTER)
    fb:SetPoint("RIGHT", MerchantFrameSearchBox, "LEFT", -6, 0)
    fb:SetWidth(70); fb:SetHeight(22)
    fb:SetScript("OnClick", function() ExtVendor_DisplayFilterDropDown(this) end)

    -- Dropdown anchor
    CreateFrame("Frame", "MerchantFrameFilterDropDown", UIParent, "UIDropDownMenuTemplate")
end

function ExtVendor_UpdateButtonPositions(isBuyBack)
    local vertSpacing, horizSpacing

    if isBuyBack then
        vertSpacing  = -30
        horizSpacing = 50
    else
        vertSpacing  = -16
        horizSpacing = 12
    end

    for i = 1, MERCHANT_ITEMS_PER_PAGE do
        local btn = getglobal("MerchantItem"..i)
        if not btn then break end

        if isBuyBack then
            if i > BUYBACK_ITEMS_PER_PAGE then
                btn:Hide()
            else
                if i == 1 then
                    btn:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 64, -120)
                elseif mod(i, 3) == 1 then
                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", getglobal("MerchantItem"..(i-3)), "BOTTOMLEFT", 0, vertSpacing)
                else
                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", getglobal("MerchantItem"..(i-1)), "TOPRIGHT", horizSpacing, 0)
                end
            end
        else
            btn:Show()
            btn:ClearAllPoints()
            -- Every EXTVENDOR_ITEMS_PER_SUBPAGE items starts a new sub-page (new column pair)
            if mod(i - 1, EXTVENDOR_ITEMS_PER_SUBPAGE) == 0 then
                -- First item of a sub-page: anchor relative to frame or previous sub-page
                if i == 1 then
                    btn:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 24, -80)
                else
                    -- New column pair: go to the right of the last item of previous sub-page
                    btn:SetPoint("TOPLEFT", getglobal("MerchantItem"..(i - (EXTVENDOR_ITEMS_PER_SUBPAGE - 1))), "TOPRIGHT", horizSpacing, 0)
                end
            elseif mod(i, 2) == 1 then
                -- Odd items (except first of sub-page): go below the item 2 rows up
                btn:SetPoint("TOPLEFT", getglobal("MerchantItem"..(i-2)), "BOTTOMLEFT", 0, vertSpacing)
            else
                -- Even items: go to the right of the previous item
                btn:SetPoint("TOPLEFT", getglobal("MerchantItem"..(i-1)), "TOPRIGHT", horizSpacing, 0)
            end
        end
    end
end

function ExtVendor_UpdateMerchantInfo()
    EXTVENDOR_HOOKS["MerchantFrame_UpdateMerchantInfo"]()
    ExtVendor_UpdateButtonPositions()

    MerchantNameText:SetText(UnitName("NPC"))
    SetPortraitTexture(MerchantFramePortrait, "NPC")

    if not EXTVENDOR_DATA then EXTVENDOR_DATA = {} end
    if not EXTVENDOR_DATA['config'] then EXTVENDOR_DATA['config'] = {} end
    local cfg = EXTVENDOR_DATA['config']

    local totalItems = GetMerchantNumItems()
    local visibleItems = 0
    local indexes = {}
    local search = EV_Trim(MerchantFrameSearchBox:GetText())

    -- Build filtered index list
    if cfg['hide_filtered'] then
        for i = 1, totalItems do
            local name, _, _, _, _, isUsable = GetMerchantItemInfo(i)
            if name then
                local link = GetMerchantItemLink(i)
                local quality = 1
                if link then
                    local _,_,q = EV_GetItemInfo(link)
                    quality = q or 1
                end
                local itemType, itemSubType, itemEquipLoc, isRecipe = EV_GetMerchantItemType(i)
                local savedFilter = cfg['armor_class_filter']
                if cfg['armor_class_never_hide'] then cfg['armor_class_filter'] = false end
                local filtered = EV_IsFiltered(name, quality, isUsable, itemType, itemSubType, itemEquipLoc, isRecipe, search, cfg, i)
                cfg['armor_class_filter'] = savedFilter
                if not filtered then
                    table.insert(indexes, i)
                    visibleItems = visibleItems + 1
                end
            end
        end
    else
        visibleItems = totalItems
        for i = 1, totalItems do table.insert(indexes, i) end
    end

    -- Clamp page
    local maxPages = math.max(1, ceil(visibleItems / MERCHANT_ITEMS_PER_PAGE))
    if MerchantFrame.page > maxPages then MerchantFrame.page = maxPages end

    MerchantPageText:SetText(format(TEXT(PAGE_NUMBER), MerchantFrame.page))

    -- Paging buttons
    if visibleItems > MERCHANT_ITEMS_PER_PAGE then
        MerchantPrevPageButton:Show(); MerchantNextPageButton:Show(); MerchantPageText:Show()
        if MerchantFrame.page <= 1 then MerchantPrevPageButton:Disable()
        else MerchantPrevPageButton:Enable() end
        if MerchantFrame.page >= maxPages then MerchantNextPageButton:Disable()
        else MerchantNextPageButton:Enable() end
    else
        MerchantPrevPageButton:Hide(); MerchantNextPageButton:Hide(); MerchantPageText:Hide()
    end

    -- Populate slots
    for i = 1, MERCHANT_ITEMS_PER_PAGE do
        local slot       = (MerchantFrame.page - 1) * MERCHANT_ITEMS_PER_PAGE + i
        local itemButton = getglobal("MerchantItem"..i.."ItemButton")
        local merchantBtn= getglobal("MerchantItem"..i)
        local moneyFrame = getglobal("MerchantItem"..i.."MoneyFrame")
        if not merchantBtn then break end

        if slot <= visibleItems then
            local idx = indexes[slot]
            local name, texture, price, quantity, numAvailable, isUsable = GetMerchantItemInfo(idx)
            getglobal("MerchantItem"..i.."Name"):SetText(name)
            SetItemButtonCount(itemButton, quantity)
            SetItemButtonStock(itemButton, numAvailable)
            SetItemButtonTexture(itemButton, texture)
            moneyFrame:Show()
            MoneyFrame_Update("MerchantItem"..i.."MoneyFrame", price)
            itemButton:SetID(idx)
            itemButton:Show()
            merchantBtn:Show()

            -- Quality colour
            local link = GetMerchantItemLink(idx)
            local quality = 1
            if link then
                local _,_,q = EV_GetItemInfo(link)
                quality = q or 1
            end
            local itemType, itemSubType, itemEquipLoc, isRecipe = EV_GetMerchantItemType(idx)
            local nameText = getglobal("MerchantItem"..i.."Name")
            local fontThreshold = cfg['rarity_font_quality'] or 2
            if cfg['rarity_font'] and (quality >= fontThreshold or (fontThreshold == 1 and quality == 0)) then
                local r, g, b = GetItemQualityColor(quality)
                nameText:SetTextColor(r, g, b)
            else
                nameText:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
            end

            local filtered = EV_IsFiltered(name, quality, isUsable, itemType, itemSubType, itemEquipLoc, isRecipe, search, cfg, idx)
            ExtVendor_SearchDimItem(merchantBtn, filtered)

            -- Vertex colours
            local colorMult = (numAvailable == 0) and 0.5 or 1.0
            local sr, sg, sb, dr, dg, db
            if not isUsable then
                sr,sg,sb = 1.0,0,0;   dr,dg,db = 1.0,0,0
            else
                sr,sg,sb = 1.0,1.0,1.0; dr,dg,db = 0.5,0.5,0.5
            end
            SetItemButtonNameFrameVertexColor(merchantBtn,   dr*colorMult, dg*colorMult, db*colorMult)
            SetItemButtonSlotVertexColor(merchantBtn,        sr*colorMult, sg*colorMult, sb*colorMult)
            SetItemButtonTextureVertexColor(itemButton,      sr*colorMult, sg*colorMult, sb*colorMult)
            SetItemButtonNormalTextureVertexColor(itemButton, sr*colorMult, sg*colorMult, sb*colorMult)
        else
            if itemButton then itemButton:Hide() end
            merchantBtn:Show()
            ExtVendor_SearchDimItem(merchantBtn, false)
            SetItemButtonNameFrameVertexColor(merchantBtn, 0.5, 0.5, 0.5)
            SetItemButtonSlotVertexColor(merchantBtn,      0.4, 0.4, 0.4)
            getglobal("MerchantItem"..i.."Name"):SetText("")
            if moneyFrame then moneyFrame:Hide() end
        end
    end

    -- Show items 11-20
    for i = 11, MERCHANT_ITEMS_PER_PAGE do
        local btn = getglobal("MerchantItem"..i)
        if btn then btn:Show() end
    end

    -- Show merchant borders; hide buyback tab art
    MerchantFrameBottomLeftBorder:Show()
    MerchantFrameBottomRightBorder:Show()
    BuybackFrameTopLeft:Hide(); BuybackFrameTopRight:Hide()
    BuybackFrameBotLeft:Hide(); BuybackFrameBotRight:Hide()
    if BuybackFrameTopMid then BuybackFrameTopMid:Hide() end
    if BuybackFrameBotMid then BuybackFrameBotMid:Hide() end

    -- Color buyback slot name by rarity
    local bbNameText = MerchantBuyBackItemName
    if bbNameText then
        local quality = nil
        local bbIndex = GetNumBuybackItems()
        if bbIndex and bbIndex > 0 then
            local colorToQuality = {
                ["157157157"] = 0, ["255255255"] = 1, ["030255000"] = 2,
                ["000112221"] = 3, ["163053238"] = 4, ["255128000"] = 5,
                ["230204128"] = 6,
            }
            EV_ScanTooltip:SetOwner(UIParent, "ANCHOR_NONE")
            EV_ScanTooltip:ClearLines()
            EV_ScanTooltip:SetBuybackItem(bbIndex)
            local line = getglobal("EVScanTooltipTextLeft1")
            if line then
                local r, g, b = line:GetTextColor()
                if r and g and b then
                    local key = string.format("%03d%03d%03d",
                        math.floor(r * 255 + 0.5),
                        math.floor(g * 255 + 0.5),
                        math.floor(b * 255 + 0.5))
                    quality = colorToQuality[key]
                end
            end
            EV_ScanTooltip:Hide()
        end
        if cfg['rarity_font'] and quality and (quality >= (cfg['rarity_font_quality'] or 2) or ((cfg['rarity_font_quality'] or 2) == 1 and quality == 0)) then
            local r, g, b = GetItemQualityColor(quality)
            bbNameText:SetTextColor(r, g, b)
        else
            bbNameText:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
        end
    end
end

------------------------------------------------------------------------
-- Shared filter check
------------------------------------------------------------------------
function EV_IsFiltered(name, quality, isUsable, itemType, itemSubType, itemEquipLoc, isRecipe, search, cfg, merchantIndex)
    if string.len(search) > 0 then
        if not string.find(string.lower(name), string.lower(search), 1, true) then
            return true
        end
    end
    if cfg['usable_items'] and quality ~= 7 then
        local effectivelyUsable = isUsable
        if isUsable and merchantIndex then
            if EV_IsMerchantItemAlreadyKnown(merchantIndex) then
                effectivelyUsable = false
            end
        end
        if not effectivelyUsable then return true end
    end
    if EXTVENDOR_SELECTED_QUALITY > 0 then
        if quality < EXTVENDOR_SELECTED_QUALITY or
           (EXTVENDOR_SPECIFIC_QUALITY and quality ~= EXTVENDOR_SELECTED_QUALITY) then
            return true
        end
    end
    if cfg['armor_class_filter'] then
        if itemType == L["ARMOR"] and itemEquipLoc ~= "INVTYPE_CLOAK" then
            if itemSubType == L["ARMOR_CLOTH"] or itemSubType == L["ARMOR_LEATHER"] or
               itemSubType == L["ARMOR_MAIL"]  or itemSubType == L["ARMOR_PLATE"] then
                if not (isRecipe and not cfg['armor_class_recipes']) then
                    local allowed =
                        (cfg['armor_class_cloth']   and itemSubType == L["ARMOR_CLOTH"])   or
                        (cfg['armor_class_leather'] and itemSubType == L["ARMOR_LEATHER"]) or
                        (cfg['armor_class_mail']    and itemSubType == L["ARMOR_MAIL"])    or
                        (cfg['armor_class_plate']   and itemSubType == L["ARMOR_PLATE"])
                    if not allowed then return true end
                end
            end
        end
    end
    return false
end

------------------------------------------------------------------------
-- Hooked MerchantFrame_UpdateBuybackInfo
------------------------------------------------------------------------
function ExtVendor_UpdateBuybackInfo()
    EXTVENDOR_HOOKS["MerchantFrame_UpdateBuybackInfo"]()
    ExtVendor_UpdateButtonPositions(true)
    if BuybackFrameTopMid then BuybackFrameTopMid:Show() end
    if BuybackFrameBotMid then BuybackFrameBotMid:Show() end
    local cfg = EXTVENDOR_DATA and EXTVENDOR_DATA['config']
    local colorToQuality = {
        ["157157157"] = 0,
        ["255255255"] = 1,
        ["030255000"] = 2,
        ["000112221"] = 3,
        ["163053238"] = 4,
        ["255128000"] = 5,
        ["230204128"] = 6,
    }
    for i = 1, BUYBACK_ITEMS_PER_PAGE do
        local btn = getglobal("MerchantItem"..i)
        if btn then ExtVendor_SearchDimItem(btn, false) end
        local nameText = getglobal("MerchantItem"..i.."Name")
        if nameText then
            local name = GetBuybackItemInfo(i)
            local quality = nil
            if name then
                EV_ScanTooltip:SetOwner(UIParent, "ANCHOR_NONE")
                EV_ScanTooltip:ClearLines()
                EV_ScanTooltip:SetBuybackItem(i)
                local line = getglobal("EVScanTooltipTextLeft1")
                if line then
                    local r, g, b = line:GetTextColor()
                    if r and g and b then
                        local key = string.format("%03d%03d%03d",
                            math.floor(r * 255 + 0.5),
                            math.floor(g * 255 + 0.5),
                            math.floor(b * 255 + 0.5))
                        quality = colorToQuality[key]
                    end
                end
                EV_ScanTooltip:Hide()
            end
            if cfg and cfg['rarity_font'] and quality and (quality >= (cfg['rarity_font_quality'] or 2) or ((cfg['rarity_font_quality'] or 2) == 1 and quality == 0)) then
                local r, g, b = GetItemQualityColor(quality)
                nameText:SetTextColor(r, g, b)
            else
                nameText:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
            end
        end
    end
end

------------------------------------------------------------------------
-- Refresh display
------------------------------------------------------------------------
function ExtVendor_UpdateDisplay()
    if MerchantFrame.selectedTab == 1 then
        ExtVendor_UpdateMerchantInfo()
    elseif MerchantFrame.selectedTab == 2 then
        ExtVendor_UpdateBuybackInfo()
    end
    CloseDropDownMenus()
end

------------------------------------------------------------------------
-- Dim/undim a slot
------------------------------------------------------------------------
function ExtVendor_SearchDimItem(itemFrame, isDimmed)
    if not itemFrame then return end
    itemFrame:SetAlpha(isDimmed and 0.25 or 1.0)
    local btn = getglobal(itemFrame:GetName().."ItemButton")
    if btn then
        if isDimmed then btn:Disable() else btn:Enable() end
    end
end

------------------------------------------------------------------------
-- Filter dropdown (UIDropDownMenu API; EasyMenu absent in vanilla)
------------------------------------------------------------------------
local function EV_FilterDropDown_Init(level)
    if not EXTVENDOR_DATA or not EXTVENDOR_DATA['config'] then return end
    local cfg = EXTVENDOR_DATA['config']
    local info

    if level == 1 then
        info = {}
        info.text = L["HIDE_UNUSABLE"]; info.checked = cfg['usable_items']
        info.func = function() ExtVendor_ToggleSetting("usable_items"); ExtVendor_UpdateDisplay() end
        UIDropDownMenu_AddButton(info, level)

        info = {}
        info.text = L["HIDE_FILTERED"]; info.checked = cfg['hide_filtered']
        info.func = function() ExtVendor_ToggleSetting("hide_filtered"); ExtVendor_UpdateDisplay() end
        UIDropDownMenu_AddButton(info, level)

        info = {}
        info.text = L["RARITY_FONT"]; info.checked = cfg['rarity_font']
        info.func = function() ExtVendor_ToggleSetting("rarity_font"); ExtVendor_UpdateDisplay() end
        UIDropDownMenu_AddButton(info, level)

        info = {}
        info.text = L["ARMOR_CLASS"]; info.hasArrow = true; info.notCheckable = true; info.value = "armor_class"
        UIDropDownMenu_AddButton(info, level)

        info = {}
        info.text = L["QUALITY_FILTER_MINIMUM"]; info.hasArrow = true; info.notCheckable = true; info.value = "quality_min"
        UIDropDownMenu_AddButton(info, level)

        info = {}
        info.text = L["QUALITY_FILTER_SPECIFIC"]; info.hasArrow = true; info.notCheckable = true; info.value = "quality_specific"
        UIDropDownMenu_AddButton(info, level)

        info = {}
        info.text = L["QUALITY_FONT"]; info.hasArrow = true; info.notCheckable = true; info.value = "quality_font"
        UIDropDownMenu_AddButton(info, level)

    elseif level == 2 then
        local val = UIDROPDOWNMENU_MENU_VALUE
        if val == "armor_class" then
            info = {}
            info.text = L["ARMOR_CLOTH"];   info.checked = cfg['armor_class_cloth']
            info.func = function()
                ExtVendor_ToggleSetting("armor_class_cloth")
                cfg['armor_class_filter'] = cfg['armor_class_cloth'] or cfg['armor_class_leather'] or cfg['armor_class_mail'] or cfg['armor_class_plate']
                ExtVendor_UpdateDisplay()
            end
            UIDropDownMenu_AddButton(info, level)

            info = {}
            info.text = L["ARMOR_LEATHER"]; info.checked = cfg['armor_class_leather']
            info.func = function()
                ExtVendor_ToggleSetting("armor_class_leather")
                cfg['armor_class_filter'] = cfg['armor_class_cloth'] or cfg['armor_class_leather'] or cfg['armor_class_mail'] or cfg['armor_class_plate']
                ExtVendor_UpdateDisplay()
            end
            UIDropDownMenu_AddButton(info, level)

            info = {}
            info.text = L["ARMOR_MAIL"];    info.checked = cfg['armor_class_mail']
            info.func = function()
                ExtVendor_ToggleSetting("armor_class_mail")
                cfg['armor_class_filter'] = cfg['armor_class_cloth'] or cfg['armor_class_leather'] or cfg['armor_class_mail'] or cfg['armor_class_plate']
                ExtVendor_UpdateDisplay()
            end
            UIDropDownMenu_AddButton(info, level)

            info = {}
            info.text = L["ARMOR_PLATE"];   info.checked = cfg['armor_class_plate']
            info.func = function()
                ExtVendor_ToggleSetting("armor_class_plate")
                cfg['armor_class_filter'] = cfg['armor_class_cloth'] or cfg['armor_class_leather'] or cfg['armor_class_mail'] or cfg['armor_class_plate']
                ExtVendor_UpdateDisplay()
            end
            UIDropDownMenu_AddButton(info, level)

            info = {}
            info.text = L["ARMOR_RECIPES"]; info.checked = cfg['armor_class_recipes']
            info.func = function() ExtVendor_ToggleSetting("armor_class_recipes"); ExtVendor_UpdateDisplay() end
            UIDropDownMenu_AddButton(info, level)

            info = {}
            info.text = L["NEVER_HIDE"];    info.checked = cfg['armor_class_never_hide']
            info.func = function() ExtVendor_ToggleSetting("armor_class_never_hide"); ExtVendor_UpdateDisplay() end
            UIDropDownMenu_AddButton(info, level)

        elseif val == "quality_min" then
            info = {}; info.text = ALL; info.checked = (EXTVENDOR_SELECTED_QUALITY == 0)
            info.func = function() ExtVendor_SetMinimumQuality(0) end
            UIDropDownMenu_AddButton(info, level)
            for qi = 2, 4 do
                info = {}
                info.text = EV_QualityHex(qi)..getglobal("ITEM_QUALITY"..qi.."_DESC")
                info.checked = (not EXTVENDOR_SPECIFIC_QUALITY and EXTVENDOR_SELECTED_QUALITY == qi)
                local q = qi; info.func = function() ExtVendor_SetMinimumQuality(q) end
                UIDropDownMenu_AddButton(info, level)
            end

        elseif val == "quality_specific" then
            info = {}; info.text = ALL; info.checked = (EXTVENDOR_SELECTED_QUALITY == 0)
            info.func = function() ExtVendor_SetMinimumQuality(0) end
            UIDropDownMenu_AddButton(info, level)
            for qi = 1, 4 do
                info = {}
                info.text = EV_QualityHex(qi)..getglobal("ITEM_QUALITY"..qi.."_DESC")
                info.checked = (EXTVENDOR_SPECIFIC_QUALITY and EXTVENDOR_SELECTED_QUALITY == qi)
                local q = qi; info.func = function() ExtVendor_SetSpecificQuality(q) end
                UIDropDownMenu_AddButton(info, level)
            end

        elseif val == "quality_font" then
            for qi = 1, 4 do
                info = {}
                info.text = EV_QualityHex(qi)..getglobal("ITEM_QUALITY"..qi.."_DESC")
                info.checked = (cfg['rarity_font'] and cfg['rarity_font_quality'] == qi)
                local q = qi; info.func = function()
                    cfg['rarity_font_quality'] = q
                    cfg['rarity_font'] = true
                    ExtVendor_UpdateDisplay()
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end
    end
end

function ExtVendor_DisplayFilterDropDown(self)
    if not EXTVENDOR_DATA then EXTVENDOR_DATA = {} end
    if not EXTVENDOR_DATA['config'] then EXTVENDOR_DATA['config'] = {} end
    UIDropDownMenu_Initialize(MerchantFrameFilterDropDown, EV_FilterDropDown_Init, "MENU")
    ToggleDropDownMenu(1, nil, MerchantFrameFilterDropDown, self:GetName(), 0, 0)
end

------------------------------------------------------------------------
-- Config helpers
------------------------------------------------------------------------
function ExtVendor_ToggleSetting(name)
    if not EXTVENDOR_DATA or not EXTVENDOR_DATA['config'] then return end
    EXTVENDOR_DATA['config'][name] = not EXTVENDOR_DATA['config'][name]
end

function ExtVendor_SetMinimumQuality(quality)
    EXTVENDOR_SELECTED_QUALITY = math.max(0, math.min(7, quality))
    EXTVENDOR_SPECIFIC_QUALITY = false
    if EXTVENDOR_DATA and EXTVENDOR_DATA['config'] then
        EXTVENDOR_DATA['config']['selected_quality'] = EXTVENDOR_SELECTED_QUALITY
        EXTVENDOR_DATA['config']['specific_quality'] = false
    end
    ExtVendor_UpdateDisplay()
end

function ExtVendor_SetSpecificQuality(quality)
    EXTVENDOR_SELECTED_QUALITY = math.max(0, math.min(7, quality))
    EXTVENDOR_SPECIFIC_QUALITY = true
    if EXTVENDOR_DATA and EXTVENDOR_DATA['config'] then
        EXTVENDOR_DATA['config']['selected_quality'] = EXTVENDOR_SELECTED_QUALITY
        EXTVENDOR_DATA['config']['specific_quality'] = true
    end
    ExtVendor_UpdateDisplay()
end
