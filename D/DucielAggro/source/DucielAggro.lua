-- DucielAggro: a ring on the ground around each nearby hostile mob, at the
-- distance where it would aggro you.
--
-- Server formula (Tortoise core, Creature::GetAttackDistance):
--   radius = 18 - (yourLevel - mobLevel), the difference capped at -25, at least 5 yards
--   world bosses (level ??) count as your level + 3
-- 18 is the default creature detection range: the client never learns a
-- creature's own value, so a few mobs may differ. Line of sight is ignored.
-- While you control another creature (Eyes of the Beast, Mind Control), the rings are for
-- it: its level, position, range auras and stealth, and the mobs hostile to it.
--
-- Needs: ducielperf.dll "models" module (DP_* functions) and SuperWoW (GUIDs as unit tokens).
-- Rings are ground shapes (DP_AttachGroundShape): laid over slopes, stairs and floors,
-- and fitted again as the mob moves. Older DLLs without it get the flat rings.
-- ducielperf 0.9.64 (DP_UpdateGroundShape): a ring changing colour or size is updated in
-- place; before it, the ring is rebuilt. ducielperf 1.0: the creature scan is centred on
-- the creature you control; before it, it is widened from you.
-- /daggro             open the options
-- /daggro toggle      on/off
-- /daggro range <n>   show rings for mobs within n yards (20-100)
-- /daggro debug       why your target has (or has no) ring
-- /daggro reset       rebuild every ring

local UPDATE_INTERVAL = 0.15
local COLORS = {
    inside = { 1.00, 0.12, 0.08, 0.90 },
    close  = { 1.00, 0.60, 0.10, 0.75 },
    far    = { 1.00, 0.95, 0.65, 0.35 },
}
local DEFAULTS = {
    enabled = true,
    range = 50,      -- yards: mobs farther than this get no ring
    margin = 5,      -- yards outside the radius drawn as "close"
    maxRings = 40,
    showFar = true,  -- faint rings for mobs you are not close to
    all = false,     -- also mobs already in combat
    minimap = true,
    minimapAngle = 200,
    stealth = true,  -- while stealthed, rings show the stealth detection range
    stealthExtra = 0, -- stealth from items, added to level and talents
}

-- Ground shape refits: at most every GROUND_INTERVAL ms, when the mob moved GROUND_MOVE yards.
local GROUND_INTERVAL = 150
local GROUND_MOVE = 1

-- Building a ring is expensive: a ground shape casts hundreds of ground rays and makes a
-- new model (~80 ms for an aggro-sized ring). So rings are built as rarely as possible:
local BUILDS_PER_UPDATE = 1  -- rings built (or rebuilt) per update, ground shapes; the
local FLAT_BUILDS_PER_UPDATE = 5 -- others wait for the next updates, nearest aggro edge first
local HYSTERESIS = 2         -- yards past an edge before a ring turns back to a safer colour
local KEEP_BONUS = 3         -- yards of priority a drawn ring has over a new one (maxRings cut)
local RANGE_SLACK = 5        -- a drawn ring stays until its mob is range + this far
local SCAN_EVERY = 3         -- updates between two DP_GetNearbyCreatures scans
local INFO_TTL = 1           -- seconds a mob's level, reaction, soothe... are cached
local RETRY_DELAY = 2        -- seconds before a refused ring is tried again

local rings = {} -- guid -> { ids = { model ids }, front, back, level, seen }
local db
local applyOptions -- forward

local function print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffff5533DucielAggro|r: " .. msg)
end

local function available()
    return DP_SpawnModel and DP_GetNearbyCreatures and DP_AttachModel and UnitPosition ~= nil
end

local function groundShapes()
    return DP_AttachGroundShape ~= nil
end

local function removeRing(guid)
    local r = rings[guid]
    if not r then return end
    if DP_RemoveModel then
        for _, id in ipairs(r.ids) do DP_RemoveModel(id) end
    end
    rings[guid] = nil
end

local function ringAlive(r)
    for _, id in ipairs(r.ids) do
        if not DP_ModelExists(id) then return false end
    end
    return true
end

local function clearAll()
    for guid in pairs(rings) do removeRing(guid) end
end

-- Ring levels: 3 inside the radius, 2 close (within the margin), 1 far, 0 no ring.
local LEVEL_COLORS = { COLORS.far, COLORS.close, COLORS.inside }
local LEVEL_NAMES = { "far", "close", "inside" }

-- Rounded like the DLL rounds shapes (a tenth of a yard), so tiny changes keep the ring.
local function tenth(v)
    return math.floor(v * 10 + 0.5) / 10
end

-- Draws the ring on the ground under the mob, following it. Circle: one shape. D (stealth,
-- smaller behind): two half discs, the front one along the mob's facing, turning with it.
-- -> list of model ids (empty when refused)
-- One spec table for every call: the DLL copies it.
local SPEC = { angle = 180, fill = 0 }
local function spec(shape, radius, rotation, c)
    SPEC.shape, SPEC.radius, SPEC.rotation = shape, radius, rotation
    SPEC.r, SPEC.g, SPEC.b, SPEC.edge = c[1], c[2], c[3], c[4]
    return SPEC
end

local function spawnGroundRing(guid, front, back, c)
    local ids = {}
    if back < front then
        local a = DP_AttachGroundShape(spec("cone", front, 0, c), guid, true, GROUND_INTERVAL, GROUND_MOVE)
        local b = DP_AttachGroundShape(spec("cone", back, 180, c), guid, true, GROUND_INTERVAL, GROUND_MOVE)
        if a then table.insert(ids, a) end
        if b then table.insert(ids, b) end
        if not (a and b) then -- half a ring is misleading: none
            for _, id in ipairs(ids) do DP_RemoveModel(id) end
            return {}
        end
    else
        local id = DP_AttachGroundShape(spec("circle", front, nil, c), guid, false, GROUND_INTERVAL, GROUND_MOVE)
        if id then table.insert(ids, id) end
    end
    return ids
end

-- ducielperf 0.9.64: a drawn ground ring gets its new colour and radii in place (no new
-- model; the old fit stays until the new one is made). Same ids order as spawnGroundRing.
-- -> true, or false when a model is gone (the caller rebuilds the ring)
local function updateGroundRing(ids, front, back, c)
    if back < front then
        return DP_UpdateGroundShape(ids[1], spec("cone", front, 0, c)) ~= nil
            and DP_UpdateGroundShape(ids[2], spec("cone", back, 180, c)) ~= nil
    end
    return DP_UpdateGroundShape(ids[1], spec("circle", front, nil, c)) ~= nil
end

-- Older DLLs: a flat ring model that follows the mob.
local function spawnFlatRing(k)
    local path
    if k.back < k.front then
        path = DP_DRingModelPath(k.front, k.back, k.c[1], k.c[2], k.c[3], k.c[4])
    else
        path = DP_RingModelPath(k.front, k.c[1], k.c[2], k.c[3], k.c[4])
    end
    local id = DP_SpawnModel(path, k.x, k.y, k.z, k.facing)
    if not id then return {} end
    DP_AttachModel(id, k.guid, 0, 1) -- follow the unit and turn with it
    return { id }
end

-- The real level: UnitLevel says -1 for mobs 10+ levels above you, DP_UnitLevel
-- reads what the server sent. Without it: your level + 10, at most 63.
local function realLevel(playerLevel, guid)
    local level = DP_UnitLevel and DP_UnitLevel(guid)
    if not level or level <= 0 then level = UnitLevel(guid) end
    if not level or level <= 0 then level = math.min(playerLevel + 10, 63) end
    return level
end

-- The level the server compares against yours (GetLevelForTarget): world bosses count
-- as your level + 3.
local function mobLevelFor(playerLevel, guid)
    if UnitClassification(guid) == "worldboss" then return playerLevel + 3 end
    return realLevel(playerLevel, guid)
end

-- Detect range auras (Tortoise core, Creature::GetAttackDistance; values from Spell.dbc):
-- on the mob, SPELL_AURA_MOD_DETECT_RANGE, only while the mob's level is at most the
-- spell's MaxTargetLevel; on you, SPELL_AURA_MOD_DETECTED_RANGE. Spell ids come from
-- SuperWoW's extra UnitBuff/UnitDebuff return value.
local MOB_RANGE_AURAS = { -- spell id -> { yards, max mob level }
    [453] = { -10, 40 }, [8192] = { -10, 55 }, [10953] = { -10, 70 },  -- Mind Soothe 1-3
    [2908] = { -10, 40 }, [8955] = { -10, 55 }, [9901] = { -10, 70 },  -- Soothe Animal 1-3
    [45529] = { -10, 70 },                                             -- Calm Elements
}
local PLAYER_RANGE_AURAS = { [52823] = -7 } -- Advanced Camouflage
local playerRangeMod = 0                    -- refreshed each update

-- --- The unit the rings are for -----------------------------------------------------------
-- You, or the creature you control: Eyes of the Beast (hunter, your pet) or Mind Control
-- (priest, a mob or a player). Mobs then aggro on that creature, by its own level and
-- detected range auras (GetAttackDistance reads the unit coming close), and it is the
-- one walking up to them. In 1.12 the controlled creature is your "pet" unit, carrying the
-- spell's aura. A pet you don't control (following you, an enslaved demon) leaves the
-- rings on you. Below, "player" names (playerLevel, playerBR...) mean this unit.
local CONTROL_SPELLS = { -- aura on the controlled creature (SuperWoW spell ids)
    [1002] = true,                                -- Eyes of the Beast
    [605] = true, [10911] = true, [10912] = true, -- Mind Control 1-3
}
local CONTROL_ICONS = { "Ability_EyeOfTheOwl", "Spell_Shadow_ShadowWordDominate" } -- other ids (server's own)
local ref = "player"   -- token for the game API: "player", or "pet" while you control it
local refId = "player" -- the same for the DLL: "player", or the creature's GUID

local function controlAura(tex, id)
    if id and CONTROL_SPELLS[id] then return true end
    for _, name in ipairs(CONTROL_ICONS) do
        if string.find(tex, name, 1, true) then return true end
    end
    return false
end

local function petControlled()
    if not UnitExists("pet") then return false end
    for i = 1, 32 do
        local tex, _, id = UnitBuff("pet", i)
        if not tex then break end
        if controlAura(tex, id) then return true end
    end
    for i = 1, 16 do
        local tex, _, _, id = UnitDebuff("pet", i)
        if not tex then break end
        if controlAura(tex, id) then return true end
    end
    return false
end

-- Picks the unit (with the auras). A controlled creature the DLL can't place stays on you.
-- -> true when it changed
local function refreshRef()
    local old, oldId = ref, refId
    ref, refId = "player", "player"
    if petControlled() then
        local _, guid = UnitExists("pet")
        local id = guid or "pet"
        if DP_UnitWorldPosition(id) then ref, refId = "pet", id end
    end
    return ref ~= old or refId ~= oldId
end

-- The controlled creature's level as the server sent it (UnitLevel says -1 when it is
-- 10+ above you); unknown: yours.
local function refLevel()
    if ref == "player" then return UnitLevel("player") end
    local level = DP_UnitLevel and refId ~= "pet" and DP_UnitLevel(refId)
    if not level or level <= 0 then level = UnitLevel("pet") end
    if not level or level <= 0 then level = UnitLevel("player") end
    return level
end

local function mobRangeMod(guid, level)
    local mod = 0
    level = level or realLevel(refLevel(), guid)
    for i = 1, 16 do
        local tex, _, _, id = UnitDebuff(guid, i)
        if not tex then break end
        local a = id and MOB_RANGE_AURAS[id]
        if a and level and level > 0 and level <= a[2] then mod = mod + a[1] end
    end
    return mod
end

local function refreshPlayerRangeMod()
    playerRangeMod = 0
    for i = 1, 32 do
        local tex, _, id = UnitBuff(ref, i)
        if not tex then break end
        if id and PLAYER_RANGE_AURAS[id] then playerRangeMod = playerRangeMod + PLAYER_RANGE_AURAS[id] end
    end
end

local function aggroRadius(playerLevel, guid)
    local mobLevel = mobLevelFor(playerLevel, guid)
    local diff = playerLevel - mobLevel
    if diff < -25 then diff = -25 end
    local radius = 18 - diff + mobRangeMod(guid) + playerRangeMod
    if radius < 5 then radius = 5 end
    return radius
end

-- --- Stealth ------------------------------------------------------------------------------
-- Tortoise core, Unit::CanDetectStealthOf (creature detecting a player):
--   visible = 5/6 + (5 * mobLevel + mobDetectBonus - stealth) * yardsPerLevel / 5
--     yardsPerLevel = 5/6, doubled when the mob is more than 3 levels above you
--   clamped to 0..30, then 9 yards less when you are outside the 180 degrees in
--   front of the mob; closer than 1.5 yards it always sees you. These distances
--   are edge to edge (both bounding radii), the aggro radius is centre to centre.
-- stealth = 5 * your level (Stealth, Prowl: Spell.dbc, effect value 5 per level)
--   + Master of Deception / Feral Instinct talents + the options' extra value.
-- A mob's own detection bonus is never sent to the client: assumed 0.

local STEALTH_SPELLS = { -- buff spell ids with SPELL_AURA_MOD_STEALTH (Spell.dbc)
    [1784] = true, [1785] = true, [1786] = true, [1787] = true,                    -- Stealth
    [5215] = true, [6783] = true, [9913] = true, [8152] = true,                    -- Prowl
    [24450] = true, [24452] = true, [24453] = true,
    [11327] = true, [11329] = true,                                                -- Vanish
    [743] = true, [20580] = true, [20581] = true,                                  -- Shadowmeld
}
local STEALTH_ICONS = { "Ability_Stealth", "Ability_Ambush", "Ability_Vanish" } -- without spell ids
local STEALTH_TALENTS = {                                                       -- value per rank (Spell.dbc)
    ["Master of Deception"] = { 3, 6, 9, 12, 15 },
    ["Feral Instinct"] = { 5, 10, 15, 12, 15 },
}
local talentBonus -- cached, nil = recompute

local function isStealthed()
    for i = 1, 32 do
        local tex, _, id = UnitBuff(ref, i) -- a controlled cat's Prowl counts, your own stealth not
        if not tex then return false end
        if id then
            if STEALTH_SPELLS[id] then return true end
        else
            for _, name in ipairs(STEALTH_ICONS) do
                if string.find(tex, name, 1, true) then return true end
            end
        end
    end
    return false
end

local function stealthTalentBonus()
    if talentBonus then return talentBonus end
    talentBonus = 0
    for tab = 1, (GetNumTalentTabs and GetNumTalentTabs() or 0) do
        for i = 1, GetNumTalents(tab) do
            local name, _, _, _, rank = GetTalentInfo(tab, i)
            local values = name and STEALTH_TALENTS[name]
            if values and rank and rank > 0 then talentBonus = talentBonus + (values[rank] or 0) end
        end
    end
    return talentBonus
end

local function stealthValue(playerLevel)
    if ref ~= "player" then return 5 * playerLevel end -- a pet's Prowl: no talents, no gear
    return 5 * playerLevel + stealthTalentBonus() + (db.stealthExtra or 0)
end

-- Edge-to-edge detection distance in front of the mob (behind: 9 less).
local function detectRange(playerLevel, mobLevel, stealth)
    local perLevel = 5 / 6
    if mobLevel - playerLevel > 3 then perLevel = perLevel * 2 end
    local v = 5 / 6 + (5 * mobLevel - stealth) * perLevel / 5
    if v > 30 then v = 30 elseif v < 0 then v = 0 end
    return v
end

local function wanted(guid)
    if not UnitExists(guid) or UnitIsDead(guid) or UnitIsPlayer(guid) then return false end
    if UnitPlayerControlled(guid) then return false end -- pets, totems, charmed
    local reaction = UnitReaction(guid, ref)
    if not reaction or reaction > 2 then return false end -- only red (hostile) mobs aggro
    if not UnitCanAttack(ref, guid) then return false end -- e.g. escorts and caravans you can't hit
    if not db.all and UnitAffectingCombat(guid) then return false end
    return true
end

-- The ring for one mob: front and back radius (centre to centre, front = the way
-- the mob faces). Not stealthed, or without D rings in the DLL: a circle.
local function ringShape(playerLevel, guid, stealth, playerBR, mobBR)
    local radius = aggroRadius(playerLevel, guid)
    if not stealth then return radius, radius end
    local vis = detectRange(playerLevel, mobLevelFor(playerLevel, guid), stealth)
    local br = (playerBR or 0) + (mobBR or 0)
    local front = math.max(vis, 1.5) + br
    local back = math.max(vis - 9, 1.5) + br
    return math.min(radius, front), math.min(radius, back)
end

-- --- Per-mob cache ------------------------------------------------------------------------
-- What changes rarely (reaction, level, soothe auras...) is read once per INFO_TTL per mob:
-- guid -> { ok, level, boss, rangeMod, nextAt, seen, retryAt }
local mobInfo = {}
local nextSweep = 0

local function infoFor(guid, now, playerLevel)
    local e = mobInfo[guid]
    if not e then
        e = { nextAt = 0, retryAt = 0 }
        mobInfo[guid] = e
    end
    e.seen = now
    if now >= e.nextAt then
        e.nextAt = now + INFO_TTL
        local reaction = UnitReaction(guid, ref)
        e.ok = UnitExists(guid) and not UnitIsPlayer(guid) and not UnitPlayerControlled(guid)
            and reaction and reaction <= 2 and UnitCanAttack(ref, guid) and true or false
        if e.ok then
            e.level = realLevel(playerLevel, guid)
            e.boss = UnitClassification(guid) == "worldboss"
            e.rangeMod = mobRangeMod(guid, e.level)
        end
    end
    return e
end

-- Forgets mobs not seen for a while (every 10 s).
local function sweepInfo(now)
    if now < nextSweep then return end
    nextSweep = now + 10
    for guid, e in pairs(mobInfo) do
        if now - e.seen > 30 then mobInfo[guid] = nil end
    end
end

-- The cached wanted(): dead and in-combat checks every update, the rest from the cache.
local function wantedInfo(guid, now, playerLevel)
    if UnitIsDead(guid) then return nil end
    if not db.all and UnitAffectingCombat(guid) then return nil end
    local e = infoFor(guid, now, playerLevel)
    if e.ok then return e end
    return nil
end

-- ringShape() from cached values.
local function cachedShape(playerLevel, e, stealth, playerBR, mobBR)
    local mobLevel = e.boss and playerLevel + 3 or e.level
    local diff = playerLevel - mobLevel
    if diff < -25 then diff = -25 end
    local radius = 18 - diff + e.rangeMod + playerRangeMod
    if radius < 5 then radius = 5 end
    if not stealth then return radius, radius end
    local vis = detectRange(playerLevel, mobLevel, stealth)
    local br = (playerBR or 0) + (mobBR or 0)
    local front = math.max(vis, 1.5) + br
    local back = math.max(vis - 9, 1.5) + br
    return math.min(radius, front), math.min(radius, back)
end

-- Level from the distance to the aggro edge (edge > 0: outside). A more dangerous level
-- shows at once; a safer one only HYSTERESIS yards past the edge, so a ring does not
-- flip (and get rebuilt) while you or the mob stand on the edge.
local function rawLevel(edge)
    if edge <= 0 then return 3 end
    if edge <= db.margin then return 2 end
    if db.showFar then return 1 end
    return 0
end

local function levelFor(edge, prev)
    local lvl = rawLevel(edge)
    if prev and lvl < prev then
        lvl = rawLevel(edge - HYSTERESIS)
        if lvl > prev then lvl = prev end
    end
    return lvl
end

-- New unit for the rings: the cached reactions were seen from the other one, and the scan
-- range changes. -> true when it changed
local function checkRef()
    if not refreshRef() then return false end
    for guid in pairs(mobInfo) do mobInfo[guid] = nil end
    return true
end

-- Without the DLL's centre unit, DP_GetNearbyCreatures counts its range from you: for a
-- creature you control, it is widened by how far that creature is from you (at most
-- MAX_SCAN yards).
local MAX_SCAN = 200
local function scanRange(px, py, pz)
    local range = db.range + RANGE_SLACK
    if ref == "player" then return range end
    local x, y, z = DP_UnitWorldPosition("player")
    if not x then return range end
    local dx, dy, dz = x - px, y - py, z - pz
    return math.min(range + math.sqrt(dx * dx + dy * dy + dz * dz), MAX_SCAN)
end

-- DP_GetNearbyCreatures(range [, unit]) (ducielperf 1.0): -> guids, ok. ok is true when the
-- unit (token or GUID) was found and the range counts from it; false when it was not (the
-- list is then around you, or empty out of the world). Older DLLs ignore the unit: nil.
local centreArg -- nil: not known yet, true: the DLL takes it, false: older DLL

-- The creatures around the unit the rings are for. -> list, true when the DLL centred it
local function scanCreatures(px, py, pz)
    local range = db.range + RANGE_SLACK
    if ref == "player" then return DP_GetNearbyCreatures(range), false end
    if centreArg ~= false then
        local list, centred = DP_GetNearbyCreatures(range, refId)
        if centred then
            centreArg = true
            return list, true
        end
        if centred == nil then centreArg = false end -- older DLL: one call from now on
    end
    return DP_GetNearbyCreatures(scanRange(px, py, pz)), false
end

-- --- Update -------------------------------------------------------------------------------

local cands = {}    -- pooled candidate tables, cands[1..nCands] valid this update
local guids = {}    -- last DP_GetNearbyCreatures scan
local scanIn = 0    -- updates before the next scan
local serial = 0    -- stamps the rings kept this update
local auraDirty = true
local auraNextAt = 0
local stealthed = false

local function byPriority(a, b) return a.prio < b.prio end

-- Aura events, and once a second in case one is missed: the unit the rings are for, its
-- range auras and stealth. (Out of update(): Lua 5.0 allows 32 upvalues per function.)
local function refreshAuras(now)
    if not auraDirty and now < auraNextAt then return end
    auraDirty = false
    auraNextAt = now + 1
    if checkRef() then scanIn = 0 end
    refreshPlayerRangeMod()
    stealthed = isStealthed()
end

-- Where the unit the rings are for stands: x, y, z, facing, bounding radius. A controlled
-- creature the DLL lost: nil, and the next update goes back on you.
local function refPosition()
    local x, y, z, facing, br = DP_UnitWorldPosition(refId)
    if not x and ref ~= "player" then auraDirty = true end
    return x, y, z, facing, br
end

local function update()
    local now = GetTime()
    refreshAuras(now)
    local px, py, pz, _, playerBR = refPosition()
    if not px then return end
    local playerLevel = refLevel()
    local dShapes = groundShapes() or DP_DRingModelPath ~= nil
    local stealth = db.stealth and stealthed and stealthValue(playerLevel) or nil
    scanIn = scanIn - 1
    if scanIn <= 0 then
        scanIn = SCAN_EVERY
        guids = scanCreatures(px, py, pz)
    end
    serial = serial + 1
    -- Every mob that would get a ring, then the maxRings nearest their aggro edge.
    local n = 0
    for i = 1, table.getn(guids) do
        local guid = guids[i]
        local e = wantedInfo(guid, now, playerLevel)
        if e then
            local x, y, z, facing, mobBR = DP_UnitWorldPosition(guid)
            local r = rings[guid]
            if x then
                local dx, dy, dz = x - px, y - py, z - pz
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                if dist <= db.range or (r and dist <= db.range + RANGE_SLACK) then
                    local front, back = cachedShape(playerLevel, e, stealth, playerBR, mobBR)
                    if not dShapes or not facing then back = front end
                    front, back = tenth(front), tenth(back)
                    -- Which half of the ring you are in: in front of the mob uses `front`.
                    local radius = front
                    if back < front and dx * math.cos(facing) + dy * math.sin(facing) > 0 then
                        radius = back -- dx points from you to the mob: positive = you are behind it
                    end
                    local edge = dist - radius
                    local lvl = levelFor(edge, r and r.level)
                    if lvl > 0 then
                        n = n + 1
                        local c = cands[n]
                        if not c then c = {} cands[n] = c end
                        c.guid, c.info, c.x, c.y, c.z, c.facing = guid, e, x, y, z, facing or 0
                        c.front, c.back, c.level, c.c, c.edge = front, back, lvl, LEVEL_COLORS[lvl], edge
                        c.prio = r and edge - KEEP_BONUS or edge
                        c.wait = false
                    end
                end
            end
        end
    end
    local maxRings = db.maxRings
    if n > maxRings then
        table.setn(cands, n) -- sort only the valid entries
        table.sort(cands, byPriority)
        n = maxRings
    end
    for i = 1, n do
        local r = rings[cands[i].guid]
        if r then r.seen = serial end
    end
    -- Remove the dropped rings first so their model slots are free.
    for guid, r in pairs(rings) do
        if r.seen ~= serial or not ringAlive(r) then removeRing(guid) end
    end
    local ground = groundShapes()
    -- Colour or radius changed on a drawn ground ring: updated in place, every ring at
    -- once (a cheap call, fitted within the DLL's own budget). Only a switch between a
    -- circle and a D ring (stealth) needs a new ring. Older DLLs: rebuilt below.
    if ground and DP_UpdateGroundShape then
        for i = 1, n do
            local c = cands[i]
            local r = rings[c.guid]
            if r and (r.front ~= c.front or r.back ~= c.back or r.level ~= c.level)
                and (r.back < r.front) == (c.back < c.front) then
                if updateGroundRing(r.ids, c.front, c.back, c.c) then
                    r.front, r.back, r.level = c.front, c.back, c.level
                else
                    removeRing(c.guid) -- a model is gone: built again below
                end
            end
        end
    end
    -- Build what changed, a few rings per update, the nearest aggro edge first. A ring
    -- waiting for its turn keeps its old colour.
    local budget = ground and BUILDS_PER_UPDATE or FLAT_BUILDS_PER_UPDATE
    while budget > 0 do
        local best
        for i = 1, n do
            local c = cands[i]
            if not c.wait and now >= c.info.retryAt and (not best or c.edge < best.edge) then
                local r = rings[c.guid]
                if not r or r.front ~= c.front or r.back ~= c.back or r.level ~= c.level then
                    best = c
                else
                    c.wait = true -- up to date: skip it on the next pass
                end
            end
        end
        if not best then break end
        best.wait = true
        budget = budget - 1
        local guid = best.guid
        local ids = ground and spawnGroundRing(guid, best.front, best.back, best.c) or spawnFlatRing(best)
        if table.getn(ids) > 0 then
            local r = rings[guid]
            if r then -- the new ring is made before the old one goes: no blink
                if DP_RemoveModel then
                    for _, id in ipairs(r.ids) do DP_RemoveModel(id) end
                end
            else
                r = {}
                rings[guid] = r
            end
            r.ids, r.front, r.back, r.level, r.seen = ids, best.front, best.back, best.level, serial
        else
            best.info.retryAt = now + RETRY_DELAY -- refused: don't spend every update on it
        end
    end
    sweepInfo(now)
end

local frame = CreateFrame("Frame", "DucielAggroFrame")
local elapsed = 0
frame:SetScript("OnUpdate", function()
    elapsed = elapsed + arg1
    if elapsed < UPDATE_INTERVAL then return end
    elapsed = 0
    update()
end)
frame:Hide()

local function apply()
    if db.enabled and available() then
        frame:Show()
    else
        frame:Hide()
        clearAll()
    end
    if applyOptions then applyOptions() end
end

local function setOption(key, value)
    db[key] = value
    if key == "minimap" and DucielAggroMinimapButton then
        if value then DucielAggroMinimapButton:Show() else DucielAggroMinimapButton:Hide() end
    end
    if key == "range" or key == "maxRings" or key == "showFar" or key == "all" or key == "margin" then
        clearAll() -- rebuilt on the next update with the new settings
    end
    apply()
end

-- --- Minimap button ---------------------------------------------------------------------

local button = CreateFrame("Button", "DucielAggroMinimapButton", Minimap)
button:SetWidth(31)
button:SetHeight(31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
local icon = button:CreateTexture(nil, "BACKGROUND")
icon:SetTexture("Interface\\Icons\\Ability_Warrior_Challange")
icon:SetWidth(20)
icon:SetHeight(20)
icon:SetPoint("TOPLEFT", button, "TOPLEFT", 6, -5)
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetWidth(53)
border:SetHeight(53)
border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)

local function placeButton()
    local a = math.rad(db.minimapAngle or DEFAULTS.minimapAngle)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
end

local function dragUpdate()
    local mx, my = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    db.minimapAngle = math.mod(math.deg(math.atan2(y / s - my, x / s - mx)) + 360, 360)
    placeButton()
end

button:SetScript("OnDragStart", function() this:SetScript("OnUpdate", dragUpdate) end)
button:SetScript("OnDragStop", function() this:SetScript("OnUpdate", nil) end)
button:SetScript("OnClick", function()
    if arg1 == "RightButton" then
        setOption("enabled", not db.enabled)
        print(db.enabled and "on." or "off.")
    else
        if DucielAggroOptions:IsShown() then DucielAggroOptions:Hide() else DucielAggroOptions:Show() end
    end
end)
button:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_LEFT")
    GameTooltip:SetText("DucielAggro")
    GameTooltip:AddLine(db.enabled and "|cff00ff00On|r" or "|cffff5555Off|r")
    GameTooltip:AddLine("Left-click: options", 1, 1, 1)
    GameTooltip:AddLine("Right-click: on / off", 1, 1, 1)
    GameTooltip:AddLine("Drag: move", 1, 1, 1)
    GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- --- Options panel ----------------------------------------------------------------------

local panel = CreateFrame("Frame", "DucielAggroOptions", UIParent)
panel:SetWidth(300)
panel:SetHeight(410)
panel:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
panel:SetFrameStrata("DIALOG")
panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
})
panel:EnableMouse(true)
panel:SetMovable(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", function() this:StartMoving() end)
panel:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
panel:Hide()
tinsert(UISpecialFrames, "DucielAggroOptions") -- Escape closes it

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOP", panel, "TOP", 0, -18)
title:SetText("DucielAggro")

local close = CreateFrame("Button", "DucielAggroOptionsClose", panel, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -6)

local controls = {}

local function tooltip(widget, text)
    widget:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, 1)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function checkbox(key, label, help, y)
    local name = "DucielAggroOpt_" .. key
    local cb = CreateFrame("CheckButton", name, panel, "UICheckButtonTemplate")
    cb:SetWidth(26)
    cb:SetHeight(26)
    cb:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, y)
    getglobal(name .. "Text"):SetText(label)
    cb:SetScript("OnClick", function() setOption(key, this:GetChecked() and true or false) end)
    tooltip(cb, help)
    controls[key] = function() cb:SetChecked(db[key]) end
end

local function slider(key, label, help, minV, maxV, step, unit, y)
    local name = "DucielAggroOpt_" .. key
    local s = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
    s:SetWidth(240)
    s:SetHeight(16)
    s:SetPoint("TOPLEFT", panel, "TOPLEFT", 30, y)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    getglobal(name .. "Low"):SetText(minV)
    getglobal(name .. "High"):SetText(maxV)
    local text = getglobal(name .. "Text")
    local updating
    s:SetScript("OnValueChanged", function()
        local v = math.floor(this:GetValue() / step + 0.5) * step
        text:SetText(label .. ": " .. v .. unit)
        if not updating and v ~= db[key] then setOption(key, v) end
    end)
    tooltip(s, help)
    controls[key] = function()
        updating = true
        s:SetValue(db[key])
        text:SetText(label .. ": " .. db[key] .. unit)
        updating = nil
    end
end

checkbox("enabled", "Show aggro rings", "Draw a ring around each nearby hostile mob at its aggro radius.", -48)
checkbox("showFar", "Show faint rings for far mobs",
    "Off: only mobs you are close to (orange) or inside the radius of (red) get a ring.", -76)
checkbox("all", "Include mobs already in combat",
    "Mobs fighting you or someone else no longer aggro by proximity, so they are hidden by default.", -104)
checkbox("minimap", "Minimap button", "Show this addon's minimap button. /daggro opens these options.", -132)
checkbox("stealth", "Stealth: show detection range",
    "While stealthed, rings shrink to where the mob would see you: a D shape, smaller behind the mob.", -160)
slider("range", "Show rings within", "Mobs farther away than this get no ring.", 20, 100, 5, " yd", -208)
slider("margin", "Orange warning margin",
    "A mob's ring turns orange when you are within this many yards outside its aggro radius.", 0, 15, 1, " yd", -258)
slider("maxRings", "Maximum rings", "Most rings drawn at once (the closest mobs first).", 5, 60, 5, "", -308)
slider("stealthExtra", "Extra stealth from items", "Stealth bonuses from gear or enchants (talents are counted already).", 0, 20, 1, "", -358)

-- Only refreshes the panel: the minimap button is placed once at login and
-- when dragged, so a button collector (e.g. pfUI's addon button panel) keeps it.
applyOptions = function()
    for _, refresh in pairs(controls) do refresh() end
end

local function showButton()
    if db.minimap then button:Show() else button:Hide() end
end

-- --- Events and slash command ---------------------------------------------------------------

frame:RegisterEvent("VARIABLES_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("CHARACTER_POINTS_CHANGED")
frame:RegisterEvent("PLAYER_AURAS_CHANGED")
frame:RegisterEvent("UNIT_AURA")
frame:RegisterEvent("UNIT_PET")
frame:RegisterEvent("PLAYER_CONTROL_LOST")
frame:RegisterEvent("PLAYER_CONTROL_GAINED")
frame:SetScript("OnEvent", function()
    if event == "PLAYER_AURAS_CHANGED" or (event == "UNIT_AURA" and (arg1 == "player" or arg1 == "pet"))
        or event == "UNIT_PET" or event == "PLAYER_CONTROL_LOST" or event == "PLAYER_CONTROL_GAINED" then
        auraDirty = true -- also picks the unit the rings are for again
    elseif event == "VARIABLES_LOADED" then
        DucielAggroDB = DucielAggroDB or {}
        db = DucielAggroDB
        for k, v in pairs(DEFAULTS) do
            if db[k] == nil then db[k] = v end
        end
        if not available() then
            print("disabled: needs ducielperf.dll with the \"models\" module, and SuperWoW.")
        end
        placeButton()
        showButton()
        apply()
    elseif event == "PLAYER_ENTERING_WORLD" then
        if db then clearAll() end -- models are per map; start fresh
        for guid in pairs(mobInfo) do mobInfo[guid] = nil end
        scanIn = 0
        auraDirty = true
        talentBonus = nil
    elseif event == "CHARACTER_POINTS_CHANGED" then
        talentBonus = nil
    end
end)

SLASH_DUCIELAGGRO1 = "/daggro"
SlashCmdList["DUCIELAGGRO"] = function(msg)
    if not db then return end
    local _, _, cmd, val = string.find(msg or "", "^%s*(%a*)%s*(%d*)")
    if cmd == "range" and tonumber(val) then
        local n = tonumber(val)
        if n < 20 then n = 20 elseif n > 100 then n = 100 end
        setOption("range", n)
        print("range " .. n .. " yards.")
    elseif cmd == "debug" then
        local yn = function(v) return v and "yes" or "no" end
        print("enabled " .. yn(db.enabled) .. ", DLL/SuperWoW found " .. yn(available()) ..
            ", update running " .. yn(frame:IsShown()) .. ", range " .. db.range .. ", rings drawn " ..
            (function() local n = 0 for _ in pairs(rings) do n = n + 1 end return n end)())
        if available() and checkRef() then scanIn, auraDirty = 0, true end
        local lvl = refLevel()
        print("rings for " .. (ref == "player" and "you" or "your controlled pet " .. tostring(UnitName("pet")) ..
            " (" .. refId .. ")") .. ", level " .. lvl .. ", pet controlled " .. yn(petControlled()))
        local px, py, pz, _, pbr = DP_UnitWorldPosition(refId)
        local guids, centred = {}, false
        if DP_GetNearbyCreatures then
            if px then guids, centred = scanCreatures(px, py, pz) else guids = DP_GetNearbyCreatures(db.range) end
        end
        local scan = "around you"
        if ref ~= "player" then
            scan = centred and "centred on the pet by the DLL" or "widened from you, " .. (px and math.floor(scanRange(px, py, pz)) or "?") ..
                " yd (" .. (centreArg == false and "DLL without centre unit" or "DLL did not find the pet") .. ")"
        end
        print("creature scan " .. scan .. ", " .. table.getn(guids) .. " creatures")
        local _, guid = UnitExists("target")
        if not guid then print("target a mob for details.") return end
        local listed = false
        for i = 1, table.getn(guids) do
            if string.upper(guids[i]) == string.upper(guid) then listed = true end
        end
        local x, y, z = DP_UnitWorldPosition(guid)
        local dist = (px and x) and math.sqrt((x-px)*(x-px) + (y-py)*(y-py) + (z-pz)*(z-pz)) or nil
        print("target " .. guid .. ": in nearby list " .. yn(listed) .. " (" .. table.getn(guids) .. " creatures)" ..
            ", position " .. (x and string.format("%.1f %.1f %.1f", x, y, z) or "none") ..
            ", distance " .. (dist and string.format("%.1f", dist) or "?"))
        refreshPlayerRangeMod()
        print("range modifiers: mob " .. mobRangeMod(guid) .. " yd (soothe), " .. (ref == "player" and "you " or "pet ") ..
            playerRangeMod .. " yd")
        print("reaction " .. tostring(UnitReaction(guid, ref)) .. " (needs 1-2), in combat " ..
            yn(UnitAffectingCombat(guid)) .. ", player-controlled " .. yn(UnitPlayerControlled(guid)) .. ", attackable " .. yn(UnitCanAttack(ref, guid)) ..
            ", dead " .. yn(UnitIsDead(guid)) .. ", level " .. tostring(UnitLevel(guid)) .. " (real " .. tostring(DP_UnitLevel and DP_UnitLevel(guid)) .. ", used " .. mobLevelFor(lvl, guid) .. ")" ..
            ", radius " .. aggroRadius(lvl, guid) .. ", passes filters " .. yn(wanted(guid)))
        local r = rings[guid] or rings[string.upper(guid)]
        local st = isStealthed()
        local _, _, _, mfacing, mbr = DP_UnitWorldPosition(guid)
        local f, b = ringShape(lvl, guid, st and stealthValue(lvl), pbr, mbr)
        print("stealthed " .. yn(st) .. ", stealth " .. stealthValue(lvl) .. " (talents " .. stealthTalentBonus() .. "), ring front " .. string.format("%.1f", f) .. " back " .. string.format("%.1f", b) .. ", ground shapes in DLL " .. yn(groundShapes()) .. ", D rings in DLL " .. yn(DP_DRingModelPath))
        local desc = "none"
        if r then
            local parts = {}
            for _, id in ipairs(r.ids) do
                table.insert(parts, "model " .. id .. " exists " .. yn(DP_ModelExists(id)))
            end
            desc = table.concat(parts, ", ") .. string.format(" (front %.1f, back %.1f, %s)", r.front, r.back,
                LEVEL_NAMES[r.level] or "?")
        end
        print("ring: " .. desc)
    elseif cmd == "reset" then
        clearAll()
        if DP_RemoveAllModels then DP_RemoveAllModels() end
        print("rings rebuilt.")
    elseif cmd == "toggle" then
        setOption("enabled", not db.enabled)
        print(db.enabled and "on." or "off.")
    else
        DucielAggroOptions:Show()
    end
end
