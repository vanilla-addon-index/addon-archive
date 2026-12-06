local G = Goblinomics
G.identityAttempts = 0

function G:RefreshIdentity()
    if not self.initialized then return end
    local identity = self.Compat:Identity()
    if identity then
        local old = self.Storage.identity
        if not old or old.key ~= identity.key then
            self.Storage:BindCharacter(identity)
            self.Storage:CaptureCash()
            if self.Ledger and self.Ledger.initialized then self.Ledger:Observe(true) end
            self.UI:RestorePosition()
            self.ScanStore:Maintain()
        end
        if self.identityTask then self.Work:Cancel(self.identityTask); self.identityTask = nil end
    elseif self.identityAttempts < 10 and not self.identityTask then
        self.identityAttempts = self.identityAttempts + 1
        self.identityTask = self.Work:After(1, function()
            G.identityTask = nil
            G:RefreshIdentity()
        end)
    end
    self.UI:Refresh()
end

function G:Initialize()
    self.Commands:Install()
    if self.BetaAccess:Refresh()~=true then return end
    if self.initialized then self:RefreshIdentity(); return end
    self.Storage:Open()
    self.Diagnostics:SetEnabled(self.Storage:GetSetting("diagnostics"))
    self.initialized = true
    self.Scan:Initialize()
    self.Trading:Initialize()
    self.Posting:Initialize()
    if self.Metadata then self.Metadata:Initialize() end
    if self.Vendor then self.Vendor:Initialize() end
    if not self.marketEvents then
        self.marketEvents=true
        self.Events:Subscribe("AUCTION_HOUSE_SHOW",function()
            local ok,reason=pcall(G.MarketUI.AttachAuctionButton,G.MarketUI)
            if not ok then G:ReportError("auction market button",reason) end
            G.AHUI:Open()
        end)
        self.Events:Subscribe("AUCTION_HOUSE_CLOSED",function() G.AHUI:Closed() end)
    end
    self.Commands:Install()
    self:RefreshIdentity()
    if self.Ledger then self.Ledger:Initialize() end
    if self.Inventory then self.Inventory:Initialize() end
    if self.Mail then self.Mail:Initialize() end
    if self.Reconcile then self.Reconcile:Initialize() end
    if self.Tooltips then self.Tooltips:Initialize() end
    local ok, message = pcall(self.UI.Minimap, self.UI)
    if not ok then self:ReportError("minimap", message) end
    self.Diagnostics:Record("lifecycle", "initialized")
    if self.Commands.command then self:Print(string.format(self:Text("LOADED"), self.Commands.command)) end
end

G.Events:Subscribe("VARIABLES_LOADED", function() G.variablesReady=true; G:Initialize() end)
G.Events:Subscribe("PLAYER_LOGIN", function() if G.variablesReady then G:Initialize() end end)
G.Events:Subscribe("PLAYER_ENTERING_WORLD", function() if G.variablesReady then G:Initialize() end end)
G.Events:Subscribe("UNIT_NAME_UPDATE", function(name, unit)
    if unit == "player" and G.variablesReady then G:Initialize() end
end)
G.Events:Subscribe("PLAYER_MONEY", function()
    if G.initialized and G.BetaAccess.allowed==true then
        G.Storage:CaptureCash(); G.UI:Refresh()
        local ok,reason=pcall(G.MarketUI.RefreshHeader,G.MarketUI)
        if not ok then G:ReportError("market balance",reason) end
    end
end)
G.Events:Subscribe("PLAYER_LOGOUT", function()
    if G.initialized then if G.BetaAccess.allowed==true then G.Storage:CaptureCash() end; G.HistoryCodec:OnLogout() end
end)
G.Events:Install()
