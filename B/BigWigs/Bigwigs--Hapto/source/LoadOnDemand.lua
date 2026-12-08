------------------------------
--      Are you local?      --
------------------------------
local BZ = AceLibrary("Babble-Zone-2.2")

local withcore = {}
local inzone = {}
local zonelist = {}

local bwAvReboot = nil
local bwAbReboot = nil

local function Split(str, sep)
	local x, y = string.find(str, sep) or 0, string.len(sep) or 1
	return tonumber(string.sub(str, 1, x - 1)) or string.sub(str, 1, x - 1), tonumber(string.sub(str, x + y)) or string.sub(str, x + y)
end

local function Trim(str)
	str = string.gsub(str, "^%s*", "")
	str = string.gsub(str, "%s*$", "")
	return str
end

local function Explode(str, sep)
	local a, b = Split(str, sep)
	if not b or b == "" then
		return Trim(a)
	end
	if not string.find(b, sep) then
		return Trim(a), Trim(b)
	end
	return Trim(a), Explode(b, sep)
end

------------------------------
--    Addon Declaration     --
------------------------------

BigWigsLoD = AceLibrary("AceAddon-2.0"):new("AceEvent-2.0")

------------------------------
--      Initialization      --
------------------------------

function BigWigsLoD:OnInitialize()
	self:InitializeLoD()
	-- list the packs in the options right away, even while the core is disabled (solo)
	BigWigs:CreateLoDMenu()
end

function BigWigsLoD:OnEnable()

	self:RegisterEvent("BigWigs_CoreEnabled")

	self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:RegisterEvent("CHAT_MSG_SYSTEM")
	self:RegisterEvent("BigWigs_JoinedGroup")
	self:RegisterEvent("BigWigs_LeftGroup")

	if AceLibrary("AceEvent-2.0"):IsFullyInitialized() then
		self:ZONE_CHANGED_NEW_AREA()
	else
		-- AceEvent keeps one handler per event, so a second RegisterEvent for
		-- AceEvent_FullyInitialized would replace this one (it used to, which
		-- skipped the login zone check). ZONE_CHANGED_NEW_AREA covers AV/AB too.
		self:RegisterEvent("AceEvent_FullyInitialized", "ZONE_CHANGED_NEW_AREA")
	end
end

-- Login, /reload and instance transfers: load the zone's module pack as early
-- as possible, before boss syncs from the raid arrive.
function BigWigsLoD:PLAYER_ENTERING_WORLD()
	self:LoadZone(GetRealZoneText())
	self:WarnMissingPacks()
end

------------------------------
--   Missing packs warning  --
------------------------------

-- Every raid module pack shipped in BigWigs\Raids. Keep in sync with the
-- Raids\<X>\BigWigs_<X>.toc files (tools\link-lod-addons.bat links them all).
local expectedPacks = {
	"BigWigs_AQ20", "BigWigs_AQ40", "BigWigs_BWL", "BigWigs_BlackMorass",
	"BigWigs_DireMaul", "BigWigs_EmeraldSanctum", "BigWigs_Karazhan",
	"BigWigs_KarazhanUpper", "BigWigs_MC", "BigWigs_Naxxramas", "BigWigs_Onyxia",
	"BigWigs_TMH", "BigWigs_UBRS", "BigWigs_ZG",
}

local packsWarned = nil

-- Packs the game doesn't see (link script not run, or run before a pack was
-- added), and packs switched off in the AddOns list.
function BigWigsLoD:FindMissingPacks()
	local present = {}
	for i = 1, GetNumAddOns() do
		local name, _, _, enabled = GetAddOnInfo(i)
		if name then present[name] = enabled and true or false end
	end
	local missing, disabled = {}, {}
	for _, pack in ipairs(expectedPacks) do
		if present[pack] == nil then
			table.insert(missing, pack)
		elseif present[pack] == false then
			table.insert(disabled, pack)
		end
	end
	return missing, disabled
end

StaticPopupDialogs["BIGWIGS_LOD_MISSING"] = {
	text = "%s",
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

-- How the game can see the packs: through the DucielPerf DLL's "Nested addon
-- folders" setting (0.9.28+, DucielPerf_GetNestedAddons) or through the folder
-- links made by tools\link-lod-addons.bat. Returns the fix to show.
local function packsFix()
	local bat = "double-click\nInterface\\AddOns\\BigWigs\\tools\\link-lod-addons.bat"
	if type(DucielPerf_GetNestedAddons) == "function" then
		local ok, info = pcall(DucielPerf_GetNestedAddons)
		if ok and type(info) == "table" and info.on and info.active then
			-- on and active this login, yet packs are missing: the links are the way
			return "To fix it: close the game, " .. bat .. "\nthen start the game again.",
				"double-click BigWigs\\tools\\link-lod-addons.bat and restart the game"
		end
		if ok and type(info) == "table" and info.on then
			-- setting just turned on: it takes effect at the next login to the account
			return "DucielPerf's \"Nested addon folders\" is on: log out to the login\n" ..
				"screen and back in (a /reload is not enough).\n\nOr close the game and " .. bat .. "\nthen start the game again.",
				"log out and back in (DucielPerf nested addon folders), or run BigWigs\\tools\\link-lod-addons.bat"
		end
		return "Either turn on DucielPerf's \"Nested addon folders\"\n" ..
			"(settings window, Features tab) and log out and back in,\n\nor close the game and " .. bat .. "\nthen start the game again.",
			"turn on DucielPerf's \"Nested addon folders\" and relog, or run BigWigs\\tools\\link-lod-addons.bat"
	end
	return "To fix it: close the game, " .. bat .. "\nthen start the game again.",
		"double-click BigWigs\\tools\\link-lod-addons.bat and restart the game"
end

function BigWigsLoD:WarnMissingPacks()
	if packsWarned then return end
	packsWarned = true

	local missing, disabled = self:FindMissingPacks()
	if table.getn(missing) == 0 and table.getn(disabled) == 0 then return end

	local text
	local fixPopup, fixChat = packsFix()
	if table.getn(missing) > 0 then
		if table.getn(missing) == table.getn(expectedPacks) then
			text = "|cffff8080BigWigs: boss modules are not installed.|r\n\n" ..
				"BigWigs will show no boss timers or warnings in raids and dungeons.\n\n"
		else
			text = "|cffff8080BigWigs: some boss modules are not installed.|r\n\n" ..
				"Missing: " .. table.concat(missing, ", ") .. "\n\n"
		end
		text = text .. fixPopup
	else
		text = "|cffff8080BigWigs: some boss modules are disabled.|r\n\n" ..
			"Disabled: " .. table.concat(disabled, ", ") .. "\n\n" ..
			"Enable them in the AddOns list on the character screen."
	end

	-- also in chat, in case the popup is missed
	DEFAULT_CHAT_FRAME:AddMessage("|cffff8080BigWigs|r: " ..
		(table.getn(missing) > 0 and ("missing boss module packs: " .. table.concat(missing, ", ") ..
			". Fix: " .. fixChat .. ".")
		or ("disabled boss module packs: " .. table.concat(disabled, ", ") .. ".")))
	StaticPopup_Show("BIGWIGS_LOD_MISSING", text)
end

------------------------------
--     Event Handlers       --
------------------------------

function BigWigsLoD:BigWigs_CoreEnabled()

	local loaded = false
	for k, v in pairs(withcore) do
		if not IsAddOnLoaded(v) then
			loaded = true
			LoadAddOn(v)
		end
	end

	withcore = {}

	-- Fire an event to have the target monitor check its stuff
	if loaded then
		self:TriggerEvent("BigWigs_ModulePackLoaded")
	end
end

function BigWigsLoD:ZONE_CHANGED_NEW_AREA()
	self:LoadZone(GetRealZoneText())

	if GetZoneText() == "The Black Morass" or GetZoneText() == "Dire Maul" or GetZoneText() == "Stratholme" then
		BigWigs:ToggleActive(true)
	end

	if GetZoneText() == "Alterac Valley" and not BigWigs:IsModuleActive("Alterac Valley", "Alterac Valley") then
		BigWigs:EnableModule("Alterac Valley", "Alterac Valley")
		bwAvReboot = true
	end

	if GetZoneText() == "Alterac Valley" and BigWigs:IsModuleActive("Alterac Valley", "Alterac Valley") and bwAvReboot == true then
		self:TriggerEvent("BigWigs_RebootModule", "Alterac Valley", "Alterac Valley")
		bwAvReboot = nil
	end

	if GetZoneText() == "Arathi Basin" and not BigWigs:IsModuleActive("Arathi Basin", "Arathi Basin") then
		BigWigs:EnableModule("Arathi Basin", "Arathi Basin")
		bwAbReboot = true
	end

	if GetZoneText() == "Arathi Basin" and BigWigs:IsModuleActive("Arathi Basin", "Arathi Basin") and bwAbReboot == true then
		self:TriggerEvent("BigWigs_RebootModule", "Arathi Basin", "Arathi Basin")
		bwAbReboot = nil
	end
end

function BigWigsLoD:MINIMAP_ZONE_CHANGED()
	if GetZoneText() == "Alterac Valley" then
		BigWigsLoD:ZONE_CHANGED_NEW_AREA()
	end

	if GetZoneText() == "Arathi Basin" then
		BigWigsLoD:ZONE_CHANGED_NEW_AREA()
	end
end

function BigWigsLoD:CHAT_MSG_SYSTEM(msg)
	if string.find(msg, "^" .. ERR_RAID_YOU_LEFT) then
		self:TriggerEvent("BigWigs_LeftGroup")
	elseif string.find(msg, ERR_RAID_YOU_JOINED) then
		self:TriggerEvent("BigWigs_JoinedGroup")
	end
end

function BigWigsLoD:BigWigs_JoinedGroup()
	BigWigs:ToggleActive(true)
end

function BigWigsLoD:BigWigs_LeftGroup()
	BigWigs:ToggleActive(false)
end

------------------------------
--     Utility Functions    --
------------------------------

-- Every LoD addon with "## X-BigWigs-LoadInZone: Zone A, Zone B" is loaded the
-- first time the player enters one of those zones. The first zone listed is
-- the options group the pack's modules register under (see Core CreateLoDMenu).
function BigWigsLoD:InitializeLoD()
	local numAddons = GetNumAddOns()
	local found = 0
	for i = 1, numAddons do
		if not IsAddOnLoaded(i) and IsAddOnLoadOnDemand(i) then
			local meta = GetAddOnMetadata(i, "X-BigWigs-LoadInZone")
			if meta then
				found = found + 1
				local zones = { Explode(meta, ",") }
				for n = 1, table.getn(zones) do
					local v = zones[n]
					local zone = BZ:HasTranslation(v) and BZ[v] or v
					if not inzone[zone] then
						inzone[zone] = {}
					end
					-- Explode() repeats the last item, skip the duplicate
					if inzone[zone][table.getn(inzone[zone])] ~= i then
						table.insert(inzone[zone], i)
					end
					if n == 1 then
						if not zonelist[zone] then
							zonelist[zone] = {}
						end
						table.insert(zonelist[zone], i)
					end
				end
			end
			meta = GetAddOnMetadata(i, "X-BigWigs-LoadWithCore")
			if meta then
				-- register this addon for loading with core
				table.insert(withcore, i)
			end
		end
	end
	-- missing packs are reported by WarnMissingPacks (popup) on the first loading screen
end

function BigWigsLoD:LoadZone(zone)
	if inzone[zone] then
		local packs = inzone[zone]
		inzone[zone] = nil
		self:LoadPacks(packs, zone)
	end
end

-- Load a list of addon indexes; notifies TargetMonitor and the options menu.
function BigWigsLoD:LoadPacks(packs, zone)
	local loaded = false
	for _, i in ipairs(packs) do
		if not IsAddOnLoaded(i) then
			local ok, reason = LoadAddOn(i)
			if ok then
				loaded = true
			else
				DEFAULT_CHAT_FRAME:AddMessage("|cffff8080BigWigs|r: could not load " .. tostring(GetAddOnInfo(i)) .. " (" .. tostring(reason) .. ")")
			end
		end
	end
	if loaded then
		BigWigs:UpdateLoDMenus()
		self:TriggerEvent("BigWigs_ModulePackLoaded", zone)
	end
end

-- zone -> list of addon indexes, for the options placeholders
function BigWigsLoD:GetZones()
	return zonelist
end
