-- One reusable harmful-aura snapshot per tracked GUID. Raw Nampower fields
-- also include helpful immunities, so they have a separate, lazy read.
if not Cursive.nampower then return end
local cache, slots, pending = {}, {}, {}
local stats = { scans=0, hits=0, fields=0, events=0, deltas=0 }
local function state(guid)
	local s = cache[guid]
	if not s then
		s = {rows={}, count=0, seen={}, expires={}, dirty=true}
		cache[guid] = s
	end
	return s
end

function Cursive.DropAuras(guid)
	if guid then cache[guid], pending[guid] = nil, nil else cache, pending = {}, {} end
end

local function invalidate(guid)
	local s = cache[guid]
	if s then s.dirty, s.rawUntil = true, nil end
end
Cursive.InvalidateAuras = invalidate

function Cursive.AuraFields(guid, fresh)
	local s, now = state(guid), GetTime()
	if fresh or not s.rawUntil or now >= s.rawUntil then
		stats.fields = stats.fields + 1
		local raw = GetUnitField(guid, "aura")
		local copy = s.rawCopy
		if not copy then copy = {}; s.rawCopy = copy end
		for k in pairs(copy) do copy[k] = nil end
		if raw then
			for k, v in pairs(raw) do copy[k] = v end
			s.raw = copy
		else
			s.raw = nil
		end
		s.rawUntil = now + .25
	end
	return s.raw
end

local function token(guid)
	local _, target = UnitExists("target")
	if target == guid then return "target" end
	local _, other = UnitExists("targettarget")
	if other == guid then return "targettarget" end
	return guid
end

local function confirm(guid, id, spell, duration, expiration)
	local curses = Cursive.curses
	local data = curses.guids[guid] and curses.guids[guid][spell.name]
	if not data or not data.currentPlayer or data.spellID ~= id then
		curses:ApplyCurse(id, guid, expiration - duration, duration, true)
		data = curses.guids[guid][spell.name]
		Cursive.core.addGuid(guid)
	end
	data.start, data.duration = expiration - duration, duration
	data.predictedAt, data.previous = nil, nil
	data.spellID, data.rank, data.classicConfirmed = id, spell.rank, true
end

-- Server variants can use a different ID while retaining the original icon.
local function shadowMatch(id, name, icon)
	if id == 17800 then return "spell ID" end
	if name == "Shadow Vulnerability" then return "name" end
	if type(icon) == "string" and string.find(string.lower(icon), "spell_shadow_shadowbolt", 1, true) then
		return "icon"
	end
end

-- Apply deltas to the last complete set only. Never retain the event payload.
local function delta(s, unit, info)
	local api = C_UnitAuras
	if not api or not api.GetAuraDataBySlot or not api.GetAuraDataByAuraInstanceID then return end
	s.wantInstances = true
	if type(info) ~= "table" or info.isFullUpdate or not s.indexed or s.api ~= api then
		s.indexed, s.changed = false, false
		return
	end
	local instances = s.instances
	local removed = info.removedAuraInstanceIDs
	if removed then
		for i=1,table.getn(removed) do instances[removed[i]] = nil end
	end
	for pass=1,2 do
		local ids = info.addedAuraInstanceIDs
		if pass == 2 then ids = info.updatedAuraInstanceIDs end
		if ids then
			for i=1,table.getn(ids) do
				local key = ids[i]
				local d
				if instances[key] then d = api.GetAuraDataByAuraInstanceID(unit, key, instances[key])
				else d = api.GetAuraDataByAuraInstanceID(unit, key) end
				if not d or d.auraInstanceID ~= key or d.isHarmful == nil or not d.spellId then
					s.indexed, s.changed = false, false
					return
				end
				instances[key] = d.isHarmful and d or nil
			end
		end
	end
	s.changed = true
end

local function refresh(guid, unit, s, now, api)
	s.revision = (s.revision or 0) + 1
	local incremental = api and s.indexed and s.changed and s.api == api and now < s.nextScan
	s.changed = false
	local count, continuation
	if incremental then
		stats.deltas = stats.deltas + 1
		count = 0
		for _, instance in pairs(s.instances) do
			count = count + 1
			slots[count] = instance.auraInstanceID
		end
	else
		stats.scans = stats.scans + 1
		if api then continuation, count = api.GetAuraSlots(unit, "HARMFUL", nil, nil, slots) end
	end
	local authoritative = type(count) == "number"
	-- Never remove personal effects on the strength of a partial page.
	local complete = authoritative and (not continuation or continuation == 0)
	local index = complete and api.GetAuraDataBySlot and s.wantInstances
	if index and not incremental then
		s.instances = s.instances or {}
		for k in pairs(s.instances) do s.instances[k] = nil end
	end
	local curses = Cursive.curses
	for k in pairs(s.seen) do s.seen[k] = nil end
	for k in pairs(s.expires) do s.expires[k] = nil end
	s.count, s.api = 0, api
	if not incremental then s.nextScan = now + (authoritative and 1 or .3) end
	local _, playerGuid = UnitExists("player")
	local shadow, shadowEnd, shadowStacks, banishMine
	for i = 1, (authoritative and count or 64) do
		local name, icon, stacks, duration, expiration, source, id, caster
		if index then
			local d
			if incremental then d = s.instances[slots[i]]
			else d = api.GetAuraDataBySlot(unit, slots[i]) end
			if d and d.auraInstanceID and d.spellId then
				s.instances[d.auraInstanceID] = d
				id, name, icon, stacks = d.spellId, d.name, d.icon, d.applications
				duration, expiration, source, caster = d.duration, d.expirationTime, d.sourceUnit, d.sourceGUID
			else
				complete = false
			end
		end
		if authoritative and not id then
			local _
			name, icon, stacks, _, duration, expiration, source, _, _, id =
				api.UnitAuraBySlot(unit, slots[i])
			if not id then complete = false end
		elseif not authoritative then
			icon, stacks = UnitDebuff(unit, i)
			if not icon then break end
		end
		if icon or id then
			local mine
			if caster and playerGuid then
				mine = caster == playerGuid
			elseif source and source ~= "" then
				mine = (source == "player" or UnitIsUnit(source, "player")) and true or false
			end
			local n = s.count + 1
			local row = s.rows[n]
			if not row then row = {}; s.rows[n] = row end
			s.count = n
			row.id, row.icon, row.stacks, row.source = id, icon, stacks, source or caster
			row.mine, row.expiration, row.duration = mine, expiration, duration
			local spell = id and curses.trackedCurseIds[id]
			if (id == 710 or id == 18647) and banishMine ~= true then banishMine = mine end
			row.name = spell and spell.name
			if id and expiration and expiration > now then
				if mine or not s.expires[id] then s.expires[id] = expiration end
				s.nextScan = math.min(s.nextScan, expiration)
			end
			if spell and mine ~= false then
				s.seen[spell.name] = true
				if mine and duration and duration > 0 and expiration and expiration > now then
					confirm(guid, id, spell, duration, expiration)
				end
			end
			local match = shadowMatch(id, name, icon)
			if match and (not shadow or id == 17800) then
				shadow, shadowEnd, shadowStacks = match, expiration, stacks
			end
		end
	end
	-- Restore the 1.6.2 target lookup if the slot snapshot missed the proc.
	s.banishMine = banishMine
	s.indexed = index and complete
	if not shadow and authoritative and unit == "target" and api.UnitAura and Cursive.db.profile.notifyshadowvuln and (not incremental or s.shadowMatch == "target lookup") then
		for i = 1, 64 do
			local name, icon, stacks, _, _, expiration, _, _, _, id = api.UnitAura(unit, i, "HARMFUL")
			if not name and not icon then break end
			if shadowMatch(id, name, icon) then
				shadow, shadowEnd, shadowStacks = "target lookup", expiration, stacks
				break
			end
		end
	end
	s.shadowMatch = shadow
	s.dirty = false
	if shadow then
		s.shadowStart = s.shadowStart or now
		s.shadowEnd = (shadowEnd and shadowEnd > 0 and shadowEnd) or (s.shadowStart + 9)
	else
		s.shadowStart, s.shadowEnd = nil, nil
	end
	s.shadowStacks = shadowStacks
	local entries = curses.guids[guid]
	if complete and entries then
		for name, data in pairs(entries) do
			if data.currentPlayer and data.predictedAt and now-data.predictedAt >= 1 and not s.seen[name] and
				data.appliedSpellID == data.spellID and not curses.travelTimeSpellIds[data.spellID] then
				curses:RemoveCurse(guid, name)
			elseif data.classicConfirmed and data.currentPlayer and not s.seen[name] then
				curses:RemoveCurse(guid, name)
			end
		end
	end
end

function Cursive.AuraSnapshot(guid, unit)
	pending[guid] = nil
	local s, now = state(guid), GetTime()
	local api = Cursive.db.profile.useclassicapi and C_UnitAuras
	if not api or not api.GetAuraSlots or not api.UnitAuraBySlot then api = nil end
	if s.dirty or s.api ~= api or now >= s.nextScan then
		refresh(guid, unit or token(guid), s, now, api)
	else
		stats.hits = stats.hits + 1
	end
	return s
end

-- Reconcile tracked personal effects before filters run, even on hidden rows.
function Cursive.FlushAuraEvents()
	for guid in pairs(pending) do
		pending[guid] = nil
		if UnitExists(guid) then Cursive.AuraSnapshot(guid) else Cursive.DropAuras(guid) end
	end
end

function Cursive.HasPersonalDot(s, name, texture)
	for i = 1, s.count do
		local row = s.rows[i]
		if row.mine ~= false and (row.name == name or
			(not row.name and type(row.icon) == "string" and string.find(row.icon, texture, 1, true))) then
			return true
		end
	end
	return false
end

function Cursive.ControlExpiration(guid, id, now)
	local expiration = Cursive.AuraSnapshot(guid).expires[id]
	if expiration and expiration > now then return expiration end
	local entries = Cursive.curses.guids[guid]
	if entries then
		for _, data in pairs(entries) do
			if data.currentPlayer and data.spellID == id and data.start and data.duration then
				return data.start + data.duration
			end
		end
	end
end

local function Reconcile(unit)
	if not Cursive.db.profile.enabled or not unit then return end
	local exists, guid = UnitExists(unit)
	if not exists then return end
	if not guid and UnitGUID then guid = UnitGUID(unit) end
	if not guid then return end
	invalidate(guid)
	if unit == "target" or Cursive.curses.guids[guid] then
		Cursive.AuraSnapshot(guid, unit)
	end
end
Cursive.ReconcileClassicAuras = Reconcile
local bridge = CreateFrame("Frame")
bridge:RegisterEvent("PLAYER_TARGET_CHANGED")
if not pcall(bridge.RegisterEvent, bridge, "UNIT_AURA_GUID") then bridge:RegisterEvent("UNIT_AURA") end
bridge:RegisterEvent("PLAYER_ENTERING_WORLD")
if C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
	pcall(bridge.RegisterEvent, bridge, "UNIT_AURA_DELTA")
end
bridge:SetScript("OnEvent", function()
	if event == "PLAYER_ENTERING_WORLD" then Cursive.DropAuras() end
	if not Cursive.db.profile.enabled then return end
	if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
		Reconcile("target")
	elseif arg1 then
		stats.events = stats.events + 1
		local _, guid = UnitExists(arg1)
		guid = guid or arg1
		invalidate(guid)
		if event == "UNIT_AURA_DELTA" and cache[guid] and Cursive.db.profile.useclassicapi then
			delta(cache[guid], arg1, arg2)
		end
		if Cursive.curses.guids[guid] or (Cursive.core.guids and Cursive.core.guids[guid]) then
			pending[guid] = true
		end
		-- Coalesce event bursts until the next row update. Bootstrap the
		-- current target even when the cast event hasn't arrived yet.
		if not cache[guid] then
			local _, target = UnitExists("target")
			if target == guid then Reconcile("target") end
		end
	end
end)

if SlashCmdList then
	-- Profile only on request. The memory API walks the whole Lua heap.
	local lastTime, lastCPU, lastMemory, lastScans, lastDeltas
	SLASH_CURSIVEPERF1 = "/cvperf"
	SlashCmdList.CURSIVEPERF = function()
		local now, cpu, memory = GetTime()
		if UpdateAddOnCPUUsage and GetAddOnCPUUsage then
			UpdateAddOnCPUUsage()
			cpu = GetAddOnCPUUsage("Cursive")
		end
		if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
			UpdateAddOnMemoryUsage()
			memory = GetAddOnMemoryUsage("Cursive")
		end
		local chat = DEFAULT_CHAT_FRAME
		if memory then chat:AddMessage(string.format("Cursive memory %.1f KB",memory)) end
		if not cpu or cpu == 0 then
			chat:AddMessage("CPU unavailable or zero. Check ClassicAPI, /console scriptProfile 1 and /reload.")
		end
		if lastTime and now > lastTime then
			local elapsed = now - lastTime
			chat:AddMessage(string.format("Cursive %.1fs, %.2f scans/s, %.2f delta batches/s",
				elapsed, (stats.scans-lastScans)/elapsed, (stats.deltas-lastDeltas)/elapsed))
			if cpu and lastCPU and cpu >= lastCPU and cpu > 0 then
				chat:AddMessage(string.format("CPU %.3f ms/s", (cpu-lastCPU)/elapsed))
			end
			if memory and lastMemory then chat:AddMessage(string.format("Memory change %+.1f KB",memory-lastMemory)) end
		else
			chat:AddMessage("Cursive baseline saved. Run /cvperf again after combat.")
		end
		lastTime,lastCPU,lastMemory,lastScans,lastDeltas = now,cpu,memory,stats.scans,stats.deltas
	end
	SLASH_CURSIVEAURAS1 = "/cvauras"
	SlashCmdList.CURSIVEAURAS = function()
		local _, guid = UnitExists("target")
		local s = guid and Cursive.AuraSnapshot(guid, "target")
		DEFAULT_CHAT_FRAME:AddMessage(string.format("Cursive: %d events, %d scans, %d delta batches, %d cache hits, %d field reads",
			stats.events, stats.scans, stats.deltas, stats.hits, stats.fields))
		if not s then return end
		DEFAULT_CHAT_FRAME:AddMessage("Shadow Vulnerability: " .. (s.shadowMatch or "not detected"))
		for i = 1, s.count do
			local r = s.rows[i]
			DEFAULT_CHAT_FRAME:AddMessage(string.format("%s  source=%s  stacks=%s  remaining=%s",
				tostring(r.id or r.icon), tostring(r.source or "?"), tostring(r.stacks or "?"),
				r.expiration and r.expiration > 0 and string.format("%.1f", math.max(0,r.expiration-GetTime())) or "?"))
		end
	end
end
