local gfind = string.gmatch or string.gfind

local expansion
ShaguTweaks.GetExpansion = function()
  if expansion then return expansion end

  local _, _, _, client = GetBuildInfo()
  client = client or 11200

  -- detect client expansion once; the client build cannot change during a
  -- running session, so repeated helpers don't need to query it again.
  if client >= 20000 and client <= 20400 then
    expansion = "tbc"
  elseif client >= 30000 and client <= 30300 then
    expansion = "wotlk"
  else
    expansion = "vanilla"
  end

  return expansion
end

ShaguTweaks.GetGlobalEnv = function()
  if ShaguTweaks.GetExpansion() == 'vanilla' then
    return getfenv(0)
  else
    return _G or getfenv(0)
  end
end

local _G = ShaguTweaks.GetGlobalEnv()

-- Keep the full hyperlink payload and formatting outside the player's label.
ShaguTweaks.FormatChatPlayerLinks = function(text, formatLink, context)
  if type(text) ~= "string" or not string.find(text, "|Hplayer:", 1, true) then return text end
  local parts, cursor = {}, 1
  while true do
    local first, last, payload, label = string.find(text, "|Hplayer:([^|]+)|h(.-)|h", cursor)
    if not first then break end
    local nextPosition = last + 1
    if string.sub(text, nextPosition, nextPosition + 1) == "|r" then nextPosition = nextPosition + 2 end
    if string.sub(text, nextPosition, nextPosition) == "]" then
      nextPosition = nextPosition + 1
      if string.sub(text, nextPosition, nextPosition + 1) == "|r" then nextPosition = nextPosition + 2 end
    end
    local replacement
    if not string.find(label, "|H", 1, true) then
      local _, _, name = string.find(payload, "^([^:]+)")
      local shown = string.gsub(label, "|c%x%x%x%x%x%x%x%x", "")
      shown = string.gsub(shown, "|r", "")
      local bracketed = name and shown == "[" .. name .. "]"
      if name and (shown == name or bracketed) then
        replacement = formatLink(string.sub(text, first, last), payload, name, label, bracketed,
          string.sub(text, last + 1, nextPosition - 1), text, nextPosition, context)
      end
    end
    table.insert(parts, string.sub(text, cursor, first - 1))
    table.insert(parts, replacement or string.sub(text, first, nextPosition - 1))
    cursor = nextPosition
  end
  table.insert(parts, string.sub(text, cursor))
  return table.concat(parts)
end

local chatLinkColor, chatLinkColorEnabled, chatLinkLevel

local function FormatChatLink(link, payload, name, label, bracketed, suffix, original, nextPosition, color)
  local decorated = color and nextPosition > color and chatLinkColor(link, payload, name, label, bracketed, suffix) or link .. suffix
  local level = chatLinkLevel and chatLinkLevel(name, original, nextPosition)
  return level and decorated .. level or decorated
end

-- Match the original chat body as a suffix so the sender header can keep
-- ClassicAPI's color even when the body links to the sender again.
local function ChatBodyStart(text)
  local api = ShaguTweaks.API
  local _, body, sender
  if api and api.GetCurrentChatEvent then _, body, sender = api.GetCurrentChatEvent() end
  if sender and type(body) == "string" and body ~= "" then
    local ending = string.len(text)
    local length = string.len(body)
    while ending > length do
      local first = ending - length + 1
      if string.sub(text, first, ending) == body then return first end
      if string.sub(text, ending - 1, ending) ~= "|r" then break end
      ending = ending - 2
    end
  end

  -- Restored history has no active chat event. Recognize the standard
  -- player link followed by the chat header delimiter.
  local _, linkEnd = string.find(text, "|Hplayer:[^|]+|h.-|h")
  if not linkEnd then return end
  local _, boundary = string.find(text, "^[|r%]%s]*:%s", linkEnd + 1)
  if not boundary then
    _, boundary = string.find(text, "^[|r%]%s]* |c%x%x%x%x%x%x%x%x%d+|r:%s", linkEnd + 1)
  end
  if boundary then return boundary + 1 end
end

function ShaguTweaks.InstallChatPlayerLinkHook()
  if _G.Prat then return end
  for i = 1, _G.NUM_CHAT_WINDOWS do
    local frame = _G["ChatFrame" .. i]
    if frame and not frame.ShaguTweaksPlayerLinkHook then
      local addMessage = frame.AddMessage
      local function AddMessage(self, text, a1, a2, a3, a4, a5)
        if not _G.Prat then
          local color = chatLinkColorEnabled and chatLinkColorEnabled()
          if color and type(text) == "string" and string.find(text, "|Hplayer:", 1, true) then
            color = ChatBodyStart(text)
          else
            color = nil
          end
          if color or chatLinkLevel then text = ShaguTweaks.FormatChatPlayerLinks(text, FormatChatLink, color) end
        end
        return addMessage(self, text, a1, a2, a3, a4, a5)
      end
      frame.ShaguTweaksPlayerLinkHook = AddMessage
      frame.AddMessage = AddMessage
    end
  end
end

function ShaguTweaks.SetChatPlayerLinkColor(formatLink, enabled)
  chatLinkColor, chatLinkColorEnabled = formatLink, enabled
  ShaguTweaks.InstallChatPlayerLinkHook()
end

function ShaguTweaks.SetChatPlayerLinkLevel(formatLevel)
  chatLinkLevel = formatLevel
  ShaguTweaks.InstallChatPlayerLinkHook()
end

local gradientcolors = {}
ShaguTweaks.GetColorGradient = function(perc)
  perc = perc > 1 and 1 or perc
  perc = perc < 0 and 0 or perc
  perc = floor(perc*100)/100

  local index = perc
  if not gradientcolors[index] then
    local r1, g1, b1, r2, g2, b2

    if perc <= 0.5 then
      perc = perc * 2
      r1, g1, b1 = 1, 0, 0
      r2, g2, b2 = 1, 1, 0
    else
      perc = perc * 2 - 1
      r1, g1, b1 = 1, 1, 0
      r2, g2, b2 = 0, 1, 0
    end

    local r = ShaguTweaks.round(r1 + (r2 - r1) * perc, 4)
    local g = ShaguTweaks.round(g1 + (g2 - g1) * perc, 4)
    local b = ShaguTweaks.round(b1 + (b2 - b1) * perc, 4)
    local h = ShaguTweaks.rgbhex(r,g,b)

    gradientcolors[index] = {}
    gradientcolors[index].r = r
    gradientcolors[index].g = g
    gradientcolors[index].b = b
    gradientcolors[index].h = h
  end

  return gradientcolors[index].r,
    gradientcolors[index].g,
    gradientcolors[index].b,
    gradientcolors[index].h
end

ShaguTweaks.HookScript = function(f, script, func)
  local prev = f:GetScript(script)
  f:SetScript(script, function(a1,a2,a3,a4,a5,a6,a7,a8,a9)
    if prev then prev(a1,a2,a3,a4,a5,a6,a7,a8,a9) end
    func(a1,a2,a3,a4,a5,a6,a7,a8,a9)
  end)
end

-- One event listener for deferred addon/global initialization. Deliberately
-- retain the old three triggers rather than invoking already-ready hooks inline.
do
  local listener, draining
  local pending, ready, checked = {}, {}, {}
  local function Drain()
    if draining then return end
    draining = true
    local previousThis, previousEvent = this, event
    local a1,a2,a3,a4,a5,a6,a7,a8,a9 = arg1,arg2,arg3,arg4,arg5,arg6,arg7,arg8,arg9
    local remaining = 0
    local count = table.getn(pending)
    for i = 1, count do
      local entry = pending[i]
      local available = checked[entry.name]
      if available == nil then
        available = (IsAddOnLoaded(entry.name) or _G[entry.name]) and true or false
        checked[entry.name] = available
      end
      if available then table.insert(ready, entry)
      else remaining = remaining + 1; pending[remaining] = entry end
    end
    for i = count, remaining + 1, -1 do pending[i] = nil end
    table.setn(pending, remaining) -- Lua 5.0 caches lengths used by table.insert.
    for name in pairs(checked) do checked[name] = nil end
    -- Dispatch only the snapshot: callbacks may register more work/load addons.
    for i = 1, table.getn(ready) do
      local callback = ready[i].callback
      ready[i] = nil
      this, event = listener, previousEvent
      arg1,arg2,arg3,arg4,arg5,arg6,arg7,arg8,arg9 = a1,a2,a3,a4,a5,a6,a7,a8,a9
      listener.func = callback
      local ok, failure = pcall(callback, listener)
      listener.func = nil
      if not ok then pcall(geterrorhandler(), failure) end
    end
    table.setn(ready, 0)
    this, event = previousThis, previousEvent
    arg1,arg2,arg3,arg4,arg5,arg6,arg7,arg8,arg9 = a1,a2,a3,a4,a5,a6,a7,a8,a9
    draining = nil
    if not next(pending) then listener:UnregisterAllEvents() end
  end
  ShaguTweaks.HookAddonOrVariable = function(addon, func)
    if not listener then listener = CreateFrame("Frame", nil); listener:SetScript("OnEvent", Drain) end
    if not next(pending) then
      listener:RegisterEvent("ADDON_LOADED")
      listener:RegisterEvent("VARIABLES_LOADED")
      listener:RegisterEvent("PLAYER_ENTERING_WORLD")
    end
    table.insert(pending, { name = addon, callback = func })
  end
end

ShaguTweaks.hooksecurefunc = function(tbl, name, func, prepend)
  if type(tbl) == "string" then
    prepend, func, name, tbl = func, name, tbl, _G
  end

  if not tbl or type(tbl[name]) ~= "function" or type(func) ~= "function" then return end

  -- Capture each hook's state in its own closure. The old implementation keyed
  -- shared state by tostring(func), so reusing the same callback for another
  -- hook could overwrite the first wrapper's original function.
  local old = tbl[name]
  local new = func

  if prepend then
    tbl[name] = function(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16)
      new(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16)
      return old(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16)
    end
  else
    tbl[name] = function(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16)
      local r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12, r13, r14, r15, r16 = old(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16)
      new(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16)
      return r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12, r13, r14, r15, r16
    end
  end
end

local sanitize_cache = {}
ShaguTweaks.SanitizePattern = function(pattern)
  if not sanitize_cache[pattern] then
    local ret = pattern
    -- escape magic characters
    ret = gsub(ret, "([%+%-%*%(%)%?%[%]%^])", "%%%1")
    -- remove capture indexes
    ret = gsub(ret, "%d%$","")
    -- catch all characters
    ret = gsub(ret, "(%%%a)","%(%1+%)")
    -- convert all %s to .+
    ret = gsub(ret, "%%s%+",".+")
    -- set priority to numbers over strings
    ret = gsub(ret, "%(.%+%)%(%%d%+%)","%(.-%)%(%%d%+%)")
    -- cache it
    sanitize_cache[pattern] = ret
  end

  return sanitize_cache[pattern]
end

local capture_cache = {}
ShaguTweaks.GetCaptures = function(pat)
  local r = capture_cache

  if not r[pat] then
    for a, b, c, d, e in gfind(gsub(pat, "%((.+)%)", "%1"), gsub(pat, "%d%$", "%%(.-)$")) do
      r[pat] = { a, b, c, d, e}
    end

    r[pat] = r[pat] or {}
  end

  return r[pat][1], r[pat][2], r[pat][3], r[pat][4], r[pat][5]
end

ShaguTweaks.cmatch = function(str, pat)
  -- read capture indexes
  local a,b,c,d,e = ShaguTweaks.GetCaptures(pat)
  local _, _, va, vb, vc, vd, ve = string.find(str, ShaguTweaks.SanitizePattern(pat))

  -- put entries into the proper return values
  local ra, rb, rc, rd, re
  ra = e == "1" and ve or d == "1" and vd or c == "1" and vc or b == "1" and vb or va
  rb = e == "2" and ve or d == "2" and vd or c == "2" and vc or a == "2" and va or vb
  rc = e == "3" and ve or d == "3" and vd or a == "3" and va or b == "3" and vb or vc
  rd = e == "4" and ve or a == "4" and va or c == "4" and vc or b == "4" and vb or vd
  re = a == "5" and va or d == "5" and vd or c == "5" and vc or b == "5" and vb or ve

  return ra, rb, rc, rd, re
end

local timer
ShaguTweaks.QueueFunction = function(a1,a2,a3,a4,a5,a6,a7,a8,a9)
  if not timer then
    timer = CreateFrame("Frame")
    timer.queue = {}
    timer.interval = TOOLTIP_UPDATE_TIME
    timer.DeQueue = function()
      local item = table.remove(timer.queue,1)
      if item then
        item[1](item[2],item[3],item[4],item[5],item[6],item[7],item[8],item[9])
      end
      if table.getn(timer.queue) == 0 then
        timer:Hide() -- no need to run the OnUpdate when the queue is empty
      end
    end
    timer:SetScript("OnUpdate",function()
      this.sinceLast = (this.sinceLast or 0) + arg1
      while (this.sinceLast > this.interval) do
        this.DeQueue()
        this.sinceLast = this.sinceLast - this.interval
      end
    end)
  end
  table.insert(timer.queue,{a1,a2,a3,a4,a5,a6,a7,a8,a9})
  timer:Show() -- start the OnUpdate
end

ShaguTweaks.strsplit = function(delimiter, subject)
  if not subject then return nil end
  local delimiter, fields = delimiter or ":", {}
  local pattern = string.format("([^%s]+)", delimiter)
  string.gsub(subject, pattern, function(c) fields[table.getn(fields)+1] = c end)
  return unpack(fields)
end

ShaguTweaks.rgbhex = function(r, g, b, a)
  local _r, _g, _b, _a

  if type(r) == "table" then
    if r.r then
      _r, _g, _b, _a = r.r, r.g, r.b, (r.a or 1)
    elseif table.getn(r) >= 3 then
      _r, _g, _b, _a = r[1], r[2], r[3], (r[4] or 1)
    end
  elseif tonumber(r) then
    _r, _g, _b, _a = r, g, b, (a or 1)
  end

  if _r and _g and _b and _a then
    -- limit values to 0-1
    _r = _r + 0 > 1 and 1 or _r + 0
    _g = _g + 0 > 1 and 1 or _g + 0
    _b = _b + 0 > 1 and 1 or _b + 0
    _a = _a + 0 > 1 and 1 or _a + 0
    return string.format("|c%02x%02x%02x%02x", _a*255, _r*255, _g*255, _b*255)
  end

  return ""
end

local border = {
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 8, edgeSize = 16,
  insets = { left = 0, right = 0, top = 0, bottom = 0 }
}
ShaguTweaks.AddBorder = function(frame, inset, color)
  if not frame then return end
  if frame.ShaguTweaks_border then return frame.ShaguTweaks_border end

  local top, right, bottom, left

  if type(inset) == "table" then
    top, right, bottom, left = unpack((inset))
    left, bottom = -left, -bottom
  end

  if not frame.ShaguTweaks_border then
    frame.ShaguTweaks_border = CreateFrame("Frame", nil, frame)
    frame.ShaguTweaks_border:SetPoint("TOPLEFT", frame, "TOPLEFT", (left or -inset), (top or inset))
    frame.ShaguTweaks_border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", (right or inset), (bottom or -inset))
    frame.ShaguTweaks_border:SetBackdrop(border)

    if color then
      frame.ShaguTweaks_border:SetBackdropBorderColor(color.r, color.g, color.b, 1)
    end
  end

  return frame.ShaguTweaks_border
end

ShaguTweaks.round = function(input, places)
  if not places then places = 0 end
  if type(input) == "number" and type(places) == "number" then
    local pow = 1
    for i = 1, places do pow = pow * 10 end
    return floor(input * pow + 0.5) / pow
  end
end

ShaguTweaks.Abbreviate = function(number, eachk)
  local sign = number < 0 and -1 or 1
  number = math.abs(number)

  if number > 1000000 then
    return ShaguTweaks.round(number/1000000*sign,2) .. "m"
  elseif not eachk and number > 10000 then
    return ShaguTweaks.round(number/1000*sign,2) .. "k"
  elseif eachk and number > 1000 then
    return ShaguTweaks.round(number/1000*sign,2) .. "k"
  end

  return number
end

ShaguTweaks.TimeConvert = function(remaining)
  local color = "|cffffffff"

  if remaining < 5 then
    color = "|cffff5555"
  elseif remaining < 10 then
    color = "|cffffff55"
  end

  if remaining < 60 then
    return color..ceil(remaining)
  elseif remaining < 3600 then
    return color..ceil(remaining/60).."m"
  elseif remaining < 86400 then
    return color..ceil(remaining/3600).."h"
  else
    return color..ceil(remaining/86400).."d"
  end
end

-- http://lua-users.org/wiki/SortedIteration
local function __genOrderedIndex(t, sortFunc)
  local orderedIndex = {}
  for key in pairs(t) do
    table.insert( orderedIndex, key )
  end
  table.sort(orderedIndex, sortFunc)
  return orderedIndex
end

local function orderedNext(t, state)
  local key = nil
  if state == nil then
    key = t.__orderedIndex[1]
  else
    for i = 1,table.getn(t.__orderedIndex) do
      if t.__orderedIndex[i] == state then
        key = t.__orderedIndex[i+1]
      end
    end
  end

  if key then
    return key, t[key]
  end

  t.__orderedIndex = nil
  return
end

ShaguTweaks.spairs = function(t, sortFunc)
  t.__orderedIndex = __genOrderedIndex(t, sortFunc)
  return orderedNext, t, nil
end

local function LegacyItemIDFromLink(itemLink)
  if not itemLink then return end
  local _, _, itemID = string.find(itemLink, "item:(%d+)")
  return itemID and tonumber(itemID) or nil
end

ShaguTweaks.GetItemIDFromLink = function(itemLink)
  local API = ShaguTweaks.API
  if API and API.GetItemIDFromLink then
    return API.GetItemIDFromLink(itemLink)
  end
  return LegacyItemIDFromLink(itemLink)
end

ShaguTweaks.GetItemCount = function(itemName)
  if not itemName then return 0 end

  local API = ShaguTweaks.API
  local count = 0
  for bag = 4, 0, -1 do
    for slot = 1, GetContainerNumSlots(bag) do
      local itemCount = API and API.GetContainerItemStackCount
        and API.GetContainerItemStackCount(bag, slot) or 0

      if itemCount > 0 then
        local itemID = API and API.GetContainerItemID
          and API.GetContainerItemID(bag, slot)
        local queryName = itemID and API and API.GetItemNameByID
          and API.GetItemNameByID(itemID)

        if queryName == itemName then
          count = count + itemCount
        end
      end
    end
  end

  return count
end
