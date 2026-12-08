pfUI:RegisterModule("updatenotify", function ()
  if pfUI.version.string == "dev" then return end

  local alreadyshown
  local localversion  = tonumber(pfUI.version.major*10000 + pfUI.version.minor*100 + pfUI.version.fix)
  local remoteversion = tonumber(pfUI_init.updateavailable) or 0
  local loginchannels = { "BATTLEGROUND", "RAID", "GUILD" }
  local groupchannels = { "BATTLEGROUND", "RAID" }

  local ADDON_PREFIX = "pfUI-brues"

  local localbranch = "main"
  local versionmsg  = "VERSION:" .. localversion .. ":" .. localbranch

  -- (Duciel) addon messages come ~280 times a second in a raid; each one went
  -- through pfUI's event registry (~10 us) for this prefix check: 3.3 ms/s.
  -- A plain frame does it. With pfui_ab bit 8 off, the registry again.
  local function OnAddonMessage(_, prefix, message)
    if prefix ~= ADDON_PREFIX then return end

    local v, rv, branch = pfUI.api.strsplit(":", message)
    rv = tonumber(rv)
    -- only process VERSION messages from the same branch
    -- messages without a branch tag (old versions) are ignored
    if v == "VERSION" and rv and branch == localbranch then
      if rv > localversion then
        pfUI_init.updateavailable = rv
      end
    end
  end

  local registryhandle
  local addonframe = CreateFrame("Frame")
  addonframe:RegisterEvent("CHAT_MSG_ADDON")
  addonframe:SetScript("OnEvent", function()
    if pfUI.DucielAB(8) then
      if registryhandle then registryhandle:Unregister() registryhandle = nil end
      OnAddonMessage(nil, arg1, arg2)
    elseif not registryhandle then
      registryhandle = pfUI.events:RegisterFrameEventAndCallbackWithHandle("CHAT_MSG_ADDON", OnAddonMessage)
      OnAddonMessage(nil, arg1, arg2)
    end
  end)

  local group = 0
  pfUI.events:RegisterFrameEventAndCallback("PARTY_MEMBERS_CHANGED", function()
    local groupsize = IsInRaid() and GetNumRaidMembers() or IsInGroup() and GetNumPartyMembers() or 0
    if group < groupsize then
      for _, chan in pairs(groupchannels) do
        SendAddonMessage(ADDON_PREFIX, versionmsg, chan)
      end
    end
    group = groupsize
  end)

  pfUI.events:RegisterFrameEventAndCallback("PLAYER_ENTERING_WORLD", function()
    if not alreadyshown and localversion < remoteversion then
      DEFAULT_CHAT_FRAME:AddMessage(string.format(T["|cff33ffccpf|rUI: New version available! Get it at %s"], GetAddOnMetadata(pfUI.name, "X-Website") .. "/releases"))
      DEFAULT_CHAT_FRAME:AddMessage(T["|cffddddddIt's always safe to upgrade |cff33ffccpf|rUI. |cffddddddYou won't lose any of your configuration."])
      pfUI_init.updateavailable = localversion
      alreadyshown = true
    end

    for _, chan in pairs(loginchannels) do
      SendAddonMessage(ADDON_PREFIX, versionmsg, chan)
    end
  end)
end)
