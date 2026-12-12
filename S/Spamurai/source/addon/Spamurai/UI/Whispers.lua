-- Saved whisper conversations. Native live player tabs remain owned by the
-- existing adapter; this page only presents the same archive and settings.
local S = Spamurai;
local B, L, U = S.Build, S.L, S.Util;
local P = { people = {}, records = {}, pool = {}, mode = "conversations", lastCount = -1 };
S.WhispersTab = P;

local function conversation(name)
	local records = S.Archive:recordsOf(name); local out = {};
	for _, rec in ipairs(records) do
		if rec.k == "WHISPER" and rec.c == S.Init.PlayerName() then
			local last = out[table.getn(out)];
			local duplicate = last and not last.wv and not rec.wv and last.t == rec.t and last.m == rec.m and last.o == rec.o;
			if not duplicate then table.insert(out, rec); end
		end
	end
	return out;
end

local function wheel()
	local range = math.max(0, P.child:GetHeight() - P.scroll:GetHeight());
	P.scroll:SetVerticalScroll(math.max(0,math.min(range,P.scroll:GetVerticalScroll()-(arg1 or 0)*42)));
end

local function bubble(index)
	if P.pool[index] then return P.pool[index]; end
	local row = CreateFrame("Frame", B.Name("Bubble"), P.child);
	row:SetWidth(488);
	row.date = B.Text(row,"GameFontNormalSmall","",488,18);
	row.date:SetPoint("TOPLEFT",row,"TOPLEFT",0,0); row.date:SetJustifyH("CENTER");
	row.back = S.Skin.Panel(row,0,0,440,40);
	row.caption = B.Text(row,"GameFontNormalSmall","",420,16);
	row.body = CreateFrame("ScrollingMessageFrame", B.Name("BubbleText"), row);
	row.body:SetFontObject(GameFontHighlightSmall); row.body:SetFading(false); row.body:SetMaxLines(32);
	row.body:SetWidth(420); row.body:SetJustifyH("LEFT"); row.body:SetJustifyV("TOP"); row.body:EnableMouse(true);
	row.body:EnableMouseWheel(true); row.body:SetScript("OnMouseWheel",wheel);
	row.body:SetScript("OnHyperlinkClick",function()
		if not arg1 then return; end
		if IsShiftKeyDown() and ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
			ChatFrameEditBox:Insert("|cffffffff|H"..arg1.."|h["..(arg2 or arg1).."]|h|r");
		else pcall(SetItemRef,arg1,arg2,arg3); end
	end);
	P.pool[index] = row; return row;
end

function P.Render(keepPosition)
	local old = P.scroll:GetVerticalScroll();
	local atEnd = old >= math.max(0,P.child:GetHeight()-P.scroll:GetHeight())-2;
	local y, day, used = 0, nil, 0;
	for i = math.max(1,table.getn(P.records)-99), table.getn(P.records) do
		local rec = P.records[i]; used = used + 1; local row = bubble(used);
		row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT",P.child,"TOPLEFT",0,-y);
		local heading = 0;
		if rec.d ~= day then heading = 24; row.date:SetText(U.formatDate(rec.d)); row.date:Show(); day = rec.d; else row.date:Hide(); end
		local lines = 0;
		for part in string.gfind(U.plain(rec.m),"[^\n]+") do lines=lines+math.max(1,math.ceil(string.len(part)/58)); end
		lines = math.min(24,math.max(1,lines)); local height=32+lines*14;
		local x = rec.o == 1 and 44 or 0;
		row.back:ClearAllPoints(); row.back:SetPoint("TOPLEFT",row,"TOPLEFT",x,-heading);
		row.back:SetHeight(height);
		if rec.o == 1 then row.back:SetTexture(.28,.20,.11,1); else row.back:SetTexture(.18,.17,.15,1); end
		row.caption:ClearAllPoints(); row.caption:SetPoint("TOPLEFT",row,"TOPLEFT",x+10,-heading-6);
		row.caption:SetText((rec.o==1 and L.WhisperYou or rec.s).."  "..U.formatTime(rec.t));
		row.caption:SetTextColor(.85,.67,.33); row.caption:SetJustifyH("LEFT");
		row.body:ClearAllPoints(); row.body:SetPoint("TOPLEFT",row,"TOPLEFT",x+10,-heading-24);
		row.body:SetHeight(lines*14); row.body:Clear(); row.body:AddMessage(S.Live.DisplayText(rec.m),.914,.878,.816);
		row:SetHeight(heading+height+8); y=y+heading+height+8;
	end
	for i=used+1,table.getn(P.pool) do P.pool[i]:Hide(); end
	P.child:SetHeight(math.max(334,y)); P.scroll:UpdateScrollChildRect();
	local range=math.max(0,P.child:GetHeight()-334);
	P.scroll:SetVerticalScroll(keepPosition and not atEnd and math.min(old,range) or range);
	P.empty:SetText(P.name and (used==0 and L.NoMessages or "") or L.ChooseConversation);
end

function P.Select(name)
	P.name = name; P:Refresh(); P.Render(false);
end

function P.Settings(name)
	S.UI.Show("whispers"); P.mode="settings"; P.view:Hide(); P.options:Show();
	if name then S.SettingsTab.SelectWhisperPlayer(name); else S.SettingsTab.RefreshWhispers(); end
end

function P.Build(page)
	P.page=page; P.view=CreateFrame("Frame",nil,page); P.view:SetAllPoints(page);
	P.options=CreateFrame("Frame",nil,page); P.options:SetAllPoints(page); P.options:Hide();
	S.SettingsTab.BuildWhispers(P.options);
	B.Button(P.options,610,0,166,26,L.BackConversations,function() P.mode="conversations"; P.options:Hide(); P.view:Show(); P:Refresh(); end);
	local view=P.view;
	P.search=B.EditBox(view,0,0,224,26,60); S.Skin.Tooltip(P.search,L.SearchTip);
	P.search:SetScript("OnEnterPressed",function() this:ClearFocus(); P:Refresh(); end);
	P.search:SetScript("OnEscapePressed",function() this:SetText(""); this:ClearFocus(); P:Refresh(); end);
	B.Heading(view,L.WhisperSection,0,-38,220);
	P.list=B.List(view,0,-68,224,10,32);
	for _,row in ipairs(P.list.rows) do
		row.text:ClearAllPoints(); row.text:SetPoint("TOPLEFT",row,"TOPLEFT",5,-1); row.text:SetWidth(164); row.text:SetHeight(15);
		row.right:ClearAllPoints(); row.right:SetPoint("TOPRIGHT",row,"TOPRIGHT",-4,-1); row.right:SetWidth(28); row.right:SetHeight(15);
		row.preview=B.Text(row,"GameFontHighlightSmall","",192,14); row.preview:SetPoint("TOPLEFT",row,"TOPLEFT",5,-16); row.preview:SetJustifyH("LEFT"); row.preview:SetTextColor(.66,.63,.58);
	end
	P.list.onClick=function(index) P.Select(P.people[index].name); end;
	P.sort=B.Button(view,0,-420,224,28,L.SortRecent,function()
		S.SetSetting("ui.historySort",S.Setting("ui.historySort")=="name" and "recent" or "name"); P:Refresh();
	end);
	P.title=B.Heading(view,L.ChooseConversation,256,0,370);
	P.count=B.Label(view,"",256,-26,500,18);
	B.Button(view,646,0,130,26,L.WhisperSettings,function() P.Settings(); end);
	P.scroll=CreateFrame("ScrollFrame","SpamuraiConversationScroll",view,"UIPanelScrollFrameTemplate");
	S.Skin.Scrollbar(P.scroll);
	P.scroll:SetPoint("TOPLEFT",view,"TOPLEFT",256,-60); P.scroll:SetWidth(492); P.scroll:SetHeight(334);
	P.child=CreateFrame("Frame",nil,P.scroll); P.child:SetWidth(488); P.child:SetHeight(334); P.scroll:SetScrollChild(P.child);
	P.scroll:EnableMouseWheel(true); P.scroll:SetScript("OnMouseWheel",wheel);
	P.empty=B.Label(view,L.ChooseConversation,268,-96,460,40);
	P.copy=B.Button(view,256,-420,170,28,L.CopyConversation,function()
		if P.name then S.ExportDialog.Open(conversation(P.name),string.format(L.ConversationCopy,P.name)); end
	end);
	P.open=B.Button(view,438,-420,160,28,L.WhisperOpen,function() if P.name then S.WhisperTabs.Open(P.name,true); end end);
	P.playerSettings=B.Button(view,610,-420,166,28,L.PlayerSettings,function() if P.name then P.Settings(P.name); end end);
	page:SetScript("OnUpdate",function()
		if (P.lastUpdate or 0)+1>GetTime() then return; end
		P.lastUpdate=GetTime();
		if P.lastCount~=S.Archive:recordCount() then P:Refresh(true); end
	end);
end

function P:Refresh(keepPosition)
	if not P.page then return; end
	P.lastCount=S.Archive:recordCount(); P.lastUpdate=GetTime(); P.people={};
	local byName={}; local query=string.lower(U.trim(P.search:GetText()));
	for _,id in ipairs(S.Archive:each()) do
		local rec=S.Archive:get(id);
		if rec.k=="WHISPER" and rec.c==S.Init.PlayerName() and (query=="" or string.find(string.lower(rec.s),query,1,true)) then
			local person=byName[rec.s];
			if not person then person={name=rec.s,n=0}; byName[rec.s]=person; table.insert(P.people,person); end
			person.n=person.n+1; person.last=rec;
		end
	end
	table.sort(P.people,function(a,b)
		if S.Setting("ui.historySort")~="name" and a.last.t~=b.last.t then return a.last.t>b.last.t; end
		return a.name<b.name;
	end);
	P.list.selected=nil;
	P.list:Update(table.getn(P.people),function(row,index)
		local person=P.people[index]; row.text:SetText(person.name); row.right:SetText(tostring(person.n));
		row.preview:SetText(U.truncate(U.plain(person.last.m),31));
		if person.name==P.name then P.list.selected=index; end
	end); P.list:Refresh();
	P.records=P.name and conversation(P.name) or {};
	P.title:SetText(P.name or L.ChooseConversation);
	P.count:SetText(P.name and string.format(L.WhisperCount,math.min(100,table.getn(P.records)),table.getn(P.records)) or "");
	P.sort:SetText(S.Setting("ui.historySort")=="name" and L.SortName or L.SortRecent);
	for _,button in ipairs({P.copy,P.open,P.playerSettings}) do if P.name then button:Enable(); else button:Disable(); end end
	if not S.Setting("ui.whisperTabs") then P.open:Disable(); end
	P.Render(keepPosition);
end
