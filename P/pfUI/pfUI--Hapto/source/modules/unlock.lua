pfUI:RegisterModule("unlock", function ()
  local rawborder, default_border = GetBorderSize()

  -- grouped frames
  local clusters = {
    -- Name            Shift  Ctrl
    { "pfCombo",          5       },
    { "pfRaid",           40,   5 },
    { "pfRaidPet",        40,   5 },
    { "pfGroup",          4       },
    { "pfBoss",           5       },
    { "pfLootRollFrame",  4       },
  }

  local anchors = {
    "TOPLEFT", "TOP", "TOPRIGHT", "RIGHT", "BOTTOMRIGHT", "BOTTOM", "BOTTOMLEFT", "LEFT", "CENTER"
  }


  local spanframe = CreateFrame("Frame", "pfUnlockSelector", UIParent)
  spanframe:Hide()

  -- the config page of each frame label (the page ids of gui_pages.lua),
  -- with the variant it shows where the page has several
  local frame_configs = {
    -- unitframes
    ["Player"]             = { "unitframes.frames", "player" },
    ["Target"]             = { "unitframes.frames", "target" },
    ["TargetTarget"]       = { "unitframes.frames", "ttarget" },
    ["TargetTargetTarget"] = { "unitframes.frames", "tttarget" },
    ["Pet"]                = { "unitframes.frames", "pet" },
    ["PetTarget"]          = { "unitframes.frames", "ptarget" },
    ["Focus"]              = { "unitframes.frames", "focus" },
    ["Boss%d"]             = { "unitframes.frames", "boss" },

    -- combopoints
    ["Combo%d"]       = { "unitframes.frames", "target" },

    -- combat
    ["SwingTimerMainhand"] = "combat.swingtimer",
    ["SwingTimerRanged"]   = "combat.swingtimer",
    ["MarkTracking"]       = "combat.marktracking",
    ["ReactiveIndicator"]  = "combat.reactive",
    ["SpellQueue"]         = "combat.nampower",

    -- groupframes
    ["Raid%d"]        = { "unitframes.frames", "raid" },
    ["Raid%d%d"]      = { "unitframes.frames", "raid" },
    ["RaidPet%d"]     = { "unitframes.frames", "raidpet" },
    ["RaidPet%d%d"]   = { "unitframes.frames", "raidpet" },
    ["Group%d"]       = { "unitframes.frames", "group" },
    ["Party%dTarget"] = { "unitframes.frames", "grouptarget" },
    ["PartyPet%d"]    = { "unitframes.frames", "grouppet" },

    -- chat
    ["ChatLeft"]      = "chat",
    ["ChatRight"]     = "chat",
    ["ChatInputBox"]  = "chat",

    -- loot
    ["LootRollFrame%d"] = "loot",

    -- panel
    ["PanelLeft"]        = "panel",
    ["PanelRight"]       = "panel",
    ["PanelMinimap"]     = "panel",
    ["PanelMicroButton"] = "panel",

    -- actionbar
    ["ActionBarMain"]        = { "actionbar.bars", "bar1" },
    ["ActionBarPaging"]      = { "actionbar.bars", "bar2" },
    ["ActionBarRight"]       = { "actionbar.bars", "bar3" },
    ["ActionBarVertical"]    = { "actionbar.bars", "bar4" },
    ["ActionBarLeft"]        = { "actionbar.bars", "bar5" },
    ["ActionBarTop"]         = { "actionbar.bars", "bar6" },
    ["ActionBarStanceBar1"]  = { "actionbar.bars", "bar7" },
    ["ActionBarStanceBar2"]  = { "actionbar.bars", "bar8" },
    ["ActionBarStanceBar3"]  = { "actionbar.bars", "bar9" },
    ["ActionBarStanceBar4"]  = { "actionbar.bars", "bar10" },
    ["ActionBarStances"]     = { "actionbar.bars", "bar11" },
    ["ActionBarPet"]         = { "actionbar.bars", "bar12" },

    -- castbar
    ["TargetCastbar"]  = { "castbar.bars", "target" },
    ["PlayerCastbar"]  = { "castbar.bars", "player" },
    ["FocusCastbar"]   = { "castbar.bars", "focus" },

    -- minimap
    ["Minimap"]        = "minimap.minimap",
    ["UITracking"]     = "minimap.minimap",

    -- buffs
    ["BuffFrame"]      = "buffs.icons",
    ["DebuffFrame"]    = "buffs.icons",

    -- buffbars
    ["PlayerBuffBar"]   = { "buffs.bars", "pbuff" },
    ["PlayerDebuffBar"] = { "buffs.bars", "pdebuff" },
    ["TargetDebuffBar"] = { "buffs.bars", "tdebuff" },
  }

  -- A frame with an attachTo frame stays anchored to it, and moves with it,
  -- until the frame gets a position of its own.
  local function IsAttached(frame)
    local position = C.position[frame:GetName()]
    return frame.attachTo and not (position and position.xpos)
  end

  -- the frame that moves a frame: the end of its chain of attached frames
  local function GetRoot(frame)
    while IsAttached(frame) do frame = frame.attachTo end
    return frame
  end

  -- the frames attached, directly or through others, to a frame of the list
  local function GetAttached(frames)
    local attached = {}
    for _, movable in pairs(pfUI.movables) do
      if IsAttached(movable) then
        local root = GetRoot(movable)
        for _, frame in pairs(frames) do
          if frame == root then
            table.insert(attached, movable)
            break
          end
        end
      end
    end
    return attached
  end

  -- [ Linked frames ]
  -- Frames linked with Alt+click move together. pfUI_config.unlockgroups
  -- maps a frame name to its link group id. One group is active while
  -- unlocked: Alt+click adds a frame to it or takes a member out, and
  -- Alt+click on a member of another group makes that group the active one.
  local group_colors = {
    { 1, .6, .2 }, { 1, .3, .8 }, { 1, .9, .2 },
    { .3, .6, 1 }, { .6, 1, .3 }, { 1, .35, .35 },
  }
  local activegroup

  local function GetGroups()
    pfUI_config.unlockgroups = pfUI_config.unlockgroups or {}
    return pfUI_config.unlockgroups
  end

  -- the frames of a group that are movable right now
  local function GetGroupFrames(id)
    local frames = {}
    for name, gid in pairs(GetGroups()) do
      if gid == id and pfUI.movables[name] ~= nil and _G[name] then
        table.insert(frames, _G[name])
      end
    end
    return frames
  end

  local function CountGroup(id)
    local count = 0
    for name, gid in pairs(GetGroups()) do
      if gid == id then count = count + 1 end
    end
    return count
  end

  local function DissolveGroup(id)
    local groups = GetGroups()
    for name, gid in pairs(groups) do
      if gid == id then groups[name] = nil end
    end
    if activegroup == id then activegroup = nil end
  end

  local function NewGroupId()
    local id = 0
    for name, gid in pairs(GetGroups()) do
      if gid > id then id = gid end
    end
    return id + 1
  end

  local function GetGroupColor(id)
    local c = group_colors[math.mod(id - 1, table.getn(group_colors)) + 1]
    if id == activegroup then return c[1], c[2], c[3] end
    return c[1] * .6, c[2] * .6, c[3] * .6
  end

  -- the dragger's resting border: its group color, or the default one
  local function ResetDragBorder(drag)
    CreateBackdrop(drag, nil, nil, .8)
    local id = GetGroups()[drag.fname]
    if id then
      local r, g, b = GetGroupColor(id)
      drag.backdrop:SetBackdropBorderColor(r, g, b, 1)
    end
  end

  local function UpdateGroupBorders()
    for name, frame in pairs(pfUI.movables) do
      local frame = frame or _G[name]
      if frame and frame.drag and frame.drag ~= pfUI.unlock.dock.parent then
        ResetDragBorder(frame.drag)
      end
    end
  end

  local function ToggleGroup(drag)
    local groups = GetGroups()
    local id = groups[drag.fname]

    if id and id ~= activegroup then
      -- another group's member: make that group the active one
      activegroup = id
    elseif id then
      -- a member of the active group leaves it; one frame is no group
      groups[drag.fname] = nil
      if CountGroup(id) <= 1 then DissolveGroup(id) end
    else
      activegroup = activegroup or NewGroupId()
      groups[drag.fname] = activegroup
    end

    UpdateGroupBorders()
  end

  local function GetFrames(frame)
    -- Return frames based on Ctrl and Shift state
    -- 'frame'  [frame]       the base frame
    -- return   [list]        all frames that should be selected
    -- Attached frames are left out: they follow the frame they attach to.

    local frames = { frame }

    if IsShiftKeyDown() or IsControlKeyDown() then
      -- search and add clustered frames
      for id, cluster in pairs(clusters) do
        local len = strlen(cluster[1])
        local fid = tonumber(strsub(frame:GetName(),len+1,len+2))
        if fid and strsub(frame:GetName(),0,len) == cluster[1] then
          if IsShiftKeyDown() and cluster[2] then
            for i = 1, cluster[2] do
              local member = _G[cluster[1] .. i]
              if member and member ~= frame and not IsAttached(member) then
                table.insert(frames, member)
              end
            end
          elseif IsControlKeyDown() and cluster[3] then
            local id = fid

            local b = 1
            for i = cluster[3]+1, cluster[2], cluster[3] do
              b = ( id >= i ) and i or b
            end

            for i = b, b + cluster[3] - 1 do
              local member = _G[cluster[1] .. i]
              if member and member ~= frame and not IsAttached(member) then
                table.insert(frames, member)
              end
            end
          end
        end
      end
    end

    return frames
  end

  local function SaveScale(frame, scale)
    frame:SetScale(scale)

    if not C.position[frame:GetName()] then
      C.position[frame:GetName()] = {}
    end
    C.position[frame:GetName()]["scale"] = scale

    frame.drag.text:SetText(T["Scale"] .. ": " .. scale)
    frame.drag.fade:Stop()
    frame.drag.fade:Play()
  end

  -- the chats keep their text above the bottom panels; they measure again
  -- once one of these frames moved or scaled
  local chat_layout = { pfChatLeft = true, pfChatRight = true, pfPanelLeft = true, pfPanelRight = true }
  local function RefreshChatLayout(frame)
    if pfUI.chat and pfUI.chat.RefreshChat and chat_layout[frame:GetName()] then
      pfUI.chat:RefreshChat()
    end
  end

  local function SavePosition(frame)
    SaveMovable(frame)
    UpdateMovable(frame)
    RefreshChatLayout(frame)
  end

  local function DrawGrid()
    local grid = CreateFrame("Frame", this:GetName() .. "Grid", pfUI.unlock)
    grid:SetAllPoints(this)

    local size = 1
    local line = {}

    local width = GetScreenWidth()
    local height = GetScreenHeight()

    local ratio = width / GetScreenHeight()
    local rheight = GetScreenHeight() * ratio

    local wStep = width / 128
    local hStep = rheight / 128

    -- vertical lines
    for i = 0, 128 do
      if i == 128 / 2 then
        line = grid:CreateTexture(nil, 'BORDER')
        line:SetColorTexture(.1, .5, .4)
      else
        line = grid:CreateTexture(nil, 'BACKGROUND')
        line:SetColorTexture(0, 0, 0, .5)
      end
      line:SetPoint("TOPLEFT", grid, "TOPLEFT", i*wStep - (size/2), 0)
      line:SetPoint('BOTTOMRIGHT', grid, 'BOTTOMLEFT', i*wStep + (size/2), 0)
    end

    -- horizontal lines
    for i = 1, floor(height/hStep) do
      if i == floor(height/hStep / 2) then
        line = grid:CreateTexture(nil, 'BORDER')
        line:SetColorTexture(.1, .5, .4)
      else
        line = grid:CreateTexture(nil, 'BACKGROUND')
        line:SetColorTexture(0, 0, 0)
      end

      line:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -(i*hStep) + (size/2))
      line:SetPoint('BOTTOMRIGHT', grid, 'TOPRIGHT', 0, -(i*hStep + size/2))
    end

    return grid
  end

  -- the id of the config page of a frame label
  local function GetConfigPage(dlabel)
    local page
    for label, id in pairs(frame_configs) do
      if string.gsub(dlabel, label, "") == "" then
        page = id
      end
    end

    return page
  end

  local function UpdateDockValues()
    if not pfUI.unlock.dock:IsShown() then return end

    local dock = pfUI.unlock.dock
    local drag = dock.parent
    local frame = drag.frame

    -- update dock position
    SetAutoPoint(dock, drag, default_border*2+2)

    -- update dock entries
    dock.title:SetText(drag.label)
    if pfUI_config["position"] and pfUI_config["position"][drag.fname] and pfUI_config["position"][drag.fname]["xpos"] then
      dock.xcoord:SetText(pfUI_config["position"][drag.fname]["xpos"])
      dock.ycoord:SetText(pfUI_config["position"][drag.fname]["ypos"])
      dock.reset:SetText(RESET)

      dock.up:Enable()
      dock.down:Enable()
      dock.left:Enable()
      dock.right:Enable()

      dock.up.texture:SetVertexColor(1,.8,0)
      dock.down.texture:SetVertexColor(1,.8,0)
      dock.left.texture:SetVertexColor(1,.8,0)
      dock.right.texture:SetVertexColor(1,.8,0)
    else
      dock.reset:SetText(T["Unlock"])
      dock.xcoord:SetText(NOT_APPLICABLE)
      dock.ycoord:SetText(NOT_APPLICABLE)

      dock.up:Disable()
      dock.down:Disable()
      dock.left:Disable()
      dock.right:Disable()

      dock.up.texture:SetVertexColor(.4,.4,.4)
      dock.down.texture:SetVertexColor(.4,.4,.4)
      dock.left.texture:SetVertexColor(.4,.4,.4)
      dock.right.texture:SetVertexColor(.4,.4,.4)
    end

    -- show the saved anchor, or none for a frame without a saved position
    dock.anchor:GenerateMenu()

    -- update config button
    if GetConfigPage(drag.label) then
      dock.config:Enable()
    else
      dock.config:Disable()
    end
  end

  local function SetDockToFrame(frame)
    if pfUI.unlock.dock.parent then
      -- reset previous border color
      ResetDragBorder(pfUI.unlock.dock.parent)
    end

    -- add the new frame
    pfUI.unlock.dock.parent = frame

    if frame then
      pfUI.unlock.dock.parent.backdrop:SetBackdropBorderColor(.2,1,.8,1)
      pfUI.unlock.dock:Show()
      UpdateDockValues()
    else
      pfUI.unlock.dock:Hide()
    end
  end

  -- the frames that a scroll, drag or reset on a frame acts on, and the
  -- attached frames that follow them. With 'withgroup', a drag also takes
  -- the frames linked to it (a linked attached frame brings its whole stack).
  local function GetSelection(frame, withgroup)
    local selection = GetFrames(frame)

    local id = withgroup and GetGroups()[frame:GetName()]
    if id then
      local selected = {}
      for _, f in pairs(selection) do selected[f] = true end
      for _, f in pairs(GetGroupFrames(id)) do
        f = GetRoot(f)
        if not selected[f] then
          selected[f] = true
          table.insert(selection, f)
        end
      end
    end

    return selection, GetAttached(selection)
  end

  local function DraggerOnMouseWheel()
    local frame = GetRoot(this.frame)
    local scale = round(frame:GetScale() + arg1/10, 1)

    local selection, attached = GetSelection(frame)
    pfUI.unlock.selection = selection
    for _, frame in pairs(selection) do
      SaveScale(frame, scale)
    end
    for _, frame in pairs(attached) do
      SaveScale(frame, scale)
    end

    -- repaint hackfix for panels
    if pfUI.panel and pfUI.chat then
      pfUI.panel.left:SetScale(pfUI.chat.left:GetScale())
      pfUI.panel.right:SetScale(pfUI.chat.right:GetScale())
    end

    for id, frame in pairs(pfUI.unlock.selection) do
      RefreshChatLayout(frame)
    end

    if frame.OnMove then frame:OnMove() end
    RunNextFrame(UpdateDockValues)
  end

  -- [ Snapping ]
  -- While a frame is dragged, its left, center and right (and bottom, center
  -- and top) are matched against the other movable frames, the screen and the
  -- grid. Guides show the match, and the frame lands on it when dropped.
  -- Edges of the same side line up; opposite edges sit side by side with a
  -- border gap so the backdrops don't overlap. Hold Alt to place freely.
  local SNAP_RANGE = 8 -- in UIParent units
  local GRID_RANGE = 4
  local snapgap = default_border * 2

  -- the lines to snap to, as { position, side, exact }: side is 1 for
  -- left/bottom, 2 for center and 3 for right/top. Screen lines are exact:
  -- they never take the gap.
  local snapx, snapy = {}, {}

  local snapframe = CreateFrame("Frame", "pfUnlockSnap", UIParent)
  snapframe:SetAllPoints(UIParent)
  snapframe:SetFrameStrata("TOOLTIP")
  snapframe:Hide()

  snapframe.v = snapframe:CreateTexture(nil, "OVERLAY")
  snapframe.v:SetColorTexture(.2, 1, .8, .9)
  snapframe.v:SetWidth(1)

  snapframe.h = snapframe:CreateTexture(nil, "OVERLAY")
  snapframe.h:SetColorTexture(.2, 1, .8, .9)
  snapframe.h:SetHeight(1)

  -- left, center x, right, bottom, center y, top in UIParent units
  local function GetSnapBounds(frame)
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    local width, height = frame:GetWidth(), frame:GetHeight()
    if not left or not bottom or not width or not height or width <= 0 or height <= 0 then return end

    local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    left, bottom, width, height = left * s, bottom * s, width * s, height * s
    return left, left + width / 2, left + width, bottom, bottom + height / 2, bottom + height
  end

  -- the frames that move (the selection and the frames attached to it) are
  -- no targets
  local function CollectSnapTargets(selection, attached)
    snapx, snapy = {}, {}

    local skip = {}
    for _, frame in pairs(selection) do skip[frame] = true end
    for _, frame in pairs(attached or {}) do skip[frame] = true end

    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    table.insert(snapx, { 0, 1, true })
    table.insert(snapx, { w / 2, 2, true })
    table.insert(snapx, { w, 3, true })
    table.insert(snapy, { 0, 1, true })
    table.insert(snapy, { h / 2, 2, true })
    table.insert(snapy, { h, 3, true })

    for name, frame in pairs(pfUI.movables) do
      local frame = frame or _G[name]
      if frame and not skip[frame] and frame:IsVisible() then
        local l, cx, r, b, cy, t = GetSnapBounds(frame)
        if l then
          table.insert(snapx, { l, 1 })
          table.insert(snapx, { cx, 2 })
          table.insert(snapx, { r, 3 })
          table.insert(snapy, { b, 1 })
          table.insert(snapy, { cy, 2 })
          table.insert(snapy, { t, 3 })
        end
      end
    end
  end

  -- the smallest move that puts one of the edges on a target, and the line
  -- to show for it
  local function FindSnap(edges, targets)
    local best, line
    for side = 1, 3 do
      local edge = edges[side]
      for _, target in pairs(targets) do
        local pos
        if target[2] == side then
          pos = target[1]
        elseif not target[3] and side == 1 and target[2] == 3 then
          pos = target[1] + snapgap
        elseif not target[3] and side == 3 and target[2] == 1 then
          pos = target[1] - snapgap
        end

        if pos then
          local diff = pos - edge
          if math.abs(diff) <= SNAP_RANGE and (not best or math.abs(diff) < math.abs(best)) then
            best, line = diff, target[1]
          end
        end
      end
    end
    return best, line
  end

  -- the grid has lines every 'step' from 'origin'
  local function FindGridSnap(edges, origin, step)
    local best, line
    for side = 1, 3 do
      local pos = origin + floor((edges[side] - origin) / step + .5) * step
      local diff = pos - edges[side]
      if math.abs(diff) <= GRID_RANGE and (not best or math.abs(diff) < math.abs(best)) then
        best, line = diff, pos
      end
    end
    return best, line
  end

  -- the outer bounds of all moving frames, which snap as one block
  local function GetBlockBounds(frames)
    local l, r, b, t
    for _, frame in pairs(frames) do
      local fl, _, fr, fb, _, ft = GetSnapBounds(frame)
      if fl then
        l = (not l or fl < l) and fl or l
        r = (not r or fr > r) and fr or r
        b = (not b or fb < b) and fb or b
        t = (not t or ft > t) and ft or t
      end
    end
    if not l then return end
    return l, (l + r) / 2, r, b, (b + t) / 2, t
  end

  -- the selection and the frames attached to it
  local function GetMoving()
    local frames = {}
    for _, f in pairs(pfUI.unlock.selection) do table.insert(frames, f) end
    for _, f in pairs(pfUI.unlock.attached) do table.insert(frames, f) end
    return frames
  end

  -- returns the snap offset in UIParent units and the guide lines
  local function GetSnapOffset()
    if IsAltKeyDown() then return 0, 0 end

    local l, cx, r, b, cy, t = GetBlockBounds(GetMoving())
    if not l then return 0, 0 end

    local xs, ys = { l, cx, r }, { b, cy, t }
    local dx, lx = FindSnap(xs, snapx)
    local dy, ly = FindSnap(ys, snapy)

    -- the grid only counts where no frame or screen line is in range
    local step = GetScreenWidth() / 128
    if not dx then dx, lx = FindGridSnap(xs, 0, step) end
    if not dy then dy, ly = FindGridSnap(ys, UIParent:GetHeight(), step) end

    return dx or 0, dy or 0, lx, ly
  end

  local function ShowSnapGuides(lx, ly)
    if lx then
      snapframe.v:ClearAllPoints()
      snapframe.v:SetPoint("TOP", UIParent, "TOPLEFT", lx, 0)
      snapframe.v:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", lx, 0)
      snapframe.v:Show()
    else
      snapframe.v:Hide()
    end

    if ly then
      snapframe.h:ClearAllPoints()
      snapframe.h:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, ly)
      snapframe.h:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, ly)
      snapframe.h:Show()
    else
      snapframe.h:Hide()
    end

    snapframe:Show()
  end

  -- a frame's bottom left corner in UIParent units
  local function GetUIPosition(frame)
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    if not left or not bottom then return end
    local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return left * s, bottom * s
  end

  -- remembers where each other selected frame sits next to the dragged one
  local function StoreSelectionOffsets(frame, selection)
    local ml, mb = GetUIPosition(frame)
    for _, f in pairs(selection) do
      f.dragoffset = nil
      if f ~= frame and ml then
        local l, b = GetUIPosition(f)
        if l then f.dragoffset = { l - ml, b - mb } end
      end
    end
  end

  -- moves the other selected frames along with the dragged one; attached
  -- frames follow their own anchors
  local function FollowSelection(frame, selection)
    local ml, mb = GetUIPosition(frame)
    if not ml then return end
    for _, f in pairs(selection) do
      if f ~= frame and f.dragoffset then
        local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (ml + f.dragoffset[1]) / s, (mb + f.dragoffset[2]) / s)
      end
    end
  end

  -- the dragged frame: the root of an attached frame's stack, or the frame
  -- itself with Alt
  local function DraggerOnUpdate()
    FollowSelection(pfUI.unlock.dragged, pfUI.unlock.selection)
    local _, _, lx, ly = GetSnapOffset()
    ShowSnapGuides(lx, ly)
  end

  -- moves a dropped frame (and the selection with it) onto its snap target
  local function ApplySnap(frame)
    snapframe:Hide()

    local dx, dy = GetSnapOffset()
    if dx == 0 and dy == 0 then return end

    local s = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local point, relativeTo, relativePoint, x, y = frame:GetPoint()
    frame:ClearAllPoints()
    if relativeTo then
      frame:SetPoint(point, relativeTo, relativePoint, x + dx * s, y + dy * s)
    else
      frame:SetPoint(point, x + dx * s, y + dy * s)
    end
  end

  local function DraggerOnDragStart()
    -- an attached frame drags the frames it is attached to, or with Alt
    -- splits off to a position of its own
    local frame = IsAltKeyDown() and this.frame or GetRoot(this.frame)

    local selection, attached = GetSelection(frame, true)
    pfUI.unlock.selection = selection
    pfUI.unlock.attached = attached
    pfUI.unlock.dragged = frame

    for _, frame in pairs(selection) do
      frame:SetParent("UIParent")
      frame:StartMoving()
      frame:StopMovingOrSizing()
      frame.drag.backdrop:SetBackdropBorderColor(.2,1,.8,1)
    end
    for _, frame in pairs(attached) do
      frame.drag.backdrop:SetBackdropBorderColor(.2,1,.8,1)
    end

    StoreSelectionOffsets(frame, selection)
    frame:StartMoving()

    CollectSnapTargets(pfUI.unlock.selection, pfUI.unlock.attached)
    this:SetScript("OnUpdate", DraggerOnUpdate)

    if frame.OnMove then frame:OnMove() end
  end

  local function DraggerOnDragStop()
    local frame = pfUI.unlock.dragged

    frame:StopMovingOrSizing()
    this.dragstop = GetTime()

    this:SetScript("OnUpdate", nil)
    FollowSelection(frame, pfUI.unlock.selection)
    ApplySnap(frame)
    FollowSelection(frame, pfUI.unlock.selection)

    -- detect best anchor, over the attached frames too
    local bestanchor = "TOPLEFT"
    local left, top, right, bottom
    spanframe:ClearAllPoints()

    local function Span(frame)
      if not left or frame:GetLeft() < left then
        spanframe:SetPoint("LEFT", frame, "LEFT", 0, 0)
        left = frame:GetLeft()
      end
      if not top or frame:GetTop() > top then
        top = frame:GetTop()
        spanframe:SetPoint("TOP", frame, "TOP", 0, 0)
      end
      if not right or frame:GetRight() > right then
        right = frame:GetRight()
        spanframe:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
      end
      if not bottom or frame:GetBottom() < bottom then
        bottom = frame:GetBottom()
        spanframe:SetPoint("BOTTOM", frame, "BOTTOM", 0, 0)
      end
    end
    for _, frame in pairs(pfUI.unlock.selection) do Span(frame) end
    for _, frame in pairs(pfUI.unlock.attached) do Span(frame) end
    bestanchor = GetBestAnchor(spanframe)

    -- save all frame positions
    for _, frame in pairs(pfUI.unlock.selection) do
      frame.dragoffset = nil
      ResetDragBorder(frame.drag)
      local anchor, x, y = ConvertFrameAnchor(frame, bestanchor)
      frame:ClearAllPoints()
      frame:SetPoint(anchor, UIParent, anchor, x, y)
      SavePosition(frame)
    end
    for _, frame in pairs(pfUI.unlock.attached) do
      ResetDragBorder(frame.drag)
    end

    this.backdrop:SetBackdropBorderColor(1,1,1,1)
    UpdateDockValues()
  end

  local function DraggerOnClick()
    if arg1 == "LeftButton" then
      -- Alt+click links frames; the release that ends a drag is no click
      if IsAltKeyDown() and this.dragstop ~= GetTime() then
        ToggleGroup(this)
        if pfUI.unlock.dock.parent == this then
          this.backdrop:SetBackdropBorderColor(.2,1,.8,1)
        end
      end
      return
    elseif arg1 == "RightButton" and IsAltKeyDown() then
      -- end the active group, so the next Alt+click starts a new one
      activegroup = nil
      UpdateGroupBorders()
      return
    elseif arg1 == "RightButton" then
      -- add dockframe to the dragger to show advanced options
      if pfUI.unlock.dock.parent == this and pfUI.unlock.dock:IsShown() then
        SetDockToFrame(nil)
      else
        SetDockToFrame(this)
      end
      return
    elseif arg1 == "MiddleButton" then
      -- reset positions of dragger and all connected frames; a split-off
      -- frame goes back to the frame it is attached to
      local selection, attached = GetSelection(GetRoot(this.frame))
      pfUI.unlock.selection = selection
      for _, list in pairs({ selection, attached }) do
        for _, frame in pairs(list) do
          pfUI_config["position"][frame:GetName()] = nil
          UpdateMovable(frame)
          RefreshChatLayout(frame)

          if frame.OnMove then frame:OnMove() end
        end
      end
      UpdateDockValues()
    end
  end

  local function DraggerOnEnter()
    if pfUI.unlock.dock.parent ~= this then
      this.backdrop:SetBackdropBorderColor(1,1,1,1)
    end
  end

  local function DraggerOnLeave()
    if pfUI.unlock.dock.parent ~= this then
      ResetDragBorder(this)
    end
  end

  local function CreateDragger(f)
    local fname = f:GetName()
    local label = string.sub(fname, 1, 2) == "pf" and strsub(fname,3) or fname

    local d = CreateFrame("Button", fname .. "Drag", f)
    d:RegisterForClicks("LeftButtonUp", "MiddleButtonUp", "RightButtonUp")
    d:RegisterForDrag("LeftButton")
    d:SetAllPoints(f)
    d:SetAlpha(1)
    d:EnableMouseWheel(1)

    d:SetFrameLevel(128)

    -- (Duciel) the text sits in its own frame, which owns the fade: a
    -- FontString that owns an animation group makes ClassicAPI look up every
    -- region of every shown frame each frame, for the rest of the session
    d.textframe = CreateFrame("Frame", nil, d)
    d.textframe:SetAllPoints(d)
    d.textframe:SetFrameLevel(d:GetFrameLevel() + 1)
    d.text = d.textframe:CreateFontString("Status", "LOW", "GameFontNormal")
    d.text:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    d.text:ClearAllPoints()
    d.text:SetAllPoints(d)
    d.text:SetPoint("CENTER", 0, 0)
    d.text:SetFontObject(GameFontWhite)

    -- Fades out the scale readout, then puts the frame name back
    d.fade = d.textframe:CreateAnimationGroup()
    local fade = d.fade:CreateAnimation("Alpha")
    fade:SetChange(-1)
    fade:SetDuration(.3)
    d.fade:SetScript("OnFinished", function()
      d.text:SetText(strsub(f:GetName(),3))
    end)

    d.frame = f
    d.fname = fname
    d.label = label

    if d:GetHeight() > (2 * d:GetWidth()) then
      label = strvertical(label)
    end

    d.text:SetText(label)

    d:SetScript("OnMouseWheel", DraggerOnMouseWheel)
    d:SetScript("OnDragStart", DraggerOnDragStart)
    d:SetScript("OnDragStop", DraggerOnDragStop)
    d:SetScript("OnClick", DraggerOnClick)
    d:SetScript("OnEnter", DraggerOnEnter)
    d:SetScript("OnLeave", DraggerOnLeave)

    CreateBackdrop(d, nil, nil, .8)
    return d
  end

  table.insert(UISpecialFrames, "pfUnlock")
  pfUI.unlock = CreateFrame("Button", "pfUnlock", UIParent)
  pfUI.unlock.selection = {}
  pfUI.unlock.attached = {}
  pfUI.unlock:Hide()
  pfUI.unlock:SetAllPoints(WorldFrame)
  pfUI.unlock:SetFrameStrata("BACKGROUND")
  pfUI.unlock:SetScript("OnClick", function()
    this:Hide()
  end)

  pfUI.unlock:SetScript("OnShow", function()
    if this.skip then this.skip = nil return end

    this.grid = this.grid or DrawGrid()

    -- (Duciel) raid frames are created on demand: make all of them now, so
    -- they can be placed without being in a 40 man raid
    if pfUI.uf and pfUI.uf.raid and pfUI.uf.raid.CreateAll then pfUI.uf.raid:CreateAll() end
    if pfUI.uf and pfUI.uf.group and pfUI.uf.group.CreateAll then pfUI.uf.group:CreateAll() end
    if pfUI.uf and pfUI.uf.boss and pfUI.uf.boss.CreateAll then pfUI.uf.boss:CreateAll() end
    -- the radar is also built on first use
    if pfUI.GetRadar then pfUI.GetRadar() end

    for name, frame in pairs(pfUI.movables) do
      local frame = frame or _G[name]

      if not frame:IsShown() then frame.hideLater = true end
      frame.drag = frame.drag or CreateDragger(frame)
      frame:SetMovable(true)
      frame.drag:Show()
      frame:Show()
    end

    activegroup = nil
    UpdateGroupBorders()

    -- lift the range and offline fade while unlocked
    pfUI.uf:UpdateAllVisibility()

    local txt = T["Unlock Mode allows you to move, scale and reset frames:\n\n|cff33ffcc[Left Click]|r Drag Frame\n|cff33ffcc[Middle Click]|r Reset Frame\n|cff33ffcc[Right Click]|r Option Box\n\nHold |cff33ffcc[Shift]|r to select all frames of the same kind\nHold |cff33ffcc[Ctrl]|r to select all frames of the same group\nHold |cff33ffcc[Alt]|r to split a frame off its stack\n\n|cff33ffcc[Scroll]|r to change the scale of a frame\n\n|cff33ffcc[Click]|r on an empty area or press |cff33ffcc[Esc]|r to exit\n"]
    txt = txt .. T["Frames snap to each other, the screen and the grid while dragged.\nHold |cff33ffcc[Alt]|r while dragging to place a frame freely.\n"]
    txt = txt .. T["\nHold |cff33ffcc[Alt]|r and click to link frames; linked frames move together.\n|cff33ffcc[Alt-Right Click]|r starts a new link with the next frame.\n"]
    CreateInfoBox(txt, 15, pfUI.unlock, 195)
    pfUI.gui:Hide()
  end)

  pfUI.unlock:SetScript("OnHide", function()
    if this.skip then this.skip = nil return end

    for name, frame in pairs(pfUI.movables) do
      local frame = frame or _G[name]

      if frame.hideLater == true then frame:Hide() end
      frame:StopMovingOrSizing()
      frame:SetMovable(false)
      frame.drag:SetScript("OnUpdate", nil)
      frame.drag:Hide()
      UpdateMovable(frame)
    end

    -- show the unit frames whose unit came and hide the ones whose unit went
    -- while unlocked
    pfUI.uf:UpdateAllVisibility()

    -- a link needs two frames; a lone frame left from Alt+click is no link
    local groups = GetGroups()
    for name, id in pairs(groups) do
      if CountGroup(id) < 2 then groups[name] = nil end
    end
    activegroup = nil

    snapframe:Hide()
    SetDockToFrame(nil)
    pfUI.unlock:Hide()
    pfUI.gui:Show()
  end)

  -- dock frame
  pfUI.unlock.dock = CreateFrame("Button", "pfUnlockDock", pfUI.unlock)
  pfUI.unlock.dock:SetWidth(150)
  pfUI.unlock.dock:SetHeight(160)
  pfUI.unlock.dock:SetFrameStrata("FULLSCREEN_DIALOG")
  pfUI.unlock.dock:Hide()
  CreateBackdrop(pfUI.unlock.dock)

  -- title
  pfUI.unlock.dock.title = pfUI.unlock.dock:CreateFontString("Status", "DIALOG", "GameFontNormal")
  pfUI.unlock.dock.title:SetTextColor(1,1,1,1)
  pfUI.unlock.dock.title:SetFont(pfUI.font_default, C.global.font_size + 2, "OUTLINE")
  pfUI.unlock.dock.title:SetJustifyH("left")
  pfUI.unlock.dock.title:SetPoint("TOP", 0, -5)

  -- anchor
  -- SetupMenu reads the selection at once, before any frame is docked
  local function IsDockAnchor(anchor)
    local drag = pfUI.unlock.dock.parent
    local position = drag and pfUI_config["position"] and pfUI_config["position"][drag.fname]
    return position and position["xpos"] and (position["anchor"] or "TOPLEFT") == anchor
  end

  -- moves the frame's saved position to count from another point of the screen
  local function SetDockAnchor(anchor)
    local frame = pfUI.unlock.dock.parent.frame
    local point, x, y = ConvertFrameAnchor(frame, anchor)
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, point, x, y)

    SavePosition(frame)
    UpdateDockValues()
  end

  pfUI.unlock.dock.anchor = CreateFrame("DropdownButton", nil, pfUI.unlock.dock, "pfUIDropdownTemplate")
  pfUI.unlock.dock.anchor:SetPoint("TOP", 0, -28)
  pfUI.unlock.dock.anchor:SetWidth(140)
  pfUI.unlock.dock.anchor:SetDefaultText(NOT_APPLICABLE)
  CreateBackdrop(pfUI.unlock.dock.anchor, nil, true)
  pfUI.unlock.dock.anchor:SetupMenu(function(dropdown, rootDescription)
    for _, anchor in ipairs(anchors) do
      rootDescription:CreateRadio(anchor, IsDockAnchor, SetDockAnchor, anchor)
    end
  end)

  -- x coordinates
  pfUI.unlock.dock.xcoordcap = pfUI.unlock.dock:CreateFontString("Status", "DIALOG", "GameFontNormal")
  pfUI.unlock.dock.xcoordcap:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
  pfUI.unlock.dock.xcoordcap:SetJustifyH("LEFT")
  pfUI.unlock.dock.xcoordcap:SetPoint("TOPLEFT", 5, -63)
  pfUI.unlock.dock.xcoordcap:SetText("X:")
  pfUI.unlock.dock.xcoord = CreateFrame("EditBox", nil, pfUI.unlock.dock)
  pfUI.unlock.dock.xcoord:SetTextInsets(5, 5, 5, 5)
  pfUI.unlock.dock.xcoord:SetJustifyH("CENTER")
  pfUI.unlock.dock.xcoord:SetWidth(45)
  pfUI.unlock.dock.xcoord:SetHeight(18)
  pfUI.unlock.dock.xcoord:SetPoint("TOPLEFT", pfUI.unlock.dock, "TOPLEFT", 20, -60)
  pfUI.unlock.dock.xcoord:SetFontObject(GameFontNormal)
  pfUI.unlock.dock.xcoord:SetAutoFocus(false)

  pfUI.unlock.dock.xcoord:SetScript("OnEnterPressed", function(self)
    local newXPos = tonumber(this:GetText())
    if newXPos then
      local frame = pfUI.unlock.dock.parent.frame
      local anchor, _, _, xpos, ypos = frame:GetPoint()
      frame:SetPoint(anchor, newXPos, ypos)
      SavePosition(frame)
    else
      UpdateDockValues()
    end
    this:ClearFocus()
  end)

  pfUI.unlock.dock.xcoord:SetScript("OnTextChanged", function(self)
    if tonumber(this:GetText()) then
      this:SetTextColor(1,1,1,1)
    else
      this:SetTextColor(1,.3,.3,1)
    end
  end)

  CreateBackdrop(pfUI.unlock.dock.xcoord, nil, true)

  -- y coordinates
  pfUI.unlock.dock.ycoordcap = pfUI.unlock.dock:CreateFontString("Status", "DIALOG", "GameFontNormal")
  pfUI.unlock.dock.ycoordcap:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
  pfUI.unlock.dock.ycoordcap:SetText("Y:")
  pfUI.unlock.dock.ycoordcap:SetJustifyH("LEFT")
  pfUI.unlock.dock.ycoordcap:SetPoint("TOPLEFT", 75, -63)
  pfUI.unlock.dock.ycoord = CreateFrame("EditBox", nil, pfUI.unlock.dock)
  pfUI.unlock.dock.ycoord:SetTextInsets(5, 5, 5, 5)
  pfUI.unlock.dock.ycoord:SetJustifyH("CENTER")
  pfUI.unlock.dock.ycoord:SetWidth(45)
  pfUI.unlock.dock.ycoord:SetHeight(18)
  pfUI.unlock.dock.ycoord:SetPoint("TOPLEFT", pfUI.unlock.dock, "TOPLEFT", 90, -60)
  pfUI.unlock.dock.ycoord:SetFontObject(GameFontNormal)
  pfUI.unlock.dock.ycoord:SetAutoFocus(false)

  pfUI.unlock.dock.ycoord:SetScript("OnEnterPressed", function(self)
    local newYPos = tonumber(this:GetText())
    if newYPos then
      local frame = pfUI.unlock.dock.parent.frame
      local anchor, _, _, xpos, ypos = frame:GetPoint()
      frame:SetPoint(anchor, xpos, newYPos)
      SavePosition(frame)
    else
      UpdateDockValues()
    end
    this:ClearFocus()
  end)

  pfUI.unlock.dock.ycoord:SetScript("OnTextChanged", function(self)
    if tonumber(this:GetText()) then
      this:SetTextColor(1,1,1,1)
    else
      this:SetTextColor(1,.3,.3,1)
    end
  end)

  CreateBackdrop(pfUI.unlock.dock.ycoord, nil, true)

  -- reset button
  pfUI.unlock.dock.reset = CreateFrame("Button", "pfDragDockReset", pfUI.unlock.dock, "UIPanelButtonTemplate")
  pfUI.unlock.dock.reset:SetHeight(18)
  pfUI.unlock.dock.reset:SetPoint("TOPLEFT", 5, -85)
  pfUI.unlock.dock.reset:SetPoint("TOPRIGHT", -5, -85)
  pfUI.unlock.dock.reset:SetScript("OnClick", function()
    local frame = pfUI.unlock.dock.parent.frame

    if this:GetText() == RESET then
      pfUI_config["position"][frame:GetName()] = nil
      frame:ClearAllPoints()
      UpdateMovable(frame)
      RefreshChatLayout(frame)
    else
      frame:StartMoving()
      frame:StopMovingOrSizing()
      SavePosition(frame)
    end

    if frame.OnMove then frame:OnMove() end

    RunNextFrame(function() SetDockToFrame(pfUI.unlock.dock.parent) end)
  end)
  SkinButton(pfUI.unlock.dock.reset,.2,1,.8)

  -- move left
  pfUI.unlock.dock.left = CreateFrame("Button", "pfDragDockPosUp", pfUI.unlock.dock, "UIPanelButtonTemplate")
  pfUI.unlock.dock.left:SetHeight(18)
  pfUI.unlock.dock.left:SetWidth(18)
  pfUI.unlock.dock.left:SetPoint("TOP", -50, -110)
  pfUI.unlock.dock.left.texture = pfUI.unlock.dock.left:CreateTexture("arrow")
  pfUI.unlock.dock.left.texture:SetTexture(pfUI.media["img:left"])
  pfUI.unlock.dock.left.texture:ClearAllPoints()
  pfUI.unlock.dock.left.texture:SetPoint("TOPLEFT", pfUI.unlock.dock.left, "TOPLEFT", 4, -2)
  pfUI.unlock.dock.left.texture:SetPoint("BOTTOMRIGHT", pfUI.unlock.dock.left, "BOTTOMRIGHT", -4, 2)
  pfUI.unlock.dock.left:SetScript("OnClick", function()
    local frame = pfUI.unlock.dock.parent.frame
    local anchor, _, _, xpos, ypos = frame:GetPoint()
    frame:SetPoint(anchor or "TOPLEFT", xpos - 1, ypos)
    SavePosition(frame)
    UpdateDockValues()
  end)
  SkinButton(pfUI.unlock.dock.left,.2,1,.8)

  -- move right
  pfUI.unlock.dock.right = CreateFrame("Button", "pfDragDockPosUp", pfUI.unlock.dock, "UIPanelButtonTemplate")
  pfUI.unlock.dock.right:SetHeight(18)
  pfUI.unlock.dock.right:SetWidth(18)
  pfUI.unlock.dock.right:SetPoint("TOP", -25, -110)
  pfUI.unlock.dock.right.texture = pfUI.unlock.dock.right:CreateTexture("arrow")
  pfUI.unlock.dock.right.texture:SetTexture(pfUI.media["img:right"])
  pfUI.unlock.dock.right.texture:ClearAllPoints()
  pfUI.unlock.dock.right.texture:SetPoint("TOPLEFT", pfUI.unlock.dock.right, "TOPLEFT", 4, -2)
  pfUI.unlock.dock.right.texture:SetPoint("BOTTOMRIGHT", pfUI.unlock.dock.right, "BOTTOMRIGHT", -4, 2)
  pfUI.unlock.dock.right:SetScript("OnClick", function()
    local frame = pfUI.unlock.dock.parent.frame
    local anchor, _, _, xpos, ypos = frame:GetPoint()
    frame:SetPoint(anchor or "TOPLEFT", xpos + 1, ypos)
    SavePosition(frame)
    UpdateDockValues()
  end)
  SkinButton(pfUI.unlock.dock.right,.2,1,.8)

  -- move up
  pfUI.unlock.dock.up = CreateFrame("Button", "pfDragDockPosUp", pfUI.unlock.dock, "UIPanelButtonTemplate")
  pfUI.unlock.dock.up:SetHeight(18)
  pfUI.unlock.dock.up:SetWidth(18)
  pfUI.unlock.dock.up:SetPoint("TOP", 25, -110)
  pfUI.unlock.dock.up.texture = pfUI.unlock.dock.up:CreateTexture("arrow")
  pfUI.unlock.dock.up.texture:SetTexture(pfUI.media["img:up"])
  pfUI.unlock.dock.up.texture:ClearAllPoints()
  pfUI.unlock.dock.up.texture:SetPoint("TOPLEFT", pfUI.unlock.dock.up, "TOPLEFT", 4, -2)
  pfUI.unlock.dock.up.texture:SetPoint("BOTTOMRIGHT", pfUI.unlock.dock.up, "BOTTOMRIGHT", -4, 2)
  pfUI.unlock.dock.up:SetScript("OnClick", function()
    local frame = pfUI.unlock.dock.parent.frame
    local anchor, _, _, xpos, ypos = frame:GetPoint()
    frame:SetPoint(anchor or "TOPLEFT", xpos, ypos + 1)
    SavePosition(frame)
    UpdateDockValues()
  end)
  SkinButton(pfUI.unlock.dock.up,.2,1,.8)

  -- move down
  pfUI.unlock.dock.down = CreateFrame("Button", "pfDragDockPosUp", pfUI.unlock.dock, "UIPanelButtonTemplate")
  pfUI.unlock.dock.down:SetHeight(18)
  pfUI.unlock.dock.down:SetWidth(18)
  pfUI.unlock.dock.down:SetPoint("TOP", 50, -110)
  pfUI.unlock.dock.down.texture = pfUI.unlock.dock.down:CreateTexture("arrow")
  pfUI.unlock.dock.down.texture:SetTexture(pfUI.media["img:down"])
  pfUI.unlock.dock.down.texture:ClearAllPoints()
  pfUI.unlock.dock.down.texture:SetPoint("TOPLEFT", pfUI.unlock.dock.down, "TOPLEFT", 4, -2)
  pfUI.unlock.dock.down.texture:SetPoint("BOTTOMRIGHT", pfUI.unlock.dock.down, "BOTTOMRIGHT", -4, 2)
  pfUI.unlock.dock.down:SetScript("OnClick", function()
    local frame = pfUI.unlock.dock.parent.frame
    local anchor, _, _, xpos, ypos = frame:GetPoint()
    frame:SetPoint(anchor or "TOPLEFT", xpos, ypos - 1)
    SavePosition(frame)
    UpdateDockValues()
  end)
  SkinButton(pfUI.unlock.dock.down,.2,1,.8)

  -- open config
  pfUI.unlock.dock.config = CreateFrame("Button", "pfDragDockConfigOpen", pfUI.unlock.dock, "UIPanelButtonTemplate")
  pfUI.unlock.dock.config:SetHeight(18)
  pfUI.unlock.dock.config:SetPoint("BOTTOMLEFT", 5, 5)
  pfUI.unlock.dock.config:SetPoint("BOTTOMRIGHT", -5, 5)
  pfUI.unlock.dock.config:SetText(T["Configure"])
  pfUI.unlock.dock.config:SetScript("OnClick", function()
    local page = GetConfigPage(pfUI.unlock.dock.parent.label)
    if type(page) == "table" then
      pfUI.gui:OpenPage(page[1], page[2])
    elseif page then
      pfUI.gui:OpenPage(page)
    end
  end)
  SkinButton(pfUI.unlock.dock.config,.2,1,.8)
end)
