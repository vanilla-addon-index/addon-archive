if not Cursive.nampower then
	return
end

-- add (1) for first stack of buffs/debuffs
-- other addons already do this, avoid having to parse both formats
AURAADDEDOTHERHELPFUL = "%s gains %s (1)."
AURAADDEDOTHERHARMFUL = "%s is afflicted by %s (1)."
AURAADDEDSELFHARMFUL = "You are afflicted by %s (1)."
AURAADDEDSELFHELPFUL = "You gain %s (1)."

Cursive.core = CreateFrame("Frame", "Cursive", UIParent)

Cursive.core.tooltipScan = CreateFrame("GameTooltip", "CursiveTooltipScan", UIParent, "GameTooltipTemplate")

Cursive.core.guids = {}

Cursive.core.add = function(unit)
	local _, guid = UnitExists(unit)

	if guid and not UnitIsDead(unit) then
		Cursive.core.guids[guid] = GetTime()
	end
end

Cursive.core.addGuid = function(guid)
	if UnitExists(guid) and not UnitIsDead(guid) then
		Cursive.core.guids[guid] = GetTime()
	end
end

Cursive.core.remove = function(guid)
	if Cursive.DropAuras then Cursive.DropAuras(guid) end
	Cursive.core.guids[guid] = nil
end

Cursive.core.enable = function()
	-- unitstr
	Cursive.core:RegisterEvent("PLAYER_TARGET_CHANGED")
	-- arg1
  Cursive.core:RegisterEvent("UNIT_COMBAT_GUID") -- this can get called with player/target/raid1 etc
  Cursive.core:RegisterEvent("UNIT_MODEL_CHANGED_GUID")
  -- Older builds may not expose this dedicated event.
  pcall(Cursive.core.RegisterEvent, Cursive.core, "UNIT_FLAGS_GUID")
end

Cursive.core.disable = function()
	if Cursive.DropAuras then Cursive.DropAuras() end
	Cursive.core:UnregisterAllEvents()
	Cursive.core.guids = {}
end

Cursive.core:SetScript("OnEvent", function()
	if event == "PLAYER_TARGET_CHANGED" then
		this.add("target")
	elseif event == "UNIT_FLAGS_GUID" then
		-- Flags changes include more than combat. Discover only living,
		-- attackable NPCs the client currently reports as in combat.
		local guid = arg1
		if guid and not this.guids[guid] and UnitExists(guid) and UnitAffectingCombat(guid)
			and not UnitIsPlayer(guid) and UnitCanAttack("player", guid) then
			this.addGuid(guid)
		end
	else
		-- arg1 is guid
		this.addGuid(arg1)
	end
end)
