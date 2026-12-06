local G = Goblinomics
local S = { version = 1 }
G.Schema = S
S.tables = {"markets", "characters", "items", "vendorPrices", "vendorDataset", "scanSessions",
    "observations", "marketAggregates", "pricePreferences", "personalPriceHistory", "intents",
    "cashObservations", "transactions", "inventorySnapshots", "costPools", "pendingReconciliation",
    "importRuns", "legacySummaries"}
S.defaults = { scale = 1, minimap = true, diagnostics = false, appearance = "auto", maximized = false, categoriesCollapsed = false, listView = "medium", previewCharacter = false, tooltipPrices = false, bagPriceTooltips = true }

function S:CopyShallow(value)
    local copy = {}
    for key, entry in pairs(value) do copy[key] = entry end
    return copy
end

function S:CopyTree(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, entry in pairs(value) do copy[self:CopyTree(key, seen)] = self:CopyTree(entry, seen) end
    return copy
end

function S:Settings(value)
    if value ~= nil and type(value) ~= "table" then return nil, "invalid settings table" end
    local result = self:CopyShallow(value or {})
    for key, default in pairs(self.defaults) do
        if result[key] == nil then result[key] = default end
    end
    if not G:IsFinite(result.scale) or result.scale < 0.75 or result.scale > 1.5 then return nil, "invalid window scale" end
    if type(result.bagPriceTooltips)~="boolean" then return nil,"invalid bag tooltip preference" end
    if type(result.tooltipPrices)~="boolean" then return nil,"invalid tooltip preference" end
    if type(result.minimap) ~= "boolean" or type(result.diagnostics) ~= "boolean" then return nil, "invalid settings flags" end
    return result
end

function S:Validate(root)
    if type(root) ~= "table" or type(root.meta) ~= "table" then return false, "missing schema metadata" end
    if root.meta.schemaVersion ~= self.version then return false, "unsupported schema version" end
    if not G:IsFinite(root.meta.nextLocalSequence) or root.meta.nextLocalSequence < 1 or math.floor(root.meta.nextLocalSequence) ~= root.meta.nextLocalSequence then return false, "invalid sequence" end
    if type(root.meta.migrationLog) ~= "table" then return false, "invalid migration log" end
    local settings, reason = self:Settings(root.settings)
    if not settings then return false, reason end
    for _, name in ipairs(self.tables) do
        if type(root[name]) ~= "table" then return false, "invalid table: " .. name end
    end
    return true
end

function S:SmallEnough(root)
    local seen, count = {}, 0
    local function visit(value, depth)
        if type(value) ~= "table" or seen[value] then return true end
        if depth > 20 then return false end
        seen[value] = true
        for key, entry in pairs(value) do
            count = count + 1
            if count > 4000 or not visit(key, depth + 1) or not visit(entry, depth + 1) then return false end
        end
        return true
    end
    return visit(root, 0)
end

function S:Prepare(original)
    if original ~= nil and type(original) ~= "table" then return nil, "saved root is not a table" end
    local root = original or {}
    local isNew = next(root) == nil
    local version = type(root.meta) == "table" and root.meta.schemaVersion or nil
    if not isNew and version == nil then return nil, "unversioned data preserved" end
    if not isNew and version ~= 0 and version ~= self.version then return nil, "unsupported schema version" end
    if version == 0 and not self:SmallEnough(root) then return nil, "migration needs an external backup; data preserved" end
    if root.meta ~= nil and type(root.meta) ~= "table" then return nil, "invalid metadata" end
    local candidate
    if version == 0 then candidate = self:CopyTree(root) else candidate = self:CopyShallow(root) end
    candidate.meta = self:CopyShallow(candidate.meta or {})
    candidate.meta.schemaVersion = self.version
    if candidate.meta.nextLocalSequence == nil then candidate.meta.nextLocalSequence = 1 end
    if candidate.meta.migrationLog == nil then candidate.meta.migrationLog = {} end
    candidate.meta.build = G.version
    local settings, reason = self:Settings(candidate.settings)
    if not settings then return nil, reason end
    candidate.settings = settings
    for _, name in ipairs(self.tables) do
        if candidate[name] == nil then candidate[name] = {} end
    end
    local ok, errorMessage = self:Validate(candidate)
    if not ok then return nil, errorMessage end
    if version == 0 then
        -- v0 is an explicit pre-release schema, not a guessed foreign import.
        candidate.meta.migrationLog = self:CopyShallow(candidate.meta.migrationLog)
        table.insert(candidate.meta.migrationLog, {from = 0, to = 1, build = G.version})
        candidate.recovery = { preMigration = original }
    end
    return candidate
end
