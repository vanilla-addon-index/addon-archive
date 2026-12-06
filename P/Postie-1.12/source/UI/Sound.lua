-- The sound for mail that arrives.  The files are in Media\Sounds.
-- The client cannot list a folder, so every sound is named in FILES.
local P = Postie;
local SOUND = {
	DIR = "Interface\\AddOns\\Postie\\Media\\Sounds\\",
	FILES = {
		"mail.mp3", "mail2.mp3", "mail3.mp3", "mail4.mp3", "mail5.mp3",
		"mail6.mp3", "mail7.mp3", "mail8.mp3", "mail9.mp3", "mail10.mp3",
	},
};
P.Sound = SOUND;

-- The path of a sound, or nil when Postie does not know that name.
function SOUND.Path(name)
	for _, file in ipairs(SOUND.FILES) do
		if file == name then return SOUND.DIR .. file; end
	end
	return nil;
end

-- The number of a sound in the list, or nil when Postie does not know it.
function SOUND.Number(name)
	for i, file in ipairs(SOUND.FILES) do
		if file == name then return i; end
	end
	return nil;
end

-- What a sound is called on the screen.
function SOUND.Label(name)
	local number = SOUND.Number(name);
	if number then return "Sound " .. number; end
	return tostring(name);
end

-- Plays a sound on the game's effects, so the game's own music is left
-- alone.  The game says nothing when it cannot play a file, so listen after
-- /postie sound test.
function SOUND.Play(name)
	local chosen = name or P.Setting("sound");
	local path = SOUND.Path(chosen);
	if not path then return false, "There is no sound by the name of " .. tostring(chosen) .. "."; end
	if type(PlaySoundFile) ~= "function" then
		return false, "this client has no PlaySoundFile.";
	end
	local ok, err = pcall(PlaySoundFile, path);
	if not ok then return false, tostring(err); end
	return true, path;
end
