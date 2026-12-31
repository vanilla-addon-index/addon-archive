-- Globally used
local G = getfenv(0)
local oGlow = oGlow

local GetQuestItemLink = GetQuestItemLink
local GetQuestLogItemLink = GetQuestLogItemLink
local NUM_ITEMS = MAX_NUM_ITEMS or 10

local function clearPrefix(prefix)
	for i = 1, NUM_ITEMS do
		local button = G[prefix .. i]
		if button and button.bc then button.bc:Hide() end
	end
end

-- Quest icons have no slot frame, so they get the same dark slot edge as bag
-- buttons; the glow is then the regular oGlow glow, scaled to the icon.
local function setColor(self, r, g, b)
	self.glow:SetVertexColor(r, g, b)
end

local function prepare(button, icon)
	if button.bc or not icon then return end
	local size = icon:GetWidth()
	if not size or size == 0 then size = 39 end

	local bc = CreateFrame("Frame", nil, button)
	bc:SetFrameLevel(button:GetFrameLevel() + 1)
	bc:SetAllPoints(icon)

	local slot = bc:CreateTexture(nil, "ARTWORK")
	slot:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	slot:SetWidth(size * 64 / 37)
	slot:SetHeight(size * 64 / 37)
	slot:SetPoint("CENTER", icon, "CENTER", 0, -1)

	local glow = bc:CreateTexture(nil, "OVERLAY")
	glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	glow:SetBlendMode("ADD")
	glow:SetAlpha(0.8)
	glow:SetWidth(size * 70 / 37)
	glow:SetHeight(size * 70 / 37)
	glow:SetPoint("CENTER", icon)

	bc.glow = glow
	bc.SetVertexColor = setColor
	bc:Hide()
	button.bc = bc
end

-- prefix is "QuestLogItem", "QuestDetailItem", "QuestRewardItem" or "QuestProgressItem"
local function updatePrefix(prefix, isLog)
	for i = 1, NUM_ITEMS do
		local button = G[prefix .. i]
		if not button then break end
		local link
		if button:IsShown() then
			local t = button.type
			if t == "choice" or t == "reward" or t == "required" then
				if isLog then
					link = GetQuestLogItemLink(t, button:GetID())
				else
					link = GetQuestItemLink(t, button:GetID())
				end
			end
		end
		if link then
			prepare(button, G[prefix .. i .. "IconTexture"])
			oGlow(button, getQuality(link))
		elseif button.bc then
			button.bc:Hide()
		end
	end
end

local function clearAll()
	clearPrefix("QuestLogItem")
	clearPrefix("QuestDetailItem")
	clearPrefix("QuestRewardItem")
	clearPrefix("QuestProgressItem")
end

local origItems = QuestFrameItems_Update
QuestFrameItems_Update = function(questState)
	origItems(questState)
	if not oGlow.preventQuest then
		updatePrefix(questState .. "Item", questState == "QuestLog")
	end
end

local origProgress = QuestFrameProgressItems_Update
QuestFrameProgressItems_Update = function()
	origProgress()
	if not oGlow.preventQuest then updatePrefix("QuestProgressItem") end
end

local function update()
	if QuestLogFrame:IsShown() then updatePrefix("QuestLogItem", true) end
	if QuestFrame:IsShown() then
		if QuestFrameDetailPanel:IsShown() then updatePrefix("QuestDetailItem") end
		if QuestFrameRewardPanel:IsShown() then updatePrefix("QuestRewardItem") end
		if QuestFrameProgressPanel:IsShown() then updatePrefix("QuestProgressItem") end
	end
end

oGlow.updateQuest = update
oGlow.clearQuest  = clearAll
oGlow:RegisterRefresh(function()
	if not oGlow.preventQuest then update() end
end)
