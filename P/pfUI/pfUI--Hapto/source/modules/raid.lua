pfUI:RegisterModule("raid", function ()
  -- do not go further on disabled UFs
  if C.unitframes.disable == "1" then return end

  -- tell RaidFrame.lua pfUI replaces party frames
  HookAddon("Blizzard_RaidUI", function()
    -- must reach _G: RaidFrame.lua reads this global, and pfUI.env has
    -- __index but no __newindex, so a bare assignment stays in the sandbox
    _G.GROUP_REPLACE_PARTY = "1"
  end)

  pfUI.uf.raid = CreateFrame("Frame", "pfRaidUpdater", UIParent)

  local maxraid = tonumber(C.unitframes.maxraid)
  local rawborder, default_border = GetBorderSize("chat")
  local cluster = CreateFrame("Frame", "pfRaidCluster", UIParent)
  cluster:SetFrameLevel(20)
  cluster:SetSize(120, 10)
  cluster:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", default_border*2, C.chat.left.height + default_border*5)
  UpdateMovable(cluster)

  -- Separate, independently-movable block that mirrors the raid grid layout
  -- for pet frames (raidpet1..40). Defaults to the right of the raid grid.
  local petcluster = CreateFrame("Frame", "pfRaidPetCluster", UIParent)
  petcluster:SetFrameLevel(20)
  petcluster:SetSize(120, 10)
  petcluster:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", default_border*2 + 300, C.chat.left.height + default_border*5)
  UpdateMovable(petcluster)

  -- flat pool of pet frames, laid out by LayoutPets (mirror or collapsed)
  pfUI.uf.raid.pets = {}

  -- (Duciel) The tanks are saved by libroles, which also owns their "Set as
  -- Tank" menu entry. tankrole stays for the addons that write to it:
  -- PallyPowerTW sets tanks from its own window and from the marks other
  -- paladins' PallyPower sends. Reads come from the saved tanks; writes go
  -- through SetPlayerRole (saved, frames redrawn) only with "Use The Tanks Set
  -- By PallyPowerTW", and are dropped otherwise (a tank set so loses its
  -- healer mark, as from the menu). It is an empty proxy: pairs() on it
  -- finds nothing, use GetRolePlayers("tank").
  pfUI.uf.raid.tankrole = setmetatable({}, {
    __index = function(tab, name) return GetPlayerRole(name, "tank") end,
    __newindex = function(tab, name, state)
      -- kept on this client: PallyPower has its own sync
      if C.unitframes.pallypowertanks == "1" then SetPlayerRole(name, "tank", state, true) end
    end,
  })

  -- (Duciel) raid frames are created on demand: only as many as the group
  -- needs, all of them in unlock mode and /pftest. Creating all 40 (and 40
  -- pet frames) took ~120 ms of every /reload, even solo.
  local built = 0

  -- how many raid frames the current group needs
  local function NeededFrames()
    if pfUI.uf.showall or (pfUI.unlock and pfUI.unlock:IsShown()) then
      return maxraid
    end

    local need = 1
    if IsInRaid() then
      if C.unitframes.raid.collapse == "1" then
        need = GetNumRaidMembers()
      else
        -- each subgroup has its 5 fixed slots
        for i=1, GetNumRaidMembers() do
          local _, _, subgroup = GetRaidRosterInfo(i)
          if subgroup and subgroup * 5 > need then need = subgroup * 5 end
        end
      end
    elseif IsInGroup() and C.unitframes.raidforgroup == "1" then
      need = 5
    end

    return min(max(need, 1), maxraid)
  end

  -- creates frames up to count, if not there yet
  function pfUI.uf.raid:EnsureFrames(count)
    if count <= built then return end
    built = count
    self:UpdateConfig()
  end

  -- every frame, for unlock mode and /pftest
  function pfUI.uf.raid:CreateAll()
    self:EnsureFrames(maxraid)
  end

  function pfUI.uf.raid:UpdateConfig()
    maxraid = tonumber(C.unitframes.maxraid)
    local showpets = C.unitframes.raidpet.visible == "1"
    self.showpets = showpets

    built = max(min(built, maxraid), NeededFrames())
    for i=1,built do
      pfUI.uf.raid[i] = pfUI.uf.raid[i] or pfUI.uf:CreateUnitFrame("Raid", i, C.unitframes.raid)
      pfUI.uf.raid[i]:SetParent(cluster)

      pfUI.uf.raid[i]:UpdateConfig()
      pfUI.uf.raid[i]:UpdateFrameSize()

      if showpets then
        self.pets[i] = self.pets[i] or pfUI.uf:CreateUnitFrame("RaidPet", i, C.unitframes.raidpet, 0.5)
        self.pets[i]:SetParent(petcluster)
        self.pets[i]:UpdateConfig()
        self.pets[i]:UpdateFrameSize()
      elseif self.pets[i] then
        self.pets[i]:UpdateConfig()
        self.pets[i]:Hide()
        RemoveMovable(self.pets[i])
      end
    end

    if showpets then
      self.petgrid = pfUI.uf:GetRaidGrid(C.unitframes.raidpet, self.pets[1], maxraid)
    end

    local grid = pfUI.uf:GetRaidGrid(C.unitframes.raid, pfUI.uf.raid[1], maxraid)
    for i=1, grid.x*grid.y do
      if pfUI.uf.raid[i] then
        pfUI.uf:PlaceInRaidGrid(pfUI.uf.raid[i], grid, i, cluster)
        UpdateMovable(pfUI.uf.raid[i], true)
      end
    end

    self:LayoutPets()

    self:QueueUpdate(0)
    self:UpdateHover()
  end

  function pfUI.uf.raid:LayoutPets()
    if not self.showpets or not self.petgrid then return end
    local grid = self.petgrid

    local function place(pet, cell, id)
      pet.label = "raidpet"
      pet.id = id
      pfUI.uf:PlaceInRaidGrid(pet, grid, cell, petcluster)
      UpdateMovable(pet, true)
      pet:UpdateVisibility()
    end

    if pfUI.uf.showall then
      for id = 1, maxraid do
        if self.pets[id] then place(self.pets[id], id, id) end
      end
      return
    end

    -- Party shown as a raid grid: mirror slots 1..5 (player + party members)
    -- into fixed cells. UpdateVisibility maps each slot to pet / partypet<N>.
    if not IsInRaid() and IsInGroup() and C.unitframes.raidforgroup == "1" then
      for id = 1, maxraid do
        if self.pets[id] then
          if id <= 5 then
            place(self.pets[id], id, id)
          else
            self.pets[id].id = 0
            self.pets[id]:Hide()
          end
        end
      end
      return
    end

    if C.unitframes.raidpet.collapse == "1" then
      -- Pack the pets that exist into the leading cells, no gaps.
      local k = 0
      for id = 1, maxraid do
        if UnitExists("raidpet"..id) and self.pets[k+1] then
          k = k + 1
          place(self.pets[k], k, id)
        end
      end
      for j = k+1, maxraid do
        if self.pets[j] then self.pets[j].id = 0 self.pets[j]:Hide() end
      end
    else
      -- Mirror: cell N always shows raidpet<N> at a fixed position.
      for id = 1, maxraid do
        if self.pets[id] then place(self.pets[id], id, id) end
      end
    end
  end

  -- run UpdateRoster after delay; a newer request replaces a pending one
  function pfUI.uf.raid:QueueUpdate(delay)
    if self.timer then self.timer:Cancel() end
    self.timer = C_Timer.NewTimer(delay, function() self:UpdateRoster() end)
  end

  -- (Duciel) "Only Show On Mouseover": the raid and raid pet frames stay
  -- invisible, but still take clicks, until the cursor is over any of them;
  -- then all of them show. They stay shown for a moment after the cursor
  -- leaves, so crossing the gaps between frames does not flicker. Unlock mode
  -- and /pftest always show them. Each frame is hidden through its own alpha
  -- (RefreshUnitState): frames moved in unlock mode are saved with UIParent
  -- as their parent, so the clusters' alpha does not reach them.
  local HOVER_TICK, HOVER_LINGER = .1, .5
  local hover = CreateFrame("Frame", nil, UIParent)
  hover:Hide()

  local function CursorOver(frame)
    if not frame or not frame:IsVisible() then return end
    local left, right = frame:GetLeft(), frame:GetRight()
    local top, bottom = frame:GetTop(), frame:GetBottom()
    if not left or not right or not top or not bottom then return end
    local x, y = GetCursorPosition()
    local scale = frame:GetEffectiveScale()
    x, y = x / scale, y / scale
    return x >= left and x <= right and y >= bottom and y <= top
  end

  local hidden = false

  local function SetHidden(state)
    hidden = state
    for i = 1, maxraid do
      for _, f in pairs({ pfUI.uf.raid[i], pfUI.uf.raid.pets[i] }) do
        f.hoverhidden = state or nil
        if f:IsShown() then pfUI.uf:RefreshUnitState(f) end
      end
    end
  end

  hover:SetScript("OnUpdate", function()
    this.tick = (this.tick or 0) + arg1
    if this.tick < HOVER_TICK then return end
    this.tick = 0

    local over = pfUI.uf.showall or (pfUI.unlock and pfUI.unlock:IsShown())
    if not over then
      for i = 1, maxraid do
        if CursorOver(pfUI.uf.raid[i]) or CursorOver(pfUI.uf.raid.pets[i]) then
          over = true
          break
        end
      end
    end

    if over then this.last = GetTime() end
    local hide = not (this.last and GetTime() - this.last < HOVER_LINGER)
    if hide ~= hidden then SetHidden(hide) end
  end)

  -- also run by UpdateConfig, so frames created later take the current state
  function pfUI.uf.raid:UpdateHover()
    if C.unitframes.raid.hoveronly == "1" then
      hover:Show()
      SetHidden(hidden)
    else
      hover:Hide()
      SetHidden(false)
    end
  end

  pfUI.uf.raid:UpdateConfig()

  -- Only assigns: UpdateRoster checks every frame once all slots are set, so a
  -- member who keeps their slot is never hidden and shown again on the way.
  local function SetRaidIndex(frame, id)
    frame.id = id
    frame.label = "raid"
  end

  -- add units to their groups; collapse packs everyone into the leading slots
  function pfUI.uf.raid:AddUnitToGroup(index, group)
    if C.unitframes.raid.collapse == "1" then
      for ids = 1, maxraid do
        if pfUI.uf.raid[ids] and pfUI.uf.raid[ids].id == 0 and pfUI.uf.raid[ids].config.visible == "1" then
          SetRaidIndex(pfUI.uf.raid[ids], index)
          return
        end
      end
    else
      for subindex = 1, 5 do
        local ids = subindex + 5*(group-1)
        if pfUI.uf.raid[ids] and pfUI.uf.raid[ids].id == 0 and pfUI.uf.raid[ids].config.visible == "1" then
          SetRaidIndex(pfUI.uf.raid[ids], index)
          return
        end
      end
    end
  end

  pfUI.uf.raid:RegisterEvent("RAID_ROSTER_UPDATE")
  pfUI.uf.raid:RegisterEvent("PARTY_MEMBERS_CHANGED")
  pfUI.uf.raid:RegisterEvent("PARTY_LEADER_CHANGED")
  pfUI.uf.raid:RegisterEvent("VARIABLES_LOADED")
  pfUI.uf.raid:RegisterEvent("PLAYER_ENTERING_WORLD")
  pfUI.uf.raid:RegisterEvent("UNIT_PET")
  pfUI.uf.raid:SetScript("OnEvent", function()
    if event == "UNIT_PET" then
      if this.showpets and C.unitframes.raidpet.collapse == "1" then
        this:LayoutPets()
      end
      return
    end
    -- Debounce: delay update by 0.5s to batch rapid roster changes (mass swaps)
    -- (Duciel) a roster event starts the retries of UpdateRoster over
    this.retries = 0
    this:QueueUpdate(.5)
  end)

  function pfUI.uf.raid:UpdateRoster()
    self:EnsureFrames(NeededFrames())

    -- Without a raid there is nothing to sort, but a party shown as a raid
    -- grid still needs its pet frames placed and mapped to the party pets.
    if not IsInRaid() then
      self:LayoutPets()
      return
    end

    -- clear all existing frames
    for i=1, maxraid do
      if pfUI.uf.raid[i] then SetRaidIndex(pfUI.uf.raid[i], 0) end
    end

    -- sort tanks into their groups: first of their own subgroup (or first of
    -- the whole grid when it is collapsed)
    for i=1, GetNumRaidMembers() do
      local name, _, subgroup  = GetRaidRosterInfo(i)
      if name and GetPlayerRole(name, "tank") then
        pfUI.uf.raid:AddUnitToGroup(i, subgroup)
      end
    end

    -- sort players into roster
    for i=1, GetNumRaidMembers() do
      local name, _, subgroup  = GetRaidRosterInfo(i)
      if name and not GetPlayerRole(name, "tank") then
        pfUI.uf.raid:AddUnitToGroup(i, subgroup)
      end
    end

    -- Apply the new slots. Clearing them all above went through id 0, which
    -- hid every frame and showed it again here: an OnHide, an OnShow with a
    -- full refresh and a portrait reload per member, even for one who stayed.
    -- A frame whose member changed gets its full refresh from the check
    -- below.
    for i=1, maxraid do
      if pfUI.uf.raid[i] then pfUI.uf.raid[i]:UpdateVisibility() end
    end

    self:LayoutPets()

    -- (Duciel) Only refresh the frames whose slot now holds someone else than
    -- the frame shows. Until this pass (the .5 s debounce) the frames keep the
    -- old raid indices, so the unit events of a member who took an index over
    -- redraw the frame that still holds it: a newcomer took the player's
    -- index and the player's frame showed the newcomer (name, class colour,
    -- auras). That frame's GUID in frameToGuid was still the player's, so the
    -- GUID compare alone left it wrong. What a frame shows is its namecache
    -- (set by every RefreshUnit) and its name text (textcache). A member the
    -- client does not know yet (no name, "Unknown", no GUID) is refreshed now
    -- and the pass runs again a little later, a few times at most.
    local tracker = pfUI.uf.guidTracker
    local missing
    for i = 1, maxraid do
      local frame = pfUI.uf.raid[i]
      if frame and frame.label == "raid" and type(frame.id) == "number" and frame.id > 0 then
        local unit = "raid" .. frame.id
        local guid = UnitGUID(unit)
        local name = UnitName(unit)
        local shown = frame.textcache and frame.textcache.name
        local unknown = not name or name == UNKNOWNOBJECT

        if unknown or not guid then missing = true end

        if unknown or guid ~= tracker.frameToGuid[frame]
        or name ~= frame.namecache or (shown and shown ~= name) then
          pfUI.uf:QueueUpdate(frame, "full")
        elseif frame.id ~= frame.rosterid then
          -- (Duciel) Same member, new raid index (someone before them left or
          -- moved). The frame's RAID_ROSTER_UPDATE (and a role callback) drew
          -- its icons before this pass, from the old index, which now holds
          -- someone else: the role, leader and loot icons of that member.
          pfUI.uf:QueueUpdate(frame, "indicators")
        end
        frame.rosterid = frame.id
        tracker.frameToGuid[frame] = guid
      end
    end

    if missing and (self.retries or 0) < 3 then
      self.retries = (self.retries or 0) + 1
      self:QueueUpdate(1)
    else
      self.retries = 0
    end

    -- rebuild unitmap after frame IDs are assigned
    if pfUI.uf.RebuildUnitmap then
      pfUI.uf.RebuildUnitmap()
    end
  end

  -- (Duciel) a role set or cleared (menu, roster prune, PallyPowerTW): sort
  -- the raid again and redraw the role icons of every shown unit frame, the
  -- party frames included. A hidden frame gets them with its next full
  -- refresh, on show.
  RegisterRoleCallback(function()
    pfUI.uf.raid:QueueUpdate(0)
    for _, frame in pairs(pfUI.uf.frames) do
      if frame.roleIcon and frame:IsShown() then
        pfUI.uf:QueueUpdate(frame, "indicators")
      end
    end
  end)
end)
