local label = GetAddOnMetadata("pfQuest", "Version") or ""
local _, _, year, month, day = string.find(label, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
if not year then return end
local version = tonumber(year .. month .. day)

local strsplit = strsplit or function(delimiter, subject)
  if not subject then
    return nil
  end
  local delimiter, fields = delimiter or ":", {}
  local pattern = string.format("([^%s]+)", delimiter)
  string.gsub(subject, pattern, function(c)
    fields[table.getn(fields) + 1] = c
  end)
  return unpack(fields)
end


local ADDON_PREFIX = "pfQuest-Octo"

local channels = { "BATTLEGROUND", "RAID", "GUILD" }
local remote, displayed
local versioncheck = CreateFrame("Frame")
versioncheck:RegisterEvent("CHAT_MSG_ADDON")
versioncheck:RegisterEvent("PARTY_MEMBERS_CHANGED")
versioncheck:RegisterEvent("PLAYER_ENTERING_WORLD")
versioncheck:SetScript("OnEvent", function()
  if event == "CHAT_MSG_ADDON" then
    if arg1 == ADDON_PREFIX then
      local v, remoteversion = strsplit(":", arg2)
      remoteversion = tonumber(remoteversion)
      if v == "VERSION" and remoteversion then
        remote = remote and max(remote, remoteversion) or remoteversion
        if remote > version then
          pfQuest_config.latestOctoDate = remote
        end
      end
    end
    return
  end

  -- abort here without local version
  if not version then
    return
  end

  -- send updates
  for _, chan in pairs(channels) do
    SendAddonMessage(ADDON_PREFIX, "VERSION:" .. version, chan)
  end

  -- abort here on group member events
  if event == "PARTY_MEMBERS_CHANGED" then
    return
  end

  -- display available update
  if version and version > 0 and pfQuest_config.latestOctoDate and pfQuest_config.latestOctoDate > version and not displayed then
    DEFAULT_CHAT_FRAME:AddMessage(
      pfQuest_Loc["|cff33ffccpf|rQuest: New version available! Have a look at https://octowow.st/git/OEVG/pfQuest-Octo !"]
    )
    displayed = true
  end
end)
