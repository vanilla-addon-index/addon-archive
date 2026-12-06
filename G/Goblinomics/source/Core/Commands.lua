local G = Goblinomics
local C = {}
G.Commands = C

function C:Handle(message)
    if not G.BetaAccess:Require() then return end
    local _, _, command, argument = string.find(string.lower(message or ""), "^%s*(%S*)%s*(.-)%s*$")
    if command == "" or command=="market" then G.MarketUI:Show("market")
    elseif command=="buy" or command=="sell" or command=="auctions" or command=="history" or command=="pricing" or command=="compare" or command=="about" then G.MarketUI:Show(command)
    elseif command == "deals" then G.MarketUI:Show("deals")
    elseif command == "ledger" then G.FinanceUI:ShowStandalone()
    elseif command == "settings" then G.UI:Show("settings")
    elseif command == "scan" then
        -- Preserve item-name case and byte sequences; lower-case only the verb.
        local _, _, rest=string.find(message or "", "^%s*%S+%s*(.-)%s*$")
        local _, _, action, value=string.find(rest or "", "^(%S*)%s*(.-)%s*$")
        action=string.lower(action or "")
        local ok, reason
        if action == "" or action == "show" then G.MarketUI:Show("scan"); return
        elseif action == "status" then G:Print(G.Scan:Report()); return
        elseif action == "pause" then ok, reason=G.Scan:Pause()
        elseif action == "cancel" then ok, reason=G.Scan:Cancel()
        elseif action == "resume" then ok, reason=G.Scan:Resume(value ~= "" and value or nil)
        else ok, reason=G.Scan:Start(action,value) end
        if not ok then G:Print(reason) end
        G.ScanUI:Show()
    elseif command == "help" then G:Print(G:Text("HELP"))
    elseif command == "status" then
        G:Print(G.version .. " / " .. tostring(G.Storage.status) .. " / errors: " .. G.errors)
        if G.Storage.reason then G:Print(G.Storage.reason) end
    elseif command == "diagnostics" then
        if argument == "on" or argument == "off" then
            G.Storage:SetSetting("diagnostics", argument == "on")
            G:Print(G:Text("DIAGNOSTICS") .. ": " .. G:Text(argument))
        elseif argument == "clear" then G.Diagnostics:Clear()
        elseif argument == "" or argument == "show" then G.UI:Show("diagnostics")
        else G:Print(G:Text("BAD_COMMAND")) end
    elseif command == "minimap" then
        if argument == "on" or argument == "off" then G.Storage:SetSetting("minimap", argument == "on")
        else G:Print(G:Text("BAD_COMMAND")) end
    elseif command == "scale" then
        local value = tonumber(argument)
        if not value or not G.Storage:SetSetting("scale", value) then G:Print(G:Text("INVALID_SCALE")) end
    elseif command == "center" then G.UI:Center()
    else G:Print(G:Text("BAD_COMMAND")) end
end

function C:FreeCommand(command)
    for key, value in pairs(G.globals) do
        if type(key) == "string" and string.sub(key, 1, 6) == "SLASH_" and type(value) == "string" and string.lower(value) == command then return false end
    end
    return true
end

function C:Install()
    if self.installed then return end
    if type(SlashCmdList) ~= "table" then return end
    if SlashCmdList.GOBLINOMICS_M1 ~= nil then G:Print(G:Text("NO_SLASH")); return end
    local command
    for _, candidate in ipairs({"/goblinomics", "/goblinomicsui"}) do
        if self:FreeCommand(candidate) then command = candidate; break end
    end
    if not command then G:Print(G:Text("NO_SLASH")); return end
    self.command = command
    self.installed = true
    SlashCmdList.GOBLINOMICS_M1 = function(message)
        local ok, reason = pcall(C.Handle, C, message)
        if not ok then G:ReportError("command", reason) end
    end
    SLASH_GOBLINOMICS_M11 = command
    if command ~= "/goblinomics" then G:Print(G:Text("SLASH_CONFLICT") .. command) end
end
