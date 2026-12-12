-- A stand-in for the parts of this client's API that Spamurai calls, so that
-- the whole add-on can be loaded and its window operated once outside the
-- game. It knows which frame methods exist and refuses any other, so a
-- misspelled method is an error. It says nothing about how anything looks,
-- where it is drawn, or whether this client really has every method.
--
-- The scroll frames follow the 1.12.1 FrameXML templates (UIPanelTemplates
-- .xml and .lua, as published): the scroll bar tells its scroll frame where
-- it stands, the frame's handlers keep bar and arrow buttons in step, and a
-- frame gets the mouse wheel only when it is switched on for it. That is a
-- model of the client's FrameXML, not the client.
local M = { clock = 100.0, prints = {}, shown = {}, menus = {}, frames = {} };

local METHODS = {};
local function known(list)
	for name in string.gfind(list, "[%w_]+") do METHODS[name] = true; end
end
known([[
SetWidth SetHeight SetPoint ClearAllPoints SetAllPoints SetText GetText SetChecked GetChecked
Show Hide IsShown IsVisible EnableMouse RegisterEvent UnregisterAllEvents SetBackdrop GetBackdrop
SetBackdropColor SetBackdropBorderColor SetFontObject SetTextColor SetJustifyH SetJustifyV SetMultiLine
SetMaxLetters SetAutoFocus SetFocus ClearFocus HighlightText Insert SetTextInsets Enable Disable
LockHighlight UnlockHighlight SetHighlightTexture SetNormalTexture SetPushedTexture SetFrameStrata
SetMovable IsMovable RegisterForDrag RegisterForClicks SetClampedToScreen SetAlpha SetTexture SetTexCoord SetDisabledTexture SetFont
GetID SetID SetValueStep GetOrientation GetThumbTexture SetVerticalScroll GetVerticalScroll
GetVerticalScrollRange UpdateScrollChildRect SetScrollChild ScrollToTop ScrollUp ScrollDown
StartMoving StopMovingOrSizing AddMessage SetOwner SetHyperlink IsObjectType GetModel GetPoint
SetHitRectInsets SetButtonState GetFont SetWordWrap GetNumLines GetStringHeight RegisterForRotate
]]);

local Frame = {};
-- Every method of the game's frames begins with a capital letter. One that
-- is not known is an error. A name that begins with a small letter is a
-- field the add-on kept on the frame itself: missing means nothing.
Frame.__index = function(self, key)
	local method = Frame[key];
	if method then return method; end
	if METHODS[key] then return function() end; end
	if type(key) ~= "string" or string.sub(key, 1, 1) ~= string.lower(string.sub(key, 1, 1)) then
		error("Spamurai calls a frame method this stand-in does not know: " .. tostring(key), 2);
	end
	return nil;
end

local function newObject(kind, name, parent)
	local object = setmetatable({
		kind = kind, name = name, parent = parent, scripts = {}, shown = true, scale = 1,
		width = 0, height = 0, text = "", events = {}, enabled = true, value = 0, low = 0, high = 0,
	}, Frame);
	if name then
		rawset(getfenv(0), name, object);
		M.frames[name] = object;
	end
	if parent and parent.children then table.insert(parent.children, object); end
	object.children = {};
	return object;
end
M.newObject = newObject;

-- Runs a frame's script the way the game does: with `this` and the arguments
-- as globals.
-- (Lua 5.0 has no ... in an assignment, hence the fixed list of arguments)
function M.fire(script, frame, a1, a2, a3, a4)
	local saved = { this, event, arg1, arg2, arg3, arg4 };
	local handler = frame.scripts[script];
	if not handler then error("the frame " .. tostring(frame.name or frame.kind) .. " has no script " .. script); end
	if script == "OnMouseWheel" and frame.mouseWheel ~= true then
		error("the frame " .. tostring(frame.name or frame.kind) .. " gets no mouse wheel: it is not switched on for it");
	end
	this, event = frame, nil;
	arg1, arg2, arg3, arg4 = a1, a2, a3, a4;
	local ok, err = pcall(handler);
	this, event, arg1, arg2, arg3, arg4 = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6];
	if not ok then error(err, 0); end
end

function M.fireEvent(frame, eventName, a1, a2, a3)
	local saved = { this, event, arg1, arg2, arg3 };
	local handler = frame.scripts.OnEvent;
	this, event = frame, eventName;
	arg1, arg2, arg3 = a1, a2, a3;
	local ok, err = pcall(handler);
	this, event, arg1, arg2, arg3 = saved[1], saved[2], saved[3], saved[4], saved[5];
	if not ok then error(err, 0); end
end

local function number(value, what)
	assert(type(value) == "number", what .. " needs a number, got " .. type(value));
	return value;
end

function Frame:SetScript(name, handler)
	assert(self:HasScript(name), tostring(self.name) .. " doesn't have a " .. name .. " script");
	self.scripts[name] = handler;
end
function Frame:GetScript(name) return self.scripts[name]; end
function Frame:HasScript(name)
	if string.sub(name, 1, 11) == "OnHyperlink" then
		return self.kind == "ScrollingMessageFrame" or self.kind == "SimpleHTML";
	end
	return true;
end
function Frame:SetFading(value)
	assert(self.kind == "ScrollingMessageFrame"); self.fading = value;
end
function Frame:SetMaxLines(value)
	assert(self.kind == "ScrollingMessageFrame"); self.maxLines = value;
end
function Frame:Clear()
	assert(self.kind == "ScrollingMessageFrame"); self.messages = {};
end
function Frame:Show()
	self.shown = true;
	if self.scripts.OnShow then M.fire("OnShow", self); end
end
function Frame:Hide()
	local was = self.shown;
	self.shown = false;
	if was and self.scripts.OnHide then M.fire("OnHide", self); end
end
function Frame:IsShown() return self.shown; end
function Frame:IsVisible()
	if not self.shown then return false; end
	if self.parent then return self.parent:IsVisible(); end
	return true;
end
function Frame:SetText(text)
	assert(type(text) == "string" or type(text) == "number", "SetText needs text, got " .. type(text));
	self.text = text;
end
function Frame:GetText() return self.text; end
function Frame:SetChecked(value) self.checked = value; end
function Frame:GetChecked() if self.checked then return 1; end; return nil; end
-- A slider's value always lies inside its range. When it moves it says so,
-- and the scroll bar's own handler passes that on to its scroll frame.
function Frame:SetValue(value)
	number(value, "SetValue");
	local before = self.value;
	if self.kind == "Slider" or self.high > self.low then
		if value < self.low then value = self.low; end
		if value > self.high then value = self.high; end
	end
	self.value = value;
	if self.scripts.OnValueChanged and before ~= value then M.fire("OnValueChanged", self, value); end
end
function Frame:GetValue() return self.value; end
function Frame:SetMinMaxValues(low, high)
	self.low, self.high = number(low, "min"), number(high, "max");
	-- a slider cannot stand beyond its range: it is pulled back
	if self.kind == "Slider" then self:SetValue(self.value); end
end
function Frame:GetMinMaxValues() return self.low, self.high; end
function Frame:SetValueStep(step) self.step = number(step, "SetValueStep"); end
function Frame:EnableMouseWheel(enable) self.mouseWheel = (enable == nil or enable == true); end
function Frame:IsMouseWheelEnabled() return self.mouseWheel == true; end
function Frame:SetWidth(width) self.width = number(width, "SetWidth"); end
function Frame:SetHeight(height) self.height, self.heightSet = number(height, "SetHeight"), true; end
function Frame:GetWidth() return self.width; end
-- A scroll bar is anchored 16 pixels inside its scroll frame at both ends.
function Frame:GetHeight()
	if self.scrolled and not self.heightSet then return math.max(0, self.scrolled:GetHeight() - 32); end
	return self.height;
end
function Frame:GetFontString() return self.fontString; end
function Frame:GetThumbTexture() return self.thumbTexture; end
function Frame:GetName() return self.name; end
function Frame:GetParent() return self.parent; end
function Frame:SetParent(parent) self.parent = parent; end
function Frame:GetWidth() return self.width; end
function Frame:GetScale() return self.scale; end
function Frame:GetEffectiveScale()
	if self.parent then return self.scale * self.parent:GetEffectiveScale(); end
	return self.scale;
end
function Frame:SetScale(scale) self.scale = number(scale, "SetScale"); end
function Frame:SetVertexColor(r, g, b, a) self.colour = { r, g, b, a or 1 }; end
function Frame:GetVertexColor()
	local colour = self.colour or { 1, 1, 1, 1 };
	return colour[1], colour[2], colour[3], colour[4];
end
function Frame:GetLeft() return 10; end
function Frame:GetBottom() return 20; end
function Frame:GetCenter() return 300, 300; end
function Frame:CreateTexture(name) return newObject("Texture", name, self); end
function Frame:CreateFontString(name) return newObject("FontString", name, self); end
function Frame:HasFocus() return self.focused == true; end
function Frame:SetFocus() self.focused = true; end
function Frame:ClearFocus() self.focused = false; end
function Frame:Enable() self.enabled = true; end
function Frame:Disable() self.enabled = false; end
function Frame:GetFrameLevel() return self.level or 1; end
function Frame:SetFrameLevel(level) self.level = level; end
function Frame:RegisterEvent(eventName) self.events[eventName] = true; end
function Frame:SetID(id) self.id = id; end
function Frame:GetID() return self.id or 0; end
function Frame:UnregisterAllEvents() self.events = {}; end
function Frame:GetPoint() return "TOPLEFT", self.parent, "TOPLEFT", 0, 0; end
function Frame:Insert(text) self.text = self.text .. text; end
function Frame:AddMessage(text, r, g, b)
	assert(type(text) == "string", "AddMessage needs text");
	if self.kind == "ScrollingMessageFrame" then
		self.messages = self.messages or {};
		table.insert(self.messages, text);
	else
		table.insert(M.prints, text);
	end
end
function Frame:SetScrollChild(child) self.child = child; end
function Frame:ScrollToTop() self:SetVerticalScroll(self.low); end
-- A scroll frame that is told to scroll passes the place on to its script.
function Frame:SetVerticalScroll(value)
	self.value = number(value, "SetVerticalScroll");
	if self.scripts.OnVerticalScroll then M.fire("OnVerticalScroll", self, self.value); end
end
function Frame:GetVerticalScroll() return self.value; end
function Frame:GetVerticalScrollRange() return math.max(0, (self.high or 0) - (self.low or 0)); end

-- What the templates create next to the frame itself, by name.
local CHILD_TEXT = { UICheckButtonTemplate = { "Text" }, OptionsSliderTemplate = { "Text", "Low", "High" }, UIDropDownMenuTemplate = { "Text" } };
local CHILD_TEXTURE = { UIDropDownMenuTemplate = { "Left", "Middle", "Right" } };
local CHILD_BUTTON = { UIDropDownMenuTemplate = { "Button" } };

-- What a frame created from the game's scroll templates comes with.
local function scrollTemplate(frame, name)
	local function part(kind, suffix, parent)
		return M.CreateFrame(kind, name and (name .. suffix) or nil, parent);
	end
	local bar = part("Slider", "ScrollBar", frame);
	bar.thumbTexture = part("Texture", "ScrollBarThumbTexture", bar);
	local up = part("Button", "ScrollBarScrollUpButton", bar);
	local down = part("Button", "ScrollBarScrollDownButton", bar);
	local child = part("Frame", "ScrollChildFrame", frame);
	bar.scrolled = frame;
	-- UIPanelScrollBarTemplate
	bar:SetScript("OnValueChanged", function() this:GetParent():SetVerticalScroll(arg1); end);
	up:SetScript("OnClick", function()
		local parent = this:GetParent();
		parent:SetValue(parent:GetValue() - (parent:GetHeight() / 2));
	end);
	down:SetScript("OnClick", function()
		local parent = this:GetParent();
		parent:SetValue(parent:GetValue() + (parent:GetHeight() / 2));
	end);
	-- UIPanelScrollFrameTemplate. Everything is found by name there, as in
	-- the game's own template.
	local function lookup(name) return getfenv(0)[name]; end
	frame:SetScript("OnVerticalScroll", function()
		local scrollbar = lookup(this:GetName() .. "ScrollBar");
		scrollbar:SetValue(arg1);
		local _, max = scrollbar:GetMinMaxValues();
		if arg1 == 0 then
			lookup(scrollbar:GetName() .. "ScrollUpButton"):Disable();
		else
			lookup(scrollbar:GetName() .. "ScrollUpButton"):Enable();
		end
		if (scrollbar:GetValue() - max) == 0 then
			lookup(scrollbar:GetName() .. "ScrollDownButton"):Disable();
		else
			lookup(scrollbar:GetName() .. "ScrollDownButton"):Enable();
		end
	end);
	frame:SetScript("OnMouseWheel", function() ScrollFrameTemplate_OnMouseWheel(arg1); end);
	frame.scrollBarOf, frame.upButtonOf, frame.downButtonOf, frame.childFrameOf = bar, up, down, child;
	-- ScrollFrame_OnLoad
	up:Disable();
	down:Disable();
	bar:SetMinMaxValues(0, 0);
	bar:SetValue(0);
	frame.offset = 0;
end

function M.CreateFrame(kind, name, parent, template)
	local frame = newObject(kind, name, parent);
	if kind == "Button" then
		frame.fontString = newObject("FontString", nil, frame);
	end
	local texts = CHILD_TEXT[template or ""];
	if texts and name then
		for i = 1, table.getn(texts) do newObject("FontString", name .. texts[i], frame); end
	end
	local textures = CHILD_TEXTURE[template or ""];
	if textures and name then
		for i = 1, table.getn(textures) do newObject("Texture", name .. textures[i], frame); end
	end
	local buttons = CHILD_BUTTON[template or ""];
	if buttons and name then
		for i = 1, table.getn(buttons) do M.CreateFrame("Button", name .. buttons[i], frame); end
	end
	if template == "FauxScrollFrameTemplate" or template == "UIPanelScrollFrameTemplate" then
		scrollTemplate(frame, name);
	end
	return frame;
end

return M;
