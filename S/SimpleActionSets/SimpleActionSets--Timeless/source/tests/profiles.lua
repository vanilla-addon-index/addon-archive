-- Run from the addon root with Lua 5.0.3.
local noop = function() end
local frames, bars, spells, talents, menuOptions, messages, macros, superMacros;
local cursor, editVisible, npc, selections, writes, failPlacement, creations;
local bindingCommands, bindingKeys, bindingScope, bindingSaves, bindingWrites;
local function reset(locale)
	frames, bars, spells, talents = {}, {}, {{name="Heal", rank="Rank 1"}, {name="Smite", rank="Rank 1"}}, {1,0,0};
	menuOptions = {"Save 1st Specialization", "gossip", "Activate 2nd Specialization (0/1/0)", "gossip",
		"Reset my talents", "gossip"};
	messages = {};
	macros, creations = {}, 0;
	superMacros, SM_ACTION = {}, {};
	bindingCommands, bindingKeys, bindingScope, bindingSaves, bindingWrites = {"ACTIONBUTTON1", "JUMP"}, {}, 2, 0, 0;
	KeyBindingFrame = nil;
	DGossipFrame, DGossipFrameNpcNameText = nil, nil;
	cursor, editVisible, npc = nil, false, "Goblin Brainwashing Device";
	selections, writes, failPlacement = 0, 0, nil;
	SAS_Saved = nil;
	SAS_SwappingSet = nil;
	SASFrame, SASFakeDragFrame, SASToolTip = {}, {}, {};
	SASMain = {IsVisible = function() return editVisible; end};
	SAS_Temp = nil;
	SASMinimapFrame = {Hide = noop};
	CT_HotbarButtons_Locked = 1;
	BOOKTYPE_SPELL = "spell";
	ERR_NOT_ENOUGH_MONEY = "Not enough money.";
	DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) table.insert(messages, text); end};
	WorldFrame = {GetScript = noop, SetScript = noop};
	GameTooltip = {SetAction = noop};
	function CreateFrame()
		local frame = {
			SetScript = function(self, key, callback) self[key] = callback; end,
			SetOwner = noop, RegisterEvent = noop, UnregisterEvent = noop
		};
		table.insert(frames, frame);
		return frame;
	end
	function UnitName(which) if which == "player" then return "Tester"; end return npc; end
	function GetCVar() return "TestRealm"; end
	function UnitClass() return "Priest", "PRIEST"; end
	function GetLocale() return locale or "enUS"; end
	function GetCurrentBindingSet() return bindingScope; end
	function GetNumBindings() return table.getn(bindingCommands); end
	function GetBinding(index) return bindingCommands[index]; end
	function GetBindingKey(command)
		local keys = {};
		for key, action in pairs(bindingKeys) do
			if action == command then table.insert(keys, key); end
		end
		return unpack(keys);
	end
	function GetBindingAction(key) return bindingKeys[key] or ""; end
	function SetBinding(key, command)
		bindingWrites = bindingWrites + 1;
		bindingKeys[key] = command;
		return 1;
	end
	function SaveBindings(scope)
		assert(scope == bindingScope);
		bindingSaves = bindingSaves + 1;
	end
	function GetNumTalentTabs() return 3; end
	function GetNumTalents() return 1; end
	function GetTalentTabInfo(tab) return "Tree", nil, talents[tab]; end
	function GetTalentInfo(tab) return "Talent", nil, 1, 1, talents[tab]; end
	function GetNumSpellTabs() return 1; end
	function GetSpellTabInfo() return "Book", nil, 0, table.getn(spells); end
	function GetSpellName(index) local spell = spells[index]; if spell then return spell.name, spell.rank; end end
	function GetGossipOptions() return unpack(menuOptions); end
	function SelectGossipOption(index) selections = selections + 1; return index, "native"; end
	function HasAction(slot) return bars[slot] ~= nil; end
	function PickupAction(slot) cursor, bars[slot] = bars[slot], nil; end
	function PickupSpell(index) cursor = spells[index]; end
	function PickupMacro(index, superName) cursor = superName and superMacros[superName] or macros[index]; end
	function GetSuperMacroInfo(name, field)
		local macro = superMacros[name];
		if macro then return macro[field]; end
	end
	function GetMacroInfo(index)
		local macro = macros[index];
		if macro then return macro.name, "Interface\\Icons\\Test", macro.body; end
	end
	function GetMacroIndexByName(name)
		for index, macro in pairs(macros) do
			if macro.name == name then return index; end
		end
	end
	function GetNumMacros()
		local account, character = 0, 0;
		for index in pairs(macros) do
			if index > 18 then character = character + 1; else account = account + 1; end
		end
		return account, character;
	end
	function GetNumMacroIcons() return 1; end
	function GetMacroIconInfo() return "Interface\\Icons\\Test"; end
	function CreateMacro(name, icon, body, localOnly, perCharacter)
		assert(icon == 1 and localOnly == nil);
		local account, character = GetNumMacros();
		local index = perCharacter and 19 + character or 1 + account;
		macros[index] = {name = name, body = body};
		creations = creations + 1;
		return index;
	end
	function PlaceAction(slot)
		writes = writes + 1;
		if failPlacement == slot then error("simulated placement failure"); end
		bars[slot], cursor = cursor, nil;
		SM_ACTION[slot] = bars[slot] and bars[slot].superName;
	end
	function CursorHasSpell() return cursor ~= nil; end
	function getglobal(name) return _G[name]; end
	function setglobal(name, value) _G[name] = value; end
	strlower, tinsert = string.lower, table.insert;

	for _, path in ipairs({
		"localization.lua", "SimpleActionSets.lua", "SimpleActionSets_Profiles.lua",
		"SimpleActionSets_Brainwasher.lua", "SimpleActionSets_Hooks.lua"
	}) do dofile(path); end
	local readAction = SAS_GetActionInfo;
	-- Use slot descriptors returned by the game without a tooltip renderer.
	SAS_GetActionInfo = function(slot)
		if SM_ACTION[slot] then return readAction(slot); end
		local action = bars[slot];
		if action and action.body then
			for index, macro in pairs(macros) do
				if macro == action then return SAS_ReadProfileMacro(index); end
			end
			return;
		end
		if action then return action.name, "Interface\\Icons\\Test", action.rank; end
	end
	SASFakeDrag_Drop = noop;
	local store = SAS_Store();
	return store;
end

local function tick(count, elapsed)
	for _ = 1, count do
		for _, frame in ipairs(frames) do
			if frame.OnUpdate then
				this, arg1 = frame, elapsed or 0.3;
				frame.OnUpdate();
			end
		end
	end
end

local function fire(name, value)
	this, event, arg1 = frames[1], name, value;
	SASFrame_Event();
end

local function selectOption(index)
	fire("GOSSIP_SHOW");
	local result, extra = SelectGossipOption(index);
	assert(result == index and extra == "native");
end

local function action(name)
	return SAS_BuildActionInfo(name, "Interface\\Icons\\Test", "Rank 1");
end

local function saveFixture(store)
	store.s.Brainwasher1 = {[0] = {[1] = action("Heal")}, [1] = {[0]=1, [2]=action("Heal")}};
	store.TalentSignatures = {[1] = SAS_TalentSignature()};
	talents = {0,1,0};
	store.s.Brainwasher2 = {[0] = {[1] = action("Smite")}};
	store.TalentSignatures[2] = SAS_TalentSignature();
	talents = {1,0,0};
	store.CurrentSet = "Brainwasher1";
	bars[1] = spells[1];
end

local store = reset();
SAS_ProfilesReady();
local function setupEditor()
	editVisible = true;
	UIDropDownMenu_Initialize, UIDropDownMenu_SetSelectedID, UIDropDownMenu_SetSelectedName = noop, noop, noop;
	SASActionSetsDropDownButton, SASActionsDelete = {Enable = noop, Disable = noop}, {Enable = noop, Disable = noop};
	SASActionSetsDropDownText = {SetText = noop};
	SASActionsSave = {Disable = noop, GetButtonState = function() return "DISABLED"; end};
	SASActions_Display, HideUIPanel = noop, noop;
	SASSaveMenuHelp = {Hide = noop};
end
setupEditor();
bars[1] = spells[1];
SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher1");
local firstSignature = SAS_TalentSignature();
assert(store.s.Brainwasher1[0][1] == action("Heal") and store.TalentSignatures[1] == firstSignature);

SASActions_LoadCurrent();
talents, bars[1] = {0,1,0}, spells[2];
SASSaveMenu_Save("Brainwasher2");
assert(not store.s.Brainwasher2 and not store.TalentSignatures[2]);

SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher1");
assert(store.s.Brainwasher1[0][1] == action("Heal") and store.TalentSignatures[1] == firstSignature);

SASActions_Load("Brainwasher1");
SASSaveMenu_Save("Brainwasher3");
assert(store.s.Brainwasher3 and not store.TalentSignatures[3]);

bars[1] = {};
SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher2");
assert(not store.s.Brainwasher2 and not store.TalentSignatures[2]);

bars[1] = spells[2];
SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher2");
assert(store.s.Brainwasher2[0][1] == action("Smite") and store.TalentSignatures[2] == SAS_TalentSignature());
editVisible = false;
SASActions_OnHide();
menuOptions[1] = "Activate 1st Specialization (1/0/0)";
selectOption(1);
fire("GOSSIP_CLOSED");
talents = {1,0,0};
tick(3);
assert(store.CurrentSet == "Brainwasher1" and writes == 1 and bars[1].name == "Heal");

store = reset();
local function checkEncoding(separator)
	local text = table.concat({"Heal", "TestIcon", "1", "", "42", ""}, separator);
	local name, texture, rank, _, macro = SAS_ParseActionInfo(text);
	assert(name == "Heal" and texture == "TestIcon" and rank == 1 and macro == 42);
end
checkEncoding("·");
checkEncoding(string.char(183));
-- The native handler still forwards calls before the addon is initialized.
PickupAction(12);
local result = SelectGossipOption(2);
assert(result == 2 and selections == 1 and not SAS_BrainwasherPending());
SAS_ProfilesReady();
saveFixture(store);
fire("GOSSIP_SHOW");
fire("GOSSIP_CLOSED");
assert(not SAS_BrainwasherPending() and writes == 0);
selectOption(2);
fire("GOSSIP_CLOSED");
tick(3);
assert(writes == 0 and store.CurrentSet == "Brainwasher1");
talents = {0,1,0};
spells = {{name="Heal", rank="Rank 1"}};
tick(3);
assert(writes == 0 and SAS_BrainwasherPending());
spells[2] = {name="Smite", rank="Rank 1"};
tick(4);
assert(store.CurrentSet == "Brainwasher2" and writes == 1 and bars[1].name == "Smite");
tick(4);
assert(writes == 1 and not SAS_BrainwasherPending() and selections == 2);
assert(CT_HotbarButtons_Locked == 1);

local operation, slot, points = SAS_ParseBrainwasherOption("|cff00ff005. Activate 2nd Specialization (0 / 1 / 0)|r");
assert(operation == "activate" and slot == 2 and points == "0/1/0");
assert(not SAS_ParseBrainwasherOption("Activate 12th Specialization (1/0/0)"));
assert(SAS_ParseBrainwasherOption("Cancel") == "other");
assert(SAS_ParseBrainwasherOption("Reset my talents") == "other");

store = reset();
SAS_ProfilesReady();
saveFixture(store);
npc = nil;
DGossipFrame = {IsVisible = function() return true; end};
DGossipFrameNpcNameText = {GetText = function() return "Goblin Brainwashing Device"; end};
menuOptions = {"Save 1st Specialization", "gossip", "Activate 2nd Specialization (0/1/0)", "gossip",
	"Reset my talents", "gossip"};
fire("GOSSIP_SHOW");
-- DialogUI resolves its visible numbering against the native option ID.
local displayedOption = {GetID = function() return 2; end};
SelectGossipOption(displayedOption:GetID());
fire("GOSSIP_CLOSED");
tick(3);
assert(writes == 0 and SAS_BrainwasherPending() and selections == 1);
talents = {0,1,0};
tick(4);
assert(store.CurrentSet == "Brainwasher2" and bars[1] == spells[2] and writes == 1);
npc = "Unrelated merchant";
selectOption(1);
assert(not SAS_BrainwasherPending());

store = reset();
SAS_ProfilesReady();
npc = "Goblin Brainwashing Device";
bars[1] = spells[1];
menuOptions = {"Save 1st Specialization", "gossip", "Reset my talents", "gossip"};
selectOption(1);
tick(3);
assert(not store.s.Brainwasher1 and SAS_BrainwasherPending());
menuOptions[5], menuOptions[6] = "Activate 1st Specialization (1/0/0)", "gossip";
fire("GOSSIP_SHOW");
tick(3);
assert(store.s.Brainwasher1[0][1] == action("Heal") and store.TalentSignatures[1] == SAS_TalentSignature());

store = reset();
SAS_ProfilesReady();
saveFixture(store);
npc = "Unrelated merchant";
selectOption(2);
assert(not SAS_BrainwasherPending() and selections == 1);
npc = "Goblin Brainwashing Device";
selectOption(2);
fire("GOSSIP_CLOSED");
SAS_NoteLiveActionChange(1);
talents = {0,1,0};
tick(4);
assert(not SAS_BrainwasherPending() and writes == 0);

store = reset();
SAS_ProfilesReady();
saveFixture(store);
selectOption(2);
fire("UI_ERROR_MESSAGE", ERR_NOT_ENOUGH_MONEY);
fire("GOSSIP_CLOSED");
talents = {0,1,0};
tick(10);
assert(store.CurrentSet == "Brainwasher1" and writes == 0 and not SAS_BrainwasherPending());
talents = {1,0,0};
selectOption(2);
fire("GOSSIP_CLOSED");
tick(22, 1);
assert(writes == 0 and not SAS_BrainwasherPending());
local savedProfile = store.s.Brainwasher1;
selectOption(1);
fire("GOSSIP_CLOSED");
tick(3);
assert(store.s.Brainwasher1 == savedProfile);
editVisible = true;
SAS_Temp = {[0]={[1]=action("Smite")}};
selectOption(1);
menuOptions[7], menuOptions[8] = "Activate 1st Specialization (1/0/0)", "gossip";
fire("GOSSIP_SHOW");
tick(3);
assert(store.s.Brainwasher1 ~= savedProfile);
assert(SAS_ParseActionInfo(store.s.Brainwasher1[0][1]) == "Heal");
assert(store.s.Brainwasher1[1][0] == 1 and store.s.Brainwasher1[2] == nil and writes == 0);
savedProfile = store.s.Brainwasher1;
bars[1] = spells[2];
selectOption(1);
fire("GOSSIP_SHOW");
tick(3);
assert(store.s.Brainwasher1 == savedProfile and not SAS_BrainwasherPending());
menuOptions[7] = "Activate 1st Specialization (0/1/0)";
selectOption(1);
fire("GOSSIP_SHOW");
tick(3);
assert(store.s.Brainwasher1 == savedProfile and SAS_BrainwasherPending());
menuOptions[7] = "Activate 1st Specialization (1/0/0)";
fire("GOSSIP_SHOW");
tick(3);
assert(SAS_ParseActionInfo(store.s.Brainwasher1[0][1]) == "Smite");
assert(not SAS_BrainwasherPending());

store = reset();
SAS_ProfilesReady();
saveFixture(store);
store.s.Brainwasher2 = nil;
selectOption(2);
fire("GOSSIP_CLOSED");
talents = {0,1,0};
tick(4);
assert(store.s.Brainwasher2 == nil and store.CurrentSet == nil and writes == 0);

store = reset();
SAS_ProfilesReady();
saveFixture(store);
SAS_NoteLiveActionChange(12);
bars[12] = spells[2];
tick(2);
assert(SAS_ParseActionInfo(store.s.Brainwasher1[0][12]) == "Smite");
assert(store.s.Brainwasher1[1][0] == 1);
SAS_NoteLiveActionChange(12);
bars[12] = nil;
fire("PLAYER_LOGOUT");
assert(store.s.Brainwasher1[0][12] == nil);
SAS_NoteLiveActionChange(1);
SAS_SetCurrentSet("Brainwasher2");
tick(3);
assert(SAS_ParseActionInfo(store.s.Brainwasher2[0][1]) == "Smite");

store = reset();
SAS_ProfilesReady();
saveFixture(store);
talents = {0,1,0};
fire("PLAYER_ENTERING_WORLD");
tick(4);
assert(store.CurrentSet == "Brainwasher2" and writes == 1);
fire("PLAYER_ENTERING_WORLD");
tick(4);
assert(writes == 1);
store.TalentSignatures[1] = store.TalentSignatures[2];
assert(SAS_LoginRestoreTarget(SAS_TalentSignature()) == nil);

store = reset();
SAS_ProfilesReady();
saveFixture(store);
store.CurrentSet = nil;
talents = {0,1,0};
fire("PLAYER_ENTERING_WORLD");
SAS_NoteLiveActionChange(1);
tick(4);
assert(not SAS_LoginRestorePending() and writes == 0);

store = reset();
SAS_ProfilesReady();
saveFixture(store);
store.s.Brainwasher2[0][2] = action("Unavailable");
talents = {0,1,0};
assert(SAS_RestoreProfileSafely("Brainwasher2") == false);
assert(writes == 0 and bars[1].name == "Heal");
store.s.Brainwasher2[0][2] = action("Heal");
failPlacement = 2;
assert(SAS_RestoreProfileSafely("Brainwasher2") == false);
assert(writes == 2 and SAS_GetCurrentSet() == nil and not SAS_SwappingSet);
assert(CT_HotbarButtons_Locked == 1 and not CursorHasSpell());

store = reset();
SAS_ProfilesReady();
local macroBody = "/say olá ·\n/say another line " .. string.char(183);
macros[19] = {name = "TestMacro", body = macroBody};
bars[12] = macros[19];
store.s.Macros = SAS_CaptureLiveProfile();
local savedMacro = store.s.Macros[0][12];
assert(SAS_FindProfileMacro(savedMacro) == 19);

-- A new index within the same scope still refers to the same macro.
macros[20], macros[19] = macros[19], {name = "OtherMacro", body = ""};
bars[12] = spells[1];
assert(SAS_RestoreProfileSafely("Macros") and bars[12] == macros[20] and creations == 0);

macros[20] = nil;
bars[12] = spells[1];
assert(SAS_RestoreProfileSafely("Macros") and bars[12] == spells[1] and creations == 0);
store.RestoreMacros = true;
store.s.Macros[0][11] = action("Unavailable");
assert(not SAS_RestoreProfileSafely("Macros") and bars[12] == spells[1] and creations == 0);
store.s.Macros[0][11] = savedMacro;
local createMacro = CreateMacro;
CreateMacro = function() error("simulated macro creation failure"); end
assert(SAS_RestoreProfileSafely("Macros") and bars[12] == spells[1] and creations == 0);
CreateMacro = createMacro;
assert(SAS_RestoreProfileSafely("Macros"));
assert(creations == 1 and macros[20].body == macroBody and bars[11] == bars[12]);

-- A same-name macro with different text is left alone, including on manual swaps.
macros[20].body = "/say changed";
bars[12] = spells[1];
assert(SAS_RestoreProfileSafely("Macros"));
SAS_SwapSet("Macros");
assert(creations == 1 and macros[20].body == "/say changed" and bars[12] == spells[1]);

macros[20] = nil;
SAS_SwapSet("Macros");
assert(creations == 2 and bars[12] == macros[20] and macros[20].body == macroBody);
assert(SAS_IdentifyBarMacro("TestMacro", "Interface\\Icons\\Test") == 20);
macros[21] = {name = "TestMacro", body = "/say ambiguous"};
assert(not SAS_IdentifyBarMacro("TestMacro", "Interface\\Icons\\Test"));
macros[21] = nil;

-- A legacy reference can use an existing macro without inventing a body.
store.s.LegacyMacro = {[0] = {[12] = SAS_BuildActionInfo("TestMacro", "Interface\\Icons\\Test", nil, nil, 19)}};
assert(SAS_RestoreProfileSafely("LegacyMacro") and creations == 2);
macros[20] = nil;
bars[12] = spells[1];
assert(SAS_RestoreProfileSafely("LegacyMacro") and creations == 2 and bars[12] == spells[1]);

-- An unresolved legacy macro in slot 72 must not block a different bar.
local gbuff = SAS_BuildActionInfo("gbuff", "Interface\\Icons\\Spell_Holy_DivineSpirit", nil, nil, 3);
store.s.Brainwasher1 = {[0] = {[1] = action("Heal")}, [5] = {[12] = gbuff}};
bars[1], bars[72] = spells[2], spells[2];
SAS_SwapSet("Brainwasher1");
assert(bars[1] == spells[1] and bars[72] == spells[2] and store.s.Brainwasher1[5][12] == gbuff);
assert(string.find(messages[table.getn(messages)], "gbuff (72)", 1, true));
bars[1] = spells[2];
assert(SAS_RestoreProfileSafely("Brainwasher1"));
assert(bars[1] == spells[1] and bars[72] == spells[2]);

-- Resolve a legacy macro by its native name when its numeric slot has moved.
macros[40] = {name = "gbuff", body = "/say moved"};
assert(SAS_RestoreProfileSafely("Brainwasher1") and bars[72] == macros[40]);

store = reset();
SAS_ProfilesReady();
superMacros.Example = {superName = "Example", texture = "Interface\\Icons\\Test", body = "/say SuperMacro"};
PickupMacro(nil, "Example");
local draggedMacro = SAS_SavedPickup;
PlaceAction(12);
assert(SM_ACTION[12] == "Example");
store.s.Super = SAS_CaptureLiveProfile();
assert(store.s.Super[0][12] == draggedMacro);
bars[12], SM_ACTION[12] = spells[1], nil;
assert(SAS_RestoreProfileSafely("Super") and SM_ACTION[12] == "Example");
bars[12], SM_ACTION[12], superMacros.Example = spells[1], nil, nil;
store.RestoreMacros = true;
assert(SAS_RestoreProfileSafely("Super") and bars[12] == spells[1] and creations == 0);

store = reset();
SAS_ProfilesReady();
setupEditor();
store.RestoreBindings = true;
table.insert(bindingCommands, "SAS_PROFILE_NEXT");
bindingKeys = {W = "ACTIONBUTTON1", F = "ACTIONBUTTON1", K = "ACTIONBUTTON1", Z = "SAS_PROFILE_NEXT"};
bars[1] = spells[1];
SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher1");
assert(store.s.Brainwasher1.Bindings.keys.K == "ACTIONBUTTON1");
assert(store.s.Brainwasher1.Bindings.commands.JUMP);
assert(not store.s.Brainwasher1.Bindings.keys.Z and not store.s.Brainwasher1.Bindings.commands.SAS_PROFILE_NEXT);
talents = {0,1,0};
bindingKeys = {W = "JUMP", G = "ACTIONBUTTON1", Z = "SAS_PROFILE_NEXT"};
bars[1] = spells[2];
SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher2");
editVisible = false;
SASActions_OnHide();
menuOptions[1] = "Activate 1st Specialization (1/0/0)";
selectOption(1);
fire("GOSSIP_CLOSED");
talents = {1,0,0};
local nativeSetBinding = SetBinding;
SetBinding = function(key, command)
	assert(bars[1] == spells[1]); -- Bindings are applied only after the bar.
	return nativeSetBinding(key, command);
end
tick(3);
SetBinding = nativeSetBinding;
assert(store.CurrentSet == "Brainwasher1" and bindingSaves == 1 and bindingKeys.W == "ACTIONBUTTON1");
assert(bindingKeys.F == "ACTIONBUTTON1" and bindingKeys.K == "ACTIONBUTTON1" and not bindingKeys.G);
assert(bindingKeys.Z == "SAS_PROFILE_NEXT");
assert(SAS_RestoreProfileSafely("Brainwasher1") and bindingSaves == 1);

bindingScope = 1;
SAS_SwapSet("Brainwasher2");
assert(bars[1] == spells[2] and bindingKeys.W == "ACTIONBUTTON1" and bindingSaves == 1);
bindingScope = 2;
table.insert(bindingCommands, "OTHER_ADDON");
bindingKeys.G = "OTHER_ADDON";
SAS_SwapSet("Brainwasher2");
assert(bindingKeys.W == "ACTIONBUTTON1" and bindingKeys.G == "OTHER_ADDON" and bindingSaves == 1);
bindingKeys.G, bindingKeys.M = nil, "OTHER_ADDON";
KeyBindingFrame = {IsVisible = function() return true; end};
SAS_SwapSet("Brainwasher2");
assert(bindingKeys.W == "ACTIONBUTTON1" and bindingSaves == 1);
KeyBindingFrame = nil;

failPlacement = 1;
bars[1] = spells[1];
assert(not SAS_RestoreProfileSafely("Brainwasher2"));
assert(bindingKeys.W == "ACTIONBUTTON1" and bindingSaves == 1);
failPlacement = nil;

local writesBeforeFailure = bindingWrites;
SetBinding = function(key, command)
	if bindingWrites == writesBeforeFailure + 1 then
		bindingWrites = bindingWrites + 1;
		return nil;
	end
	return nativeSetBinding(key, command);
end
SAS_SwapSet("Brainwasher2");
assert(bindingWrites > writesBeforeFailure + 2 and bindingSaves == 1);
assert(bindingKeys.W == "ACTIONBUTTON1" and bindingKeys.F == "ACTIONBUTTON1" and not bindingKeys.G);
SetBinding = nativeSetBinding;
SAS_SwapSet("Brainwasher2");
assert(bindingKeys.W == "JUMP" and bindingKeys.G == "ACTIONBUTTON1" and bindingKeys.M == "OTHER_ADDON");
assert(not bindingKeys.F and not bindingKeys.K and bindingSaves == 2);

local saveBindings = SaveBindings;
local rejectSave = true;
SaveBindings = function(scope)
	if rejectSave then rejectSave = false; error("simulated binding save failure"); end
	return saveBindings(scope);
end
SAS_SwapSet("Brainwasher1");
assert(bindingKeys.W == "JUMP" and bindingKeys.G == "ACTIONBUTTON1" and not bindingKeys.K);
assert(bindingSaves == 3);
SaveBindings = saveBindings;

store.RestoreBindings = false;
SAS_SwapSet("Brainwasher1");
assert(bindingKeys.W == "JUMP" and bindingSaves == 3);
store.RestoreBindings = true;
store.s.LegacyBindings = {[0] = {[1] = action("Heal")}};
SAS_SwapSet("LegacyBindings");
assert(bindingKeys.W == "JUMP" and bindingSaves == 3);

-- Transfer preserves disabled, empty, and omitted bars and the saved metadata.
local transferMacro = SAS_BuildActionInfo("TransferMacro", "Interface\\Icons\\Test", nil, nil, 19, nil, nil, "C2f73617920c3a1");
local superAction = SAS_BuildActionInfo("Example", "Interface\\Icons\\Test", nil, nil, 0, nil, nil, "S");
local oldAction = table.concat({"Heal", "Test", "1", ""}, string.char(183));
store.s.TransferSource = {
	[0] = {[1] = oldAction},
	[2] = {},
	[5] = {[0] = 1, [12] = transferMacro},
	[9] = {[12] = superAction},
	Bindings = {scope = 2, commands = {JUMP = true, MOVEFORWARD = true}, keys = {SPACE = "JUMP"}}
};
local exported = assert(SAS_ExportProfile("TransferSource"));
local savedWrites, savedBindingWrites, savedCreations = writes, bindingWrites, creations;
local imported = assert(SAS_ImportProfile("Imported set", string.gsub(exported, "\n", "\r\n")));
local copied = store.s[imported];
assert(copied[0][1] == oldAction and not copied[1] and next(copied[2]) == nil);
assert(copied[5][0] == 1 and copied[5][12] == transferMacro and copied[9][12] == superAction);
assert(copied.Bindings.scope == 2 and copied.Bindings.keys.SPACE == "JUMP");
assert(copied.Bindings.commands.MOVEFORWARD and SAS_ExportProfile(imported) == exported);
assert(writes == savedWrites and bindingWrites == savedBindingWrites and creations == savedCreations);
assert(not SAS_ImportProfile(imported, exported) and store.s[imported] == copied);
assert(not SAS_ImportProfile("brainwasher1", exported));
assert(not SAS_ImportProfile("Truncated", string.sub(exported, 1, -2)));
assert(not SAS_ImportProfile("Repeated", "SAS1\nB 0 0\nB 0 1\nEND"));
assert(not SAS_ImportProfile("Bad slot", "SAS1\nB 0 0\nA 121 ff\nEND"));
assert(not SAS_ImportProfile("Bad binding", "SAS1\nS 2\nK 41 42\nEND"));
assert(not SAS_ImportProfile("Invalid action", "SAS1\nB 0 0\nA 1 ff\nEND"));
assert(not SAS_ImportProfile("Extra code", exported .. "\nreturn 1"));
assert(not SAS_ImportProfile("Unknown version", string.gsub(exported, "^SAS1", "SAS2")));
assert(not SAS_ImportProfile("Oversize", string.rep("0", 262145)));
assert(not store.s.Truncated and not store.s.Repeated);

-- Exercise the editor entry point with the WoW widgets stubbed out.
local dialogWidgets = {};
local function transferWidget()
	return setmetatable({}, {__index = function(_, method)
		if method == "CreateFontString" then return transferWidget; end
		if method == "SetScript" then return function(self, key, callback) self[key] = callback; end; end
		if method == "SetText" then return function(self, value) self.text = value; end; end
		if method == "GetText" then return function(self) return self.text; end; end
		return noop;
	end});
end
local createFrame = CreateFrame;
CreateFrame = function(_, name)
	local widget = transferWidget();
	dialogWidgets[name] = widget;
	return widget;
end
SASActions_GetLoaded = function() return "TransferSource"; end
SASActions_Transfer();
CreateFrame = createFrame;
assert(dialogWidgets.SASProfileTransferCode:GetText() == exported);
dialogWidgets.SASProfileTransferName:SetText("Copied from editor");
dialogWidgets.SASProfileTransferImport.OnClick();
assert(SAS_ExportProfile("Copied from editor") == exported);
assert(writes == savedWrites and bindingWrites == savedBindingWrites and creations == savedCreations);

store = reset();
SAS_ProfilesReady();
saveFixture(store);
store.s.Alpha = {[0] = {[1] = action("Smite")}};
store.s.Zulu = {[0] = {[1] = action("Heal")}};
SAS_CycleProfile(1);
assert(store.CurrentSet == "Zulu");
SAS_CycleProfile(1);
assert(store.CurrentSet == "Alpha");
SAS_CycleProfile(-1);
assert(store.CurrentSet == "Zulu");
selectOption(2);
assert(SAS_BrainwasherPending());
SAS_CycleProfile(-1);
assert(store.CurrentSet == "Zulu" and SAS_BrainwasherPending());
SAS_AbandonBrainwasherRequest();
SAS_CycleProfile(-1);
assert(store.CurrentSet == "Brainwasher1" and bars[1].name == "Heal");

store = reset();
store.s.Existing = {[0]={[1]=action("Smite")}};
store.sets = {
	Existing = {[0] = {enable=true, [1]={"Heal", "Rank 1", nil, nil, "Test"}}},
	Legacy = {[0] = {[12]={"Heal", "Rank 1", nil, nil, "Test"}}}
};
SAS_Saved.BackUp = {snapshot = {[0]={[1]=action("Heal")}}};
SAS_Saved.debug = true;
SAS_UpgradeSets();
assert(SAS_ParseActionInfo(store.s.Existing[0][1]) == "Smite");
assert(SAS_ParseActionInfo(store.s.Legacy[0][12]) == "Heal");
assert(store.s.Legacy[0][0] == 1 and store.sets.Legacy);
local migrated = store.s.Legacy;
SAS_UpgradeSets();
assert(store.s.Legacy == migrated);
store = reset("ptBR");
SAS_ProfilesReady();
setupEditor();
assert(SAS_TEXT_LOADCURRENT == "Load Live Actions");
assert(SAS_TEXT_TRANSFER_IMPORT == "Import");
assert(BINDING_NAME_SAS_PROFILE_PREVIOUS == "Previous action set");
assert(SAS_ImportProfile("Perfil de teste", exported) == "Perfil de teste");
assert(SAS_ExportProfile("Perfil de teste") == exported);
store.s["Ações atuais"] = {[0] = {[1] = action("Smite")}};
SASActions_Load("Ações atuais");
assert(SAS_Temp[0][1] == action("Smite"));
bars[1] = spells[1];
SASActions_LoadCurrent();
SASSaveMenu_Save("Brainwasher1");
assert(store.s.Brainwasher1[0][1] == action("Heal"));
assert(string.find(table.concat(messages, "\n"), "Brainwasher1 linked to your active talents.", 1, true));

print("Passed: English UI and gossip, ANSI/UTF-8 profiles, first-time setup, DialogUI selection, rejection, timeout, verified saves, deferred restore, autosave, login, macros, key bindings, import/export, shortcuts, preflight and failure cleanup.");
