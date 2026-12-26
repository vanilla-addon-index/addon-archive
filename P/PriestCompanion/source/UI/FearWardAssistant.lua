local PC=PriestCompanion
local M=PC.Modules.FearWardAssistant
local windowLayout=PC.UI.FloatingWindowLayout
local scroll,child=PC.UI.FearWardAssistantOptionsPanel,PC.UI.FearWardAssistantContent
if not M or not scroll or not child then return end
local function Tip(owner,title,body)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:SetText(title)
    GameTooltip:AddLine(body,1,1,1,true);GameTooltip:Show()
end
local function HideTip() if GameTooltip then GameTooltip:Hide() end end
local function Label(text,y)
    local label=child:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    label:SetPoint("TOPLEFT",child,"TOPLEFT",14,-y);label:SetWidth(355)
    label:SetJustifyH("LEFT");label:SetText(text);return label
end
local function Report(ok,reason)
    if not ok and reason and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffPriest Companion:|r "..reason)
    end
end
Label("Fear Ward Assistant",12)
Label("Left-click: cast on the preferred player. Right-click: cast on yourself. Ctrl + left-click: remember your current friendly target. Ctrl + right-click: clear the preferred player. Neither Ctrl action casts.",40)
local checks={}
local function Check(key,text,y,help)
    local check=CreateFrame("CheckButton","PriestCompanionFWAssistant"..key,child,"UICheckButtonTemplate")
    check:SetWidth(24);check:SetHeight(24);check:SetPoint("TOPLEFT",child,"TOPLEFT",14,-y)
    local caption=child:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    caption:SetPoint("LEFT",check,"RIGHT",4,0);caption:SetText(text);check.optionCaption=caption
    local hit=CreateFrame("Button",nil,child)
    hit:SetPoint("LEFT",check,"RIGHT",4,0);hit:SetWidth(300);hit:SetHeight(24);check.optionHitBox=hit
    local function Toggle() M.SetOption(key,not M.GetOption(key)) end
    check:SetScript("OnClick",Toggle);hit:SetScript("OnClick",Toggle)
    local function Help() Tip(check,text,help) end
    check:SetScript("OnEnter",Help);hit:SetScript("OnEnter",Help)
    check:SetScript("OnLeave",HideTip);hit:SetScript("OnLeave",HideTip)
    checks[key]=check;return check
end
local enable=Check("enabled","Enable",90,"Shows the manual Fear Ward window. Disable removes this assistant's event subscriptions and update handler. The Announcer and its overwrite protection are configured independently.")
Check("locked","Lock position",122,"Prevents dragging the floating window. Your position and preferred player are saved per character.")
Check("raidOnly","Show only in ZG, Onyxia and Naxxramas",154,
    "With Enable on, automatically show this window only inside Zul'Gurub, Onyxia's Lair or Naxxramas. "..
    "Entering or leaving updates visibility. Outside those instances the window is hidden and its refresh ticker stops. "..
    "Uncheck to remove the instance filter. All checked visibility filters apply together. Preferred target, size and position are preserved.")
Check("groupOnly","Show only in a party or raid",186,
    "Hide the window while solo. Join or leave a party/raid to update visibility automatically. "..
    "All checked visibility filters must be satisfied together. Your preferred player and position are preserved.")
Check("combatOnly","Show only in combat",218,
    "Show the window only while your character is in combat. It hides when combat ends. "..
    "This changes visibility only; spells still require a manual click. All checked visibility filters apply together.")
local targetText=Label("",262)
local function Button(text,x,y,width,fn,help)
    local button=CreateFrame("Button",nil,child,"UIPanelButtonTemplate")
    button:SetWidth(width);button:SetHeight(24);button:SetPoint("TOPLEFT",child,"TOPLEFT",x,-y)
    button:SetText(text);button:SetScript("OnClick",fn)
    button:SetScript("OnEnter",function() Tip(button,text,help) end);button:SetScript("OnLeave",HideTip)
    return button
end
Button("Use current target",14,299,165,function() Report(M.SetTarget("target")) end,
    "Remember the selected friendly player. Group position changes do not change the preferred player. If they leave the group and are no longer selected, the assistant waits instead of choosing someone else.")
Button("Use myself",193,299,160,function() Report(M.SetTarget("player")) end,
    "Choose yourself as the preferred recipient. This only changes the assistant's target; it does not cast.")
Button("Clear preferred target",14,335,165,function() M.ClearTarget() end,
    "Forget the preferred player. No other player is substituted automatically.")
Button("Reset position",193,335,160,M.ResetPosition,"Return the floating window to its default position.")
Label("An active Fear Ward always blocks this assistant's cast, even when the Announcer's overwrite prevention is off. Announcements still follow the Announcer's own settings.",383)
Label("ClassicAPI casts directly at the preferred unit. The Vanilla fallback temporarily selects that player during your click and restores your previous selection. Range checks are best-effort; the game makes the final decision.",448)
Label("Window size",518)
local scaleSlider=CreateFrame("Slider","PriestCompanionFearWardAssistantScale",child,"OptionsSliderTemplate")
scaleSlider:SetWidth(194);scaleSlider:SetHeight(17)
scaleSlider:SetPoint("TOPLEFT",child,"TOPLEFT",25,-550)
scaleSlider:SetMinMaxValues(0.40,1.20)
if type(scaleSlider.SetValueStep)=="function" then scaleSlider:SetValueStep(0.05) end
local scaleLabel=child:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
scaleLabel:SetPoint("TOPLEFT",child,"TOPLEFT",232,-546);scaleLabel:SetWidth(110)
local syncingScale=false
local function SyncScale()
    syncingScale=true
    local scale=M.GetWindowScale()
    scaleSlider:SetValue(scale)
    scaleLabel:SetText(tostring(math.floor(scale*100+0.5)).."%")
    syncingScale=false
end
scaleSlider:SetScript("OnValueChanged",function(value)
    if syncingScale or not M.GetOption("enabled") then return end
    local raw=tonumber(value) or scaleSlider:GetValue()
    if not raw then return end
    M.SetWindowScale(raw)
    SyncScale()
end)
scaleSlider:SetScript("OnEnter",function()
    Tip(scaleSlider,"Window size","Scale the Fear Ward window from 40% to 120% in 5% steps. "..
        "Changes only the Fear Ward window. Book of Prayer, Resurrection and Auto Mana keep their own sizes.")
end)
scaleSlider:SetScript("OnLeave",HideTip)
Button("Reset window size",14,585,165,function()
    M.SetWindowScale(1)
end,"Restore only the Fear Ward window to 100%. Other windows and saved positions are preserved.")
local button=CreateFrame("Button","PriestCompanionFearWardAssistantButton",UIParent)
PC.UI.FearWardAssistant=button
button:SetWidth(windowLayout.compactWidth);button:SetHeight(windowLayout.compactHeight);button:SetFrameStrata("MEDIUM")
button:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
    tile=true,tileSize=16,edgeSize=13,insets={left=4,right=4,top=4,bottom=4}})
button:SetBackdropColor(0.04,0.04,0.09,0.95)
button:SetMovable(true);button:EnableMouse(true);button:SetClampedToScreen(true)
button:RegisterForDrag("LeftButton");button:RegisterForClicks("LeftButtonUp","RightButtonUp");button:Hide()
local visual = CreateFrame("Frame", nil, button)
visual:SetPoint("CENTER", button, "CENTER", 0, 0)
visual:SetWidth(windowLayout.compactWidth); visual:SetHeight(windowLayout.compactHeight)
visual:EnableMouse(false)
local title=visual:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
title:SetPoint("TOP",visual,"TOP",0,-windowLayout.titleOffset);title:SetText("Fear Ward")
local icon=visual:CreateTexture(nil,"ARTWORK")
icon:SetTexture("Interface\\Icons\\Spell_Holy_Excorcism");icon:SetWidth(48);icon:SetHeight(48)
icon:SetPoint("TOP",visual,"TOP",0,-25);icon:SetTexCoord(0.07,0.93,0.07,0.93)
local recipient=visual:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
recipient:SetPoint("TOP",icon,"BOTTOM",0,-3);recipient:SetWidth(windowLayout.textWidth);recipient:SetHeight(12)
local status=visual:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
status:SetPoint("BOTTOM",visual,"BOTTOM",0,6);status:SetWidth(windowLayout.textWidth);status:SetHeight(12)
local cooldown,cooldownKey
if PC.Capabilities.classicAPISupported then
    local ok,widget=pcall(CreateFrame,"Cooldown",nil,visual,"CooldownFrameTemplate")
    if ok and widget and type(widget.SetCooldown)=="function" then
        cooldown=widget;cooldown:SetAllPoints(icon);cooldown:EnableMouse(false)
        if cooldown.SetHideCountdownNumbers then cooldown:SetHideCountdownNumbers(true) end
        cooldown:Hide()
    end
end
local moving,suppressClick=false,false
local Render
local function StopMoving()
    if not moving then return end
    moving=false;button:StopMovingOrSizing()
    local x,y=button:GetCenter();local cx,cy=UIParent:GetCenter()
    if x and y and cx and cy then M.SetPosition(x-cx,y-cy) end
end
local function ClearCooldown()
    cooldownKey=nil
    if cooldown then if cooldown.Clear then cooldown:Clear() end;cooldown:Hide() end
end
local function ControlDown()
    local value=type(IsControlKeyDown)=="function" and IsControlKeyDown()
    return value==true or value==1
end
button:SetScript("OnDragStart",function()
    if ControlDown() then return end
    if not M.GetOption("locked") then moving=true;suppressClick=true;button:StartMoving() end
end)
button:SetScript("OnDragStop",function() StopMoving();Render() end)
-- A drag's mouse-up cannot cast. A fresh mouse-down arms the next click.
button:SetScript("OnMouseDown",function() if not moving then suppressClick=false end end)
button:SetScript("OnClick",function(selfOrButton,mouseButton)
    if moving or suppressClick then suppressClick=false;return end
    -- Vanilla exposes the button through arg1; newer script dispatchers pass
    -- (self, button). Never compare the frame object with a button name.
    local clicked=type(mouseButton)=="string" and mouseButton
        or (type(selfOrButton)=="string" and selfOrButton)
        or (type(arg1)=="string" and arg1)
    if clicked~="LeftButton" and clicked~="RightButton" then return end
    if clicked=="RightButton" then
        if ControlDown() then M.ClearTarget() else Report(M.Cast(true)) end
    elseif clicked=="LeftButton" then
        if ControlDown() then Report(M.SetTarget("target"))
        else Report(M.Cast()) end
    end
    Render()
end)
button:SetScript("OnEnter",function()
    local state=M.GetState()
    local selfState=M.GetState(true)
    Tip(button,"Fear Ward Assistant",(state.name or "No preferred player")..": "..state.reason..
        ". Left-click: cast on this player. Right-click: cast on yourself ("..selfState.reason..
        "). Ctrl + left-click: remember your current friendly target without casting. "..
        "Ctrl + right-click: clear the preferred player without casting. "..
        "Drag without Ctrl to move when unlocked.")
end)
button:SetScript("OnLeave",HideTip)
button:SetScript("OnHide",function() StopMoving();ClearCooldown();HideTip() end)
local shortReasons={
    ["Choose a preferred target"]="Choose target",
    ["Preferred target unavailable"]="Target unavailable",
    ["Fear Ward not learned"]="Not learned",
    ["Player or target is dead"]="Player/target dead",
    ["Target must be a friendly player"]="Invalid target",
    ["Line of sight blocked"]="No line of sight",
    ["Ready - click to cast"]="Ready - click"
}
Render=function()
    if M.GetOption("locked") and moving then StopMoving() end
    if not M.ShouldShow() then button:Hide();ClearCooldown();return end
    if not moving then
        local scale=M.GetWindowScale()
        button:SetWidth(windowLayout.compactWidth*scale);button:SetHeight(windowLayout.compactHeight*scale)
        visual:SetScale(scale)
        button:ClearAllPoints();button:SetPoint("CENTER",UIParent,"CENTER",M.GetOption("x"),M.GetOption("y"))
    end
    local state=M.GetState()
    recipient:SetText(state.name or "Choose target")
    local text=state.hasWard and "Ward active" or (shortReasons[state.reason] or state.reason)
    if state.reason=="Cooldown" then text="Ready in "..math.ceil(state.cooldownRemaining).."s" end
    status:SetText(text)
    icon:SetAlpha((state.ready or state.hasWard) and 1 or 0.65)
    if not state.name then
        button:SetBackdropColor(0.20,0.16,0.03,0.95)
        button:SetBackdropBorderColor(1,0.8,0.15,1)
    elseif state.hasWard then
        button:SetBackdropColor(0.04,0.18,0.07,0.95)
        button:SetBackdropBorderColor(0.2,0.85,0.3,1)
    else
        button:SetBackdropColor(0.20,0.04,0.04,0.95)
        button:SetBackdropBorderColor(0.9,0.2,0.2,1)
    end
    if cooldown and state.cooldownRemaining and state.cooldownRemaining>0 then
        local key=tostring(state.cooldownStart)..":"..tostring(state.cooldownDuration)..":"..tostring(state.modRate)
        if key~=cooldownKey then
            local ok=pcall(cooldown.SetCooldown,cooldown,state.cooldownStart,state.cooldownDuration,state.modRate or 1)
            if ok then cooldownKey=key else ClearCooldown() end
        end
        if cooldownKey then cooldown:Show() end
    else ClearCooldown() end
    button:Show()
end
scroll.Refresh=function()
    SyncScale()
    for key,check in pairs(checks) do check:SetChecked(M.GetOption(key) and 1 or nil) end
    targetText:SetText("Preferred player: "..(M.GetOption("targetName") or "none"))
    PC.UI.SetModuleOptionsEnabled(child,enable,M.GetOption("enabled"))
end
scroll:SetScript("OnShow",scroll.Refresh)
M.AddListener(function() Render();if scroll:IsShown() then scroll.Refresh() end end)

Render()
