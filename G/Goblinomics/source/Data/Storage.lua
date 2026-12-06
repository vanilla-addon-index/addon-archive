local G = Goblinomics
local S = { status = "not initialized", readOnly = false, reason = nil }
G.Storage = S

function S:Open()
    if self.opened then return end
    self.opened = true
    local ok, candidate, reason = pcall(G.Schema.Prepare, G.Schema, GoblinomicsDB)
    if not ok or not candidate then
        self.readOnly = true
        self.status = "read-only recovery"
        self.reason = ok and reason or "schema validation failed"
        self.settings = G.Schema:CopyShallow(G.Schema.defaults)
        self.db = nil
        return
    end
    -- Assign only a validated candidate; failed migration never replaces the original.
    GoblinomicsDB = candidate
    self.db = candidate
    self.settings = candidate.settings
    self.status = "ready (schema 1)"
end

function S:GetSetting(name)
    return self.settings and self.settings[name]
end

function S:SetSetting(name, value)
    if not self.opened then return false end
    local candidate = G.Schema:CopyShallow(self.settings)
    if name ~= "scale" and name ~= "minimap" and name ~= "diagnostics" and name ~= "appearance" and name ~= "maximized" and name~="categoriesCollapsed" and name~="listView" and name~="previewCharacter" and name~="tooltipPrices" and name~="bagPriceTooltips" then return false end
    if name=="maximized" and type(value)~="boolean" then return false end
    if name=="categoriesCollapsed" and type(value)~="boolean" then return false end
    if name=="bagPriceTooltips" and type(value)~="boolean" then return false end
    if name=="tooltipPrices" and type(value)~="boolean" then return false end
    if name=="previewCharacter" and type(value)~="boolean" then return false end
    if name=="listView" and value~="large" and value~="medium" and value~="small" and value~="list" then return false end
    if name=="appearance" and value~="auto" and value~="wow" and value~="pfui" then return false end
    candidate[name] = value
    local checked = G.Schema:Settings(candidate)
    if not checked then return false end
    self.settings = checked
    if not self.readOnly then self.db.settings = checked end
    if name == "diagnostics" then G.Diagnostics:SetEnabled(value) end
    if G.UI then G.UI:ApplySettings() end
    return true
end

function S:BindCharacter(identity)
    self.identity = identity
    self.character = nil
    if self.readOnly or not identity then return end
    local existing = self.db.characters[identity.key]
    if existing ~= nil and (type(existing) ~= "table" or (existing.preferences ~= nil and type(existing.preferences) ~= "table")) then
        self.readOnly = true
        self.status = "read-only recovery"
        self.reason = "invalid character record preserved"
        self.db = nil
        self.settings = G.Schema:CopyShallow(self.settings)
        return
    end
    if existing == nil then
        existing = { name = identity.name, realm = identity.realm, faction = identity.faction, preferences = {} }
        self.db.characters[identity.key] = existing
    end
    if existing.preferences == nil then existing.preferences = {} end
    self.character = existing
end

function S:CaptureCash()
    local money = G.Compat:Money()
    if self.character and not self.readOnly and money ~= nil then
        self.character.lastCash = { copper = money, timestamp = G.Compat:Epoch(), clock = "client epoch (semantics pending)" }
    end
    return money
end

function S:Position()
    local prefs = self.character and self.character.preferences
    local pos = prefs and prefs.window
    if type(pos) ~= "table" then return nil end
    local anchors = {CENTER=true, TOP=true, BOTTOM=true, LEFT=true, RIGHT=true, TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}
    if not anchors[pos.point] or not anchors[pos.relativePoint] or not G:IsFinite(pos.x) or not G:IsFinite(pos.y) then return nil end
    if math.abs(pos.x) > 4000 or math.abs(pos.y) > 4000 then return nil end
    return pos
end

function S:SavePosition(point, relativePoint, x, y)
    if self.readOnly or not self.character then return end
    local pos = { point = point, relativePoint = relativePoint, x = x, y = y }
    local old = self.character.preferences.window
    self.character.preferences.window = pos
    if not self:Position() then self.character.preferences.window = old end
end
