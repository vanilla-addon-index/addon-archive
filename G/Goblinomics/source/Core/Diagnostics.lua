local G = Goblinomics
local D = { enabled = false, entries = {}, limit = 100 }
G.Diagnostics = D

function D:SetEnabled(enabled)
    self.enabled = enabled == true
    if not self.enabled then self.entries = {} end
end

function D:Record(kind, message)
    if not self.enabled then return end
    table.insert(self.entries, {kind = tostring(kind), message = string.sub(tostring(message), 1, 240)})
    if table.getn(self.entries) > self.limit then table.remove(self.entries, 1) end
end

function D:Clear()
    self.entries = {}
end

function D:Report()
    local p = G.Compat:Profile()
    local lines = {
        "Goblinomics " .. G.version .. " / Milestone " .. G.milestone,
        "Lua: " .. p.lua,
        "Client: " .. p.version .. " / build " .. p.build .. " / interface " .. p.interface,
        "Events: " .. p.eventConvention,
        "Storage: " .. tostring(G.Storage and G.Storage.status or "not initialized"),
        "Storage reason: " .. tostring(G.Storage and G.Storage.reason or "none"),
        "Command: " .. tostring(G.Commands and G.Commands.command or "unavailable"),
        "Diagnostic log: " .. (self.enabled and "on" or "off") .. " / " .. table.getn(self.entries) .. "/100",
        "Component errors: " .. G.errors,
        "Last component error: " .. tostring(G.lastError or "none"),
        "AH: shared query broker; explicit buy/bid/cancel and approved posting queue. Vendor scans: none.",
        "ClassicAPI loaded version: unverified; symbol presence is not proof of behavior",
        "Static NPC fallback: "..tostring(G.Vendor and (G.Vendor.status or (G.Vendor.provider and "verified adapter active" or "disabled; positive/zero sample verification available"))),
        "Receipt reconciliation: "..tostring(G.Reconcile and (G.Reconcile.status or "owner-approved AH sender + controlled purchase + item/cash/bag evidence required")),
        "Native sale invoice: unverified/unavailable; sales, refunds, COD and transfers use explicit Finance reconciliation",
        "Financial archives: lossless version 1; old cash/cost/mail/intent records retained; 500 active + bounded compressed chunks",
        "",
    }
    local names = {}
    for name in pairs(p.symbols) do table.insert(names, name) end
    table.sort(names)
    for _, name in ipairs(names) do table.insert(lines, name .. ": " .. p.symbols[name]) end
    table.insert(lines, "")
    table.insert(lines, G:Text("DIAG_PENDING"))
    if G.Scan then table.insert(lines, G.Scan:Report()) end
    if G.Status then table.insert(lines,G.Status:Report()) end
    if self.enabled then
        for _, entry in ipairs(self.entries) do table.insert(lines, entry.kind .. ": " .. entry.message) end
    end
    return table.concat(lines, "\n")
end
