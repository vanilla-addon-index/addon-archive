pfUI:RegisterModule("boss", function ()
  -- do not go further on disabled UFs
  if C.unitframes.disable == "1" then return end

  -- ClassicAPI's boss1..boss5: the world bosses of the encounter your group
  -- fights, in the order they joined it. A boss keeps its token until the
  -- encounter ends, dead or not, and every unit event fires for the token.
  local MAX_BOSS_FRAMES = 5

  pfUI.uf.boss = {}

  -- (Duciel) boss frames are created on demand: at the first boss, or in
  -- unlock mode and /pftest. Creating all 5 at login took ~19 ms of every
  -- /reload, for frames only boss fights show.
  local built

  local function HasBoss()
    for i = 1, MAX_BOSS_FRAMES do
      if UnitExists("boss" .. i) then return true end
    end
  end

  local function Needed()
    return HasBoss() or pfUI.uf.showall or (pfUI.unlock and pfUI.unlock:IsShown())
  end

  -- every frame, for unlock mode, /pftest and the first boss
  function pfUI.uf.boss:CreateAll()
    if built then return end
    built = true
    self:UpdateConfig()
  end

  function pfUI.uf.boss:UpdateConfig()
    if not built then
      if not Needed() then return end
      built = true
    end

    for i = 1, MAX_BOSS_FRAMES do
      self[i] = self[i] or pfUI.uf:CreateUnitFrame("Boss", i, C.unitframes.boss)
      self[i]:UpdateFrameSize()
      self[i]:ClearAllPoints()

      -- the frames stack below the first one, which unlock mode drags with
      -- them, until one gets a position of its own
      if i == 1 then
        self[i]:SetPoint("RIGHT", UIParent, "RIGHT", -120, 150)
      else
        self[i]:SetPoint("TOP", self[i-1], "BOTTOM", 0, -20)
        self[i].attachTo = self[i-1]
      end

      self[i]:UpdateConfig()
      UpdateMovable(self[i])
    end
  end

  pfUI.uf.boss:UpdateConfig()

  -- A boss getting or losing its token is the only change to which unit a
  -- frame shows; between these the token's unit events keep it current.
  local function Refresh()
    if not built then
      if not HasBoss() then return end
      pfUI.uf.boss:CreateAll()
    end
    for i = 1, MAX_BOSS_FRAMES do
      pfUI.uf:RefreshUnit(pfUI.uf.boss[i], "all")
    end
  end

  pfUI.events:RegisterFrameEventAndCallback("INSTANCE_ENCOUNTER_ENGAGE_UNIT", Refresh)
  -- a /reload during a boss fight
  pfUI.events:RegisterFrameEventAndCallback("PLAYER_ENTERING_WORLD", function()
    -- (Duciel) entering a raid or a dungeon builds them now, at the loading
    -- screen's end, not at the pull (16-18 ms in that frame). pfui_ab bit 2
    local instance, kind = IsInInstance()
    if not built and instance and (kind == "raid" or kind == "party") and pfUI.DucielAB(2) then
      pfUI.uf.boss:CreateAll()
    end
    Refresh()
  end)
end)
