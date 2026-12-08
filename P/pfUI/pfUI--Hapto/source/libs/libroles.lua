-- load pfUI environment
setfenv(1, pfUI:GetEnvironment())

--[[ libroles ]]--
-- (Duciel) The group roles set by hand from the unit right-click menus: tank
-- and healer (any number of players; a player is one or the other, never
-- both: giving one takes the other), banker and disenchanter (one player
-- each). They are saved per character in
-- pfUI_cache["roles"][realm][character], keyed by player name, so they
-- survive a /reload. The raid leader and assistants (the party leader in a
-- party; the master looter too for the loot roles) set them, for the whole
-- group: see [ Sync ]. The other players do not get the menu entries, and
-- only see what those players set.
-- Players who left the group are dropped on the next roster update; every
-- role is cleared when solo, when joining a group, and on a login or reload
-- in a group other than the saved one (see [ Group ]).
--
-- Raid frames sort and mark the tanks, nameplates color the mobs they hold,
-- the master loot menu offers the banker and the disenchanter. The unit
-- frames show the tank or healer mark in their top right corner and the
-- banker and disenchanter marks next to the leader crown; the Raid tab of
-- the social panel shows one mark per member in its leader / assistant slot,
-- and a tank and healer counter (names in its tooltip) beside the top buttons.
-- The banker and the disenchanter are loot business: their marks show only
-- to a player who runs the loot (leader, assistant or master looter).
--
-- Roles: "tank", "healer", "banker", "disenchanter".
--
-- External functions:
--   GetPlayerRole(name, role)
--     Returns true when the player has the role, else nil.
--
--   SetPlayerRole(name, role, state, nosync)
--     Gives (state true) or takes (state nil) the role. A one-player role
--     moves to the given player; giving tank takes healer and the reverse.
--     Sent to the group when the player may set it, unless nosync.
--
--   TogglePlayerRole(name, role)
--     Gives the role, or takes it if the player already has it.
--
--   GetRolePlayers(role)
--     Returns the saved table of [name] = true for that role: its keys are
--     the players' names (for name in pairs(GetRolePlayers("healer"))). Read
--     it only; change it through SetPlayerRole. nil before the saved
--     variables are loaded.
--
--   GetRolePlayer(role)
--     Returns the player holding a one-player role, or nil.
--
--   GetRoleUnits(role, units)
--     Returns an array of the unit ids of the group members who have the
--     role, in roster order: "raid1".."raid40" in a raid (the player too, as
--     its own raidN), else "player" and "party1".."party4"; empty when solo.
--     Fills `units` when given (emptied first), to spare a new table on
--     frequent calls. Offline or distant members are included: check them
--     with UnitIsConnected / UnitIsVisible / CheckInteractDistance.
--
--   UnitHasRole(unit, role)
--     Returns true when the player on `unit` has the role, else nil.
--
--   RegisterRoleCallback(func)
--     Runs func() whenever any role changes (set, taken, received from the
--     group, players who left dropped, all cleared), and when the player
--     starts or stops running the loot (the loot marks then show or hide).
--     No arguments: read the roles again. One change can run it more than
--     once (a tank made healer: tank taken, then healer given), so queue the
--     heavy work rather than doing it in func.
--
--   IsRoleManager()
--     Returns true while the player is the raid leader or an assistant, or
--     the party leader: the players who set the roles for the group.
--
--   IsLootManager()
--     Returns true while the player is the group leader, a raid assistant or
--     the master looter: the players who see the banker and disenchanter.
--
--   AddRoleMenuButton(token, role, settext, unsettext, group)
--     Makes the UnitPopup entry `token` toggle `role` on the menu's player,
--     labelled settext or unsettext as the player has the role or not. The
--     caller adds the token to the UnitPopupMenus it wants. The entry only
--     shows to the players who may set the role (see IsRoleManager and
--     IsLootManager); `group` is kept for the callers, and unused.
--
--   GetUnitPopupShown()
--     Returns the UnitPopupShown flags of the menu level being built, in
--     whichever layout the client has (Turtle: per level; 1.12.1: flat).
--
--   GetPlayerTopRole(name)
--     Returns the first role of the player the viewer may see, in the order
--     tank, healer, banker, disenchanter, or nil.
--
--   SetRoleTexture(texture, role)
--     Puts the role's mark on a texture.
--
--   SetRoleIcons(frame, name, size, roles, list)
--     Fills `frame` with one mark of `size` per role of `name` among `list`
--     (the roles to consider, in order; all of them by default), side by side,
--     and shows it, or hides it when there is none. A `roles` table of
--     [role] = true stands in for the player's roles, for previews.
--
-- (Duciel) For the other addons: the global table pfUIRoles. It reads the
-- roles only; they are set from pfUI's unit menus. Roles: "tank", "healer",
-- "banker", "disenchanter" (an unknown role has no players).
--   pfUIRoles.version
--     1; raised if the table changes.
--
--   pfUIRoles.GetPlayers(role, names)
--     Returns an array of the names of the players with the role, sorted.
--     A copy: changing it changes nothing in pfUI. Fills `names` when given
--     (emptied first), to spare a new table on frequent calls.
--
--   pfUIRoles.GetUnits(role, units)
--     Returns an array of the unit ids of the group members with the role
--     (see GetRoleUnits above).
--
--   pfUIRoles.UnitHasRole(unit, role)
--     Returns true when the player on `unit` has the role, else nil.
--
--   pfUIRoles.RegisterCallback(func)
--     Runs func() after any role change (see RegisterRoleCallback above). An
--     error in func goes to the error handler and does not stop pfUI's own.
--
--   Example, in another addon:
--     if pfUIRoles then
--       pfUIRoles.RegisterCallback(function()
--         for _, unit in ipairs(pfUIRoles.GetUnits("healer")) do
--           -- UnitMana(unit) / UnitManaMax(unit) ...
--         end
--       end)
--     end

-- return instantly when another libroles is already active
if pfUI.api.libroles then return end
pfUI.api.libroles = true

-- single: only one player at a time
-- loot: only shown to the players who run the loot
-- excludes: the role a player loses on getting this one (Duciel)
local ROLES = {
  tank = { excludes = "healer" },
  healer = { excludes = "tank" },
  banker = { single = true, loot = true },
  disenchanter = { single = true, loot = true },
}

-- display order of the marks
local ROLE_ORDER = { "tank", "healer", "banker", "disenchanter" }

-- The client has no group marks for these roles (UI-Group-MainTankIcon came
-- with 2.0 and is not in this client's data), so they are pfUI's own: drawn
-- after UI-Group-LeaderIcon / AssistantIcon / MasterLooter, in their palette,
-- outline and 16x16 size, to read as one set with them.
local ROLE_ICONS = {
  tank = "img:roletank",
  healer = "img:rolehealer",
  banker = "img:rolebank",
  disenchanter = "img:roledisenchant",
}

local store
local callbacks = {}

-- the roles of this character; nil until the saved variables are loaded
local function Store()
  if store then return store end
  local player = UnitName("player")
  if not pfUI_cache or not player then return nil end

  local realm = GetRealmName()
  pfUI_cache["roles"] = pfUI_cache["roles"] or {}
  pfUI_cache["roles"][realm] = pfUI_cache["roles"][realm] or {}
  pfUI_cache["roles"][realm][player] = pfUI_cache["roles"][realm][player] or {}
  store = pfUI_cache["roles"][realm][player]

  for role in pairs(ROLES) do
    store[role] = store[role] or {}
  end

  return store
end

local function Fire()
  for i = 1, table.getn(callbacks) do
    callbacks[i]()
  end
end

function GetPlayerRole(name, role)
  local db = Store()
  if not db or not name or not db[role] then return nil end
  return db[role][name]
end

-- sends a change to the group; set further down, with the rest of the sync
local Broadcast

-- The change itself, as made here or received from the group. Returns true
-- when something changed, and the role the player lost for it (tank or
-- healer), if any.
local function ApplyRole(name, role, state)
  local db = Store()
  if not db or not name or not ROLES[role] then return end
  state = state and true or nil
  if db[role][name] == state then return end

  if state and ROLES[role].single then
    for other in pairs(db[role]) do db[role][other] = nil end
  end

  -- (Duciel) tank and healer exclude each other: the other one goes
  local excluded = state and ROLES[role].excludes
  if excluded and db[excluded][name] then
    db[excluded][name] = nil
  else
    excluded = nil
  end

  db[role][name] = state
  Fire()
  return true, excluded
end

-- A role set by a player who may (see IsRoleManager) goes to the whole
-- group; nosync keeps it here (the roles other addons write).
function SetPlayerRole(name, role, state, nosync)
  local changed, excluded = ApplyRole(name, role, state)
  if changed and not nosync and Broadcast then
    -- (Duciel) the role taken goes first, as its own message: a pfUI that
    -- does not know the healer still drops the tank of a player made healer
    if excluded then Broadcast(name, excluded, nil) end
    Broadcast(name, role, state)
  end
end

function TogglePlayerRole(name, role)
  SetPlayerRole(name, role, not GetPlayerRole(name, role))
end

function GetRolePlayers(role)
  local db = Store()
  return db and db[role]
end

function GetRolePlayer(role)
  local db = Store()
  if not db or not db[role] then return nil end
  return next(db[role])
end

function RegisterRoleCallback(func)
  table.insert(callbacks, func)
end

-- (Duciel) the members with the role, as unit ids; see the header
function GetRoleUnits(role, units)
  units = units or {}
  while table.getn(units) > 0 do table.remove(units) end

  local players = GetRolePlayers(role)
  if not players or not next(players) or not IsInGroup() then return units end

  if IsInRaid() then
    for i = 1, GetNumRaidMembers() do
      local name = GetRaidRosterInfo(i)
      if name and players[name] then table.insert(units, "raid"..i) end
    end
  else
    if players[UnitName("player")] then table.insert(units, "player") end
    for i = 1, GetNumPartyMembers() do
      local name = UnitName("party"..i)
      if name and players[name] then table.insert(units, "party"..i) end
    end
  end

  return units
end

function UnitHasRole(unit, role)
  local name = unit and UnitName(unit)
  return name and GetPlayerRole(name, role) or nil
end

-- [ Public API ]
-- (Duciel) The roles for the other addons, read only: see the header. A bare
-- assignment lands on pfUI.env, so set the global explicitly.
_G.pfUIRoles = {
  version = 1,

  GetPlayers = function(role, names)
    names = names or {}
    while table.getn(names) > 0 do table.remove(names) end

    local players = GetRolePlayers(role)
    if players then
      for name in pairs(players) do table.insert(names, name) end
      table.sort(names)
    end

    return names
  end,

  GetUnits = function(role, units)
    return GetRoleUnits(role, units)
  end,

  UnitHasRole = function(unit, role)
    return UnitHasRole(unit, role)
  end,

  RegisterCallback = function(func)
    if type(func) ~= "function" then return end
    RegisterRoleCallback(function()
      local ok, err = pcall(func)
      if not ok then
        local handler = geterrorhandler and geterrorhandler()
        if handler then handler(err) end
      end
    end)
  end,
}

function GetUnitPopupShown()
  local shown = UnitPopupShown[UIDROPDOWNMENU_MENU_LEVEL or 1]
  if type(shown) ~= "table" then shown = UnitPopupShown end
  return shown
end

-- [ Viewer ]
-- The players who set the roles for the group: the raid leader and its
-- assistants, the party leader.
function IsRoleManager()
  if not IsInGroup() then return nil end
  if IsInRaid() then
    return (IsRaidLeader() or IsRaidOfficer()) and true or nil
  end
  return IsPartyLeader() and true or nil
end

function IsLootManager()
  if IsRoleManager() then return true end
  if not IsInGroup() then return nil end

  -- the master looter, as the unit frames' loot mark finds them
  local method, group, raid = GetLootMethod()
  if method ~= "master" then return nil end
  if group == 0 then return true end
  if raid and UnitIsUnit("raid"..raid, "player") then return true end
  return nil
end

local function MayShow(role)
  return not ROLES[role].loot or IsLootManager()
end

-- [ Icons ]
function SetRoleTexture(texture, role)
  texture:SetTexture(pfUI.media[ROLE_ICONS[role]])
  texture:SetTexCoord(0, 1, 0, 1)
  texture:SetVertexColor(1, 1, 1)
end

function GetPlayerTopRole(name)
  if not name then return nil end
  for _, role in ipairs(ROLE_ORDER) do
    if GetPlayerRole(name, role) and MayShow(role) then return role end
  end
end

function SetRoleIcons(frame, name, size, roles, list)
  local count = 0
  frame.icons = frame.icons or {}

  for _, role in ipairs(list or ROLE_ORDER) do
    local active
    if roles then
      active = roles[role]
    else
      active = name and GetPlayerRole(name, role) and MayShow(role)
    end

    if active then
      count = count + 1
      local icon = frame.icons[count]
      if not icon then
        icon = frame:CreateTexture(nil, "OVERLAY")
        frame.icons[count] = icon
      end

      SetRoleTexture(icon, role)
      icon:ClearAllPoints()
      icon:SetWidth(size)
      icon:SetHeight(size)
      icon:SetPoint("LEFT", frame, "LEFT", (count - 1) * size, 0)
      icon:Show()
    end
  end

  for i = count + 1, table.getn(frame.icons) do
    frame.icons[i]:Hide()
  end

  if count > 0 then
    frame:SetWidth(count * size)
    frame:SetHeight(size)
    frame:Show()
  else
    frame:Hide()
  end

  return count
end

-- [ Roster ]
-- Every member's name, or nil while one is not known yet: pruning then would
-- drop a member who is still there.
local members = {}
local function RosterNames()
  for name in pairs(members) do members[name] = nil end

  if IsInRaid() then
    for i = 1, GetNumRaidMembers() do
      local name = GetRaidRosterInfo(i)
      if not name or name == UNKNOWNOBJECT then return nil end
      members[name] = true
    end
  else
    members[UnitName("player")] = true
    for i = 1, GetNumPartyMembers() do
      local name = UnitName("party"..i)
      if not name or name == UNKNOWNOBJECT then return nil end
      members[name] = true
    end
  end

  return members
end

-- [ Sync ]
-- The roles set by the raid leader and its assistants (the party leader in a
-- party; the master looter too for the banker and the disenchanter) go to
-- the whole group as addon messages, and only theirs are taken in:
--   S:<role>:<name>     give the role
--   C:<role>:<name>     take it
--   F:<role>:<a>,<b>    the whole list of that role (A: adds a further part)
--   R                   ask for the whole state
-- A player who joins the group, or reloads in it, asks; the leader answers
-- at once, the assistants a little later unless someone answered already
-- with every role.
-- (Duciel) A pfUI that does not know a role (the healer, for one older than
-- it) drops its messages unread: ROLES[role] is nil there. A tank made
-- healer is sent as two messages (tank taken, healer given) so that it
-- loses its tank mark there too. An answer from such a pfUI lacks the
-- healers, so it does not stop the assistants who know them from answering.
local PREFIX = "pfUIroles"
local gfind = string.gfind or string.gmatch

local function Send(msg)
  if not IsInGroup() then return end
  SendAddonMessage(PREFIX, msg, IsInRaid() and "RAID" or "PARTY")
end

-- whether `sender` may set `role` for the group
local function MayCommand(sender, role)
  if IsInRaid() then
    for i = 1, GetNumRaidMembers() do
      local name, rank = GetRaidRosterInfo(i)
      if name == sender then
        if rank and rank > 0 then return true end
        break
      end
    end
  else
    for i = 1, GetNumPartyMembers() do
      if UnitName("party"..i) == sender then
        if UnitIsPartyLeader("party"..i) then return true end
        break
      end
    end
  end

  if ROLES[role] and ROLES[role].loot then
    local method, group, raid = GetLootMethod()
    if method == "master" then
      local unit = raid and ("raid"..raid) or (group and group > 0 and ("party"..group))
      if unit and UnitName(unit) == sender then return true end
    end
  end
end

Broadcast = function(name, role, state)
  if not IsRoleManager() and not (ROLES[role].loot and IsLootManager()) then return end
  Send((state and "S:" or "C:") .. role .. ":" .. name)
end

local function SendState()
  local db = Store()
  if not db then return end
  for _, role in ipairs(ROLE_ORDER) do
    if IsRoleManager() or (ROLES[role].loot and IsLootManager()) then
      local kind, list = "F:", ""
      for name in pairs(db[role]) do
        -- an addon message holds 255 characters
        if string.len(list) + string.len(name) > 200 then
          Send(kind .. role .. ":" .. list)
          kind, list = "A:", ""
        end
        list = list == "" and name or (list .. "," .. name)
      end
      Send(kind .. role .. ":" .. list)
    end
  end
end

local reply
local received = {}
-- the roles a full answer came in for since the last request (Duciel)
local answered = {}

local function OnMessage(sender, msg)
  if msg == "R" then
    if not IsRoleManager() then return end
    if reply then reply:Cancel() end
    for role in pairs(answered) do answered[role] = nil end
    local leader = IsRaidLeader() or (not IsInRaid() and IsPartyLeader())
    reply = C_Timer.NewTimer(leader and .5 or (1.5 + math.random() * 2), function()
      reply = nil
      SendState()
    end)
    return
  end

  local _, _, kind, role, rest = string.find(msg, "^(%a):(%a+):(.*)$")
  if not kind or not ROLES[role] or not MayCommand(sender, role) then return end

  if kind == "S" or kind == "C" then
    ApplyRole(rest, role, kind == "S")
  elseif kind == "F" or kind == "A" then
    -- someone answered with every role: no need to answer as well
    if kind == "F" then answered[role] = true end
    if reply then
      local all = true
      for known in pairs(ROLES) do
        if not answered[known] then all = nil break end
      end
      if all then reply:Cancel() reply = nil end
    end

    for name in pairs(received) do received[name] = nil end
    for name in gfind(rest, "[^,]+") do received[name] = true end

    local db = Store()
    if kind == "F" and db then
      for name in pairs(db[role]) do
        if not received[name] then ApplyRole(name, role, nil) end
      end
    end
    for name in pairs(received) do ApplyRole(name, role, true) end
  end
end

-- [ Group ]
-- The saved roles only serve to outlive a /reload (or a short disconnect)
-- in the same group, however long the player was away. Saved with them, in
-- db.group: the group's leader and its members. Each roster check then:
--   solo                   clears every role, the player's own included: the
--                          group is gone, even if it was left while offline
--   first look this session (login, reload): keeps the roles only if the
--                          group is the saved one (same leader, a saved member
--                          other than the player still there), else clears
--                          them; then asks the group, whose answer replaces
--                          them when it comes
--   joined from solo       clears every role and asks the group
--   then                   drops the roles of the players who left
-- Right after a login the roster can read empty, or with unknown names, for
-- a moment: the first check waits a little, and an unknown name defers it.
-- nil until the first check of this session, then whether in a group
local grouped

-- no check before this time (GetTime): a few seconds after the load, and
-- after the first PLAYER_ENTERING_WORLD
local settle = GetTime() + 5
local entered

local function ClearAll(db)
  local changed
  for role in pairs(ROLES) do
    for name in pairs(db[role]) do
      db[role][name] = nil
      changed = true
    end
  end
  return changed
end

local function GroupLeader()
  if IsInRaid() then
    for i = 1, GetNumRaidMembers() do
      local name, rank = GetRaidRosterInfo(i)
      if rank == 2 then return name end
    end
  elseif IsPartyLeader() then
    return UnitName("player")
  else
    for i = 1, GetNumPartyMembers() do
      if UnitIsPartyLeader("party"..i) then return UnitName("party"..i) end
    end
  end
end

local function SaveGroup(db, roster)
  db.group = db.group or {}
  db.group.leader = GroupLeader()
  db.group.members = db.group.members or {}
  for name in pairs(db.group.members) do db.group.members[name] = nil end
  for name in pairs(roster) do db.group.members[name] = true end
end

-- whether the saved roles were set in the group the player is in now
local function SameGroup(db, roster)
  local group = db.group
  if not group or not group.members then return nil end
  if group.leader ~= GroupLeader() then return nil end

  local player = UnitName("player")
  for name in pairs(group.members) do
    if name ~= player and roster[name] then return true end
  end
  return nil
end

-- returns nil when the roster is not known yet and the check must wait
local function CheckGroup()
  local db = Store()
  if not db then return nil end
  local changed

  if not IsInGroup() then
    changed = ClearAll(db)
    db.group = nil
    grouped = false
  else
    local roster = RosterNames()
    if not roster then return nil end

    if grouped == nil then
      if not SameGroup(db, roster) then changed = ClearAll(db) end
      Send("R")
    elseif grouped == false then
      changed = ClearAll(db)
      Send("R")
    end
    grouped = true

    for role in pairs(ROLES) do
      for name in pairs(db[role]) do
        if not roster[name] then
          db[role][name] = nil
          changed = true
        end
      end
    end

    SaveGroup(db, roster)
  end

  if changed then Fire() end
  return true
end

local checker
local function ScheduleCheck(delay)
  delay = math.max(delay, settle - GetTime())
  if checker then checker:Cancel() end
  checker = C_Timer.NewTimer(delay, function()
    checker = nil
    if not CheckGroup() then ScheduleCheck(2) end
  end)
end

-- whether the loot marks were shown, to redraw when that changes
local lootview

local libroles = CreateFrame("Frame", "pfRoles", UIParent)
libroles:RegisterEvent("PLAYER_ENTERING_WORLD")
libroles:RegisterEvent("RAID_ROSTER_UPDATE")
libroles:RegisterEvent("PARTY_MEMBERS_CHANGED")
libroles:RegisterEvent("PARTY_LEADER_CHANGED")
libroles:RegisterEvent("PARTY_LOOT_METHOD_CHANGED")
libroles:RegisterEvent("CHAT_MSG_ADDON")
libroles:SetScript("OnEvent", function()
  if event == "CHAT_MSG_ADDON" then
    if arg1 == PREFIX and arg4 and arg4 ~= UnitName("player") then
      OnMessage(arg4, arg2)
    end
    return
  end

  -- promoted, demoted, made master looter or not: the loot marks follow
  local view = IsLootManager() and true or nil
  if view ~= lootview then
    lootview = view
    Fire()
  end

  if event == "PARTY_LOOT_METHOD_CHANGED" then return end

  -- the first look of the session waits for the roster to come in
  if event == "PLAYER_ENTERING_WORLD" and not entered then
    entered = true
    settle = math.max(settle, GetTime() + 3)
  end

  -- a roster change comes as a burst of events, and a leaver's name can
  -- linger for a moment: check once it has settled
  ScheduleCheck(1)
end)

-- [ Unit Menus ]
-- token -> { role, settext, unsettext, group }
local menubuttons = {}

-- the player of the menu being built, from UnitPopup_ShowMenu's own arguments
local menuname

-- The player of the open menu: its dropdown's name, else its unit's name.
-- ClassicAPI_ToggleUnitMenu (the pfUI unit frames' right-click) passes only
-- a unit to UnitPopup_ShowMenu, which then names the dropdown after it.
local function MenuName()
  local menu = UIDROPDOWNMENU_INIT_MENU
  if type(menu) == "string" then menu = _G[menu] end

  if type(menu) == "table" then
    if menu.name and menu.name ~= "" then return menu.name end
    if menu.unit then
      local name = UnitName(menu.unit)
      if name and name ~= UNKNOWNOBJECT then return name end
    end
  end

  return menuname
end

local hooked
local function HookUnitPopup()
  if hooked then return end
  hooked = true

  -- label each entry for the player the menu is built for; the menu reads
  -- UnitPopupButtons[token].text while it adds its buttons
  local UnitPopup_ShowMenu_orig = UnitPopup_ShowMenu
  _G.UnitPopup_ShowMenu = function(dropdownMenu, which, unit, name, userData, a6, a7)
    menuname = name or (unit and UnitName(unit)) or nil
    for token, data in pairs(menubuttons) do
      if UnitPopupButtons[token] then
        UnitPopupButtons[token].text = (menuname and GetPlayerRole(menuname, data.role)) and data.unsettext or data.settext
      end
    end
    return UnitPopup_ShowMenu_orig(dropdownMenu, which, unit, name, userData, a6, a7)
  end

  -- Our entries are handled here and go no further: UnitPopup_OnClick and
  -- the hooks chained on it do not know them. A bare assignment lands on
  -- pfUI.env, so set the global explicitly.
  local UnitPopup_OnClick_orig = UnitPopup_OnClick
  _G.UnitPopup_OnClick = function(a1, a2)
    local data = this and this.value and menubuttons[this.value]
    if not data then return UnitPopup_OnClick_orig(a1, a2) end

    local name = MenuName()
    if name then TogglePlayerRole(name, data.role) end
    PlaySound("UChatScrollButton")
  end

  -- only the players who set the roles for the group get the entries: the
  -- leader and assistants, and the master looter for the loot roles
  hooksecurefunc("UnitPopup_HideButtons", function()
    local menu = UIDROPDOWNMENU_INIT_MENU
    if type(menu) == "string" then menu = _G[menu] end
    local list = type(menu) == "table" and menu.which and UnitPopupMenus[menu.which]
    if not list then return end

    local shown = GetUnitPopupShown()
    for index, value in ipairs(list) do
      local data = menubuttons[value]
      if data then
        local allowed = ROLES[data.role].loot and IsLootManager() or IsRoleManager()
        if not allowed then shown[index] = 0 end
      end
    end
  end)
end

function AddRoleMenuButton(token, role, settext, unsettext, group)
  menubuttons[token] = { role = role, settext = settext, unsettext = unsettext, group = group }
  UnitPopupButtons[token] = { text = settext, dist = 0 }
  HookUnitPopup()
end

-- [ Tank / Healer Menu ]
-- On every grouped player's menu (pfUI's unit frames show the PARTY menu for
-- party and raid members alike, the Raid tab the RAID one) and on your own.
-- The labels are read once the translations are loaded.
pfUI:RegisterModule("roles", function ()
  AddRoleMenuButton("PF_TANK_TOGGLE", "tank", T["Set as Tank"], T["Unset Tank"], true)
  AddRoleMenuButton("PF_HEALER_TOGGLE", "healer", T["Set as Healer"], T["Unset Healer"], true) -- (Duciel)
  for _, menu in pairs({ "RAID", "PARTY", "SELF" }) do
    if UnitPopupMenus[menu] then
      table.insert(UnitPopupMenus[menu], 3, "PF_TANK_TOGGLE")
      table.insert(UnitPopupMenus[menu], 4, "PF_HEALER_TOGGLE")
    end
  end

  -- [ Raid Tab ]
  -- One mark per member of the Raid tab in the social panel, in the 14x14
  -- slot the Raid UI keeps for the leader / assistant mark, left of the name
  -- (RaidGroupButton<N>RankIcon), by priority: leader > assistant > tank >
  -- healer > banker > disenchanter. RaidGroupFrame_Update sets that slot for
  -- every member on each roster update (the leader or assistant mark, else
  -- ""), so the role mark goes in right after it, and again when a role
  -- changes.
  local function MarkMember(button, index)
    local slot = _G[button:GetName().."RankIcon"]
    if not slot then return end

    local name, rank = GetRaidRosterInfo(index)
    rank = rank or 0
    local role = C.unitframes.raidtabroleicons == "1" and GetPlayerTopRole(button.name or name)

    if rank > 0 then
      -- the Raid UI's own mark, put back where a role mark was drawn
      if slot.pfRole then
        slot:SetTexture(rank == 2 and RAID_LEADER_ICON or RAID_ASSISTANT_ICON)
        slot:SetTexCoord(0, 1, 0, 1)
        slot.pfRole = nil
      end
    elseif role then
      SetRoleTexture(slot, role)
      slot.pfRole = role
    elseif slot.pfRole then
      slot:SetTexture("")
      slot.pfRole = nil
    end
  end

  -- [ Raid Tab Counter ]
  -- (Duciel) How many tanks and healers the group has, at a glance: the two
  -- marks with a count each, in the title row of the Raid tab, left of its
  -- "Raid" title, above the Add Member button. Counts the players in
  -- the group now (the raid, else the party and the player). The names show
  -- in a tooltip. Hidden when solo; shown with the Raid tab's role icons
  -- option. Redrawn from UpdateRaidTab, so only while the tab is visible.
  local PARTY_UNITS = { "party1", "party2", "party3", "party4" }
  local counter
  local counted = {}

  -- how many players the group has, the player included; 0 when solo
  local function NumMembers()
    if not IsInGroup() then return 0 end
    if IsInRaid() then return GetNumRaidMembers() end
    return GetNumPartyMembers() + 1
  end

  -- the name of the i-th player of the group, in roster order
  local function MemberName(i)
    if IsInRaid() then return (GetRaidRosterInfo(i)) end
    if i == 1 then return UnitName("player") end
    return UnitName(PARTY_UNITS[i - 1])
  end

  local function ShowCounterTip()
    if not counter then return end
    GameTooltip:SetOwner(counter, "ANCHOR_BOTTOM")
    GameTooltip:ClearLines()

    local first = true
    for _, role in ipairs({ "tank", "healer" }) do
      for i = table.getn(counted), 1, -1 do counted[i] = nil end
      for i = 1, NumMembers() do
        local name = MemberName(i)
        if name and GetPlayerRole(name, role) then table.insert(counted, name) end
      end
      table.sort(counted)

      local title = (role == "tank" and T["Tanks"] or T["Healers"]) .. " (" .. table.getn(counted) .. ")"
      if not first then GameTooltip:AddLine(" ") end
      GameTooltip:AddLine(title, 1, 1, 1)
      for i = 1, table.getn(counted) do
        GameTooltip:AddLine(counted[i], .8, .8, .8)
      end
      first = nil
    end

    GameTooltip:Show()
  end

  local function CreateCounter()
    local frame = CreateFrame("Frame", "pfRoleCounter", RaidFrame)
    frame:SetHeight(16)
    frame:SetFrameLevel(RaidFrame:GetFrameLevel() + 3)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", ShowCounterTip)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- the title row, left of "Raid", right above the Add Member button: the
    -- row of buttons under it (Add Member, Ready Check, Raid Info) has no gap
    frame:SetWidth(70)
    local anchor = RaidFrameAddMemberButton
    if anchor then
      frame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 4, 4)
    else
      frame:SetPoint("TOPLEFT", RaidFrame, "TOPLEFT", 12, -10)
    end

    -- the two groups side by side, from the left: mark, then count
    local size = (C.global.font_size or 12)
    for index, role in ipairs({ "tank", "healer" }) do
      local icon = frame:CreateTexture(nil, "OVERLAY")
      icon:SetWidth(14)
      icon:SetHeight(14)
      SetRoleTexture(icon, role)

      local text = frame:CreateFontString(nil, "OVERLAY")
      text:SetFont(pfUI.font_default, size, "OUTLINE")
      text:SetWidth(16)
      text:SetJustifyH("LEFT")

      icon:SetPoint("LEFT", frame, "LEFT", index == 1 and 0 or 36, 0)
      text:SetPoint("LEFT", icon, "RIGHT", 2, 0)

      frame[role.."icon"] = icon
      frame[role.."text"] = text
    end

    return frame
  end

  local function SetCount(frame, role, count)
    frame[role.."text"]:SetText(tostring(count))
    local alpha = count > 0 and 1 or .4
    frame[role.."icon"]:SetAlpha(alpha)
    frame[role.."text"]:SetAlpha(alpha)
  end

  local function UpdateCounter()
    local members = NumMembers()
    if members == 0 or C.unitframes.raidtabroleicons ~= "1" then
      if counter then counter:Hide() end
      return
    end

    counter = counter or CreateCounter()

    local tanks, healers = 0, 0
    for i = 1, members do
      local name = MemberName(i)
      if name then
        if GetPlayerRole(name, "tank") then
          tanks = tanks + 1
        elseif GetPlayerRole(name, "healer") then
          healers = healers + 1
        end
      end
    end

    SetCount(counter, "tank", tanks)
    SetCount(counter, "healer", healers)
    counter:Show()
  end

  local function UpdateRaidTab()
    if not RaidFrame or not RaidFrame:IsVisible() then return end
    for i = 1, MAX_RAID_MEMBERS do
      local button = _G["RaidGroupButton"..i]
      if button and button:IsShown() then
        MarkMember(button, button.id or i)
      end
    end
    UpdateCounter()
  end

  -- (Duciel) the Raid UI may not redraw on a party's roster changes: the
  -- counter follows the roster events itself, while the Raid tab is shown
  local rosterwatch = CreateFrame("Frame")
  rosterwatch:RegisterEvent("RAID_ROSTER_UPDATE")
  rosterwatch:RegisterEvent("PARTY_MEMBERS_CHANGED")
  rosterwatch:SetScript("OnEvent", function()
    if RaidFrame and RaidFrame:IsVisible() then UpdateCounter() end
  end)

  HookAddon("Blizzard_RaidUI", function()
    hooksecurefunc("RaidGroupFrame_Update", UpdateRaidTab)
    if RaidFrame then RaidFrame:HookScript("OnShow", UpdateRaidTab) end
  end)

  RegisterRoleCallback(UpdateRaidTab)
end)
