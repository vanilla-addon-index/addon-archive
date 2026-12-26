-- Observe the player's gossip selection without changing or sending it.

local deviceName = "Goblin Brainwashing Device";
local menu;
local pending;
local timer = CreateFrame("Frame");

function SAS_TalentSignature()
	local tabs = GetNumTalentTabs();
	if not tabs or tabs < 1 then return nil; end
	local signature, treePoints = {}, {};
	for tab = 1, tabs do
		local _, _, spent = GetTalentTabInfo(tab);
		local count = GetNumTalents(tab);
		if not count or count < 1 or type(spent) ~= "number" then return nil; end
		local total = 0;
		table.insert(signature, tostring(count));
		for index = 1, count do
			local name, _, _, _, rank = GetTalentInfo(tab, index);
			if not name or type(rank) ~= "number" then return nil; end
			total = total + rank;
			table.insert(signature, tostring(rank));
		end
		if total ~= spent then return nil; end
		table.insert(treePoints, tostring(spent));
	end
	return table.concat(signature, ":"), table.concat(treePoints, "/");
end

local function CleanOption(text)
	if type(text) ~= "string" then return; end
	text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "");
	text = string.gsub(text, "|r", "");
	text = string.gsub(text, "^%s*%d+%.%s*", "");
	return (string.gsub(text, "^%s+", ""));
end

local function IsTalentReset(text)
	return string.find(text, "^Reset my talents") ~= nil;
end

local function ReadTalentTotals(suffix)
	local _, _, a, b, c = string.find(suffix, "^%s*%(%s*(%d+)%s*/%s*(%d+)%s*/%s*(%d+)%s*%)");
	if a then return table.concat({tonumber(a), tonumber(b), tonumber(c)}, "/"); end
end

local function ParseOption(text)
	local _, _, slot = string.find(text, "^Save%s+([1-4])%a*%s+Specialization");
	if slot then return "save", tonumber(slot); end
	local _, finish, activateSlot = string.find(text, "^Activate%s+([1-4])%a*%s+Specialization");
	if activateSlot then return "activate", tonumber(activateSlot), ReadTalentTotals(string.sub(text, finish + 1)); end
	if IsTalentReset(text) or string.find(text, "^Buy%s") or string.find(text, "^Cancel") then return "other"; end
end

function SAS_ParseBrainwasherOption(text)
	text = CleanOption(text);
	if text then return ParseOption(text); end
end

local function ReadSavedSlot(choices, wantedSlot)
	local mainMenu, listed, points;
	for index = 1, table.getn(choices), 2 do
		local text = CleanOption(choices[index]);
		if text then
			if IsTalentReset(text) then mainMenu = true; end
			local operation, slot, savedPoints = ParseOption(text);
			if operation == "activate" and slot == wantedSlot then
				listed, points = true, savedPoints;
			end
		end
	end
	return mainMenu, listed, points;
end

local function IsDevice()
	local name = UnitName("npc");
	if name and name ~= "" then return name == deviceName; end
	if DGossipFrame and DGossipFrame:IsVisible() and DGossipFrameNpcNameText then
		return DGossipFrameNpcNameText:GetText() == deviceName;
	end
	if GossipFrame and GossipFrame:IsVisible() and GossipFrameNpcNameText then
		return GossipFrameNpcNameText:GetText() == deviceName;
	end
end

function SAS_IsBrainwasherOpen()
	return menu ~= nil and IsDevice();
end

function SAS_BrainwasherPending()
	return pending ~= nil;
end

function SAS_CanTrackProfile(set)
	if type(set) ~= "string" then return false; end
	local _, _, slot = string.find(set, "^Brainwasher([1-4])$");
	if not slot then return not string.find(set, "^Brainwasher%d+$"); end
	local store = SAS_Store();
	local saved = store and store.TalentSignatures and store.TalentSignatures[tonumber(slot)];
	return saved ~= nil and saved == SAS_TalentSignature();
end

function SAS_AbandonBrainwasherRequest()
	pending = nil;
	timer:SetScript("OnUpdate", nil);
end

local function DetachUnverifiedProfile(before)
	local current = SAS_GetCurrentSet();
	local talents = SAS_TalentSignature();
	if current and ((before and talents and talents ~= before)
	or not SAS_CanTrackProfile(current)) then SAS_SetCurrentSet(nil); end
end

function SAS_CancelBrainwasherRequest()
	if not pending then return; end
	local before = pending.before;
	SAS_AbandonBrainwasherRequest();
	DetachUnverifiedProfile(before);
	SASPrint(SAS_TEXT_BRAINWASHER_SKIPPED);
end

function SAS_BrainwasherMenuOpened()
	if not IsDevice() then
		menu = nil;
		SAS_CancelBrainwasherRequest();
	elseif not menu then
		SAS_CancelBrainwasherRequest();
		menu = {};
	elseif pending and pending.operation == "save" and pending.menu == menu then
		-- A refreshed main menu can confirm a new or changed saved spec.
		-- Equal totals on an existing entry do not prove it was saved.
		local mainMenu, _, points = ReadSavedSlot({ GetGossipOptions() }, pending.slot);
		if mainMenu and points == pending.treePoints
		and (not pending.slotWasListed or pending.previousPoints ~= points) then
			pending.saveObserved = true;
		end
	end
end

function SAS_BrainwasherMenuClosed()
	-- The server can still change talents after closing the gossip.
	menu = nil;
end

function SAS_BrainwasherError(message)
	if pending and (message == ERR_NOT_ENOUGH_MONEY
	or message == ERR_CANT_DO_THAT_RIGHT_NOW or message == ERR_NOT_WHILE_IN_COMBAT)
	and type(message) == "string" then
		SAS_CancelBrainwasherRequest();
	end
end

local function SaveSignature(store, slot, signature)
	store.TalentSignatures = store.TalentSignatures or {};
	store.TalentSignatures[slot] = signature;
end

function SAS_AssociateBrainwasherSet(set, signature)
	local _, _, slot = string.find(set, "^Brainwasher([1-4])$");
	if not slot then return true; end
	if not signature or not SAS_ProfileCanApply() or signature ~= SAS_TalentSignature() then
		SASPrint(SAS_TEXT_BRAINWASHER_LIVE_READY);
		return false;
	end

	local store = SAS_Store();
	slot = tonumber(slot);
	local saved = store and store.TalentSignatures and store.TalentSignatures[slot];
	if not store then return false; end
	if saved and saved ~= signature and SAS_SetExists(set) then
		SASPrint(string.format(SAS_TEXT_BRAINWASHER_LINK_EXISTS, set));
		return false;
	end
	SAS_AbandonBrainwasherRequest();
	SAS_StopLoginRestore();
	SaveSignature(store, slot, signature);
	SASPrint(string.format(SAS_TEXT_BRAINWASHER_LINKED, set));
	return true;
end

local function ResolveRequest(request, talents)
	local store = SAS_Store();
	if not store then return; end
	if request.operation == "save" then
		if talents ~= request.before then
			DetachUnverifiedProfile(request.before);
			SASPrint(SAS_TEXT_BRAINWASHER_SAVE_CHANGED);
			return;
		end
		store.s[request.set] = request.actions;
		SaveSignature(store, request.slot, talents);
		SAS_SetCurrentSet(request.set);
		SASPrint(SAS_TEXT_SAVING .. request.set);
	elseif request.expected and request.expected ~= talents then
		DetachUnverifiedProfile(request.before);
		SASPrint(string.format(SAS_TEXT_BRAINWASHER_BUILD_MISMATCH, request.set));
	elseif not SAS_SetExists(request.set) then
		if SAS_GetCurrentSet() ~= request.set then SAS_SetCurrentSet(nil); end
		SASPrint(SAS_TEXT_BRAINWASHER_NO_SET);
	else
		local applied, unavailable = SAS_RestoreProfileSafely(request.set, true);
		if unavailable then return unavailable; end
		if applied then
			SaveSignature(store, request.slot, talents);
			SASPrint(SAS_TEXT_RESTORED .. request.set);
		else
			DetachUnverifiedProfile(request.before);
		end
	end
end

local function CheckRequest()
	local request = pending;
	if not request then return; end
	request.age = request.age + arg1;
	request.interval = request.interval + arg1;
	if request.age >= 20 then
		SAS_AbandonBrainwasherRequest();
		DetachUnverifiedProfile(request.before);
		if request.unavailable then
			SASPrint(string.format(SAS_TEXT_BRAINWASHER_UNAVAILABLE, request.unavailable));
		else
			SASPrint(SAS_TEXT_BRAINWASHER_UNCONFIRMED);
		end
		return;
	end
	if request.interval < 0.25 or not SAS_ProfileCanApply() then return; end
	request.interval = 0;
	local talents, spells = SAS_TalentSignature(), SAS_SpellbookSignature();
	local stable = talents and spells and talents == request.talents and spells == request.spells;
	request.talents, request.spells = talents, spells;
	if not stable then return; end

	local matchedActivation = request.operation == "activate" and request.expected
		and talents ~= request.before and talents == request.expected;
	if not request.saveObserved and not matchedActivation then return; end
	request.unavailable = ResolveRequest(request, talents);
	if not request.unavailable then SAS_AbandonBrainwasherRequest(); end
end

function SAS_ObserveBrainwasherSelection(text, choices)
	if not SAS_IsBrainwasherOpen() then return; end
	local operation, slot = SAS_ParseBrainwasherOption(text);
	if not operation then return; end
	if operation == "other" then
		SAS_CancelBrainwasherRequest();
		return;
	end
	if pending and pending.menu == menu and pending.operation == operation
	and pending.slot == slot then return; end
	if pending then SAS_CancelBrainwasherRequest(); end

	if not SAS_ProfileCanApply() then return; end
	local store = SAS_Store();
	local before, treePoints = SAS_TalentSignature();
	if not store or not before then return; end
	SAS_StopLoginRestore();
	SAS_FlushLiveActionChanges();

	local name = "Brainwasher" .. slot;
	local actions, slotWasListed, previousPoints;
	if operation == "save" then
		local mainMenu;
		mainMenu, slotWasListed, previousPoints = ReadSavedSlot(choices or { GetGossipOptions() }, slot);
		if not mainMenu or (slotWasListed and (not previousPoints or previousPoints == treePoints)) then return; end
		actions = SAS_CaptureLiveProfile(store.s[name]);
		if not actions then
			SASPrint(SAS_TEXT_BRAINWASHER_READ_FAILED);
			return;
		end
	end

	pending = {
		menu = menu, operation = operation, slot = slot, set = name,
		before = before, actions = actions, age = 0, interval = 0,
		treePoints = treePoints, slotWasListed = slotWasListed, previousPoints = previousPoints,
		expected = store.TalentSignatures and store.TalentSignatures[slot]
	};
	timer:SetScript("OnUpdate", CheckRequest);
end

function SAS_ObserveBrainwasherIndex(index)
	if not SAS_IsBrainwasherOpen() or type(index) ~= "number"
	or index < 1 or index ~= math.floor(index) then return; end
	local choices = { GetGossipOptions() };
	SAS_ObserveBrainwasherSelection(choices[index * 2 - 1], choices);
end
