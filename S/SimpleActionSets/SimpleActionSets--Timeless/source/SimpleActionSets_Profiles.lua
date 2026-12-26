-- Safe synchronization and automatic restoration of saved action profiles.

local ready = false;
local editTimer = CreateFrame("Frame");
local editSet, editSlots, editElapsed;
local loginTimer = CreateFrame("Frame");
local loginStarted = false;
local loginPending = false;
local macroSnapshots = {};
local transferLimit = 262144;

local function EncodeBytes(value)
	return (string.gsub(value, ".", function(byte) return string.format("%02x", string.byte(byte)); end));
end

local function DecodeBytes(value)
	if not value or math.mod(string.len(value), 2) ~= 0 or not string.find(value, "^%x*$") then return; end
	return (string.gsub(value, "(%x%x)", function(byte) return string.char(tonumber(byte, 16)); end));
end

function SAS_ProfilesReady()
	ready = true;
end

function SAS_ActionHooksReady()
	return ready and SASFrame and SASFakeDragFrame and SASToolTip;
end

function SAS_CursorBusy()
	return (CursorHasItem and CursorHasItem())
		or (CursorHasSpell and CursorHasSpell())
		or (CursorHasMacro and CursorHasMacro());
end

function SAS_ProfileCanApply()
	return ready and not SAS_SwappingSet and not SAS_CursorBusy()
		and not (InCombatLockdown and InCombatLockdown())
		and not (UnitAffectingCombat and UnitAffectingCombat("player"));
end

local function MacroScope(index)
	return index > 18 and "C" or "A";
end

function SAS_ReadProfileMacro(index)
	if type(index) ~= "number" or index < 1 then return; end
	local name, texture, body = GetMacroInfo(index);
	if not name then return; end
	local snapshot;
	if type(body) == "string" then
		local cached = macroSnapshots[index];
		if not cached or cached.body ~= body then
			-- Encode the body so it can contain the field delimiter and line breaks.
			snapshot = MacroScope(index) .. EncodeBytes(body);
			macroSnapshots[index] = {body = body, snapshot = snapshot};
		else
			snapshot = cached.snapshot;
		end
	end
	return name, texture, nil, nil, index, nil, nil, snapshot;
end

function SAS_IdentifyBarMacro(name, texture)
	local account, character = GetNumMacros();
	local named, textured, names, textures = nil, nil, 0, 0;
	for index = 1, 18 + (character or 0) do
		if index <= (account or 0) or index > 18 then
			local macroName, icon = GetMacroInfo(index);
			if macroName == name then
				named, names = index, names + 1;
				if texture and icon and string.lower(icon) == string.lower(texture) then
					textured, textures = index, textures + 1;
				end
			end
		end
	end
	if textures == 1 then return textured; end
	if names == 1 then return named; end
end

function SAS_ReadProfileSuperMacro(name)
	local texture = GetSuperMacroInfo and GetSuperMacroInfo(name, "texture");
	if texture then return name, texture, nil, nil, 0, nil, nil, "S"; end
end

local function FindProfileMacro(name, texture, index, snapshot)
	if snapshot == "S" then
		if SAS_ReadProfileSuperMacro(name) then return 0; end
		return;
	end
	if not snapshot then return SAS_FindMacro(name, SAS_FullPath(texture), index); end
	local scope = string.sub(snapshot, 1, 1);
	local encoded = string.sub(snapshot, 2);
	if scope ~= "A" and scope ~= "C" then return; end
	local body = DecodeBytes(encoded);
	if not body then return; end
	local account, character = GetNumMacros();
	local first, last = 1, account or 0;
	if scope == "C" then first, last = 19, 18 + (character or 0); end
	local conflict, fallback;
	for i = first, last do
		local existingName, icon, existingBody = GetMacroInfo(i);
		if existingName == name then
			conflict = true;
			if existingBody == body then
				if icon and tPath(icon) == texture then return i; end
				fallback = i;
			end
		end
	end
	return fallback, conflict, scope, body;
end

function SAS_FindProfileMacro(action)
	local name, texture, _, _, index, _, _, snapshot = SAS_ParseActionInfo(action);
	if index and name then return FindProfileMacro(name, texture, index, snapshot); end
end

local function QueueProfileMacro(store, action, macros)
	local index, conflict, scope, body = SAS_FindProfileMacro(action);
	if index then
		local superName;
		if index == 0 then superName = SAS_ParseActionInfo(action); end
		return {index = index, action = action, superName = superName};
	end
	if conflict or not scope or not store.RestoreMacros or not CreateMacro then return; end
	local name, texture = SAS_ParseActionInfo(action);
	local key = scope .. name;
	local queued = macros.pending[key];
	if queued then
		if queued.body == body and queued.texture == texture then return queued; end
		return;
	end

	local account, character = GetNumMacros();
	local count = scope == "C" and character or account;
	if not count or count + macros.count[scope] >= 18 then return; end
	local icon;
	for i = 1, GetNumMacroIcons() do
		local path = GetMacroIconInfo(i);
		if path and tPath(path) == texture then icon = i; break; end
	end
	if not icon then return; end
	queued = {action = action, name = name, texture = texture, body = body,
		icon = icon, perCharacter = scope == "C" and 1 or nil};
	macros.pending[key] = queued;
	macros.count[scope] = macros.count[scope] + 1;
	return queued;
end

function SAS_PlanProfileMacros(store, actions)
	local macros = {slots = {}, pending = {}, count = {A = 0, C = 0}};
	for bar = 0, 9 do
		local row = actions[bar];
		if type(row) == "table" and not row[0] then
			for position = 1, 12 do
				local _, _, _, _, index = SAS_ParseActionInfo(row[position]);
				if index then
					local slot = bar * 12 + position;
					local action = row[position];
					macros.slots[slot] = QueueProfileMacro(store, action, macros) or {action = action};
				end
			end
		end
	end
	return macros;
end

function SAS_CreateProfileMacros(macros)
	if not next(macros.pending) then return true; end
	if not SAS_ProfileCanApply() then
		SASPrint(SAS_TEXT_MACRO_RECREATE_WAIT);
		return false;
	end
	for _, macro in pairs(macros.pending) do
		local ok, reason = pcall(CreateMacro, macro.name, macro.icon, macro.body, nil, macro.perCharacter);
		if not ok then SASDebug(tostring(reason)); end
	end
	-- Creating a macro can reorder the client's numeric macro indices.
	for _, macro in pairs(macros.slots) do
		if macro.index or macro.icon then macro.index = SAS_FindProfileMacro(macro.action); end
	end
	return true;
end

function SAS_ReportSkippedMacros(set, macros)
	local skipped, count = {}, 0;
	for slot = 1, 120 do
		local macro = macros.slots[slot];
		if macro and not macro.index then
			count = count + 1;
			if count <= 4 then
				local name = SAS_ParseActionInfo(macro.action);
				table.insert(skipped, (name or "macro") .. " (" .. slot .. ")");
			end
		end
	end
	if count > 0 then
		local more = count > 4 and string.format(SAS_TEXT_MORE, count - 4) or "";
		SASPrint(string.format(SAS_TEXT_MACRO_SKIPPED, set, table.concat(skipped, ", "), more));
	end
end

function SAS_PickupProfileMacro(macro)
	if macro.superName then return PickupMacro(nil, macro.superName); end
	return PickupMacro(macro.index);
end

local function ReadProfileBindings()
	if not GetCurrentBindingSet or not GetNumBindings or not GetBinding or not GetBindingKey then return; end
	local scope, count = GetCurrentBindingSet(), GetNumBindings();
	if (scope ~= 1 and scope ~= 2) or type(count) ~= "number" or count < 1 then return; end
	local snapshot = {scope = scope, commands = {}, keys = {}};
	for index = 1, count do
		local command = GetBinding(index);
		-- Cycling keys should remain available after switching profiles.
		if type(command) == "string" and command ~= ""
		and command ~= "SAS_PROFILE_PREVIOUS" and command ~= "SAS_PROFILE_NEXT" then
			snapshot.commands[command] = true;
			for _, key in ipairs({GetBindingKey(command)}) do
				snapshot.keys[key] = command;
			end
		end
	end
	if next(snapshot.commands) then return snapshot; end
end

function SAS_CaptureProfileBindings(actions)
	local store = SAS_Store();
	if store and store.RestoreBindings then
		local ok, snapshot = pcall(ReadProfileBindings);
		if ok and snapshot then actions.Bindings = snapshot; end
	end
end

local function BindingAction(key)
	local command = GetBindingAction(key);
	if command and command ~= "" then return command; end
	return false;
end

local function PlanBindingChanges(saved, live)
	local changes = {};
	for key, command in pairs(saved.keys) do
		if type(key) ~= "string" or key == "" or not saved.commands[command] then return; end
		if live.commands[command] then
			local current = BindingAction(key);
			if current ~= command then
				if current and (not saved.commands[current] or not live.commands[current]) then return nil, key; end
				table.insert(changes, {key = key, current = current, wanted = command});
			end
		end
	end
	for key, current in pairs(live.keys) do
		if saved.commands[current] and saved.keys[key] == nil then
			table.insert(changes, {key = key, current = current, wanted = false});
		end
	end
	return changes;
end

local function WriteProfileBinding(key, command)
	if command then SetBinding(key, command);
	else SetBinding(key); end
	if BindingAction(key) ~= command then error("Could not change " .. key); end
end

function SAS_RestoreProfileBindings(store, actions)
	local saved = actions.Bindings;
	if not store.RestoreBindings or type(saved) ~= "table"
	or type(saved.commands) ~= "table" or type(saved.keys) ~= "table"
	or not GetBindingAction or not SetBinding or not SaveBindings then return; end

	local readable, live = pcall(ReadProfileBindings);
	if not readable or not live then return; end
	if live.scope ~= saved.scope then
		SASPrint(SAS_TEXT_BINDING_SCOPE);
		return;
	end
	if KeyBindingFrame and KeyBindingFrame:IsVisible() then
		SASPrint(SAS_TEXT_BINDING_WINDOW);
		return;
	end
	if not SAS_ProfileCanApply() then return; end
	local valid, changes, conflict = pcall(PlanBindingChanges, saved, live);
	if not valid or not changes then
		if conflict then SASPrint(string.format(SAS_TEXT_BINDING_CONFLICT, conflict)); end
		return;
	end
	if table.getn(changes) == 0 then return; end

	local attempted, saving = 0, false;
	local ok, reason = pcall(function()
		for index, change in ipairs(changes) do
			attempted = index;
			WriteProfileBinding(change.key, change.wanted);
		end
		saving = true;
		local result = SaveBindings(live.scope);
		if result == false or result == 0 then error("Could not save key bindings"); end
	end);
	if ok then return; end
	SASDebug(tostring(reason));
	local recovered = true;
	for index = attempted, 1, -1 do
		local change = changes[index];
		if BindingAction(change.key) ~= change.current then
			if not pcall(WriteProfileBinding, change.key, change.current) then recovered = false; end
		end
	end
	if recovered and saving then
		local restored, result = pcall(SaveBindings, live.scope);
		recovered = restored and result ~= false and result ~= 0;
	end
	if recovered then SASPrint(SAS_TEXT_BINDING_ROLLBACK);
	else SASPrint(SAS_TEXT_BINDING_ROLLBACK_FAILED); end
end

local function ReadSlot(slot)
	if not HasAction(slot) then return nil, true; end
	local name, texture, rank, link, macro, passive, missingSet, snapshot = SAS_GetActionInfo(slot);
	if not name and not link and not macro then return nil, false; end
	local action = SAS_BuildActionInfo(name, texture, rank, link, macro, passive, missingSet, snapshot);
	return action, action ~= nil;
end

function SAS_CaptureLiveProfile(previous)
	if previous ~= nil and type(previous) ~= "table" then return nil; end
	local actions = SAS_CopyTable(previous) or {};
	for bar = 0, 9 do
		local row = actions[bar];
		if not previous then
			row = {};
			actions[bar] = row;
		end
		if type(row) == "table" and not row[0] then
			for position = 1, 12 do
				local action, known = ReadSlot(bar * 12 + position);
				if not known then return nil; end
				row[position] = action;
			end
		end
	end
	SAS_CaptureProfileBindings(actions);
	return actions;
end

function SAS_DiscardLiveActionChanges()
	editTimer:SetScript("OnUpdate", nil);
	editSet, editSlots, editElapsed = nil, nil, nil;
end

function SAS_FlushLiveActionChanges()
	local set, slots = editSet, editSlots;
	SAS_DiscardLiveActionChanges();
	if not set or set ~= SAS_GetCurrentSet() or SAS_BrainwasherPending()
	or SAS_CursorBusy() or not SASMain or SASMain:IsVisible()
	or not SAS_CanTrackProfile(set) then return; end
	local store = SAS_Store();
	local actions = store and store.s[set];
	if type(actions) ~= "table" then return; end

	for slot in pairs(slots) do
		local bar = math.floor((slot - 1) / 12);
		local row = actions[bar];
		-- An absent bar and a disabled bar both belong to the saved layout.
		if row and not row[0] then
			local action, known = ReadSlot(slot);
			if known then row[slot - bar * 12] = action; end
		end
	end
end

local function TickLiveEdits()
	editElapsed = editElapsed + arg1;
	if editElapsed >= 0.3 and not SAS_CursorBusy() then
		SAS_FlushLiveActionChanges();
	end
end

function SAS_NoteLiveActionChange(slot)
	if not ready or SAS_SwappingSet or type(slot) ~= "number"
	or slot < 1 or slot > 120 or slot ~= math.floor(slot) then return; end
	-- The player's edit takes precedence over a pending restore.
	SAS_StopLoginRestore();
	if SAS_BrainwasherPending() then
		SAS_CancelBrainwasherRequest();
		return;
	end
	if not SASMain or SASMain:IsVisible() then return; end
	local current = SAS_GetCurrentSet();
	if not current then return; end
	if current ~= editSet then editSet, editSlots = current, {}; end
	editSlots[slot] = true;
	editElapsed = 0;
	editTimer:SetScript("OnUpdate", TickLiveEdits);
end

-- Both the talent and spellbook snapshots must be available and consistent
-- across separate observations. The timer that calls this is bounded.
function SAS_SpellbookSignature()
	local tabs = GetNumSpellTabs();
	if not tabs or tabs < 1 then return nil; end
	local spells = {};
	for tab = 1, tabs do
		local _, _, offset, count = GetSpellTabInfo(tab);
		if not offset or not count then return nil; end
		for index = offset + 1, offset + count do
			local name, rank = GetSpellName(index, BOOKTYPE_SPELL);
			if not name then return nil; end
			table.insert(spells, name .. ":" .. (rank or ""));
		end
	end
	if table.getn(spells) == 0 then return nil; end
	return table.concat(spells, "\n");
end

local function PlanSlot(slot, action, profileMacro)
	local name, _, rank, link, macro = SAS_ParseActionInfo(action);
	local liveName, liveRank, liveLink, liveMacro;
	if SAS_original_HasAction(slot) then
		liveName, _, liveRank, liveLink, liveMacro = SAS_GetActionInfo(slot, 1);
	end
	liveLink = SAS_FindLink(liveLink) or liveLink;
	if profileMacro then
		if liveName == name and profileMacro.index and tonumber(liveMacro) == profileMacro.index then return true; end
		return {slot = slot, macro = profileMacro, name = name};
	elseif link and name then
		local lookup = link;
		if link == "?" or link == "1" then lookup = name; end
		if liveLink and (liveLink == link and liveLink ~= "?" and liveLink ~= "1"
		or liveName == name and lookup == name) then return true; end
		local item, bag, index, equipped = SAS_FindItem(lookup);
		if item and bag then
			return {slot = slot, pickup = PickupContainerItem, first = bag,
				second = index, item = SAS_FindLink(item), name = name};
		elseif item and equipped then
			return {slot = slot, pickup = PickupInventoryItem, first = equipped,
				item = SAS_FindLink(item), name = name};
		end
	elseif name then
		if liveName == name and tRank(liveRank) == rank
		and not liveLink and not liveMacro then return true; end
		local index = SAS_FindSpell(name, rank);
		if index then
			return {slot = slot, pickup = PickupSpell, first = index,
				second = BOOKTYPE_SPELL, name = name, rank = rank};
		end
	end
	return nil;
end

local function BuildRestorePlan(store, actions, macros)
	local plan = {};
	for bar = 0, 9 do
		local row = actions[bar];
		if type(row) == "table" and not row[0]
		and (store.EmptyBars or SAS_BarHasActions(bar, actions)) then
			for position = 1, 12 do
				local slot = bar * 12 + position;
				if row[position] then
					local step = PlanSlot(slot, row[position], macros.slots[slot]);
					if not step then return nil, slot; end
					if step ~= true then table.insert(plan, step); end
				elseif not store.NoEmptyButtons and HasAction(slot) then
					table.insert(plan, {slot = slot, clear = true});
				end
			end
		end
	end
	return plan;
end

local function ApplyRestorePlan(plan, store)
	for _, step in ipairs(plan) do
		if not step.macro or step.macro.index then
			if store.MissingItems then store.MissingItems[step.slot] = nil; end
			if step.clear then
				SAS_ClearSlot(step.slot);
				if HasAction(step.slot) then error("could not clear action slot " .. step.slot); end
			else
				if step.macro then SAS_PickupProfileMacro(step.macro);
				elseif step.second ~= nil then step.pickup(step.first, step.second);
				else step.pickup(step.first); end
				PlaceAction(step.slot);
				SAS_ClearCursor();
				local name, _, rank, link, macro = SAS_GetActionInfo(step.slot, 1);
				link = SAS_FindLink(link) or link;
				if name ~= step.name or (step.macro and tonumber(macro) ~= step.macro.index)
				or (step.item and link ~= step.item and link ~= "?")
				or (not step.macro and not step.item
					and (macro or link or tRank(rank) ~= step.rank)) then
					error("could not verify action slot " .. step.slot);
				end
			end
		end
	end
end

function SAS_RestoreProfileSafely(set, waiting)
	local store = SAS_Store();
	local actions = store and store.s[set];
	if not SAS_ProfileCanApply() or type(actions) ~= "table" then return false; end
	SAS_InvalidateSpellCache();
	local parsed, plan, missing, macros = pcall(function()
		local macroPlan = SAS_PlanProfileMacros(store, actions);
		local steps, missingSlot = BuildRestorePlan(store, actions, macroPlan);
		return steps, missingSlot, macroPlan;
	end);
	if not parsed then
		SASDebug(tostring(plan));
		SASPrint(string.format(SAS_TEXT_ACTION_READ_FAILED, set));
		return false;
	end
	if not plan then
		if not waiting then
			SASPrint(string.format(SAS_TEXT_ACTION_UNAVAILABLE, set, missing));
		end
		return false, missing;
	end
	SAS_DiscardLiveActionChanges();
	if not SAS_CreateProfileMacros(macros) then return false; end

	if table.getn(plan) > 0 then
		SAS_SwappingSet = true;
		local ok, reason = pcall(function()
			SAS_ToggleBarLocks();
			ApplyRestorePlan(plan, store);
		end);
		pcall(SAS_ClearCursor);
		pcall(SAS_ToggleBarLocks, 1);
		SAS_SwappingSet = nil;
		if not ok then
			SASDebug(tostring(reason));
			SAS_SetCurrentSet(nil);
			SASPrint(string.format(SAS_TEXT_RESTORE_FAILED, set));
			return false;
		end
	end

	SAS_ReportSkippedMacros(set, macros);
	SAS_RestoreProfileBindings(store, actions);
	SAS_SetCurrentSet(set);
	TitanPanelSAS_Update();
	return true;
end

function SAS_LoginRestoreTarget(signature)
	local store = SAS_Store();
	if not store then return nil; end
	local match;
	if signature and store.TalentSignatures then
		for slot, saved in pairs(store.TalentSignatures) do
			if saved == signature and SAS_SetExists("Brainwasher" .. slot) then
				if match then return nil; end
				match = "Brainwasher" .. slot;
			end
		end
	end
	if match then return match; end

	local current = store.CurrentSet;
	-- Old tree totals and a remembered Brainwasher set are not proof
	-- of which specification the server restored on this login.
	if type(current) == "string" and not string.find(current, "^Brainwasher%d+$")
	and SAS_SetExists(current) then return current; end
	return nil;
end

function SAS_StopLoginRestore()
	loginPending = false;
	loginTimer:SetScript("OnUpdate", nil);
end

function SAS_LoginRestorePending()
	return loginPending;
end

local function DetachUnrestoredSpecialization()
	if string.find(SAS_GetCurrentSet() or "", "^Brainwasher%d+$") then
		SAS_SetCurrentSet(nil);
	end
end

function SAS_QueueLoginRestore()
	if loginStarted then return; end
	loginStarted, loginPending = true, true;
	local age, interval, lastTalents, lastSpells, unavailable = 0, 0, nil, nil, nil;
	loginTimer:SetScript("OnUpdate", function()
		age, interval = age + arg1, interval + arg1;
		if SAS_BrainwasherPending() then
			SAS_StopLoginRestore();
			return;
		end
		if age >= 12 then
			SAS_StopLoginRestore();
			DetachUnrestoredSpecialization();
			if unavailable then SASPrint(string.format(SAS_TEXT_LOGIN_UNAVAILABLE, unavailable)); end
			return;
		end
		if interval < 0.25 or not SAS_ProfileCanApply() then return; end
		interval = 0;
		local talents = SAS_TalentSignature();
		local spells = SAS_SpellbookSignature();
		if talents and spells and talents == lastTalents and spells == lastSpells then
			local target = SAS_LoginRestoreTarget(talents);
			if target then
				local applied;
				applied, unavailable = SAS_RestoreProfileSafely(target, true);
				if unavailable then return; end
				if applied then SASPrint(SAS_TEXT_RESTORED .. target);
				else DetachUnrestoredSpecialization(); end
			else
				DetachUnrestoredSpecialization();
			end
			SAS_StopLoginRestore();
		end
		lastTalents, lastSpells = talents, spells;
	end);
end

local function TransferIndex(value, minimum, maximum)
	if not value or not string.find(value, "^%d+$") then return; end
	local index = tonumber(value);
	if index >= minimum and index <= maximum then return index; end
end

local function ReadTransferText(value)
	local decoded = DecodeBytes(value);
	if decoded and decoded ~= "" and not string.find(decoded, "%c") then return decoded; end
end

local function ReadTransferAction(value)
	local action = ReadTransferText(value);
	if not action then return; end
	local separator = string.find(action, "·", 1, true) and "·" or "\183";
	local _, fieldCount = string.gsub(action, separator, "");
	if fieldCount < 2 or fieldCount > 8 or string.sub(action, -string.len(separator)) ~= separator then return; end
	local name, _, rank, link, macro, _, _, snapshot = SAS_ParseActionInfo(action);
	if not name or (rank and (rank < 0 or rank ~= math.floor(rank)))
	or (macro and (macro < 0 or macro ~= math.floor(macro))) or (link and macro) then return; end
	if snapshot == "S" then
		if macro ~= 0 then return; end
	elseif snapshot then
		local scope = string.sub(snapshot, 1, 1);
		if not macro or macro == 0 or (scope ~= "C" and scope ~= "A")
		or not DecodeBytes(string.sub(snapshot, 2)) then return; end
	end
	return action;
end

local function ReadProfileTransfer(text)
	if type(text) ~= "string" or string.len(text) > transferLimit then return nil, SAS_TEXT_TRANSFER_SIZE; end
	local actions, header, finished = {}, false, false;
	for line in string.gfind(text, "[^\r\n]+") do
		local fields = {};
		for value in string.gfind(line, "%S+") do
			if table.getn(fields) == 3 then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			table.insert(fields, value);
		end
		local token, first, second = fields[1], fields[2] or "", fields[3] or "";
		if not token or finished then return nil, SAS_TEXT_TRANSFER_FORMAT; end
		if not header then
			if token ~= "SAS1" or first ~= "" then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			header = true;
		elseif token == "END" and first == "" then
			finished = true;
		elseif token == "B" then
			local bar = TransferIndex(first, 0, 9);
			if not bar or actions[bar] or (second ~= "0" and second ~= "1") then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			actions[bar] = second == "1" and {[0] = 1} or {};
		elseif token == "A" then
			local slot = TransferIndex(first, 1, 120);
			if not slot then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			local row = actions[math.floor((slot - 1) / 12)];
			local position = math.mod(slot - 1, 12) + 1;
			local action = ReadTransferAction(second);
			if not row or row[position] or not action then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			row[position] = action;
		elseif token == "S" and second == "" and not actions.Bindings then
			local scope = TransferIndex(first, 1, 2);
			if not scope then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			actions.Bindings = {scope = scope, keys = {}, commands = {}};
		elseif token == "C" and second == "" and actions.Bindings then
			local command = ReadTransferText(first);
			if not command or actions.Bindings.commands[command] then return nil, SAS_TEXT_TRANSFER_FORMAT; end
			actions.Bindings.commands[command] = true;
		elseif token == "K" and actions.Bindings then
			local key, command = ReadTransferText(first), ReadTransferText(second);
			local bindings = actions.Bindings;
			if not key or not command or bindings.keys[key] or not bindings.commands[command] then
				return nil, SAS_TEXT_TRANSFER_FORMAT;
			end
			bindings.keys[key] = command;
		else
			return nil, SAS_TEXT_TRANSFER_FORMAT;
		end
	end
	if not finished then return nil, SAS_TEXT_TRANSFER_FORMAT; end
	return actions;
end

function SAS_ExportProfile(set)
	local store = SAS_Store();
	local actions = store and set and store.s[set];
	if type(actions) ~= "table" then return; end
	local lines = {"SAS1"};
	for bar = 0, 9 do
		local row = actions[bar];
		if type(row) == "table" then
			table.insert(lines, "B " .. bar .. (row[0] and " 1" or " 0"));
			for position = 1, 12 do
				if row[position] then
					if type(row[position]) ~= "string" then return nil, SAS_TEXT_TRANSFER_FORMAT; end
					table.insert(lines, "A " .. (bar * 12 + position) .. " " .. EncodeBytes(row[position]));
				end
			end
		end
	end
	local bindings = actions.Bindings;
	if bindings then
		if type(bindings) ~= "table" or (bindings.scope ~= 1 and bindings.scope ~= 2)
		or type(bindings.commands) ~= "table" or type(bindings.keys) ~= "table" then
			return nil, SAS_TEXT_TRANSFER_FORMAT;
		end
		table.insert(lines, "S " .. bindings.scope);
		local records = {};
		for command in pairs(bindings.commands) do table.insert(records, "C " .. EncodeBytes(command)); end
		for key, command in pairs(bindings.keys) do table.insert(records, "K " .. EncodeBytes(key) .. " " .. EncodeBytes(command)); end
		table.sort(records);
		for _, record in ipairs(records) do table.insert(lines, record); end
	end
	table.insert(lines, "END");
	local text = table.concat(lines, "\n");
	local valid, message = ReadProfileTransfer(text);
	if valid then return text; end
	return nil, message;
end

function SAS_ImportProfile(name, text)
	local store = SAS_Store();
	if not store then return nil, SAS_TEXT_TRANSFER_FORMAT; end
	name = string.gsub(name or "", "^%s*(.-)%s*$", "%1");
	local lowerName = string.lower(name);
	if name == "" or string.len(name) > 64 or string.find(name, "[%c|%%]")
	or lowerName == string.lower(SAS_TEXT_CURRENT) or string.find(lowerName, "^brainwasher%d+$") then
		return nil, SAS_TEXT_TRANSFER_NAME;
	end
	if store.s[name] then return nil, SAS_TEXT_TRANSFER_EXISTS; end
	local actions, message = ReadProfileTransfer(text);
	if not actions then return nil, message; end
	store.s[name] = actions;
	return name;
end
