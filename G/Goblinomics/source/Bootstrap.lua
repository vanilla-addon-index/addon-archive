-- Goblinomics: independently authored, conservative Lua 5.0 foundation.
if Goblinomics ~= nil then
    error("Goblinomics namespace already exists; refusing to overwrite it.")
end
Goblinomics = {
    version = "0.8.30-m7",
    milestone = 7,
    initialized = false,
    errors = 0,
    L = {},
}
local G = Goblinomics
G.globals = getfenv(0)

function G:Text(key)
    return self.L[key] or key
end

function G:Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffd6b25eGoblinomics:|r " .. tostring(message))
    end
end

function G:IsFinite(value)
    return type(value) == "number" and value == value and value > -1e308 and value < 1e308
end

function G:ReportError(component, message)
    self.errors = self.errors + 1
    self.lastError = string.sub(tostring(component) .. ": " .. tostring(message), 1, 240)
    if self.Diagnostics then self.Diagnostics:Record("error", self.lastError) end
    if self.Status then pcall(self.Status.Record,self.Status,"System","Component error: "..string.sub(tostring(component),1,80)) end
    if self.errors == 1 then self:Print(self:Text("COMPONENT_ERROR")) end
end
