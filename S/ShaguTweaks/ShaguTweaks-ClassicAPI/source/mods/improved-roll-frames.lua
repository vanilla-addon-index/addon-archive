local T = ShaguTweaks.T
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
  title = T["Improved Roll Frames"],
  description = T["Compact roll frames with countdowns and roll tracking."],
  expansions = { ["vanilla"] = true },
  category = T["Loot & Items"],
  enabled = nil,
})

module.enable = function()
  local _G = ShaguTweaks.GetGlobalEnv()
  local ROLL_FRAME_COUNT = 4
  local rowWidth, rowHeight, iconSize = 350, 24, 26.4
  local iconOffset, iconBorderOutset = -30, 4
  local voteSize = rowHeight - 4
  local voteStride = voteSize + 5
  local backdropInset = 4
  local interpolation = _G.Enum.StatusBarInterpolation
  local direction = _G.Enum.StatusBarTimerDirection

  ShaguTweaks.roll = CreateFrame("Frame", "STLootRoll", UIParent)
  ShaguTweaks.roll.frames = {}
  local pendingRolls = {}
  local ShowNextRoll

  local function FindHistoryIndex(id)
    if not id then return end

    local numItems = API.GetLootHistoryNumItems()
    for i=1,numItems do
      local rollID = API.GetLootHistoryItem(i)
      if rollID == id then
        return i
      end
    end
  end

  local function GetRollPlayers(frame, wantedType)
    local players = {}
    local itemIndex = FindHistoryIndex(frame.historyID)
    if not itemIndex then return players end

    local _, _, numPlayers = API.GetLootHistoryItem(itemIndex)
    for i=1,(numPlayers or 0) do
      local name, class, rollType, roll, isWinner, isMe =
        API.GetLootHistoryPlayerInfo(itemIndex, i)
      -- C_LootHistory may synthesize a winner row when its individual roll
      -- packet never arrived. That row has roll=0; don't mislabel it as Pass.
      if name and not isMe and not (isWinner and roll == 0)
        and rollType == wantedType then
        table.insert(players, name)
      end
    end

    return players
  end

  local function SetCounts(frame, need, greed, pass)
    frame.need.count:SetText(need > 0 and need or "")
    frame.greed.count:SetText(greed > 0 and greed or "")
    frame.pass.count:SetText(pass > 0 and pass or "")
  end

  local function RefreshHistory(frame, itemIndex)
    -- The native frame and ClassicAPI history share a roll ID. History
    -- indices can change, including when another copy of the item drops.
    itemIndex = itemIndex or FindHistoryIndex(frame.historyID)
    if not itemIndex then SetCounts(frame, 0, 0, 0); return end

    local _, _, numPlayers = API.GetLootHistoryItem(itemIndex)
    local need, greed, pass = 0, 0, 0
    for i=1,(numPlayers or 0) do
      local name, class, rollType, roll, isWinner, isMe =
        API.GetLootHistoryPlayerInfo(itemIndex, i)

      -- The original chat parser deliberately ignored "You"; preserve that
      -- behavior by not counting the local player's own roll.
      if name and not isMe and not (isWinner and roll == 0) then
        if rollType == 1 then
          need = need + 1
        elseif rollType == 2 then
          greed = greed + 1
        elseif rollType == 0 then
          pass = pass + 1
        end
      end
    end

    SetCounts(frame, need, greed, pass)
  end

  local function RefreshAllHistory()
    for i=1,ROLL_FRAME_COUNT do
      local frame = ShaguTweaks.roll.frames[i]
      if frame and frame.rollID and frame:IsVisible() then
        RefreshHistory(frame)
      end
    end
  end

  function ShaguTweaks.roll:CreateLootRoll(id)
    local f = CreateFrame("Frame", "STLootRollFrame" .. id, UIParent)

    local function CreateBackdrop(frame, b, a)
      if not frame then return end
      frame.backdrop = CreateFrame("Frame", nil, frame)
      frame.backdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", -b, b)
      frame.backdrop:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", b, -b)
      frame.backdrop:SetBackdrop({
        bgFile = "Interface/Tooltips/UI-Tooltip-Background",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = backdropInset, right = backdropInset, top = backdropInset, bottom = backdropInset },
      })

      frame.backdrop:SetBackdropColor(0, 0, 0, a)
      frame.backdrop:SetBackdropBorderColor(1, 1, 1, a)
    end

    CreateBackdrop(f, 0, .1)
    f.backdrop:SetFrameStrata("BACKGROUND")
    f.hasItem = 1

    f:SetWidth(rowWidth)
    f:SetHeight(rowHeight)

    f.icon = CreateFrame("Button", "STLootRollFrame" .. id .. "Icon", f)
    CreateBackdrop(f.icon, iconBorderOutset, .1)
    f.icon:SetPoint("LEFT", f, "LEFT", iconOffset, 0)
    f.icon:SetWidth(iconSize)
    f.icon:SetHeight(iconSize)
    -- The backdrop can report stale bounds while this roll is hidden.
    local iconOuterSize = iconSize + 2 * iconBorderOutset
    f.iconOutline = {
      size = iconOuterSize,
      left = iconOffset - iconBorderOutset,
      bottom = (rowHeight - iconOuterSize) / 2,
    }

    f.icon.tex = f.icon:CreateTexture("OVERLAY")
    f.icon.tex:SetTexCoord(.08, .92, .08, .92)
    f.icon.tex:SetAllPoints(f.icon)

    f.icon:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetLootRollItem(f.rollID)
      CursorUpdate()
    end)

    f.icon:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)

    f.icon:SetScript("OnClick", function()
      local parent = this:GetParent()
      local link = parent and parent.rollID
        and GetLootRollItemLink(parent.rollID)

      if link and API.IsControlKeyDown() then
        DressUpItemLink(link)
      elseif link and API.IsShiftKeyDown() then
        if ChatEdit_InsertLink then
          ChatEdit_InsertLink(link)
        elseif ChatFrameEditBox:IsVisible() then
          ChatFrameEditBox:Insert(link)
        end
      end
    end)

    f.need = CreateFrame("Button", "STLootRollFrame" .. id .. "Need", f)
    -- The classic dice, coin and pass textures have different transparent padding.
    f.need:SetPoint("LEFT", f, "LEFT", 6, -1)
    f.need:SetWidth(voteSize)
    f.need:SetHeight(voteSize)
    f.need:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Up")
    f.need:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Dice-Highlight")

    f.need.count = f.need:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.need.count:SetPoint("CENTER", f.need, "CENTER", 0, 0)
    f.need.count:SetJustifyH("CENTER")

    f.need:SetScript("OnClick", function()
      if f.rollID then RollOnLoot(f.rollID, 1) end
    end)
    f.need:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetText("|cff33ffcc" .. NEED)
      for _, player in pairs(GetRollPlayers(f, 1)) do
        GameTooltip:AddLine(player)
      end
      GameTooltip:Show()
    end)
    f.need:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)

    f.greed = CreateFrame("Button", "STLootRollFrame" .. id .. "Greed", f)
    f.greed:SetPoint("LEFT", f, "LEFT", 6 + voteStride, -2)
    f.greed:SetWidth(voteSize)
    f.greed:SetHeight(voteSize)
    f.greed:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up")
    f.greed:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Highlight")

    f.greed.count = f.greed:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.greed.count:SetPoint("CENTER", f.greed, "CENTER", 0, 1)
    f.greed.count:SetJustifyH("CENTER")

    f.greed:SetScript("OnClick", function()
      if f.rollID then RollOnLoot(f.rollID, 2) end
    end)
    f.greed:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetText("|cff33ffcc" .. GREED)
      for _, player in pairs(GetRollPlayers(f, 2)) do
        GameTooltip:AddLine(player)
      end
      GameTooltip:Show()
    end)
    f.greed:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)

    f.pass = CreateFrame("Button", "STLootRollFrame" .. id .. "Pass", f)
    f.pass:SetPoint("LEFT", f, "LEFT", 6 + 2 * voteStride, 0)
    f.pass:SetWidth(voteSize)
    f.pass:SetHeight(voteSize)
    f.pass:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    f.pass:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Highlight")

    f.pass.count = f.pass:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.pass.count:SetPoint("CENTER", f.pass, "CENTER", 0, -1)
    f.pass.count:SetJustifyH("CENTER")

    f.pass:SetScript("OnClick", function()
      if f.rollID then RollOnLoot(f.rollID, 0) end
    end)
    f.pass:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetText("|cff33ffcc" .. PASS)
      for _, player in pairs(GetRollPlayers(f, 0)) do
        GameTooltip:AddLine(player)
      end
      GameTooltip:Show()
    end)
    f.pass:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)

    f.boe = CreateFrame("Frame", "STLootRollFrame" .. id .. "BOE", f)
    f.boe:SetPoint("LEFT", f.pass, "RIGHT", 7, 0)
    f.boe:SetWidth(37)
    f.boe:SetHeight(rowHeight)
    f.boe.text = f.boe:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.boe.text:SetAllPoints(f.boe)
    f.boe.text:SetJustifyH("LEFT")

    f.name = CreateFrame("Frame", "STLootRollFrame" .. id .. "Name", f)
    f.name:SetPoint("LEFT", f.boe, "RIGHT", 3, 0)
    f.name:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    f.name:SetHeight(rowHeight)
    f.name.text = f.name:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.name.text:SetAllPoints(f.name)
    f.name.text:SetJustifyH("LEFT")

    f.time = CreateFrame("Frame", "STLootRollFrame" .. id .. "Time", f)
    f.time:SetPoint("TOPLEFT", f, "TOPLEFT", backdropInset, -backdropInset)
    f.time:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -backdropInset, backdropInset)
    f.time:SetFrameStrata("LOW")
    f.time.bar = CreateFrame(
      "StatusBar", "STLootRollFrame" .. id .. "TimeBar", f.time)
    f.time.bar:SetAllPoints(f.time)
    f.time.bar:SetStatusBarTexture(
      "Interface\\TargetingFrame\\UI-StatusBar")
    f.time.bar:SetMinMaxValues(0, 100)
    f.time.bar:SetStatusBarColor(1, 210/255, 0)
    f.time.bar:SetValue(20)

    return f
  end

  ShaguTweaks.roll:RegisterEvent("CANCEL_LOOT_ROLL")
  ShaguTweaks.roll:RegisterEvent("LOOT_HISTORY_ROLL_CHANGED")
  ShaguTweaks.roll:RegisterEvent("LOOT_HISTORY_ROLL_COMPLETE")
  ShaguTweaks.roll:RegisterEvent("LOOT_HISTORY_FULL_UPDATE")
  ShaguTweaks.roll:SetScript("OnEvent", function()
    if event == "CANCEL_LOOT_ROLL" then
      for i=1,ROLL_FRAME_COUNT do
        local frame = ShaguTweaks.roll.frames[i]
        if frame.rollID == arg1 then
          frame:Hide()
          frame.rollID = nil
          frame.historyID = nil
          SetCounts(frame, 0, 0, 0)
          ShowNextRoll(i)
          return
        end
      end
      for i, pending in ipairs(pendingRolls) do
        if pending.rollID == arg1 then
          table.remove(pendingRolls, i)
          return
        end
      end
    elseif event == "LOOT_HISTORY_FULL_UPDATE" then
      RefreshAllHistory()
    elseif event == "LOOT_HISTORY_ROLL_CHANGED"
      or event == "LOOT_HISTORY_ROLL_COMPLETE" then
      local itemIndex = arg1
      local historyRollID = itemIndex and API.GetLootHistoryItem(itemIndex)

      if historyRollID then
        for i=1,ROLL_FRAME_COUNT do
          local frame = ShaguTweaks.roll.frames[i]
          if frame and frame.historyID == historyRollID and frame:IsVisible() then
            RefreshHistory(frame, itemIndex)
            return
          end
        end
      else
        RefreshAllHistory()
      end
    end
  end)

  local function SetRollAppearance(frame, texture, name, quality, bop, duration)
    local color = ITEM_QUALITY_COLORS[quality]
    local border = ShaguTweaks.UIBorder
    local rarity = ShaguTweaks.ItemRarityEngine
    local r, g, b, a = 1, 1, 1, 1
    if border then r, g, b, a = border.r, border.g, border.b, border.a or 1 end

    frame.itemname = name
    frame.name.text:SetText(name)
    frame.name.text:SetTextColor(color.r, color.g, color.b, 1)
    frame.icon.tex:SetTexture(texture)
    frame.backdrop:SetBackdropBorderColor(r, g, b, a)
    frame.icon.backdrop.stPreserveRarityColor = rarity and rarity.borders or nil
    if frame.icon.backdrop.stPreserveRarityColor then
      frame.icon.backdrop:SetBackdropBorderColor(color.r, color.g, color.b, 1)
    else
      frame.icon.backdrop:SetBackdropBorderColor(r, g, b, a)
    end
    frame.time.bar:SetMinMaxValues(0, duration)
    frame.time.bar:SetStatusBarColor(color.r, color.g, color.b, .5)

    if bop then
      frame.boe.text:SetText("BoP")
      frame.boe.text:SetTextColor(1,.3,.3,1)
    else
      frame.boe.text:SetText("BoE")
      frame.boe.text:SetTextColor(.3,1,.3,1)
    end
  end

  function ShaguTweaks.roll:UpdateLootRoll(id)
    local frame = self.frames[id]
    local texture, name, _, quality, bop = GetLootRollItemInfo(frame.rollID)
    RefreshHistory(frame)
    SetRollAppearance(frame, texture, name, quality, bop, frame.rollTime)
    local time = frame.time
    local left = math.max(0, math.min(frame.rollTime, GetLootRollTimeLeft(frame.rollID) or 0))
    time.duration = time.duration or _G.C_DurationUtil.CreateDuration()
    time.duration:SetTimeFromEnd(GetTime() + left / 1000, frame.rollTime / 1000)
    time.bar:SetTimerDuration(time.duration, interpolation.Immediate, direction.RemainingTime)
    frame:Show()
  end

  local openNativeRoll = _G.GroupLootFrame_OpenNewFrame
  local stockPrepared

  local function OpenLazyPigRoll(id, rollTime)
    if not openNativeRoll or not (_G.LazyPig and type(_G.LazyPig.GreenRoll) == "function") then return end
    if not stockPrepared then
      -- LazyPig checks IsVisible() and rollID on the stock frames. Keep their
      -- native lifecycle but remove their artwork, mouse input and Lua timers.
      for i=1,(_G.NUM_GROUP_LOOT_FRAMES or ROLL_FRAME_COUNT) do
        local name = "GroupLootFrame" .. i
        local stock = _G[name]
        if stock then
          stock:SetAlpha(0)
          stock:EnableMouse(false)
          for _, child in ipairs({ stock:GetChildren() }) do child:EnableMouse(false) end
          local timer = _G[name .. "Timer"]
          if timer then timer:SetScript("OnUpdate", nil) end
        end
      end
      stockPrepared = true
    end
    openNativeRoll(id, rollTime)
  end

  local function ShowRoll(slot, id, rollTime)
    local frame = ShaguTweaks.roll.frames[slot]
    frame.rollID = id
    frame.historyID = id
    frame.rollTime = rollTime
    ShaguTweaks.roll:UpdateLootRoll(slot)
    OpenLazyPigRoll(id, rollTime)
  end

  ShowNextRoll = function(slot)
    while pendingRolls[1] do
      local pending = table.remove(pendingRolls, 1)
      local left = GetLootRollTimeLeft(pending.rollID)
      if left and left > 0 then
        ShowRoll(slot, pending.rollID, pending.rollTime)
        return
      end
    end
  end

  function _G.GroupLootFrame_OpenNewFrame(id, rollTime)
    local slot
    for i=1,ROLL_FRAME_COUNT do
      local frame = ShaguTweaks.roll.frames[i]
      if frame.rollID == id then return end
      if not slot and not frame.rollID then slot = i end
    end
    for _, pending in ipairs(pendingRolls) do
      if pending.rollID == id then return end
    end

    if slot then
      ShowRoll(slot, id, rollTime)
    else
      table.insert(pendingRolls, { rollID = id, rollTime = rollTime })
    end
  end

  for i=1,ROLL_FRAME_COUNT do
    if not ShaguTweaks.roll.frames[i] then
      ShaguTweaks.roll.frames[i] = ShaguTweaks.roll:CreateLootRoll(i)
      if i == 1 then
        ShaguTweaks.roll.frames[i]:SetPoint("CENTER", UIParent, "CENTER", 15, 35)
      else
        ShaguTweaks.roll.frames[i]:SetPoint("CENTER", ShaguTweaks.roll.frames[1], "CENTER", 0, (i - 1) * 35)
      end
      ShaguTweaks.roll.frames[i]:Hide()
    end
  end
end
