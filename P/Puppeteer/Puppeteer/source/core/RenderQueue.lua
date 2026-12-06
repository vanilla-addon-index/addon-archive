-- Cache changes are immediate; presentation is coalesced until the next OnUpdate.
-- Two reusable batches and two records per UI keep callback re-entry independent.
PTUtil.SetEnvironment(Puppeteer)
local pending, running = {}, {}
local driver = CreateFrame("Frame", "PTRenderQueue") -- Not hidden by Alt+Z.

local function ClearRecord(record)
    for key in pairs(record.changed) do record.changed[key] = nil end
    for key in pairs(record) do
        if key ~= "changed" then record[key] = nil end
    end
end

function CancelUnitRender(ui)
    pending[ui] = nil
    running[ui] = nil
    if ui.renderPending then ClearRecord(ui.renderPending) end
end

local function Flush()
    local batch = pending
    pending, running = running, batch
    for ui in pairs(batch) do
        batch[ui] = nil
        local work = ui.renderPending
        ui.renderPending, ui.renderSpare = ui.renderSpare, work
        if ui:IsActive() then
            if work.aura then
                ui:UpdateAuras()
            elseif work.auratime then
                ui:RefreshAuras(work.changed, work.auraSort)
            end
            if work.health then ui:UpdateHealth() end
            if work.power then ui:UpdatePower() end
            if work.range then ui:UpdateRange() end
            if work.sight then ui:UpdateSight() end
            if work.pvp then ui:UpdatePVP() end
        end
        ClearRecord(work)
    end
    if next(pending) == nil then driver:SetScript("OnUpdate", nil) end
end

function QueueUnitRender(ui, kind, cache)
    -- Showing a frame/group runs UpdateAll, including current incoming heals.
    if not ui:IsActive() then return end
    local record = ui.renderPending
    if not record then
        record = {changed = {}}
        ui.renderPending = record
        ui.renderSpare = {changed = {}}
    end
    if kind == "aura" then
        record.aura, record.health = true, true
        record.auratime, record.auraSort = nil, nil
        for entry in pairs(record.changed) do record.changed[entry] = nil end
    elseif kind == "auratime" then
        if not record.aura then
            record.auratime = true
            record.auraSort = record.auraSort or cache.AuraSortChanged
            -- Copy entry references, never ClassicAPI's borrowed event tables.
            for entry in pairs(cache.UpdatedAuras) do record.changed[entry] = true end
        end
    else
        record[kind] = true
    end
    pending[ui] = true
    if not driver:GetScript("OnUpdate") then driver:SetScript("OnUpdate", Flush) end
end
