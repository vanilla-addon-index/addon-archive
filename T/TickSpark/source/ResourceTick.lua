local f = CreateFrame("Frame", "ManaTickTurtle", PlayerFrameManaBar)
f:SetFrameStrata("HIGH")

local spark = f:CreateTexture(nil, "OVERLAY")
spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
spark:SetBlendMode("ADD")
spark:SetWidth(16)
spark:SetHeight(32)

local lastMana, lastHealth = 0, 0
local lastTick = GetTime() -- snap to the real server heartbeat on first regen

local swinging = false
local swingStart = 0
local swingDuration = 2

local function IsPlayerFull()
	local hp, hpMax = UnitHealth("player"), UnitHealthMax("player")
	local mana, manaMax = UnitMana("player"), UnitManaMax("player")
	return hp == hpMax and mana == manaMax
end

local function IsSwingResetSpell(msg)
	if not msg then return false end
	return string.find(msg, "^Your Heroic Strike")
		or string.find(msg, "^Your Cleave")
		or string.find(msg, "^Your Slam")
		or string.find(msg, "^Your Raptor Strike")
		or string.find(msg, "^Your Maul")
end

local function ResetSwing()
	swingStart = GetTime()
	local speed = UnitAttackSpeed("player")
	if speed and speed > 0 then
		swingDuration = speed
	else
		swingDuration = 2
	end
end

f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("UNIT_HEALTH")
f:RegisterEvent("UNIT_MANA")
f:RegisterEvent("UNIT_RAGE")
f:RegisterEvent("UNIT_ENERGY")
f:RegisterEvent("PLAYER_ENTER_COMBAT")
f:RegisterEvent("PLAYER_LEAVE_COMBAT")
f:RegisterEvent("CHAT_MSG_COMBAT_SELF_HITS")
f:RegisterEvent("CHAT_MSG_COMBAT_SELF_MISSES")
f:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE")

f:SetScript("OnEvent", function()
	if event == "PLAYER_LOGIN" then
		lastMana = UnitMana("player")
		lastHealth = UnitHealth("player")
		lastTick = GetTime()
		return
	end

	if event == "PLAYER_ENTER_COMBAT" then
		swinging = true
		ResetSwing()
		return
	end

	if event == "PLAYER_LEAVE_COMBAT" then
		swinging = false
		return
	end

	if event == "CHAT_MSG_COMBAT_SELF_HITS" or event == "CHAT_MSG_COMBAT_SELF_MISSES" then
		if swinging then
			ResetSwing()
		end
		return
	end

	if event == "CHAT_MSG_SPELL_SELF_DAMAGE" then
		if swinging and IsSwingResetSpell(arg1) then
			ResetSwing()
		end
		return
	end

	if arg1 ~= "player" then return end

	local mana, hp = UnitMana("player"), UnitHealth("player")
	if mana > lastMana or hp > lastHealth then
		lastTick = GetTime()
	end
	lastMana, lastHealth = mana, hp
end)

f:SetScript("OnUpdate", function()
	if swinging then
		local elapsed = GetTime() - swingStart
		local p = elapsed / swingDuration
		if p < 0 then p = 0 end
		if p > 1 then p = 1 end
		spark:SetPoint("CENTER", PlayerFrameManaBar, "LEFT", PlayerFrameManaBar:GetWidth() * p, 0)
		spark:Show()
		return
	end

	local hp, hpMax = UnitHealth("player"), UnitHealthMax("player")
	local mana, manaMax = UnitMana("player"), UnitManaMax("player")
	local full = (hp == hpMax and mana == manaMax)

	-- Show server regen tick only when not attacking and regenerating HP.
	if (not full) and hp < hpMax then
		local now = GetTime()
		local p = math.mod(now - lastTick, 2) / 2
		spark:SetPoint("CENTER", PlayerFrameManaBar, "LEFT", PlayerFrameManaBar:GetWidth() * p, 0)
		spark:Show()
	else
		spark:Hide()
	end
end)
