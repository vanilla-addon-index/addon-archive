local G = Goblinomics
local U = { tab = "finance" }
G.UI = U

local function label(parent, text, x, y, width, style)
    local font = parent:CreateFontString(nil, "ARTWORK", style or "GameFontHighlight")
    font:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    font:SetWidth(width)
    font:SetJustifyH("LEFT")
    font:SetText(text)
    return font
end

local function button(parent, text, x, y, width, callback)
    U.buttonCount = (U.buttonCount or 0) + 1
    local frame = CreateFrame("Button", "GoblinomicsButton" .. U.buttonCount, parent, "UIPanelButtonTemplate2")
    frame:SetWidth(width)
    frame:SetHeight(24)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    frame:SetText(text)
    frame:SetScript("OnClick", callback)
    G.Theme:Register(frame,"button")
    return frame
end

function U:Create()
    if self.frame then return true end
    if type(CreateFrame) ~= "function" or not UIParent then return false end
    local f = CreateFrame("Frame", "GoblinomicsFinanceFrame", UIParent)
    self.frame = f
    f:SetWidth(560)
    f:SetHeight(474)
    -- This separate tools window must sit above the AH workspace's child
    -- frames, rather than interleaving their levels in the same DIALOG strata.
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    if f.SetBackdrop then
        f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",
            tile=true, tileSize=32, edgeSize=32, insets={left=8,right=8,top=8,bottom=8}})
    end
    f:SetScript("OnDragStart", function() f:StartMoving() end)
    f:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local point, relativeTo, relativePoint, x, y = f:GetPoint(1)
        if relativeTo == nil or relativeTo == UIParent then G.Storage:SavePosition(point, relativePoint, x, y) end
    end)
    f:SetScript("OnShow", function() U:Refresh() end)
    f:SetScript("OnHide", function()
        f:StopMovingOrSizing()
        if U.reportBox then U.reportBox:ClearFocus() end
    end)
    G.Theme:Register(f,"window")
    if not G.Branding:Wordmark(f,24,-12,252) then
        label(f,G:Text("TITLE"),24,-22,330,"GameFontNormalLarge")
        label(f,G:Text("TAGLINE"),24,-46,330,"GameFontHighlightSmall")
    end
    button(f,G:Text("TAB_MARKET"),370,-20,140,function() G.MarketUI:Show("market") end)
    local close = CreateFrame("Button", "GoblinomicsCloseButton", f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -7, -7)
    close:SetScript("OnClick", function() U:Hide() end)
    self.tabs = {}
    self.tabs.finance = button(f, G:Text("FINANCE"), 24, -118, 156, function() U:Show("finance") end)
    self.tabs.settings = button(f, G:Text("SETTINGS"), 194, -118, 156, function() U:Show("settings") end)
    self.tabs.diagnostics = button(f, G:Text("DIAGNOSTICS"), 364, -118, 170, function() U:Show("diagnostics") end)
    self.panels = {}
    for _, name in ipairs({"finance", "settings", "diagnostics"}) do
        local panel = CreateFrame("Frame", nil, f)
        panel:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -157)
        panel:SetWidth(510)
        panel:SetHeight(250)
        self.panels[name] = panel
    end
    local finance = self.panels.finance
    self.identityText = label(finance, "", 0, 0, 510)
    label(finance, G:Text("BALANCE"), 0, -42, 510, "GameFontNormal")
    self.balanceText = label(finance, "", 0, -69, 510, "GameFontNormalLarge")
    label(finance, G:Text("OVERVIEW_NOTE"), 0, -117, 510)
    label(finance, G:Text("SHELL_NOTICE"), 0, -155, 510, "GameFontHighlightSmall")
    button(finance, G:Text("OPEN_LEDGER"), 0, -215, 180, function() G.FinanceUI:ShowStandalone() end)
    local settings = self.panels.settings
    self.minimapCheck = CreateFrame("CheckButton", "GoblinomicsMinimapCheck", settings, "UICheckButtonTemplate")
    self.minimapCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", -3, 4)
    label(settings, G:Text("MINIMAP_SETTING"), 32, -3, 465)
    self.minimapCheck:SetScript("OnClick", function() G.Storage:SetSetting("minimap", U.minimapCheck:GetChecked() and true or false) end)
    self.diagnosticCheck = CreateFrame("CheckButton", "GoblinomicsDiagnosticsCheck", settings, "UICheckButtonTemplate")
    self.diagnosticCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", -3, -32)
    label(settings, G:Text("DIAG_SETTING"), 32, -39, 465)
    self.diagnosticCheck:SetScript("OnClick", function() G.Storage:SetSetting("diagnostics", U.diagnosticCheck:GetChecked() and true or false) end)
    label(settings, G:Text("DIAG_NOTE"), 0, -79, 510, "GameFontHighlightSmall")
    self.scaleText = label(settings, "", 0, -132, 240)
    button(settings, G:Text("SMALLER"), 252, -125, 110, function() U:ChangeScale(-0.05) end)
    button(settings, G:Text("LARGER"), 375, -125, 110, function() U:ChangeScale(0.05) end)
    button(settings, G:Text("RESET_POSITION"), 0, -176, 180, function() U:Center() end)
    self.bagTooltipButton=button(settings,G:Text("TIP_BAG_TOGGLE"),242,-176,245,function() G.Storage:SetSetting("bagPriceTooltips",not G.Storage:GetSetting("bagPriceTooltips")); U:Refresh() end)
    self.appearanceButton=button(settings,"",0,-213,220,function() G.Theme:Cycle(); U:Refresh() end)
    self.tooltipButton=button(settings,G:Text("TIP_TOGGLE"),242,-213,245,function() G.Storage:SetSetting("tooltipPrices",not G.Storage:GetSetting("tooltipPrices")); U:Refresh() end)
    local diagnostics = self.panels.diagnostics
    label(diagnostics, G:Text("COPY_NOTE"), 0, 0, 510, "GameFontHighlightSmall")
    self.scroll = CreateFrame("ScrollFrame", "GoblinomicsDiagnosticsScroll", diagnostics, "UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT", diagnostics, "TOPLEFT", 0, -26)
    self.scroll:SetWidth(480)
    self.scroll:SetHeight(176)
    local edit = CreateFrame("EditBox", "GoblinomicsDiagnosticsText", self.scroll)
    self.reportBox = edit
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(GameFontHighlightSmall)
    edit:SetWidth(470)
    edit:SetHeight(700)
    edit:SetMaxLetters(40000)
    edit:SetScript("OnEscapePressed", function() U:Hide() end)
    self.scroll:SetScrollChild(edit)
    button(diagnostics, G:Text("REFRESH"), 0, -217, 150, function() U:Refresh() end)
    button(diagnostics, G:Text("CLEAR_LOG"), 166, -217, 150, function() G.Diagnostics:Clear(); U:Refresh() end)
    self.footer = label(f, "", 24, -422, 510, "GameFontHighlightSmall")
    if type(UISpecialFrames) == "table" then
        local exists = false
        for _, name in ipairs(UISpecialFrames) do if name == "GoblinomicsFinanceFrame" then exists = true end end
        if not exists then table.insert(UISpecialFrames, "GoblinomicsFinanceFrame") end
    end
    self.frameReady = true
    self:RestorePosition()
    self:ApplySettings()
    f:Hide()
    return true
end

function U:RestorePosition()
    if not self.frame then return end
    self.frame:ClearAllPoints()
    local pos = G.Storage:Position()
    if pos then
        self.frame:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
    else
        self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

function U:Center()
    if not self.frame then return end
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    G.Storage:SavePosition("CENTER", "CENTER", 0, 0)
end

function U:ChangeScale(amount)
    local scale = G.Storage:GetSetting("scale") or 1
    scale = math.floor(math.min(1.5, math.max(0.75, scale + amount)) * 100 + 0.5) / 100
    G.Storage:SetSetting("scale", scale)
end

function U:ApplySettings()
    G.Theme:Apply()
    if G.MarketUI then G.MarketUI:ApplyScale() end
    if self.frame then
        self.frame:SetScale(G.Storage:GetSetting("scale") or 1)
        self:Refresh()
    end
    self:Minimap()
end

function U:Minimap()
    if not Minimap then return end
    if not self.minimap then
        local b = CreateFrame("Button", "GoblinomicsMinimapButton", Minimap)
        self.minimap = b
        b:SetWidth(30)
        b:SetHeight(30)
        b:SetPoint("CENTER", Minimap, "CENTER", -54, -54)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetNormalTexture("Interface\\Icons\\INV_Misc_Coin_02")
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
        b:SetScript("OnClick", function(first, second)
            local clicked = second or G.globals.arg1
            if clicked == "RightButton" then U:Show("settings") else U:Toggle() end
        end)
        b:SetScript("OnEnter", function()
            if GameTooltip then
                GameTooltip:SetOwner(b, "ANCHOR_LEFT")
                GameTooltip:AddLine(G:Text("TITLE"))
                GameTooltip:AddLine(G:Text("OPEN"), 1, 1, 1)
                GameTooltip:AddLine(G:Text("OPEN_SETTINGS"), 1, 1, 1)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    if G.Storage:GetSetting("minimap") then self.minimap:Show() else self.minimap:Hide() end
end

function U:Refresh()
    if not self.frameReady then return end
    for name, panel in pairs(self.panels) do
        if name == self.tab then panel:Show(); self.tabs[name]:Disable() else panel:Hide(); self.tabs[name]:Enable() end
    end
    G.Theme:RefreshButtons()
    local identity = G.Storage.identity
    if identity then
        self.identityText:SetText(identity.name .. " - " .. identity.realm .. " / " .. identity.faction)
    else
        self.identityText:SetText(G:Text("IDENTITY_PENDING"))
    end
    local copper = G.Compat:Money()
    if copper ~= nil then
        local gold = math.floor(copper / 10000)
        local silver = math.floor(math.mod(copper, 10000) / 100)
        local remainder = math.mod(copper, 100)
        self.balanceText:SetText("|cffffd700" .. gold .. "g|r  |cffc7c7cf" .. silver .. "s|r  |cffcd7f32" .. remainder .. "c|r")
    else
        self.balanceText:SetText(G:Text("NO_MONEY"))
    end
    self.minimapCheck:SetChecked(G.Storage:GetSetting("minimap"))
    self.diagnosticCheck:SetChecked(G.Diagnostics.enabled)
    self.scaleText:SetText(G:Text("SCALE") .. ": " .. string.format("%.2f", G.Storage:GetSetting("scale") or 1))
    self.appearanceButton:SetText(G.Theme:Label().." >")
    self.bagTooltipButton:SetText(G:Text("TIP_BAG_TOGGLE")..": "..G:Text(G.Storage:GetSetting("bagPriceTooltips") and "on" or "off"))
    self.tooltipButton:SetText(G:Text("TIP_TOGGLE")..": "..G:Text(G.Storage:GetSetting("tooltipPrices") and "on" or "off"))
    self.footer:SetText(G:Text(G.Storage.readOnly and "NOT_SAVING" or "SAVE_NOTE"))
    if self.tab == "diagnostics" then
        local report = G.Diagnostics:Report()
        local height = 24
        for line in string.gfind(report .. "\n", "(.-)\n") do
            height = height + math.max(1, math.ceil(string.len(line) / 60)) * 14
        end
        self.reportBox:SetHeight(math.max(176, height))
        self.reportBox:SetText(report)
        if self.scroll.UpdateScrollChildRect then self.scroll:UpdateScrollChildRect() end
    end
end

function U:Show(tab)
    if not G.BetaAccess:Require() then return end
    if not G.initialized then G:Print(G:Text("NOT_READY")); return end
    if tab and tab ~= "finance" and tab ~= "settings" and tab ~= "diagnostics" then return end
    self.tab = tab or "finance"
    if self.unavailable then G:Print(G:Text("UI_UNAVAILABLE")); return end
    if not self.frameReady then
        local ok, result = pcall(self.Create, self)
        if not ok or not result then
            self.unavailable = true
            if self.frame then self.frame:Hide() end
            G:ReportError("window", result)
            G:Print(G:Text("UI_UNAVAILABLE"))
            return
        end
    end
    self:Refresh()
    G.Theme:Apply()
    self.frame:Show()
end

function U:Hide()
    if self.frame then self.frame:Hide() end
end

function U:Toggle()
    if G.MarketUI then
        if G.MarketUI.frame and G.MarketUI.frame:IsShown() then G.MarketUI.frame:Hide() else G.MarketUI:Show("market") end
        return
    end
    if self.frame and self.frame:IsShown() then self:Hide() else self:Show("finance") end
end
