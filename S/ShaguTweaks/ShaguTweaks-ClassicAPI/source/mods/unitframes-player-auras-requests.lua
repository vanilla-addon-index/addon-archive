local T = ShaguTweaks.T

local PlayerAuras = ShaguTweaks.PlayerAuras
local lists, Print = PlayerAuras.lists, PlayerAuras.Print
local WHISPER_WAIT, GROUP_WAIT = 5, 15
local ECHO_WAIT = 3
local ECHO_EVENTS = { WHISPER = { "CHAT_MSG_WHISPER_INFORM" }, PARTY = { "CHAT_MSG_PARTY" },
  RAID = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" } }

local requests = {}
lists.requests = requests

local asked = {}
local menu
local nextMessage = 0
local pending, linksRejected
local echo = CreateFrame("Frame")
echo:SetScript("OnEvent", function()
  if arg2 == pending.sender and string.find(arg1, pending.buff, 1, true) then
    pending = nil
    this:UnregisterAllEvents()
  end
end)

local function SendPlain()
  if not pending then return end
  local plain = pending
  pending, linksRejected = nil, true
  echo:UnregisterAllEvents()
  SendChatMessage(plain.message, plain.channel, nil, plain.name)
end

local function GetLink(buff)
  local spell = PlayerAuras.BuffVersions(buff).spell
  local link = spell and not linksRejected and C_Spell.GetSpellLink(spell)
  return link and string.find(link, "[" .. buff .. "]", 1, true) and link
end

local function CanAsk(member)
  if member.test then return true end
  local unit = member.unit
  return not member.own and UnitName(unit) == member.name and UnitIsConnected(unit)
    and UnitIsVisible(unit) and not UnitIsDeadOrGhost(unit)
end

local function FindNext(button)
  local names = asked[button.auraName]
  local first
  for pass = 1, 2 do
    for _, member in ipairs(button.candidates) do
      if member.inParty == (pass == 1) and CanAsk(member) then
        if not names or not names[member.name] then return member end
        first = first or member
      end
    end
  end
  return first, first ~= nil
end

local function Send(text, buff, wait, test, target, channel, name)
  local link = GetLink(buff)
  if test then
    Print(string.format(T["Test mode, not sent. To %s: %s"], target, string.format(text, link or buff)))
    return true
  end
  local now = GetTime()
  if now < nextMessage then
    Print(string.format(T["Wait %d sec before asking again."], math.ceil(nextMessage - now)))
    return
  end
  nextMessage = now + wait
  if link then
    pending = { message = string.format(text, buff), buff = buff, channel = channel, name = name,
      sender = name or UnitName("player") }
    for _, event in ipairs(ECHO_EVENTS[channel]) do echo:RegisterEvent(event) end
    C_Timer.After(ECHO_WAIT, SendPlain)
  end
  SendChatMessage(string.format(text, link or buff), channel, nil, name)
  return true
end

local function Whisper(member, buff)
  return Send(T["Could I get %s, please?"], buff, WHISPER_WAIT, member.test, member.name,
    "WHISPER", member.name)
end

local function GetGroupChat()
  if GetNumRaidMembers() > 0 then return "RAID", T["raid chat"] end
  return "PARTY", T["party chat"]
end

local function AskForBlessing(member, ambiguous, name)
  if not CanAsk(member) then
    Print(string.format(T["%s can't be asked right now."], member.name))
  elseif ambiguous then
    local channel, chat = GetGroupChat()
    Send(T["Could a Paladin who hasn't blessed me yet give me %s, please?"], name, GROUP_WAIT,
      member.test, chat, channel)
  else
    Whisper(member, name)
  end
end

local function OpenBlessingMenu(button, member)
  local ambiguous = button.ambiguous
  local _, chat = GetGroupChat()
  menu = MenuUtil.CreateContextMenu(button:GetParent(), function(_, root)
    root:CreateTitle(string.format(T["Ask %s for:"], ambiguous and chat or member.name))
    for _, versions in ipairs(PlayerAuras.groupBuffs) do
      local name = versions[1]
      if versions.blessing and not lists.IsHeld(versions) then
        root:CreateButton(name, function() AskForBlessing(member, ambiguous, name) end)
      end
    end
  end)
end

requests.IsMenuOpen = function()
  return menu and menu:IsShown()
end

requests.Forget = function(name)
  asked[name] = nil
end

requests.Ask = function(button)
  local member, wrapped = FindNext(button)
  if not member then return end
  if button.blessing then
    OpenBlessingMenu(button, member)
  elseif Whisper(member, button.auraName) then
    if wrapped or not asked[button.auraName] then asked[button.auraName] = {} end
    asked[button.auraName][member.name] = true
    PlayerAuras.RefreshTooltip(button)
  end
end

requests.Describe = function(button)
  local member = FindNext(button)
  if not member then return end
  if button.ambiguous then
    local _, chat = GetGroupChat()
    return string.format(T["It is unknown which Paladin already blessed you. Shift+click to choose a blessing and ask in %s."], chat)
  end
  return string.format(button.blessing and T["Shift+click to choose a blessing from %s."]
    or T["Shift+click to ask %s."], member.name)
end
