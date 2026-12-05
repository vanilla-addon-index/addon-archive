--> Library NickTag is a small library for share individual nicknames and avatars.

--> Basic Functions:
-- NickTag:SetNickname (name) -> set the player nick name, after set nicktag will broadcast the nick over addon guild channel.
-- 

local major, minor = "NickTag-1.0", 11.01
local wireVersion = 11
local namesByGuid = {}
local NickTag, oldminor = DetailsOctoLibStub:NewLibrary (major, minor)

if (not NickTag) then 
	return 
end

--> fix for old nicktag version
if (_G.DetailsOctoNickTag) then
	if (_G.DetailsOctoNickTag.OnEvent) then
		if _G.DetailsOctoNickTag.UnregisterComm then
			_G.DetailsOctoNickTag:UnregisterComm ("NickTag")
		end
		_G.DetailsOctoNickTag.OnEvent = nil
	end
end

------------------------------------------------------------------------------------------------------------------------------------------------------
--> constants

	local CONST_INDEX_NICKNAME = 1
	local CONST_INDEX_AVATAR_PATH = 2
	local CONST_INDEX_AVATAR_TEXCOORD = 3
	local CONST_INDEX_BACKGROUND_PATH = 4
	local CONST_INDEX_BACKGROUND_TEXCOORD = 5
	local CONST_INDEX_BACKGROUND_COLOR = 6
	local CONST_INDEX_REVISION = 7

	local CONST_COMM_FULLPERSONA = 1
	
	local media = [[Interface\AddOns\Details\images\]]
	DetailsOctoNICKTAG_DEFAULT_AVATAR = [[Interface\Icons\INV_Misc_QuestionMark]]
	DetailsOctoNICKTAG_DEFAULT_BACKGROUND = media .. "bar_background2.tga"
	DetailsOctoNICKTAG_DEFAULT_BACKGROUND_CORDS = {0, 1, 0, 1}
	
------------------------------------------------------------------------------------------------------------------------------------------------------
--> library stuff

	_G.DetailsOctoNickTag = NickTag --> nicktag object over global container

	local pool = {default = true} --> pointer to the cache pool and the default pool if no cache
	NickTag.debug = false

	local aceComm = DetailsOctoLibStub:GetLibrary("AceComm-3.0", true)
	if aceComm then aceComm:Embed(NickTag) end
	DetailsOctoLibStub:GetLibrary ("AceSerializer-3.0"):Embed (NickTag)
	DetailsOctoLibStub:GetLibrary ("AceTimer-3.0"):Embed (NickTag)
	local CallbackHandler = DetailsOctoLibStub:GetLibrary ("CallbackHandler-1.0")
	NickTag.callbacks = NickTag.callbacks or CallbackHandler:New (NickTag)
	
	NickTag.embeds = NickTag.embeds or {}
	local embed_functions = {
		"SetNickname",
		"SetNicknameAvatar",
		"SetNicknameBackground",
		"GetNickname",
		"GetNicknameAvatar",
		"GetNicknameBackground",
		"GetNicknameTable",
		"NickTagSetCache",
		"ResetPlayerPersona"
	}
	function NickTag:Embed (target)
		for k, v in pairs (embed_functions) do
			target[v] = self[v]
		end
		self.embeds [target] = true
		return target
	end
	
	function NickTag:Msg (...)
		if (NickTag.debug) then
			print ("|cFFFFFF00NickTag:|r", ...)
		end
	end
	
	local enUS = DetailsOctoLibStub("AceLocale-3.0"):NewLocale ("NickTag-1.0", "enUS", true)
	if (enUS) then
		enUS ["STRING_ERROR_1"] = "Your nickname is too long, max of 12 characters is allowed."
		enUS ["STRING_ERROR_2"] = "Only letters and two spaces are allowed."
		enUS ["STRING_ERROR_3"] = "You can't use the same letter three times consecutively, two spaces consecutively or more then two spaces."
		enUS ["STRING_ERROR_4"] = "Name isn't a valid string."
		enUS ["STRING_INVALID_NAME"] = "Invalid Name"
	end
	
	local ptBR = DetailsOctoLibStub("AceLocale-3.0"):NewLocale ("NickTag-1.0", "ptBR")
	if (ptBR) then
		ptBR ["STRING_ERROR_1"] = "Seu apelido esta muito longo, o maximo permitido sao 12 caracteres."
		ptBR ["STRING_ERROR_2"] = "Apenas letras, numeros e espacos sao permitidos no apelido."
		ptBR ["STRING_ERROR_3"] = "Voce nao pode usar a mesma letra mais de 2 vezes consecutivas, dois espacos consecutivos ou mais de 2 espacos."
		ptBR ["STRING_ERROR_4"] = "Nome nao eh uma string valida."
		ptBR ["STRING_INVALID_NAME"] = "Nome Invalido"
	end
	
	NickTag.background_pool = {
		{DetailsOctoNICKTAG_DEFAULT_BACKGROUND, "Default", {0, 1, 0, 1}},
		{media .. "bar_flat.tga", "Flat", {0, 1, 0, 1}},
		{media .. "bar_serenity.tga", "Serenity", {0, 1, 0, 1}},
		{media .. "bar_skyline.tga", "Skyline", {0, 1, 0, 1}},
		{media .. "bar4_glass.tga", "Glass", {0, 1, 0, 1}},
	}

	NickTag.avatar_pool = {
		{DetailsOctoNICKTAG_DEFAULT_AVATAR, "Default"},
		{[[Interface\Icons\Ability_Hunter_AimedShot]], "Hunter"},
		{[[Interface\Icons\Ability_Warrior_BattleShout]], "Warrior"},
		{[[Interface\Icons\Spell_Holy_HolyBolt]], "Paladin"},
		{[[Interface\Icons\Spell_Nature_Lightning]], "Shaman"},
		{[[Interface\Icons\Spell_Frost_FrostBolt02]], "Mage"},
		{[[Interface\Icons\Ability_Stealth]], "Rogue"},
		{[[Interface\Icons\Spell_Holy_Renew]], "Priest"},
		{[[Interface\Icons\Spell_Shadow_ShadowBolt]], "Warlock"},
		{[[Interface\Icons\Spell_Nature_Regeneration]], "Druid"},
	}
------------------------------------------------------------------------------------------------------------------------------------------------------
--> send and receive functions

	function NickTag:OnReceiveComm (prefix, data, channel, source)
	
		if channel ~= "GUILD" or type(source) ~= "string" then return end
		source = source:gsub("%-.*$", "")
		if source == "" or source == UnitName("player") then return end

		local ok, kind, guid, persona, version, characterName = NickTag:Deserialize(data)
		if not ok or kind ~= CONST_COMM_FULLPERSONA or version ~= wireVersion or type(persona) ~= "table" then return end
		if characterName and characterName ~= source then return end
		local nickname = persona[CONST_INDEX_NICKNAME]
		if not NickTag:CheckName(nickname) then return end

		local stored = NickTag:GetNicknameTable(source) or NickTag:Create(source)
		stored[CONST_INDEX_NICKNAME] = nickname
		stored[CONST_INDEX_REVISION] = tonumber(persona[CONST_INDEX_REVISION]) or 0
		if type(guid) == "string" and guid ~= "" and guid ~= UnitGUID("player") then
			namesByGuid[guid] = source
		end
	end

	if aceComm then NickTag:RegisterComm ("NickTag", "OnReceiveComm") end
	
	--frame for listening to event
	NickTag.EventFrame = NickTag.EventFrame or CreateFrame ("frame")
	NickTag.EventFrame.InfoSendCooldown = 0
	
	function NickTag.OnEvent()
		local frame = NickTag.EventFrame
		if not frame.ScheduledSend then
			frame.ScheduledSend = NickTag:ScheduleTimer("SendPersona", math.max(2, frame.InfoSendCooldown - time()))
		end
	end

	NickTag.EventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
	NickTag.EventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
	NickTag.EventFrame:RegisterEvent("PLAYER_GUILD_UPDATE")
	NickTag.EventFrame:RegisterEvent("PLAYER_LOGIN")
	NickTag.EventFrame:SetScript("OnEvent", NickTag.OnEvent)

	--send the persona in the guild comm chanel
	function NickTag:SendPersona()

		local frame = NickTag.EventFrame
		if frame.ScheduledSend then
			NickTag:CancelTimer(frame.ScheduledSend, true)
			frame.ScheduledSend = nil
		end
		NickTag.send_scheduled = false
		if not NickTag.SendCommMessage then return end

		local name = UnitName("player")
		local guid = UnitGUID("player")
		if not name or type(guid) ~= "string" or guid == "" or not IsInGuild() then return end
		local persona = NickTag:GetNicknameTable(name, true)
		if not persona then return end
		local nickname = persona[CONST_INDEX_NICKNAME]
		if not NickTag:CheckName(nickname) then nickname = name end

		frame.InfoSendCooldown = time() + 29
		namesByGuid[guid] = name
		local identity = {[CONST_INDEX_NICKNAME] = nickname, [CONST_INDEX_REVISION] = persona[CONST_INDEX_REVISION] or 0}
		NickTag:SendCommMessage("NickTag", NickTag:Serialize(CONST_COMM_FULLPERSONA, guid, identity, wireVersion, name), "GUILD")

	end

------------------------------------------------------------------------------------------------------------------------------------------------------
--> cache stuff

	--> this will clear the information about the player within nicktag cache
	function NickTag:ResetPlayerPersona()
		local playerName = UnitName ("player")
		
		if (playerName) then
			local playerPersona = NickTag:GetNicknameTable (playerName)
			if (playerPersona) then
				playerPersona [CONST_INDEX_NICKNAME] = playerName
				playerPersona [CONST_INDEX_AVATAR_PATH] = false
				playerPersona [CONST_INDEX_AVATAR_TEXCOORD] = false
				playerPersona [CONST_INDEX_BACKGROUND_PATH] = false
				playerPersona [CONST_INDEX_BACKGROUND_TEXCOORD] = false
				playerPersona [CONST_INDEX_BACKGROUND_COLOR] = false
				playerPersona [CONST_INDEX_REVISION] = playerPersona [CONST_INDEX_REVISION] + 1
				
				C_Timer.After (1, NickTag.SendPersona)
			end
		end
	end
	
	--> reset cache
	function NickTag:ResetCache()
	
		local playerName = UnitName ("player")
		
		if (playerName) then
			local player = NickTag:GetNicknameTable (playerName)
			if (player and pool.last_version == wireVersion) then
				for thisPlayerName, _ in pairs (pool) do
					if (thisPlayerName ~= playerName) then
						pool [thisPlayerName] = nil
					end
				end
				--vardump (pool)
			else
				table.wipe (pool)
			end
			
			pool.nextreset = time() + (60*60*24*15) --> 15 days or 1296000 seconds
			pool.last_version = wireVersion
		else
			--> sometimes player guid isn't available right after logon, so, just schedule until it become available.
			NickTag:ScheduleTimer ("ResetCache", 0.3)
		end
	end
	
	function NickTag:NickTagSetCache (_table)
		if (not pool.default) then
			return table.wipe (_table)
		end
		
		pool = _table
		
		if (not pool.nextreset) then
			pool.nextreset = time() + (60*60*24*15)
		end
		if (not pool.last_version) then
			pool.last_version = wireVersion
		end
		if (pool.last_version < wireVersion) then
			pool.nextreset = 1
		end
		if (time() > pool.nextreset) then
			NickTag:ResetCache()
		end
	end

------------------------------------------------------------------------------------------------------------------------------------------------------
--> basic functions

	--> trim from from http://lua-users.org/wiki/StringTrim
	function trim (s)
		local from = s:match"^%s*()"
		return from > #s and "" or s:match(".*%S", from)
	end
	--
	local titlecase = function (first, rest)
		return first:upper()..rest:lower()
	end
	--
	local have_repeated = false
	local count_spaces = 0
	local check_repeated = function (char) 
		if (char == "  ") then
			have_repeated = true
		elseif (string.len (char) > 2) then
			have_repeated = true
		elseif (char == " ") then
			count_spaces = count_spaces + 1
		end
	end

	
	--> we need to keep game smooth checking and formating nicknames.
	--> SetNickname and names comming from other player need to be check.
	function NickTag:CheckName (name)
		
		--> as nicktag only work internally in the guild, we think that is not necessary a work filter to avoid people using bad language.
		
		if (type (name) ~= "string") then
			return false, DetailsOctoLibStub ("AceLocale-3.0"):GetLocale ("NickTag-1.0")["STRING_ERROR_4"] --> error 4 = name isn't a valid string
		end
		
		name = trim (name)
		
		--> limit nickname to 12 characters, same as wow.
		local len = string.len (name)
		if (len > 12) then
			return false, DetailsOctoLibStub ("AceLocale-3.0"):GetLocale ("NickTag-1.0")["STRING_ERROR_1"] --> error 1 = nickname is too long, max of 12 characters.
		end
		
		--> check if contain any non allowed characters, by now only accpet letters, numbers and spaces.
		--> by default wow do not accetp spaces, but here will allow.
		--> tested over lua 5.2 and this capture was okey with accents, not sure why inside wow this doesn't work.
		local notallow = string.find (name, "[^a-zA-Z�������%s]")
		if (notallow) then
			return false, DetailsOctoLibStub ("AceLocale-3.0"):GetLocale ("NickTag-1.0")["STRING_ERROR_2"] --> error 2 = nickname only support letters, numbers and spaces.
		end
		
		--> check if there is sequencial repeated characters, like "Jasooon" were repeats 3 times the "o" character.
		--> got this from http://stackoverflow.com/questions/15608299/lua-pattern-matching-repeating-character
		have_repeated = false
		count_spaces = 0
		string.gsub (name, '.', '\0%0%0'):gsub ('(.)%z%1','%1'):gsub ('%z.([^%z]+)', check_repeated)
		if (count_spaces > 2) then
			have_repeated = true
		end
		if (have_repeated) then
			return false, DetailsOctoLibStub ("AceLocale-3.0"):GetLocale ("NickTag-1.0")["STRING_ERROR_3"] --> error 3 = cant use the same letter three times consecutively, 2 spaces consecutively or 3 or more spaces.
		end
		
		return true
	end

	--> set the "player" nickname and schedule for send updated persona
	function NickTag:SetNickname (name)
	
		--> check data before
		assert (type (name) == "string", "NickTag 'SetNickname' expects a string on #1 argument.")
		
		--> check if the nickname is okey to allowed to use.
		local okey, errortype = NickTag:CheckName (name)
		if (not okey) then
			NickTag:Msg ("SetNickname() invalid name ", name)
			return false, errortype
		end
		
		--> here we format the text to match titles, e.g converts name like "JASON NICKSHOW" into "Jason Nickshow". 
		name = name:gsub ("(%a)([%w_']*)", titlecase)
		
		local playerName = UnitName ("player")
		
		--> get the full nick table.
		local nickTable = NickTag:GetNicknameTable (playerName)
		if (not nickTable) then
			nickTable = NickTag:Create (playerName, true)
		end
		
		--> change the nickname for the player nick table.
		if (nickTable [CONST_INDEX_NICKNAME] ~= name) then
			nickTable [CONST_INDEX_NICKNAME] = name
			
			--increase the table revision
			NickTag:IncRevision()
			
			--> send the update for script which need it.
			NickTag.callbacks:Fire ("NickTag_Update", CONST_INDEX_NICKNAME)
			
			--> schedule a update for revision and broadcast full persona.
			--> this is a kind of protection for scripts which call SetNickname, SetColor and SetAvatar one after other, so scheduling here avoid three revisions upgrades and 3 broadcasts to the guild.			
			if (not NickTag.send_scheduled) then
				NickTag.send_scheduled = true
				NickTag:ScheduleTimer ("SendPersona", 1)
			end
			
		else
			NickTag:Msg ("SetNickname() name is the same on the pool ", name, nickTable [CONST_INDEX_NICKNAME])
		end
		
		return true
	end
	
	function NickTag:SetNicknameAvatar (texture, l, r, t, b)

		if (l == nil) then
			l, r, t, b = 0, 1, 0, 1
		elseif (type (l) == "table") then
			l, r, t, b = unpack (l)
		end
		
		--> check data before
		assert (texture and l and r and t and b, "NickTag 'SetNicknameAvatar' bad format. Usage NickTag:SetAvatar (texturepath [, L, R, T, B] or texturepath [, {L, R, T, B}])")
		
		local playerName = UnitName ("player")
		
		local nickTable = NickTag:GetNicknameTable (playerName)
		if (not nickTable) then
			nickTable = NickTag:Create (playerName, true)
		end
		
		if (nickTable [CONST_INDEX_AVATAR_PATH] ~= texture) then
			nickTable [CONST_INDEX_AVATAR_PATH] = texture
			
			--increase the table revision
			NickTag:IncRevision()
			
			--> by default, CONST_INDEX_AVATAR_TEXCOORD comes as boolean false
			if (type (nickTable [CONST_INDEX_AVATAR_TEXCOORD]) == "boolean") then
				nickTable [CONST_INDEX_AVATAR_TEXCOORD] = {}
			end
			
			nickTable [CONST_INDEX_AVATAR_TEXCOORD][1] = l
			nickTable [CONST_INDEX_AVATAR_TEXCOORD][2] = r
			nickTable [CONST_INDEX_AVATAR_TEXCOORD][3] = t
			nickTable [CONST_INDEX_AVATAR_TEXCOORD][4] = b
			
			NickTag.callbacks:Fire ("NickTag_Update", CONST_INDEX_AVATAR_PATH)
			
			if (not NickTag.send_scheduled) then
				NickTag.send_scheduled = true
				NickTag:ScheduleTimer ("SendPersona", 1)
			end
		end

		return true
	end
	
	--> set the background
	function NickTag:SetNicknameBackground (path, texcoord, color, silent)
	
		if (not silent) then
			assert (type (path) == "string", "NickTag 'SetNicknameBackground' expects a string on #1 argument.")
		else
			if (type (path) ~= "string") then
				return
			end
		end
	
		if (not texcoord) then
			texcoord = {0, 1, 0, 1}
		end
		
		if (not color) then
			color = {1, 1, 1}
		end
	
		local playerName = UnitName ("player")
		
		local nickTable = NickTag:GetNicknameTable (playerName)
		if (not nickTable) then
			nickTable = NickTag:Create (playerName, true)
		end
	
		local need_sync = false
		if (nickTable [CONST_INDEX_BACKGROUND_PATH] ~= path) then
			nickTable [CONST_INDEX_BACKGROUND_PATH] = path
			need_sync = true
		end
		
		if (nickTable [CONST_INDEX_BACKGROUND_TEXCOORD] ~= texcoord) then
			nickTable [CONST_INDEX_BACKGROUND_TEXCOORD] = texcoord
			need_sync = true
		end
		
		if (nickTable [CONST_INDEX_BACKGROUND_COLOR] ~= color) then
			nickTable [CONST_INDEX_BACKGROUND_COLOR] = color
			need_sync = true
		end
		
		if (need_sync) then
		
			--increase the table revision
			NickTag:IncRevision()
		
			NickTag.callbacks:Fire ("NickTag_Update", CONST_INDEX_BACKGROUND_PATH)
			
			if (not NickTag.send_scheduled) then
				NickTag.send_scheduled = true
				NickTag:ScheduleTimer ("SendPersona", 1)
			end
		end
		
		return true
	end	

	function NickTag:GetNickname (playerName, default, silent)
		if (not silent) then
			assert (type (playerName) == "string", "NickTag 'GetNickname' expects a string or string on #1 argument.")
		end
		
		local _table = pool [namesByGuid[playerName] or playerName]
		if (not _table) then
			return default or nil
		end
		return _table [CONST_INDEX_NICKNAME] or default or nil
	end
	
	--> return the avatar and the texcoord.
	function NickTag:GetNicknameAvatar (playerName, default, silent)
		if (not silent) then
			assert (type (playerName) == "string", "NickTag 'GetNicknameAvatar' expects a string or string on #1 argument.")
		end
		
		local _table = pool [namesByGuid[playerName] or playerName]
		
		if (not _table and default) then
			return default, {0, 1, 0, 1}
		elseif (not _table) then
			return "", {0, 1, 0, 1}
		end
		local path = _table[CONST_INDEX_AVATAR_PATH]
		if type(path) == "string" and path:find([[Interface\EncounterJournal\]], 1, true) then
			return default or DetailsOctoNICKTAG_DEFAULT_AVATAR, {0, 1, 0, 1}
		end
		return path or default or "", _table[CONST_INDEX_AVATAR_TEXCOORD] or {0, 1, 0, 1}
	end

	function NickTag:GetNicknameBackground (playerName, default_path, default_texcoord, default_color, silent)
		if (not silent) then
			assert (type (playerName) == "string", "NickTag 'GetNicknameBackground' expects a string or string on #1 argument.")
		end
		
		local _table = pool [namesByGuid[playerName] or playerName]
		if (not _table) then
			return default_path, default_texcoord, default_color
		end
		local path = _table[CONST_INDEX_BACKGROUND_PATH]
		if type(path) == "string" and path:find([[Interface\PetBattles\]], 1, true) then
			return default_path or DetailsOctoNICKTAG_DEFAULT_BACKGROUND, default_texcoord or DetailsOctoNICKTAG_DEFAULT_BACKGROUND_CORDS, _table[CONST_INDEX_BACKGROUND_COLOR] or default_color
		end
		return path or default_path, _table[CONST_INDEX_BACKGROUND_TEXCOORD] or default_texcoord, _table[CONST_INDEX_BACKGROUND_COLOR] or default_color
	end
	
	--> get the full nicktag table 
	function NickTag:GetNicknameTable (playerName, silent)
		--> check data before
		if (not silent) then
			assert (type (playerName) == "string", "NickTag 'GetNicknameTable' expects a string on #1 argument.")
		else
			if (not playerName or type (playerName) ~= "string") then
				return
			end
		end
		
		return pool [namesByGuid[playerName] or playerName]
	end

------------------------------------------------------------------------------------------------------------------------------------------------------
--> internal functions
	
	--> create a empty nick table for the player
	function NickTag:Create (playerName, isSelf)
		--> check data before
		assert (type (playerName) == "string", "NickTag 'Create' expects a string on #1 argument.")
		
		--> check if alredy exists
		local alredyHave = pool [playerName]
		if (alredyHave) then
			return alredyHave
		end
		
		--> create the table: 
		local newTable = { 
			UnitName ("player"), --[1] player nickname
			false, --[2] avatar texture path
			false, --[3] avatar texture coord
			false, --[4] background texture path
			false, --[5] background texcoord
			false, --[6] background color
			1 --[7] revision
		}
		
		--> if not my persona, set revision to 0, this make always get update after creation
		if (not isSelf) then
			newTable [CONST_INDEX_REVISION] = 0
		end
		
		pool [playerName] = newTable
		return newTable
	end

	--> inc the revision of the player persona after update nick or avatar
	function NickTag:IncRevision()
		local playerName = UnitName ("player")
		local nickTable = NickTag:GetNicknameTable (playerName)
		if (not nickTable) then
			nickTable = NickTag:Create (playerName, true)
		end
		
		nickTable [CONST_INDEX_REVISION] = nickTable [CONST_INDEX_REVISION] + 1
		
		return true
	end

	--> convert GUID into serial number (deprecated, it uses player name - realm name)
	function NickTag:GetSerial (serial, silent)
		return 0
	end
	
	--> choose avatar window
do
	local avatar_pick_frame = CreateFrame ("frame", "DetailsOctoAvatarPickFrame", UIParent)
	avatar_pick_frame:SetFrameStrata ("DIALOG")
	avatar_pick_frame:SetBackdrop ({bgFile = [[Interface\FrameGeneral\UI-Background-Marble]], edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]], tile = true, tileSize = 256, edgeSize = 32,	insets = {left = 11, right = 12, top = 12, bottom = 11}})
	avatar_pick_frame:SetBackdropColor (.3, .3, .3, .9)
	avatar_pick_frame:SetWidth (292)
	avatar_pick_frame:SetHeight (170)
	
	avatar_pick_frame.selected_avatar = 1
	avatar_pick_frame.selected_background = 1
	avatar_pick_frame.selected_color = {1, 1, 1}
	avatar_pick_frame.selected_texcoord = {0, 1, 0, 1}
	
	avatar_pick_frame:SetPoint ("center", UIParent, "center", 200, 0)
	---
		local avatar_texture = avatar_pick_frame:CreateTexture ("DetailsOctoAvatarPickFrameAvatarPreview", "overlay")
		avatar_texture:SetPoint ("topleft", avatar_pick_frame, "topleft", 18, -16)
		avatar_texture:SetSize(24, 24)
		avatar_texture:SetTexture (DetailsOctoNICKTAG_DEFAULT_AVATAR)
		--
		local background_texture = avatar_pick_frame:CreateTexture ("DetailsOctoAvatarPickFrameBackgroundPreview", "artwork")
		background_texture:SetPoint ("topleft", avatar_pick_frame, "topleft", 14, -12)
		background_texture:SetWidth (264)
		background_texture:SetHeight (32)
		background_texture:SetTexture (NickTag.background_pool[1][1])
		background_texture:SetTexCoord (unpack (NickTag.background_pool[1][3]))
		--
		local name = avatar_pick_frame:CreateFontString ("DetailsOctoAvatarPickFrameName", "overlay", "GameFontHighlight")
		name:SetPoint ("left", avatar_texture, "right", 8, 0)
		name:SetText (UnitName ("player"))
	---

	local OnClickFunction = function (button)
		button = button or this
		if not button or not button.IconID then return end
		if (button.isAvatar) then
			local avatar = NickTag.avatar_pool [button.IconID]
			_G.DetailsOctoAvatarPickFrameAvatarPreview:SetTexture ( avatar [1] )
			avatar_pick_frame.selected_avatar = avatar [1]
		elseif (button.isBackground) then
			local background = NickTag.background_pool [button.IconID]
			_G.DetailsOctoAvatarPickFrameBackgroundPreview:SetTexture ( background [1] )
			_G.DetailsOctoAvatarPickFrameBackgroundPreview:SetTexCoord (unpack (background [3]))
			avatar_pick_frame.selected_background = background [1]
			avatar_pick_frame.selected_texcoord = background [3]
		end
	end
	
	local selectedColor = function()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		background_texture:SetVertexColor (r, g, b)
		avatar_pick_frame.selected_color[1] = r
		avatar_pick_frame.selected_color[2] = g
		avatar_pick_frame.selected_color[3] = b
	end
	
	local okey = CreateFrame ("button", "DetailsOctoAvatarPickFrameAccept", avatar_pick_frame, "OptionsButtonTemplate")
	okey:SetPoint ("bottomright", avatar_pick_frame, "bottomright", -14, 12)
	okey:SetSize(84, 22)
	okey:SetText ("Accept")
	okey:SetFrameLevel (avatar_pick_frame:GetFrameLevel()+2)
	okey:SetScript ("OnClick", function (self) 
		avatar_pick_frame:Hide()
		if (avatar_pick_frame.callback) then
			avatar_pick_frame.callback (avatar_pick_frame.selected_avatar, {0, 1, 0, 1}, avatar_pick_frame.selected_background, avatar_pick_frame.selected_texcoord, avatar_pick_frame.selected_color)
		end
	end)
	local change_color = CreateFrame ("button", "DetailsOctoAvatarPickFrameColor", avatar_pick_frame, "OptionsButtonTemplate")
	change_color:SetPoint ("bottomright", avatar_pick_frame, "bottomright", -104, 12)
	change_color:SetSize(84, 22)
	change_color:SetText ("Color")
	change_color:SetFrameLevel (avatar_pick_frame:GetFrameLevel()+2)
	
	change_color:SetScript ("OnClick", function (self) 
		ColorPickerFrame.func = selectedColor
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame:SetParent (avatar_pick_frame)
		ColorPickerFrame:SetColorRGB (_G.DetailsOctoAvatarPickFrameBackgroundPreview:GetVertexColor())
		ColorPickerFrame:ClearAllPoints()
		ColorPickerFrame:SetPoint ("left", avatar_pick_frame, "right", 0, -10)
		ColorPickerFrame:Show()
	end)
	
	local reset = CreateFrame("Button", "DetailsOctoAvatarPickFrameReset", avatar_pick_frame, "OptionsButtonTemplate")
	reset:SetSize(84, 22)
	reset:SetPoint("BOTTOMLEFT", avatar_pick_frame, "BOTTOMLEFT", 14, 12)
	reset:SetText("Reset")
	reset:SetScript("OnClick", function()
		avatar_pick_frame:SetAvatar(1)
		avatar_texture:SetTexCoord(0, 1, 0, 1)
		avatar_pick_frame:SetBackground(1)
		avatar_pick_frame.selected_texcoord = DetailsOctoNICKTAG_DEFAULT_BACKGROUND_CORDS
		avatar_pick_frame:SetColor(1, 1, 1)
	end)

	local function CreateChoice(choice, index, isAvatar, width, height, x, y)
		local button = CreateFrame("Button", nil, avatar_pick_frame)
		button:SetSize(width, height)
		button:SetPoint("TOPLEFT", avatar_pick_frame, "TOPLEFT", x, y)
		button.IconID = index
		button.isAvatar = isAvatar
		button.isBackground = not isAvatar
		button:SetScript("OnClick", OnClickFunction)
		DetailsOctoCompat.ApplyButtonTexture(button, "Normal", choice[1])
		DetailsOctoCompat.ApplyButtonTexture(button, "Pushed", choice[1])
		DetailsOctoCompat.ApplyButtonTexture(button, "Highlight", choice[1], "ADD")
	end

	for index, choice in ipairs(NickTag.avatar_pool) do
		local offset = index - 1
		CreateChoice(choice, index, true, 24, 24, 14 + (offset % 5) * 30, -56 - math.floor(offset / 5) * 30)
	end
	for index, choice in ipairs(NickTag.background_pool) do
		CreateChoice(choice, index, false, 100, 12, 178, -56 - (index - 1) * 16)
	end

	function avatar_pick_frame:SetAvatar (n)
		if (type (n) ~= "number") then
			n = 1
		end
		if (n > #NickTag.avatar_pool) then
			n = 1
		end
		local avatar = NickTag.avatar_pool [n]
		_G.DetailsOctoAvatarPickFrameAvatarPreview:SetTexture ( avatar [1] )
		avatar_pick_frame.selected_avatar = avatar [1]
	end
	function avatar_pick_frame:SetBackground (n)
		if (type (n) ~= "number") then
			n = 1
		end
		if (n > #NickTag.background_pool) then
			n = 1
		end
		local background = NickTag.background_pool [n]
		_G.DetailsOctoAvatarPickFrameBackgroundPreview:SetTexture ( background [1] )
		_G.DetailsOctoAvatarPickFrameBackgroundPreview:SetTexCoord (unpack (background [3]))
		_G.DetailsOctoAvatarPickFrameBackgroundPreview:SetVertexColor (unpack (avatar_pick_frame.selected_color))
		avatar_pick_frame.selected_background = background [1]
	end
	function avatar_pick_frame:SetColor (r, g, b)
		if (type (r) ~= "number" or r > 1) then
			r = 1
		end
		if (type (g) ~= "number" or g > 1) then
			g = 1
		end
		if (type (b) ~= "number" or b > 1) then
			b = 1
		end
		_G.DetailsOctoAvatarPickFrameBackgroundPreview:SetVertexColor (r, g, b)
		avatar_pick_frame.selected_color[1] = r
		avatar_pick_frame.selected_color[2] = g
		avatar_pick_frame.selected_color[3] = b
	end
	
	avatar_pick_frame:SetScript("OnShow", function()
		local player = UnitName("player")
		local avatar, avatarCoords = NickTag:GetNicknameAvatar(player, DetailsOctoNICKTAG_DEFAULT_AVATAR, true)
		local background, coords, color = NickTag:GetNicknameBackground(player, DetailsOctoNICKTAG_DEFAULT_BACKGROUND, DetailsOctoNICKTAG_DEFAULT_BACKGROUND_CORDS, {1, 1, 1}, true)
		name:SetText(NickTag:GetNickname(player, player, true))
		avatar_texture:SetTexture(avatar)
		avatar_texture:SetTexCoord(unpack(avatarCoords))
		background_texture:SetTexture(background)
		background_texture:SetTexCoord(unpack(coords))
		background_texture:SetVertexColor(unpack(color))
		avatar_pick_frame.selected_avatar = avatar
		avatar_pick_frame.selected_background = background
		avatar_pick_frame.selected_texcoord = coords
		avatar_pick_frame.selected_color = {color[1], color[2], color[3]}
	end)

	avatar_pick_frame:Hide()
end
