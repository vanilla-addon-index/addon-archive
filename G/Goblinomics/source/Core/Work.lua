local G = Goblinomics
local W = { tasks = {}, elapsed = 0, limit = 32, perFrame = 4 }
G.Work = W

function W:After(delay, callback)
    if table.getn(self.tasks) >= self.limit then return nil, "work queue full" end
    if not G:IsFinite(delay) or delay < 0 or type(callback) ~= "function" then return nil, "invalid task" end
    if not self.frame then self.frame = CreateFrame("Frame", "GoblinomicsWorkFrame", UIParent) end
    local handle = { due = self.elapsed + delay, callback = callback, canceled = false }
    table.insert(self.tasks, handle)
    self.frame:SetScript("OnUpdate", function(first, second)
        local elapsed = second
        if type(elapsed) ~= "number" then elapsed = G.globals.arg1 end
        W:Update(elapsed)
    end)
    return handle
end

function W:Cancel(handle)
    if handle then handle.canceled = true end
end

function W:Update(elapsed)
    if G.BetaAccess and G.BetaAccess.allowed~=true then return end
    if not G:IsFinite(elapsed) or elapsed < 0 then elapsed = 0 end
    self.elapsed = self.elapsed + elapsed
    local ready = {}
    for i = table.getn(self.tasks), 1, -1 do
        local task = self.tasks[i]
        if task.canceled then
            table.remove(self.tasks, i)
        elseif task.due <= self.elapsed and table.getn(ready) < self.perFrame then
            table.remove(self.tasks, i)
            table.insert(ready, 1, task)
        end
    end
    for _, task in ipairs(ready) do
        if not task.canceled then
            local ok, message = pcall(task.callback)
            if not ok then G:ReportError("deferred work", message) end
        end
    end
    if table.getn(self.tasks) == 0 and self.frame then self.frame:SetScript("OnUpdate", nil) end
end
