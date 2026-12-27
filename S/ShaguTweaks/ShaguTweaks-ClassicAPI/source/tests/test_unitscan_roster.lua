local root = (arg[1] or ".") .. "/"
local mock = dofile(root .. "tests/fixtures/module_mock.lua")

local function CheckRoster()
  local env = mock()
  local api = env.ShaguTweaks.API
  env.ShaguTweaks.GetExpansion = function() return "vanilla" end
  env.ShaguTweaks.L = { class = { Mage = "MAGE" } }
  api.GetCurrentChatEvent = function() end
  api.eventutils = true
  env.time = function() return 1000 end
  local inRaid, raidReads, partyReads = false, 0, 0
  env.GetNumRaidMembers = function() return inRaid and 1 or 0 end
  env.GetNumPartyMembers = function() return 1 end
  env.GetRaidRosterInfo = function()
    raidReads = raidReads + 1
    return "Raidmage", nil, 1, 60, "Mage"
  end
  env.UnitClass = function() partyReads = partyReads + 1; return "Mage", "Mage" end
  env.UnitName = function() return "Partymage" end
  env.UnitLevel = function() return 42 end

  env.Load(root .. "libs/libunitscan.lua")
  local scanner = env.ShaguTweaksUnitScan
  do
    local players = env.ShaguTweaks.GetPlayerCache()
    for i = 1, 10001 do players["Legacy" .. i] = { class = "MAGE" } end
    players.Old = { lastseen_ts = 500 }
    players.Partymage = { class = "MAGE", lastseen_ts = 1001 }
    env.Invoke(scanner, "OnEvent", "PLAYER_ENTERING_WORLD")
    local remaining = 0
    for _ in pairs(players) do remaining = remaining + 1 end
    assert(remaining == 10000 and not players.Old and players.Partymage)
    partyReads = 0
  end
  assert(scanner.events.GROUP_ROSTER_UPDATE)
  assert(not scanner.events.PARTY_MEMBERS_CHANGED and not scanner.events.RAID_ROSTER_UPDATE)
  env.Invoke(scanner, "OnEvent", "GROUP_ROSTER_UPDATE")
  assert(raidReads == 0 and partyReads == 1)
  inRaid = true
  env.Invoke(scanner, "OnEvent", "GROUP_ROSTER_UPDATE")
  assert(raidReads == 1 and partyReads == 1)
end

CheckRoster()
print("Roster cache: combined raid and party scans passed")
