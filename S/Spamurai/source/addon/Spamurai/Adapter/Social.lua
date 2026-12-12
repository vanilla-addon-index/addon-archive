-- Friends and guild members, for the exemptions. Read only, and refreshed at
-- most every half minute plus whenever the game announces a change.
local S = Spamurai;
local SO = {};
S.Social = SO;

SO.REFRESH = 30;
SO.MAX = 2000;

SO.friends = nil;
SO.friendTime = 0;
SO.guildmates = nil;
SO.guildTime = 0;

function SO.RefreshFriends()
	local set = {};
	if type(GetNumFriends) == "function" and type(GetFriendInfo) == "function" then
		local ok, count = pcall(GetNumFriends);
		if ok and type(count) == "number" and count > 0 and count <= SO.MAX then
			for i = 1, count do
				local known, name = pcall(GetFriendInfo, i);
				if known and type(name) == "string" and name ~= "" then set[name] = true; end
			end
		end
	end
	SO.friends = set;
	SO.friendTime = S.Clock.time();
end

function SO.IsFriend(name)
	if type(name) ~= "string" then return false; end
	if not SO.friends or (S.Clock.time() - SO.friendTime) > SO.REFRESH then SO.RefreshFriends(); end
	return SO.friends[name] == true;
end

function SO.RefreshGuild()
	local set = {};
	if type(GetNumGuildMembers) == "function" and type(GetGuildInfo) == "function" then
		local ok, count = pcall(GetNumGuildMembers, true);
		if ok and type(count) == "number" and count > 0 and count <= SO.MAX then
			for i = 1, count do
				local known, name = pcall(GetGuildInfo, i);
				if known and type(name) == "string" and name ~= "" then set[name] = true; end
			end
		end
	end
	SO.guildmates = set;
	SO.guildTime = S.Clock.time();
end

function SO.IsGuildMember(name)
	if type(name) ~= "string" then return false; end
	if not SO.guildmates or (S.Clock.time() - SO.guildTime) > SO.REFRESH then SO.RefreshGuild(); end
	return SO.guildmates[name] == true;
end

-- The guild the player is in right now. It is written onto every guild
-- message, so that a later guild change cannot relabel old conversations.
function SO.GuildName()
	if type(GetGuildInfo) ~= "function" then return nil; end
	local ok, guild = pcall(GetGuildInfo, "player");
	if ok and type(guild) == "string" and guild ~= "" then return guild; end
	return nil;
end

-- Asks the game for the guild roster once, so that guild members can be
-- recognised before the player opens the guild window.
function SO.RequestRoster()
	if type(GuildRoster) == "function" and SO.GuildName() then
		pcall(GuildRoster);
	end
end
