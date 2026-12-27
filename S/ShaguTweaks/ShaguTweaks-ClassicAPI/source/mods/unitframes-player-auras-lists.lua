local T = ShaguTweaks.T

local PlayerAuras = ShaguTweaks.PlayerAuras
local settings, Print = PlayerAuras.settings, PlayerAuras.Print
local CONSOLIDATED, AUTO_CANCEL = T["Consolidated Buffs"], T["Auto-Cancel"]
local ICON = "Interface\\Icons\\INV_Misc_Book_09"
local CASTER_TOLERANCE = 3
local TEST_BUFFS, TEST_MISSING = 5, 3
local BLESSING_SPELL, BLESSING_LEVEL = 20217, 4
local POPUP_INSET, POPUP_CLOSE_DELAY = 10, .2

PlayerAuras.AddSettings({
  { field = "consolidate", section = CONSOLIDATED, title = T["Player Buffs Consolidate"], enabled = true,
    description = T["Collapses the buffs on your list behind one icon. Hover the icon to see them. Shift+right-click a buff to add it to the list or take it out, together with its single or group version. The list starts with the group buffs of each class."] },
  { field = "consolidatedInline", section = CONSOLIDATED, title = T["Consolidated Buffs in Buff Row"], enabled = true,
    sortAfter = T["Player Buffs Consolidate"],
    description = T["Shows the Consolidated Buffs icon at the start of the buffs instead of in its own group. In its own group you can drag it separately."] },
  { field = "missing", section = CONSOLIDATED, title = T["Player Buffs Show Missing"], enabled = true,
    description = T["Shows gray icons for buffs on your list that a nearby group member could give you. Each Paladin whose blessing you don't have gets one icon. Shift+left-click a gray icon to whisper one of them for the buff, or Shift+right-click to take it off the list."] },
  { field = "autoCancel", section = AUTO_CANCEL, title = T["Player Buffs Auto-Cancel"], enabled = true,
    description = T["Cancels the buffs on your list as soon as you get them. Ctrl+right-click a buff to add it, or use Show List below to see, add and remove buffs."] },
}, {
  { field = "consolidatedPerRow", section = CONSOLIDATED, title = T["Player Buffs Consolidated per Row"],
    min = 1, max = 16, default = 5, description = T["Sets the icons in each row of the popup."] },
})

local lists = {}
PlayerAuras.lists = lists

local consolidated, cancelled
local group = { prefix = "ShaguTweaksPlayerConsolidated", max = 32, buttons = {}, count = 0 }
local missing = { prefix = "ShaguTweaksPlayerMissing", max = 20, buttons = {}, count = 0 }
local held, members, knownSpells, blessers, auraData = {}, {}, {}, {}, {}
local roster, memberCount = {}, 0
local candidates, paladins = {}, {}
local testMembers = { { name = T["Test player"], inParty = true, test = true } }
local groupChanged, spellsChanged = true, true
local blessings = {}
for _, name in ipairs({ T["Blessing of Kings"], T["Blessing of Might"], T["Blessing of Wisdom"],
  T["Blessing of Light"], T["Blessing of Salvation"], T["Blessing of Sanctuary"], T["Blessing of Protection"],
  T["Blessing of Freedom"], T["Blessing of Sacrifice"], T["Greater Blessing of Kings"],
  T["Greater Blessing of Might"], T["Greater Blessing of Wisdom"], T["Greater Blessing of Light"],
  T["Greater Blessing of Salvation"], T["Greater Blessing of Sanctuary"] }) do
  blessings[string.lower(name)] = true
end
local book, icon, popup
local closing = 0
local cells, requested, present = {}, {}, {}

local function DefaultNames()
  local names = {}
  for _, versions in ipairs(PlayerAuras.groupBuffs) do
    for _, name in ipairs(versions) do PlayerAuras.AddName(names, name) end
  end
  return names
end

local function Truncate(list, count)
  local index = count + 1
  while list[index] do
    list[index] = nil
    index = index + 1
  end
end

lists.IsPopupOpen = function()
  return popup:IsShown()
end

local function ReadKnownSpells()
  for name in pairs(knownSpells) do knownSpells[name] = nil end
  local index = 1
  local name = GetSpellName(index, BOOKTYPE_SPELL)
  while name do
    knownSpells[name] = true
    index = index + 1
    name = GetSpellName(index, BOOKTYPE_SPELL)
  end
end

local function AddMember(unit, own, inParty)
  local name, level = UnitName(unit), UnitLevel(unit)
  local _, class = UnitClass(unit)
  if not name then return end
  inParty = inParty and true or false
  local member = roster[name]
  if not member then
    member = { name = name }
    roster[name] = member
  end
  memberCount = memberCount + 1
  local changed = members[memberCount] ~= member or member.unit ~= unit or member.class ~= class
    or member.level ~= level or member.own ~= own or member.inParty ~= inParty
  member.unit, member.class, member.level = unit, class, level
  member.own, member.inParty = own, inParty
  members[memberCount] = member
  return changed
end

local function ReadGroup()
  if not groupChanged then return end
  groupChanged = nil
  local previousCount, changed = memberCount, nil
  memberCount = 0
  local raid = GetNumRaidMembers()
  local count = raid > 0 and raid or GetNumPartyMembers()
  if count > 0 then
    if spellsChanged then
      spellsChanged, changed = nil, true
      ReadKnownSpells()
    end
    changed = AddMember("player", true, true) or changed
    for index = 1, count do
      local unit = (raid > 0 and "raid" or "party") .. index
      if UnitIsConnected(unit) and UnitIsVisible(unit) and not UnitIsUnit(unit, "player") then
        changed = AddMember(unit, false, raid == 0 or UnitInParty(unit)) or changed
      end
    end
  end
  for index = memberCount + 1, previousCount do members[index] = nil end
  return changed or memberCount ~= previousCount
end

lists.GroupChanged = function()
  groupChanged = true
end

lists.SpellsChanged = function()
  spellsChanged = true
end

lists.WantsGroup = function()
  return groupChanged and settings.consolidate and settings.missing and PlayerAuras.active
end

lists.UpdateGroup = function()
  return lists.WantsGroup() and ReadGroup()
end

local function CanCast(member, versions)
  return member.class == versions.class and (member.inParty or not versions.partyOnly)
    and (member.own and knownSpells[versions[1]] or not member.own and member.level >= (versions.level or 1))
end

local function IsListed(versions)
  for _, name in ipairs(versions) do
    if consolidated[string.lower(name)] then return true end
  end
end

lists.IsHeld = function(versions)
  for _, name in ipairs(versions) do
    if held[string.lower(name)] then return true end
  end
end

local function AddMissing(title, spell, sources, versions)
  if missing.count == missing.max then return end
  missing.count = missing.count + 1
  local button = missing.buttons[missing.count]
  button.candidates = button.candidates or {}
  local count = 0
  for index, member in ipairs(sources) do
    button.candidates[index], count = member, index
  end
  Truncate(button.candidates, count)
  button.auraName, button.versions = title, versions
  button.blessing, button.ambiguous = nil, nil
  PlayerAuras.SetIcon(button, C_Spell.GetSpellTexture(spell))
  button.icon:SetDesaturated(true)
  button:Show()
  return button
end

local function AddMissingBlessing(sources, ambiguous)
  local button = AddMissing(T["Blessing"], BLESSING_SPELL, sources)
  if button then button.blessing, button.ambiguous = true, ambiguous end
end

local function AddMissingBlessings()
  local count, unknown = 0, 0
  for _, member in ipairs(members) do
    if member.class == "PALADIN" and member.level >= BLESSING_LEVEL then
      local blessed
      for name, caster in pairs(held) do
        if blessings[name] and caster == member.name then blessed = true end
      end
      if not blessed then
        count = count + 1
        paladins[count] = member
      end
    end
  end
  Truncate(paladins, count)
  for name, caster in pairs(held) do
    if blessings[name] and caster == true then unknown = unknown + 1 end
  end
  for index = 1, count - unknown do
    if unknown == 0 then
      candidates[1] = paladins[index]
      Truncate(candidates, 1)
      AddMissingBlessing(candidates)
    else
      AddMissingBlessing(paladins, true)
    end
  end
end

local function FindMissing(testing)
  if not settings.consolidate or not settings.missing then return end
  if testing then
    for index = 1, TEST_MISSING do
      local versions = PlayerAuras.groupBuffs[index]
      AddMissing(versions[1], versions.spell, testMembers)
    end
    AddMissingBlessing(testMembers)
    AddMissingBlessing(testMembers, true)
    return
  end
  if not PlayerAuras.active then return end
  ReadGroup()
  if memberCount == 0 then return end
  local wantsBlessing
  for _, versions in ipairs(PlayerAuras.groupBuffs) do
    local listed = IsListed(versions)
    if listed and versions.blessing then
      wantsBlessing = true
    elseif lists.IsHeld(versions) then
      lists.requests.Forget(versions[1])
    elseif listed then
      local count = 0
      for _, member in ipairs(members) do
        if CanCast(member, versions) then
          count = count + 1
          candidates[count] = member
        end
      end
      Truncate(candidates, count)
      if candidates[1] then AddMissing(versions[1], versions.spell, candidates, versions) end
    end
  end
  if wantsBlessing then AddMissingBlessings() end
end

lists.ShowMissing = function(button)
  GameTooltip:SetText(button.auraName)
  GameTooltip:AddLine(T["Missing. Can come from:"], .3, 1, .8)
  local names = {}
  for _, member in ipairs(button.candidates) do table.insert(names, member.name) end
  GameTooltip:AddLine(table.concat(names, ", "), 1, 1, 1, 1)
  local hint = lists.requests.Describe(button)
  if hint then GameTooltip:AddLine(hint, 0, 1, 0, 1) end
end

local function SetConsolidated(versions, enabled)
  for _, name in ipairs(versions) do
    if enabled then PlayerAuras.AddName(consolidated, name) else consolidated[string.lower(name)] = nil end
  end
  Print(string.format(enabled and T["%s is now consolidated."] or T["%s is no longer consolidated."],
    table.concat(versions, " / ")))
  PlayerAuras.QueueRefresh()
end

lists.ClickMissing = function(button, mouseButton)
  if mouseButton == "LeftButton" then
    lists.requests.Ask(button)
  elseif button.versions then
    SetConsolidated(button.versions, false)
  end
end

lists.IsBlessing = function(name)
  return blessings[string.lower(name)]
end

local function FindBlesser(key, source, id, expiration)
  local caster = source and UnitName(source)
  if not caster and id then
    local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", id, auraData)
    caster = aura and aura.sourceGUID and UnitNameFromGUID(aura.sourceGUID)
  end
  if caster == "" or caster == UNKNOWNOBJECT then caster = nil end
  local known = blessers[key]
  if not caster then
    return known and math.abs(known.expiration - expiration) <= CASTER_TOLERANCE and known.caster
  end
  if not known then
    known = {}
    blessers[key] = known
  end
  known.caster, known.expiration = caster, expiration
  return caster
end

lists.GetGroup = function(name, source, testIndex, id, expiration)
  if not settings.consolidate then return end
  if not testIndex then
    local key = string.lower(name)
    held[key] = blessings[key] and FindBlesser(key, source, id, expiration or 0) or true
  end
  if testIndex and testIndex <= TEST_BUFFS or not testIndex and consolidated[string.lower(name)] then
    return group
  end
end

lists.ResolvePopup = function()
  icon:GetLeft()
  popup:GetLeft()
end

lists.BeginScan = function()
  group.count, missing.count = 0, 0
  for name in pairs(held) do held[name] = nil end
  for key in pairs(present) do present[key] = nil end
end

lists.CheckCancel = function(name, spellID, key)
  if not settings.autoCancel or not cancelled[string.lower(name)] then return end
  present[key] = true
  if requested[key] then return end
  requested[key] = true
  if not C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL|CANCELABLE", auraData) then return end
  C_Spell.CancelSpellByID(spellID)
  Print(string.format(T["Canceling %s."], name))
end

lists.EndScan = function(HideButton, testing)
  FindMissing(testing)
  for index = 1, missing.count do PlayerAuras.RefreshTooltip(missing.buttons[index]) end
  for key in pairs(requested) do
    if not present[key] then requested[key] = nil end
  end
  for index = group.count + 1, group.max do HideButton(group.buttons[index]) end
  for index = missing.count + 1, missing.max do HideButton(missing.buttons[index]) end
  local count = group.count + missing.count
  book.count = count > 0 and 1 or 0
  if count == 0 then
    icon:Hide()
    popup:Hide()
    return
  end

  icon.count:SetText(group.count > 0 and group.count or "")
  icon.icon:SetDesaturated(group.count == 0)
  icon:Show()
  for index = table.getn(cells), 1, -1 do table.remove(cells, index) end
  for index = 1, group.count do table.insert(cells, group.buttons[index]) end
  for index = 1, missing.count do table.insert(cells, missing.buttons[index]) end
  local perRow = settings.consolidatedPerRow
  local rows, across, down = PlayerAuras.LayoutCells(popup, cells, settings.buffSize, perRow, POPUP_INSET)
  popup:SetWidth(math.min(count, perRow) * across - settings.spacing + POPUP_INSET * 2)
  popup:SetHeight(rows * down - settings.spacing + POPUP_INSET * 2)
  popup:ClearAllPoints()
  if settings.growRight then
    popup:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, 0)
  else
    popup:SetPoint("TOPRIGHT", icon, "BOTTOMRIGHT", 0, 0)
  end
end

lists.UpdatePopup = function(elapsed)
  if not popup:IsShown() then return end
  if MouseIsOver(icon) or MouseIsOver(popup) or lists.requests.IsMenuOpen() then
    closing = 0
    return
  end
  closing = closing + elapsed
  if closing >= POPUP_CLOSE_DELAY then popup:Hide() end
end

lists.ToggleConsolidated = function(name)
  if not settings.consolidate then
    Print(T["Turn on Player Buffs Consolidate first."])
    return
  end
  SetConsolidated(PlayerAuras.BuffVersions(name), not consolidated[string.lower(name)])
end

lists.SetCancelled = function(name, enabled)
  if enabled then PlayerAuras.AddName(cancelled, name) else cancelled[string.lower(name)] = nil end
  lists.OnCancelledChanged()
  PlayerAuras.QueueRefresh()
end

lists.AddCancelled = function(name)
  if not settings.autoCancel then
    Print(T["Turn on Player Buffs Auto-Cancel first."])
    return
  end
  lists.SetCancelled(name, true)
  Print(string.format(T["%s will be canceled automatically. Type /playerauras autocancel %s to undo this."], name, name))
end

local function SortedNames(list)
  local names = {}
  for _, name in pairs(list) do table.insert(names, name) end
  table.sort(names)
  return names
end

lists.CancelledNames = function()
  return SortedNames(cancelled)
end

local function PrintList(label, list)
  local names = SortedNames(list)
  Print(label .. ": " .. (table.getn(names) > 0 and table.concat(names, ", ") or T["none"]))
end

local function PrintLists()
  PrintList(CONSOLIDATED, consolidated)
  PrintList(AUTO_CANCEL, cancelled)
end
PlayerAuras.commands.list = PrintLists

PlayerAuras.commands.consolidate = function(name)
  if name == "" then PrintLists() else lists.ToggleConsolidated(name) end
end

PlayerAuras.commands.autocancel = function(name)
  local key = string.lower(name)
  if name == "" then
    PrintLists()
  elseif cancelled[key] then
    lists.SetCancelled(name, false)
    Print(string.format(T["%s will no longer be canceled."], name))
  else
    lists.AddCancelled(name)
  end
end

local function IconOnEnter()
  closing = 0
  popup:Show()
  PlayerAuras.RefreshDriver()
end

lists.Enable = function(saved, iconGroup)
  book = iconGroup
  saved.consolidated = saved.consolidated or DefaultNames()
  saved.cancelled = saved.cancelled or {}
  consolidated, cancelled = saved.consolidated, saved.cancelled

  icon = PlayerAuras.CreateButton(book, "ShaguTweaksPlayerConsolidatedIcon", book.frame)
  book.buttons[1] = icon
  icon.icon:SetTexture(ICON)
  icon.count:Show()
  icon:SetScript("OnEnter", IconOnEnter)
  icon:SetScript("OnLeave", nil)

  popup = CreateFrame("Frame", "ShaguTweaksPlayerConsolidatedPopup", UIParent)
  popup:SetFrameStrata("DIALOG")
  popup:SetClampedToScreen(true)
  popup:EnableMouse(true)
  popup:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  popup:SetBackdropColor(0, 0, 0, .85)
  if ShaguTweaks.DarkenFrame then ShaguTweaks.DarkenFrame(popup) end
  popup:Hide()
  PlayerAuras.CreateButtons(group, popup)
  PlayerAuras.CreateButtons(missing, popup)
  for _, button in ipairs(missing.buttons) do
    button.missing = true
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  end
end
