-- Styling of Postie's own controls: the game's default look, or pfUI's look
-- when pfUI is installed and has skinned the mailbox.
local P = Postie;
local S = {};
P.Skin = S;

-- true when pfUI is installed
function S.PFUIInstalled()
	return pfUI ~= nil and pfUI.api ~= nil and type(pfUI.api.SkinButton) == "function";
end

-- true when Postie's own buttons and menus should get pfUI's look: pfUI is
-- installed and the player has not turned that off in the settings.  A
-- change there takes effect at the next login or /reload.
function S.HasPFUI()
	if not S.PFUIInstalled() then return false; end
	return P.Setting("pfuiLook") ~= false;
end

-- true once pfUI has actually redone the mailbox (it does so on MAIL_SHOW).
-- The mailbox and its tabs are pfUI's business whatever the look setting says.
function S.IsMailboxSkinned()
	return S.PFUIInstalled() and MailFrame ~= nil and MailFrame.backdrop ~= nil;
end

function S.Tooltip(button, text)
	button.postieTooltip = text;
	button:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_TOP");
		GameTooltip:SetText(text, 1, 1, 1, 1, 1);
		GameTooltip:Show();
	end);
	button:SetScript("OnLeave", function() GameTooltip:Hide(); end);
end

function S.Button(button)
	if S.HasPFUI() then
		pfUI.api.SkinButton(button);
		-- pfUI's hover colour replaces OnEnter and OnLeave, so the tooltip
		-- has to be attached again afterwards
		if button.postieTooltip then S.Tooltip(button, button.postieTooltip); end
	end
end

function S.DropDown(frame)
	if S.HasPFUI() and type(pfUI.api.SkinDropDown) == "function" then
		-- the last argument keeps pfUI from widening the menu to its longest name
		pfUI.api.SkinDropDown(frame, nil, nil, nil, true);
	end
end

function S.Checkbox(frame)
	if S.HasPFUI() and type(pfUI.api.SkinCheckbox) == "function" then
		pfUI.api.SkinCheckbox(frame, 18);
	end
end

function S.Slider(frame)
	if S.HasPFUI() and type(pfUI.api.SkinSlider) == "function" then
		pfUI.api.SkinSlider(frame);
	end
end

-- The way pfUI itself treats the game's input boxes on the Send Mail tab.
function S.EditBox(frame)
	if S.HasPFUI() and type(pfUI.api.StripTextures) == "function" and type(pfUI.api.CreateBackdrop) == "function" then
		pfUI.api.StripTextures(frame, nil, "BACKGROUND");
		pfUI.api.CreateBackdrop(frame, nil, true);
	end
end

function S.Tab(frame)
	-- the tabs always follow the mailbox, whatever the look setting says
	if S.PFUIInstalled() and type(pfUI.api.SkinTab) == "function" then
		pfUI.api.SkinTab(frame);
	end
end
