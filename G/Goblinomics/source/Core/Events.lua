local G = Goblinomics
local E = { handlers = {}, convention = "not observed" }
G.Events = E

function E:Register(name, optional)
    local ok, reason = pcall(self.frame.RegisterEvent, self.frame, name)
    if ok then if self.optionalUnavailable then self.optionalUnavailable[name] = nil end; return true end
    if optional then
        self.optionalUnavailable = self.optionalUnavailable or {}; self.optionalUnavailable[name] = true
        return nil, "Optional client event is unavailable: " .. name
    end
    error(reason)
end

function E:Subscribe(name, callback, optional)
    if self.frame then local ok, why = self:Register(name, optional); if not ok then return nil, why end end
    if not self.handlers[name] then self.handlers[name] = {} end
    local handle = { callback = callback, canceled = false, optional = optional == true }
    table.insert(self.handlers[name], handle)
    return handle
end

function E:Cancel(handle)
    if handle then handle.canceled = true end
end

function E:Dispatch(name, a1, a2, a3, a4, a5)
    if G.BetaAccess and not G.BetaAccess:EventAllowed(name) then return end
    local handlers = self.handlers[name]
    if not handlers then return end
    local count = table.getn(handlers)
    for i = 1, count do
        local handle = handlers[i]
        if not handle.canceled then
            local ok, message = pcall(handle.callback, name, a1, a2, a3, a4, a5)
            if not ok then G:ReportError("event " .. name, message) end
        end
    end
    for i = table.getn(handlers), 1, -1 do
        if handlers[i].canceled then table.remove(handlers, i) end
    end
end

function E:Install()
    if self.frame then return end
    if type(CreateFrame) ~= "function" then return end
    self.frame = CreateFrame("Frame", "GoblinomicsEventFrame", UIParent)
    self.frame:SetScript("OnEvent", function(first, second, a1, a2, a3, a4, a5)
        if type(second) == "string" then
            E.convention = "explicit self/event"
            E:Dispatch(second, a1, a2, a3, a4, a5)
        elseif type(G.globals.event) == "string" then
            E.convention = "legacy globals"
            E:Dispatch(G.globals.event, G.globals.arg1, G.globals.arg2, G.globals.arg3, G.globals.arg4, G.globals.arg5)
        end
    end)
    for name, handlers in pairs(self.handlers) do
        local optional = true; for _, handle in ipairs(handlers) do if not handle.optional then optional = false end end
        self:Register(name, optional)
    end
end
