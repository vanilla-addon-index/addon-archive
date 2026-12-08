pfUI:RegisterModule("group", function ()
  -- do not go further on disabled UFs
  if C.unitframes.disable == "1" then return end

  -- hide blizzard group frames
  local frame
  for i=1, 4 do
    frame = _G[string.format("PartyMemberFrame%d", i)]
    if frame then
      frame:Hide()
      frame:UnregisterAllEvents()
      frame.Show = function () return end
    end
  end

  pfUI.uf.group = {}

  -- (Duciel) party frames are created on demand: when you join a group, or
  -- all of them in unlock mode and /pftest. Creating them solo took ~50 ms
  -- of every /reload.
  local built

  local function Needed()
    return IsInGroup() or pfUI.uf.showall or (pfUI.unlock and pfUI.unlock:IsShown())
  end

  -- every frame, for unlock mode, /pftest and joining a group
  function pfUI.uf.group:CreateAll()
    if built then return end
    built = true
    self:UpdateConfig()
  end

  function pfUI.uf.group:UpdateConfig()
    if not built then
      if not Needed() then return end
      built = true
    end

    local startid = C.unitframes.selfingroup == "1" and 0 or 1
    local spacing = C.unitframes.group.pspace

    for i=0, 4 do
      local active = i >= 1 or startid == 0

      if active then
        pfUI.uf.group[i] = pfUI.uf.group[i] or pfUI.uf:CreateUnitFrame("Party", i, C.unitframes.group)
        pfUI.uf.group[i]:UpdateFrameSize()
        pfUI.uf.group[i]:SetPoint("TOPLEFT", 5, -5 - ((i-startid)*75))
        pfUI.uf.group[i]:UpdateConfig()
        UpdateMovable(pfUI.uf.group[i])
      elseif pfUI.uf.group[i] then
        pfUI.uf.group[i]:UpdateConfig()
        RemoveMovable(pfUI.uf.group[i])
      end

      if C.unitframes.grouptarget.visible == "1" and active then
        pfUI.uf.group[i].target = pfUI.uf.group[i].target or pfUI.uf:CreateUnitFrame("Party" .. i .. "Target", nil, C.unitframes.grouptarget)
        pfUI.uf.group[i].target:UpdateFrameSize()
        pfUI.uf:AttachGroupUnits(pfUI.uf.group[i], pfUI.uf.group[i].target)
        pfUI.uf.group[i].target:UpdateConfig()
        UpdateMovable(pfUI.uf.group[i].target)
      elseif pfUI.uf.group[i] and pfUI.uf.group[i].target then
        pfUI.uf.group[i].target:UpdateConfig()
        RemoveMovable(pfUI.uf.group[i].target)
      end

      if C.unitframes.grouppet.visible == "1" and active then
        pfUI.uf.group[i].pet = pfUI.uf.group[i].pet or pfUI.uf:CreateUnitFrame("PartyPet", i, C.unitframes.grouppet, 0.5)
        pfUI.uf.group[i].pet:UpdateFrameSize()
        pfUI.uf:AttachGroupUnits(pfUI.uf.group[i], nil, pfUI.uf.group[i].pet)
        pfUI.uf.group[i].pet:UpdateConfig()
        UpdateMovable(pfUI.uf.group[i].pet)
      elseif pfUI.uf.group[i] and pfUI.uf.group[i].pet then
        pfUI.uf.group[i].pet:UpdateConfig()
        RemoveMovable(pfUI.uf.group[i].pet)
      end
    end
  end

  pfUI.uf.group:UpdateConfig()

  -- create the frames once a group forms
  if not built then
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PARTY_MEMBERS_CHANGED")
    watcher:RegisterEvent("RAID_ROSTER_UPDATE")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:SetScript("OnEvent", function()
      if built then this:UnregisterAllEvents() return end
      if IsInGroup() then
        pfUI.uf.group:CreateAll()
        pfUI.uf:UpdateAllVisibility()
        this:UnregisterAllEvents()
      end
    end)
  end
end)
