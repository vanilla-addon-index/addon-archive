-- The Filters tab: what is filtered and where, who is never filtered, the
-- quick bypass, and the log of what was filtered in this session.
local S = Spamurai;
local U = S.Util;
local C = S.Config;
local L = S.L;
local B = S.Build;
local FT = {};
S.FiltersTab = FT;

FT.allowedPick = nil;     -- name chosen in the list of allowed players
FT.wordPick = nil;        -- phrase chosen in the list of custom phrases
FT.reviewPick = nil;      -- entry chosen in the review log

local KIND_LABELS = {
	GENERAL = L.General, WORLD = L.World, YELL = L.Yell,
	GUILD = L.Guild, WHISPER = L.Whisper, OFFICER = L.Officer,
};
local CATEGORY_LABELS = {
	guildRecruit = L.CatGuildRecruit, raidAd = L.CatRaidAd, lfg = L.CatLfg, repeated = L.CatRepeated,
};

-- Adds to a stored list. Returns true when added, false when it was there,
-- "full" when the list has no room, nil when nothing was typed.
local function addToList(list, value, max, lower)
	value = U.trim(value);
	if lower then value = string.lower(value); end
	if value == "" then return nil; end
	if U.listContains(list, value, true) then return false; end
	if not U.listAdd(list, value, max) then return "full"; end
	return true;
end

-- A list of names or phrases with a box to add one and a button to remove
-- the chosen one. opts: get(), add(text), remove(value), exists (message).
local function nameList(page, x, y, heading, width, rows, tip, opts)
	local part = { pick = nil };
	B.Heading(page, heading, x, y, width);
	local box = B.EditBox(page, x + 20, y - 20, width - 168, 22, 40);
	S.Skin.Tooltip(box, tip);
	local function addEntry()
		local result = opts.add(box:GetText());
		if result == true then
			box:SetText("");
		elseif result == "full" then
			S.Print(L.ListFull);
		elseif result == false then
			S.Print(string.format(opts.exists, U.trim(box:GetText())));
		end
		S.UI.Notify();
	end
	box:SetScript("OnEnterPressed", function()
		this:ClearFocus();
		addEntry();
	end);
	local add = B.Button(page, x + width - 142, y - 20, 62, 22, L.Add, function() addEntry(); end);
	local remove = B.Button(page, x + width - 76, y - 20, 76, 22, L.Remove, function()
		if not part.pick then S.Print(L.ChooseEntry); return; end
		opts.remove(part.pick);
		if opts.removed then S.Print(string.format(opts.removed, part.pick)); end
		part.pick = nil;
		S.UI.Notify();
	end);
	local list = B.List(page, x, y - 46, width, rows, 16);
	part.list = list;
	part.box, part.addButton, part.removeButton = box, add, remove;
	list.onClick = function(index)
		part.pick = opts.get()[index];
	end;
	function part:Refresh()
		local values = opts.get();
		local selected = nil;
		for i = 1, table.getn(values) do
			if values[i] == self.pick then selected = i; end
		end
		self.pick = values[selected];
		self.list.selected = selected;
		self.list:Update(table.getn(values), function(row, index)
			row.text:SetText(values[index]);
		end);
	end
	return part;
end

-- The chosen entry's sender goes onto the list of allowed players.
function FT.AllowSender()
	local entry = S.Review and S.Review:get(FT.reviewPick);
	if not entry then S.Print(L.ChooseEntry); return; end
	local result = addToList(S.DB.settings.filter.allowed, entry.sender, C.LIST_MAX.allowed, false);
	if result == false then S.Print(string.format(L.AlreadyAllowed, entry.sender)); end
	if result == true then S.Print(string.format(L.AllowedAdded, entry.sender)); end
	S.UI.Notify();
end

-- Switches off the category (or removes the phrase) that filtered the entry.
function FT.TurnOffRule()
	local entry = S.Review and S.Review:get(FT.reviewPick);
	if not entry then S.Print(L.ChooseEntry); return; end
	if entry.key == "custom" then
		local words = S.DB.settings.filter.blockWords;
		local normalized = S.Filter.Normalize(entry.message);
		for i = table.getn(words), 1, -1 do
			if words[i] ~= "" and string.find(normalized, words[i], 1, true) then table.remove(words, i); end
		end
	else
		local path = "filter.categories." .. entry.key;
		S.SetSetting(path, false);
	end
	S.Print(string.format(L.RuleTurnedOff, entry.text));
	S.UI.Notify();
end

function FT.RemoveEntry()
	if S.Review then
		if not S.Review:remove(FT.reviewPick) then S.Print(L.ChooseEntry); end
	end
	FT.reviewPick = nil;
	S.UI.Notify();
end

function FT.Show(mode)
 FT.mode = mode or "basic";
 for key, pane in pairs(FT.panes) do if key == FT.mode then pane:Show(); else pane:Hide(); end end
 FT:Refresh();
end

function FT.Build(page)
 FT.page = page; FT.panes = {};
 for _, key in ipairs({ "basic", "advanced", "review" }) do
  local pane = CreateFrame("Frame", nil, page); pane:SetAllPoints(page); pane:Hide(); FT.panes[key] = pane;
 end
 local basic, advanced, review = FT.panes.basic, FT.panes.advanced, FT.panes.review;
 B.Heading(basic,L.FilterHeading,0,0,500);
 FT.summary=B.Label(basic,"",0,-28,600,20);
 FT.pause=B.Button(basic,632,0,144,26,L.PauseProtection,function()
  if not S.Setting("filter.enabled") then S.SetSetting("filter.enabled",true); S.SetBypass(false);
  else S.SetBypass(not S.Status.bypass); end
 end);
 B.Heading(basic,L.FilterWhere,0,-66,500);
 for i,kind in ipairs({ "GENERAL", "WORLD", "YELL" }) do
  B.Check(basic,(i-1)*250,-92,"filter.channels."..kind,KIND_LABELS[kind],L.KindTip,210);
 end
 B.Heading(basic,L.Categories,0,-144,350); B.Heading(basic,L.NeverFilter,400,-144,350);
 for i,key in ipairs(C.CATEGORIES) do
  B.Check(basic,0,-174-(i-1)*32,"filter.categories."..key,CATEGORY_LABELS[key],key=="lfg" and L.CatLfgTip or L.CategoryTip,340);
 end
 B.Check(basic,400,-174,"filter.allowFriends",L.Friends,L.FriendsTip,330);
 B.Check(basic,400,-206,"filter.allowGuild",L.GuildMembers,L.GuildMembersTip,330);
 FT.advancedButton=B.Button(basic,0,-326,280,30,L.AdvancedFiltering,function() FT.Show("advanced"); end);
 FT.reviewButton=B.Button(basic,296,-326,280,30,L.FilteredMessages,function() FT.Show("review"); end);
 B.Note(basic,L.FiltersNote,0,-384,740);
 B.Button(advanced,0,0,150,26,L.Back,function() FT.Show("basic"); end);
 B.Heading(advanced,L.AdvancedFiltering,172,3,550);
 B.Check(advanced,0,-40,"filter.enabled",L.FilterEnabled,L.FilterEnabledTip,340);
 for i,kind in ipairs({ "GUILD", "WHISPER", "OFFICER" }) do
  B.Check(advanced,(i-1)*250,-74,"filter.channels."..kind,KIND_LABELS[kind],L.GuildWhisperOffTip,210);
 end
 B.Slider(advanced,0,-114,170,"filter.repeatWindow",L.RepeatWindow,C.RANGES.repeatWindow,5,L.Seconds,L.RepeatWindowTip);
 FT.allowed=nameList(advanced,0,-174,L.AllowedPlayers,376,7,L.AllowedTip,{
  get=function() return S.DB.settings.filter.allowed; end,
  add=function(text) return addToList(S.DB.settings.filter.allowed,text,C.LIST_MAX.allowed,false); end,
  remove=function(value) U.listRemove(S.DB.settings.filter.allowed,value); end,
  exists=L.AlreadyAllowed,removed=L.AllowedRemoved,
 });
 FT.words=nameList(advanced,400,-174,L.CustomPhrases,376,7,L.CustomPhrasesTip,{
  get=function() return S.DB.settings.filter.blockWords; end,
  add=function(text) return addToList(S.DB.settings.filter.blockWords,text,C.LIST_MAX.blockWords,true); end,
  remove=function(value) U.listRemove(S.DB.settings.filter.blockWords,value); end,exists=L.PhraseExists,
 });
 FT.bypass=B.Switch(advanced,0,-368,L.BypassCheck,L.BypassCheckTip,function() return S.Status.bypass==true; end,function(on) S.SetBypass(on); end,740);
 B.Note(advanced,L.ReviewHint,0,-406,750);
 B.Button(review,0,0,150,26,L.Back,function() FT.Show("basic"); end);
 FT.reviewHeading=B.Heading(review,"",172,3,590);
 FT.review=B.List(review,0,-44,776,20,16); FT.review.onClick=function(index) FT.reviewPick=index; end;
 B.Button(review,0,-386,150,26,L.AllowSender,function() FT.AllowSender(); end,L.AllowSenderTip);
 B.Button(review,162,-386,190,26,L.TurnOffRule,function() FT.TurnOffRule(); end,L.TurnOffRuleTip);
 B.Button(review,364,-386,140,26,L.RemoveEntry,function() FT.RemoveEntry(); end);
 B.Note(review,L.ReviewHint,0,-428,750);
 FT.lastCount=-1; FT.lastUpdate=0;
 page:SetScript("OnUpdate",function()
  if GetTime()-FT.lastUpdate<1 then return; end
  local total=S.Review and S.Review:count() or 0;
  if total~=FT.lastCount then FT:Refresh(); else FT.lastUpdate=GetTime(); end
 end);
 FT.Show("basic");
end

function FT:Refresh()
	if not FT.page then return; end
	FT.lastUpdate = GetTime();
 if FT.summary then FT.summary:SetText(string.format(L.FilterSummary,S.Recorder and S.Recorder.stats.suppressed or 0)); end
 if FT.pause then FT.pause:SetText((S.Status.bypass or not S.Setting("filter.enabled")) and L.ResumeProtection or L.PauseProtection); end
	if S.Review then
		local total = S.Review:count();
		FT.lastCount = total;
		if total == 0 then
			FT.reviewHeading:SetText(L.ReviewEmpty);
		else
			FT.reviewHeading:SetText(string.format(L.ReviewHeading, total));
		end
		if FT.reviewPick and FT.reviewPick > total then FT.reviewPick = nil; end
		FT.review.selected = FT.reviewPick;
		FT.review:Update(total, function(row, index)
			local entry = S.Review:get(index);
			local _, month, day = U.civilFromDays(U.dayOf(entry.t));
			local prefix = string.format("%02d-%02d %s  [%s]  %s: ", month, day, U.formatTime(entry.t), entry.text, entry.sender);
			row.text:SetText(prefix .. U.truncate(U.trim(U.plain(entry.message)), math.max(8, 106 - string.len(prefix))));
		end);
	end
	FT.allowed:Refresh();
	FT.words:Refresh();
end
