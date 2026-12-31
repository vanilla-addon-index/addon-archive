-- Runs PallyPower against the stubbed 1.12 API. Lua 5.0:  lua50 tests/run.lua <addon dir> <upstream dir>
local DIR = arg[1] or "."
local UPSTREAM = arg[2]
dofile(DIR .. "/tests/stubs.lua")

local failures, passed = 0, 0
local current = "?"

local function check(cond, what)
    if cond then
        passed = passed + 1
    else
        failures = failures + 1
        print("FAIL [" .. current .. "] " .. what)
    end
end

local function eq(got, want, what)
    check(got == want, what .. ": got " .. tostring(got) .. ", want " .. tostring(want))
end

local function test(name, fn)
    current = name
    local ok, err = pcall(fn)
    if not ok then
        failures = failures + 1
        print("ERROR [" .. name .. "] " .. tostring(err))
    end
end

-- a fresh client: files load, saved variables arrive, the world appears
local function Boot(saved)
    LoadAddon(DIR)
    PP = PallyPower
    if saved then
        PP_PerUser = saved
    end
    Fire("VARIABLES_LOADED")
    Fire("PLAYER_LOGIN")
    Fire("PLAYER_ENTERING_WORLD")
end

local function Paladin()
    ResetWorld()
    W.spells = PaladinBook()
    W.talents = OctoTalents()
    W.bags = { [0] = { [1] = { link = "|cffffffff|Hitem:21177:0:0:0|h[Symbol of Kings]|h|r", count = 20 },
                       [2] = { link = "|cffffffff|Hitem:2589:0:0:0|h[Linen Cloth]|h|r", count = 7 } },
               [1] = { [3] = { link = "|cffffffff|Hitem:21177:0:0:0|h[Symbol of Kings]|h|r", count = 5 } } }
end

local function ScanAll()
    PP.nextScan = 0
    Tick(1)
end

local EXPECT_SELF = "SELF 2525101010nn@nnnnnnnnn#6575103010nn"

test("solo: nothing is sent", function()
    Paladin()
    Boot()
    Tick(5)
    eq(table.getn(W.sent), 0, "messages while solo")
    check(PP.initialized, "initialized after the spell scan")
    check(PP.isPally, "recognized as a paladin")
end)

test("joining a raid: SELF goes out by itself, with the OctoWoW talent", function()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(1.5)
    eq(table.getn(W.sent), 0, "nothing before the 2 s sync")
    Tick(1)
    local msgs = SentMessages()
    eq(msgs[1], EXPECT_SELF, "SELF")
    eq(msgs[2], "SYMCOUNT 25", "symbols counted by item id, two stacks")
    eq(msgs[3], "REQ", "asks the others")
    eq(msgs[4], "PPVER 1 1.066-octo1", "version")
    eq(table.getn(msgs), 4, "message count")
    eq(W.sent[1].channel, "RAID", "channel")
    eq(W.sent[1].prefix, "PLPWR", "prefix")
    local mine = AllPallys[W.me]
    eq(mine[0].talent, 5, "Wisdom talent from Improved Blessings")
    eq(mine[1].talent, 5, "Might talent from Improved Blessings")
    eq(mine[1].rank, 2, "highest Greater Might rank")
    eq(mine[5], nil, "no Sanctuary")
    -- nothing changes: no repeat
    W.sent = {}
    Fire("SPELLS_CHANGED")
    Tick(1)
    eq(table.getn(W.sent), 0, "unchanged SELF is not sent again")
end)

test("a second person joining: SELF again, no REQ", function()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    W.sent = {}
    table.insert(W.raid, Unit("Newpriest", "PRIEST", "Priest"))
    Fire("RAID_ROSTER_UPDATE")
    Tick(3.5)
    local msgs = SentMessages()
    eq(msgs[1], EXPECT_SELF, "SELF for the newcomer")
    eq(FindSent("^REQ"), nil, "no REQ when someone else joins")
end)

test("REQs arriving together get one answer", function()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    W.sent = {}
    Fire("CHAT_MSG_ADDON", "PLPWR", "REQ", "RAID", "Tankwar")
    Tick(0.3)
    Fire("CHAT_MSG_ADDON", "PLPWR", "REQ", "RAID", "Firemage")
    Fire("CHAT_MSG_ADDON", "PLPWR", "REQ", "RAID", "Earthshaker")
    Tick(1.5)
    local msgs = SentMessages()
    eq(table.getn(msgs), 3, "SELF + SYMCOUNT + PPVER once")
    eq(msgs[1], EXPECT_SELF, "SELF")
    eq(msgs[3], "PPVER 1 1.066-octo1", "PPVER")
end)

test("parsing other paladins (new and upstream format) and Report with gaps", function()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    -- upstream client: assignment part shorter than 9 and talents as digits
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 1050nnnnnnnn@4n3", "RAID", "Palatwo")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SYMCOUNT 12", "RAID", "Palatwo")
    local p = AllPallys["Palatwo"]
    eq(p[0].rank, 1, "Palatwo Wisdom rank")
    eq(p[1].talent, 0, "Palatwo Might talent")
    eq(p[1].rank, 5, "Palatwo Might rank")
    eq(p[2], nil, "Palatwo no Salvation")
    eq(p.symbols, 12, "Palatwo symbols")
    eq(PallyPower_Assignments["Palatwo"][0], 4, "Palatwo warriors")
    eq(PallyPower_Assignments["Palatwo"][1], -1, "Palatwo rogues")
    eq(PallyPower_Assignments["Palatwo"][2], 3, "Palatwo priests")
    eq(PallyPower_Assignments["Palatwo"][8], -1, "Palatwo shamans")
    -- garbage does not break anything
    Fire("CHAT_MSG_ADDON", "PLPWR", "ASSIGN Palatwo x 3", "RAID", "Tankwar")
    Fire("CHAT_MSG_ADDON", "PLPWR", "ASSIGN Palatwo 3", "RAID", "Tankwar")
    Fire("CHAT_MSG_ADDON", "PLPWR", "MASSIGN Palatwo 9", "RAID", "Tankwar")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF", "RAID", "Tankwar")
    eq(PallyPower_Assignments["Palatwo"][3], -1, "bad ASSIGN ignored")
    -- a raid member without rank may not assign others
    Fire("CHAT_MSG_ADDON", "PLPWR", "ASSIGN Palatwo 3 1", "RAID", "Tankwar")
    eq(PallyPower_Assignments["Palatwo"][3], -1, "ASSIGN from a plain member ignored")
    -- my own assignments: only some classes
    PallyPower_Assignments[W.me] = { [0] = 1, [6] = 0 }
    W.chat = {}
    PallyPower_Report()
    eq(W.chat[1], "--- Paladin assignments ---", "report header")
    eq(W.chat[2], "Lightbringer: Wisdom (Mage); Might (Warrior)", "my line, own first, with the classes")
    eq(W.chat[3], "Palatwo: Light (Priest); Kings (Warrior)", "Palatwo line")
    eq(W.chat[5], nil, "no extra lines")
    eq(W.chatChannels[1], "RAID", "report goes to the raid")
    -- one blessing for every class
    Fire("CHAT_MSG_ADDON", "PLPWR", "MASSIGN Palatwo 4", "RAID", "Palatwo")
    W.chat = {}
    PallyPower_Report()
    eq(W.chat[3], "Palatwo: Kings (all classes)", "all classes")
    -- a paladin with no assignments at all
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 10nnnnnnnnnn@nnnnnnnnn", "RAID", "Earthshaker")
    W.chat = {}
    PallyPower_Report()
    eq(FindLine(W.chat, "^Earthshaker: Nothing$") ~= nil, true, "empty row reports Nothing")
end)

test("people leaving are forgotten", function()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 1050nnnnnnnn@nnnnnnnnn", "RAID", "Palatwo")
    check(AllPallys["Palatwo"] ~= nil, "Palatwo known")
    -- roster still loading: keep
    W.raid[2].name = "Unknown"
    Fire("RAID_ROSTER_UPDATE")
    check(AllPallys["Palatwo"] ~= nil, "kept while the roster loads")
    table.remove(W.raid, 2)
    Fire("RAID_ROSTER_UPDATE")
    eq(AllPallys["Palatwo"], nil, "Palatwo gone after leaving")
    check(AllPallys[W.me] ~= nil, "I stay")
    W.raid = {}
    Fire("RAID_ROSTER_UPDATE")
    W.sent = {}
    Tick(5)
    eq(table.getn(W.sent), 0, "nothing sent after leaving the group")
end)

local function CastSetup()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    PallyPower_Assignments[W.me] = { [0] = 1, [6] = 0 }
    ScanAll()
    check(PP.currentBuffs[0] and PP.currentBuffs[0]["raid3"] ~= nil, "warrior scanned as class 0")
    check(PP.currentBuffs[8] and PP.currentBuffs[8]["raid5"] ~= nil, "shaman scanned as class 8")
end

test("cast: success keeps my target and starts the 30 min timer", function()
    CastSetup()
    W.target = "Ogre"
    local r = PallyPower_CastBlessing(1, 0)
    eq(r, "cast", "result")
    local last = W.casts[table.getn(W.casts)]
    eq(last.what, "target", "spell aimed")
    eq(last.unit, "raid3", "at the warrior")
    eq(W.target, "Ogre", "target restored")
    eq(W.targetLastCalls, 1, "TargetLastTarget once")
    local t0 = W.time
    Tick(1.2)
    local ends = PP.expiry["1:0"]
    check(ends ~= nil and math.abs(ends - (t0 + 1800)) < 0.01, "timer = cast time + 1800 s, got " .. tostring(ends and ends - t0))
    eq(PP_PerUser.expiry["1:0"], ends, "timer saved for /reload")
end)

test("cast: no target before means no target after", function()
    CastSetup()
    W.target = nil
    W.lastTarget = "OldMobFromBefore"
    eq(PallyPower_CastBlessing(1, 0), "cast", "result")
    eq(W.target, nil, "still no target")
    eq(W.targetLastCalls, 0, "TargetLastTarget not used")
end)

test("cast: refused by the client", function()
    CastSetup()
    W.target = "Ogre"
    W.castRefuse = true
    eq(PallyPower_CastBlessing(1, 0), "refused", "result")
    eq(W.target, "Ogre", "target restored")
    eq(PP.pending, nil, "nothing pending")
    Tick(2)
    eq(PP.expiry["1:0"], nil, "no timer")
end)

test("cast: failed on the server", function()
    CastSetup()
    eq(PallyPower_CastBlessing(1, 0), "cast", "result")
    Fire("SPELLCAST_FAILED")
    W.errors = {}
    Tick(1.2)
    eq(PP.expiry["1:0"], nil, "no timer after a failure")
    check(FindLine(W.errors, "did not land") ~= nil, "failure shown")
    check(not (PP.recent["1:0"] and PP.recent["1:0"].units["raid3"]), "failed unit may be tried again")
end)

test("cast: a failure of something else while the blessing landed", function()
    CastSetup()
    eq(PallyPower_CastBlessing(1, 0), "cast", "result")
    Fire("SPELLCAST_FAILED")
    W.raid[3].buffs = { ICON.gmight }
    Tick(1.2)
    check(PP.expiry["1:0"] ~= nil, "timer set, the warrior has the blessing")
end)

test("cast: no one in range", function()
    CastSetup()
    W.target = "Ogre"
    W.inRange["raid3"] = false
    eq(PallyPower_CastBlessing(1, 0), "notarget", "result")
    eq(W.targeting, nil, "targeting cursor cleared")
    eq(W.target, "Ogre", "target restored")
end)

test("raid1 / raid10: a re-click goes on to raid10", function()
    Paladin()
    Boot()
    W.raid = {}
    W.raid[1] = Unit("Warone", "WARRIOR", "Warrior")
    for i = 2, 9 do
        W.raid[i] = Unit("Mage" .. i, "MAGE", "Mage")
    end
    W.raid[10] = Unit("Warten", "WARRIOR", "Warrior", { buffs = { ICON.gmight } })
    W.raid[11] = Unit(W.me, "PALADIN", "Paladin", { rank = 2 })
    W.leader = true
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    PallyPower_Assignments[W.me] = { [0] = 1 }
    PP_PerUser.scanperframe = 20
    ScanAll()
    eq(PallyPower_CastBlessing(1, 0), "cast", "first click")
    eq(W.casts[table.getn(W.casts)].unit, "raid1", "first click on the warrior who needs it")
    eq(PallyPower_CastBlessing(1, 0), "cast", "second click")
    eq(W.casts[table.getn(W.casts)].unit, "raid10", "second click on raid10")
end)

test("/pp buff picks the class most in need, then refreshes", function()
    Paladin()
    Boot()
    W.raid = {
        Unit(W.me, "PALADIN", "Paladin", { rank = 2 }),
        Unit("Wara", "WARRIOR", "Warrior"),
        Unit("Warb", "WARRIOR", "Warrior"),
        Unit("Magea", "MAGE", "Mage"),
    }
    W.leader = true
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    PallyPower_Assignments[W.me] = { [0] = 1, [6] = 0 }
    ScanAll()
    PallyPower_BuffNext()
    local c = W.casts[table.getn(W.casts)]
    eq(c.unit ~= nil and W.raid[tonumber(string.sub(c.unit, 5))].token, "WARRIOR", "warriors first (2 need it)")
    W.raid[2].buffs = { ICON.gmight }
    W.raid[3].buffs = { ICON.gmight }
    PallyPower_BuffNext()
    c = W.casts[table.getn(W.casts)]
    eq(c.unit, "raid4", "then the mage")
    W.raid[4].buffs = { ICON.gwis }
    Tick(2)
    ScanAll()
    W.errors = {}
    PallyPower_BuffNext()
    check(FindLine(W.errors, "No blessing is needed") ~= nil, "nothing to do with fresh timers")
    -- 26 minutes later the warriors are due first (cast first)
    Tick(26 * 60, 1)
    W.casts = {}
    PallyPower_BuffNext()
    c = W.casts[table.getn(W.casts)]
    check(c ~= nil and (c.unit == "raid2" or c.unit == "raid3"), "warriors refreshed first")
end)

test("expiry warning shows once, with sound", function()
    CastSetup()
    PallyPower_CastBlessing(1, 0)
    W.raid[3].buffs = { ICON.gmight }
    Tick(2)
    Tick(1800 - 75, 1)
    eq(table.getn(W.warnings), 0, "no warning yet")
    Tick(20, 1)
    eq(table.getn(W.warnings), 1, "one warning")
    check(W.warnings[1] and string.find(W.warnings[1], "^Might on Warrior runs out in %d+ sec$") ~= nil, "text: " .. tostring(W.warnings[1]))
    eq(W.sounds[1], "RaidWarning", "sound")
    Tick(30, 1)
    eq(table.getn(W.warnings), 1, "still one warning")
end)

test("expiry warning off", function()
    CastSetup()
    PP_PerUser.expirewarn = nil
    PallyPower_CastBlessing(1, 0)
    W.raid[3].buffs = { ICON.gmight }
    Tick(2)
    Tick(1800, 1)
    eq(table.getn(W.warnings), 0, "no warning when switched off")
end)

test("settings: defaults once, switched-off stays off, timers survive a reload", function()
    Paladin()
    Boot({ scalemain = 1.2 })
    eq(PP_PerUser.expirewarn, 1, "warning on by default")
    eq(PP_PerUser.warnsecs, 60, "60 s")
    eq(PP_PerUser.scalemain, 1.2, "old setting kept")
    eq(PP_PerUser.scanfreq, 10, "missing base setting filled")
    local saved = { scalemain = 1, scalebar = 1, scanfreq = 10, scanperframe = 1, octo = 1, warnsecs = 30,
                    expiry = { ["1:0"] = W.time + 600, ["0:6"] = W.time - 5, ["2:2"] = W.time + 99999 } }
    Paladin()
    Boot(saved)
    eq(PP_PerUser.expirewarn, nil, "switched-off warning stays off")
    eq(PP_PerUser.warnsecs, 30, "custom seconds kept")
    check(PP.expiry["1:0"] ~= nil, "running timer restored")
    eq(PP.expiry["0:6"], nil, "expired timer dropped")
    eq(PP.expiry["2:2"], nil, "impossible timer (computer restarted) dropped")
    eq(PP_PerUser.solobar, 1, "bar out of a group switched on once for an earlier install")
    Paladin()
    Boot({ scalemain = 1, scalebar = 1, scanfreq = 10, scanperframe = 1, octo = 1, octo2 = 1 })
    eq(PP_PerUser.solobar, nil, "switched-off bar out of a group stays off")
    Paladin()
    Boot({ scalemain = 1.2 })
    eq(PP_PerUser.solobar, 1, "bar out of a group on for a new install")
end)

test("auto-assign: leader only, MASSIGN when one blessing covers all", function()
    Paladin()
    Boot()
    StandardRaid()
    W.raid[2].name = "Kingsman"
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF nnnnnnnn10nn@nnnnnnnnn", "RAID", "Kingsman")
    W.leader = false
    W.raid[1].rank = 0
    W.errors = {}
    W.sent = {}
    PallyPower_AutoAssign()
    check(FindLine(W.errors, "Only the leader") ~= nil, "refused for a plain member")
    Tick(1)
    eq(table.getn(W.sent), 0, "nothing sent")
    W.officer = true
    PallyPower_AutoAssign()
    Tick(2)
    local msgs = SentMessages()
    eq(msgs[1], "MASSIGN Kingsman 4", "Kingsman: Kings everywhere, one message")
    local want = { 1, 1, 2, 2, 2, 2, 2, 2, 2 }
    for class = 0, 8 do
        eq(msgs[class + 2], "ASSIGN Lightbringer " .. class .. " " .. want[class + 1], "my class " .. class)
    end
    eq(table.getn(msgs), 10, "message count")
    eq(PallyPower_Assignments["Kingsman"][7], 4, "local copy updated")
end)

test("auto-assign: three paladins, talent and priority", function()
    Paladin()
    Boot()
    StandardRaid()
    table.insert(W.raid, Unit("Palathree", "PALADIN", "Paladin"))
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    -- Palatwo: Wisdom, Might (talent 5), Salvation, Light; Palathree: Wisdom, Might, Salvation, Sanctuary
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 20251010nnnn@nnnnnnnnn", "RAID", "Palatwo")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 202010nnnn10@nnnnnnnnn", "RAID", "Palathree")
    PallyPower_AutoAssign()
    local a = PallyPower_Assignments
    -- every class gets three different blessings
    for class = 0, 8 do
        local x, y, z = a[W.me][class], a["Palatwo"][class], a["Palathree"][class]
        check(x >= 0 and y >= 0 and z >= 0 and x ~= y and y ~= z and x ~= z,
            "class " .. class .. " three different: " .. x .. " " .. y .. " " .. z)
    end
    eq(a[W.me][0], 4, "only I have Kings: warriors get it from me")
    eq(a["Palatwo"][0], 3, "warriors: Light from Palatwo")
    eq(a["Palathree"][0], 1, "warriors: Might from Palathree")
    eq(a[W.me][6], 4, "mages: Kings from me")
    -- mages Salvation, Wisdom, Kings: only I have Kings, so an untalented Wisdom beats leaving Kings out
    local two, three = a["Palatwo"][6], a["Palathree"][6]
    check((two == 0 and three == 2) or (two == 2 and three == 0), "mages: Wisdom and Salvation from the other two, got " .. two .. " " .. three)
end)

test("/pp prio", function()
    Paladin()
    Boot()
    W.chatlines = {}
    SlashCmdList["PALLYPOWER"]("prio")
    eq(table.getn(W.chatlines), 9, "nine class lines")
    check(FindLine(W.chatlines, "Warrior: Might, Kings, Light, Salvation, Sanctuary") ~= nil, "warrior default")
    SlashCmdList["PALLYPOWER"]("prio warrior kings might")
    eq(PP_PerUser.prio[0][1], 4, "kings first")
    eq(PP_PerUser.prio[0][2], 1, "might second")
    W.chatlines = {}
    SlashCmdList["PALLYPOWER"]("prio warrior banana")
    check(FindLine(W.chatlines, "Unknown blessing: banana") ~= nil, "bad blessing")
    SlashCmdList["PALLYPOWER"]("prio wizard kings")
    check(FindLine(W.chatlines, "Unknown class: wizard") ~= nil, "bad class")
    SlashCmdList["PALLYPOWER"]("prio reset")
    eq(PP_PerUser.prio, nil, "reset")
    W.chatlines = {}
    SlashCmdList["PALLYPOWER"]("help")
    eq(table.getn(W.chatlines), 7, "help lines")
end)

test("PPVER: a newer version is announced once", function()
    Paladin()
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    W.chatlines = {}
    Fire("CHAT_MSG_ADDON", "PLPWR", "PPVER 1 1.066-octo1", "RAID", "Palatwo")
    eq(table.getn(W.chatlines), 0, "same version: quiet")
    Fire("CHAT_MSG_ADDON", "PLPWR", "PPVER 2 1.067-octo2", "RAID", "Palatwo")
    check(FindLine(W.chatlines, "A newer PallyPower %(1.067%-octo2%) is in your group") ~= nil, "announced")
    Fire("CHAT_MSG_ADDON", "PLPWR", "PPVER 3 1.068-octo3", "RAID", "Palatwo")
    eq(table.getn(W.chatlines), 1, "only once")
end)

test("party (not raid): channel, leader, grid", function()
    Paladin()
    Boot()
    W.party = { Unit("Palatwo", "PALADIN", "Paladin", { partyLeader = true }), Unit("Tankwar", "WARRIOR", "Warrior") }
    Fire("PARTY_MEMBERS_CHANGED")
    Tick(3)
    eq(W.sent[1] and W.sent[1].channel, "PARTY", "party channel")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 1050nnnnnnnn@nnnnnnnnn", "PARTY", "Palatwo")
    Fire("CHAT_MSG_ADDON", "PLPWR", "ASSIGN Lightbringer 0 1", "PARTY", "Palatwo")
    eq(PallyPower_Assignments[W.me][0], 1, "the party leader may assign me")
    Fire("CHAT_MSG_ADDON", "PLPWR", "ASSIGN Palatwo 0 4", "PARTY", "Tankwar")
    eq(PallyPower_Assignments["Palatwo"][0], -1, "a member may not")
    PallyPowerFrame:Show()
    PallyPowerGrid_Update()
    eq(PallyPowerFramePlayer1Name.text, W.me, "me first in the grid")
    eq(PallyPowerFramePlayer2Name.text, "Palatwo", "then Palatwo")
    eq(PallyPowerFramePlayer1Skill1.text, "2+5", "my Might shows rank and talent")
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBar.shown, true, "buff bar shown in a party")
end)

test("not a paladin: no SELF, but the leader still learns the paladins", function()
    ResetWorld()
    W.myToken = "SHAMAN"
    W.myClassName = "Shaman"
    Boot()
    StandardRaid()
    W.raid[1] = Unit(W.me, "SHAMAN", "Shaman", { rank = 2 })
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    eq(FindSent("^SELF"), nil, "no SELF from a shaman")
    check(FindSent("^REQ") ~= nil, "REQ sent")
    eq(PallyPowerBuffBar.shown, false, "no buff bar")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 2025101010nn@nnnnnnnnn", "RAID", "Palatwo")
    PallyPower_AutoAssign()
    eq(PallyPower_Assignments["Palatwo"][0], 1, "shaman leader can auto-assign")
end)

test("ruRU client: icons, item id and class tokens", function()
    Paladin()
    W.locale = "ruRU"
    W.myClassName = "\208\159\208\176\208\187\208\176\208\180\208\184\208\189" -- Паладин
    local rank = "\208\163\209\128\208\190\208\178\208\181\208\189\209\140 " -- "Уровень "
    for i = 1, table.getn(W.spells) do
        local s = W.spells[i]
        s.name = "\208\161\208\187\208\190\208\178\208\190 " .. i
        if s.rank ~= "" then
            s.rank = rank .. string.sub(s.rank, 6)
        end
    end
    W.talents[3][1].name = "\208\163\208\187\209\131\209\135\209\136\208\181\208\189\208\189\209\139\208\181" -- not English
    Boot()
    StandardRaid()
    for i = 2, 5 do
        W.raid[i].className = "\208\154\208\187\208\176\209\129\209\129" .. i
    end
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    eq(SentMessages()[1], EXPECT_SELF, "same SELF as an English client")
    eq(SentMessages()[2], "SYMCOUNT 25", "symbols by item id")
    PallyPower_Assignments[W.me] = { [0] = 1 }
    ScanAll()
    check(PP.currentBuffs[0] and PP.currentBuffs[0]["raid3"] ~= nil, "warrior found by class token")
    eq(PallyPower_CastBlessing(1, 0), "cast", "cast works")
end)

test("XML scripts run", function()
    Paladin()
    Boot()
    -- the option frame widgets read and write PP_PerUser
    local f = MakeFrame("x")
    f.checked = nil
    f.GetChecked = function(self) return self.checked end
    f.SetChecked = function(self, v) self.checked = v end
    f.GetNumber = function() return 45 end
    this = f
    local xml = io.open(DIR .. "/PallyPower.xml"):read("*a")
    local count, bad = 0, 0
    for tag, body in string.gfind(xml, "<(On%a+)>(.-)</On%a+>") do
        local code = string.gsub(body, "&lt;", "<")
        code = string.gsub(code, "&gt;", ">")
        code = string.gsub(code, "&amp;", "&")
        local fn = loadstring(code)
        if fn and (tag == "OnShow" or tag == "OnClick" or tag == "OnTextChanged") and
           (string.find(code, "warn") or string.find(code, "Warn")) then
            count = count + 1
            local ok, err = pcall(fn)
            if not ok then
                bad = bad + 1
                print("  xml " .. tag .. ": " .. err)
            end
        end
    end
    check(count >= 5, "warning option scripts found: " .. count)
    eq(bad, 0, "warning option scripts without errors")
    eq(PP_PerUser.warnsecs, 45, "warnsecs saved from the edit box")
end)

--[[ normal (10-minute) blessings ]]--

local function LowSetup()
    ResetWorld()
    W.spells = LowBook()
    W.talents = {}
    Boot()
    W.party = {
        Unit("Tankwar", "WARRIOR", "Warrior"),
        Unit("Wartwo", "WARRIOR", "Warrior"),
        Unit("Priesty", "PRIEST", "Priest"),
    }
    W.partyLeader = true
    Fire("PARTY_MEMBERS_CHANGED")
    Tick(3)
end

local function IsWarrior(unit)
    return unit == "party1" or unit == "party2"
end

test("low level: normal blessings are shared and assignable", function()
    LowSetup()
    eq(SentMessages()[1], "SELF nnnnnnnnnnnn@nnnnnnnnn#1020nnnnnnnn", "SELF with normal Wisdom 1 and Might 2")
    eq(AllPallys[W.me].lesser[1].rank, 2, "highest normal Might rank")
    check(PallyPower_CanBuff(W.me, 1), "can buff Might")
    check(not PallyPower_CanBuff(W.me, 2), "cannot buff Salvation")
    PallyPower_PerformCycle(W.me, 0)
    eq(PallyPower_Assignments[W.me][0], 1, "grid click gives warriors Might (no Wisdom for warriors)")
    PallyPower_PerformCycle(W.me, 2)
    eq(PallyPower_Assignments[W.me][2], 0, "priests Wisdom")
    PallyPowerFrame:Show()
    PallyPowerGrid_Update()
    eq(PallyPowerFramePlayer1Skill1.text, 2, "grid shows the normal Might rank")
    eq(PallyPowerFramePlayer1Skill1.color and PallyPowerFramePlayer1Skill1.color[1], 0.7, "in grey")
    eq(PallyPowerFramePlayer1Class0Icon.texture, ICON.might, "assignment shows the normal blessing icon")
    ScanAll()
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBar.shown, true, "buff bar shown")
    eq(PallyPowerBuffBarBuff1BuffIcon.texture, ICON.might, "bar shows the normal blessing icon")
    eq(PallyPowerBuffBarBuff1Text.text, 2, "two warriors need it")
end)

test("low level: a click blesses one player, 10-minute timer each", function()
    LowSetup()
    PallyPower_Assignments[W.me] = { [0] = 1, [2] = 0 }
    ScanAll()
    PallyPower_UpdateUI()
    local btn = PallyPowerBuffBarBuff1
    local t0 = W.time
    PallyPowerBuffButton_OnClick(btn, "LeftButton")
    local cast = W.casts[table.getn(W.casts) - 1]
    local aim = W.casts[table.getn(W.casts)]
    eq(cast.spell, 3, "normal Might rank 2 cast")
    check(IsWarrior(aim.unit), "on a warrior: " .. tostring(aim.unit))
    local first = aim.unit
    Tick(1.6)
    local name1 = Member(first).name
    local ends = PP.expiry["1:0:" .. name1]
    check(ends ~= nil and math.abs(ends - (t0 + 600)) < 0.01, "10-minute timer for " .. name1)
    eq(PP.expiry["1:0"], nil, "no class timer")
    PallyPowerBuffButton_OnClick(btn, "RightButton")
    aim = W.casts[table.getn(W.casts)]
    check(IsWarrior(aim.unit) and aim.unit ~= first, "second click on the other warrior: " .. tostring(aim.unit))
    Member(first).buffs = { ICON.might }
    Member(aim.unit).buffs = { ICON.might }
    Tick(1.2)
    ScanAll()
    PallyPower_UpdateUI()
    check(string.find(PallyPowerBuffBarBuff1Time.text or "", "^9:5") ~= nil, "bar time " .. tostring(PallyPowerBuffBarBuff1Time.text))
    eq(PallyPowerBuffBarBuff1Text.text, 0, "nobody needs it")
end)

test("low level: /pp buff goes player by player, refreshes, warns once", function()
    LowSetup()
    PallyPower_Assignments[W.me] = { [0] = 1, [2] = 0 }
    ScanAll()
    local aimed = {}
    for k = 1, 3 do
        PallyPower_BuffNext()
        local c = W.casts[table.getn(W.casts)]
        aimed[k] = c.unit
    end
    check(IsWarrior(aimed[1]) and IsWarrior(aimed[2]) and aimed[1] ~= aimed[2], "both warriors first")
    eq(aimed[3], "party3", "then the priest")
    W.party[1].buffs = { ICON.might }
    W.party[2].buffs = { ICON.might }
    W.party[3].buffs = { ICON.wis }
    Tick(2)
    ScanAll()
    check(PP.expiry["1:0:Tankwar"] and PP.expiry["1:0:Wartwo"] and PP.expiry["0:2:Priesty"], "three timers")
    W.errors = {}
    local before = table.getn(W.casts)
    PallyPower_BuffNext()
    eq(table.getn(W.casts), before, "nothing cast with fresh timers")
    check(FindLine(W.errors, "No blessing is needed") ~= nil, "said so")
    Tick(8 * 60 + 30, 1)
    PallyPower_BuffNext()
    local c = W.casts[table.getn(W.casts)]
    check(table.getn(W.casts) > before and IsWarrior(c.unit), "refresh under 2 minutes left, warriors first")
    local refreshed = Member(c.unit).name
    Tick(2)
    eq(table.getn(W.warnings), 0, "no warning yet")
    Tick(40, 1)
    eq(table.getn(W.warnings), 1, "one warning for the two blessings running out together")
    check(W.warnings[1] and string.find(W.warnings[1], "^%a+ on %a+ runs out in %d+ sec$") ~= nil, "text: " .. tostring(W.warnings[1]))
    check(W.warnings[1] and not string.find(W.warnings[1], refreshed), "not about the refreshed player")
    Tick(70, 1)
    eq(table.getn(W.warnings), 1, "still one")
    eq(PP.expiry["0:2:Priesty"], nil, "expired timer removed")
end)

test("level 60: left-click Greater, right-click normal, Greater replaces normal", function()
    CastSetup()
    PallyPower_UpdateUI()
    local btn = PallyPowerBuffBarBuff1
    eq(btn.classID, 0, "first button is the warriors")
    PallyPowerBuffButton_OnEnter(btn)
    check(FindLine(GameTooltip.lines or {}, "^Right%-click: normal blessing on one player$") ~= nil, "tooltip hint")
    PallyPowerBuffButton_OnClick(btn, "LeftButton")
    eq(W.casts[table.getn(W.casts) - 1].spell, 9, "left: Greater Blessing of Might")
    W.raid[3].buffs = { ICON.gmight }
    Tick(2)
    PallyPowerBuffButton_OnClick(btn, "RightButton")
    eq(W.casts[table.getn(W.casts) - 1].spell, 3, "right: Blessing of Might")
    eq(W.casts[table.getn(W.casts)].unit, "raid3", "on the warrior")
    W.raid[3].buffs = { ICON.might }
    Tick(1.2)
    check(PP.expiry["1:0:Tankwar"] ~= nil, "normal timer")
    check(PP.expiry["1:0"] ~= nil, "Greater timer kept")
    Tick(31, 1) -- past the 30 s in which a click moves on to someone else
    check(PP.expiry["1:0:Tankwar"] ~= nil, "normal timer kept while the warrior has the blessing")
    GameTooltip.lines = nil
    PallyPowerBuffButton_OnEnter(btn)
    check(FindLine(GameTooltip.lines or {}, "^Greater Blessing: 29:%d%d left$") ~= nil, "tooltip: Greater time")
    check(FindLine(GameTooltip.lines or {}, "^Have: Tankwar %(9:%d%d%)$") ~= nil, "tooltip: normal time for the warrior")
    eq(PallyPower_CastBlessing(1, 0), "cast", "Greater again")
    W.raid[3].buffs = { ICON.gmight }
    Tick(1.2)
    eq(PP.expiry["1:0:Tankwar"], nil, "Greater cast replaced my normal blessing")
end)

test("level 60 without Symbols of Kings: the normal blessing is used", function()
    Paladin()
    W.bags = {}
    Boot()
    StandardRaid()
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    eq(PP.symbols, 0, "no symbols")
    eq(table.getn(W.errors), 1, "one notice on joining")
    check(FindLine(W.errors, "^No Symbols of Kings left: left%-click now casts the normal blessing$") ~= nil, "no-Symbols notice")
    PallyPower_Assignments[W.me] = { [0] = 1 }
    ScanAll()
    eq(table.getn(W.errors), 1, "not repeated")
    PallyPower_UpdateUI()
    check(string.find(PallyPowerBuffBarTitleText.text or "", "^|cffff6060Pally Buffs %(0%)|r$") ~= nil, "title in red: " .. tostring(PallyPowerBuffBarTitleText.text))
    eq(PallyPowerBuffBarBuff1BuffIcon.texture, ICON.might, "bar shows the normal blessing")
    eq(PallyPowerBuffBarBuff1.both, nil, "no right-click hint")
    PallyPowerBuffButton_OnClick(PallyPowerBuffBarBuff1, "LeftButton")
    eq(W.casts[table.getn(W.casts) - 1].spell, 3, "left-click casts Blessing of Might")
    Tick(31, 1)
    PallyPower_BuffNext()
    eq(W.casts[table.getn(W.casts) - 1].spell, 3, "/pp buff casts Blessing of Might")
end)

test("scan: other paladins' Greater Blessings and the shared Sanctuary icon", function()
    LowSetup()
    W.party = {
        Unit("Tankwar", "WARRIOR", "Warrior", { buffs = { ICON.gmight }, notCastable = { [ICON.gmight] = true } }),
        Unit("Shamy", "SHAMAN", "Shaman", { buffs = { ICON.sanc }, notCastable = { [ICON.sanc] = true } }),
        Unit("Shamtwo", "SHAMAN", "Shaman", { buffs = { ICON.sanc } }),
        Unit("Wartwo", "WARRIOR", "Warrior", { buffs = { ICON.sanc }, notCastable = { [ICON.sanc] = true } }),
    }
    Fire("PARTY_MEMBERS_CHANGED")
    ScanAll()
    local cb = PP.currentBuffs
    eq(cb[0]["party1"][1], true, "Greater Might from a level 60 seen by a low-level paladin")
    eq(cb[8]["party2"][5], nil, "a shaman's Lightning Shield is not Sanctuary")
    eq(cb[8]["party3"][5], true, "Sanctuary on a shaman (castable list shows it)")
    eq(cb[0]["party4"][5], true, "Sanctuary icon on a warrior")
end)

test("auto-assign with a low-level paladin", function()
    Paladin()
    Boot()
    StandardRaid()
    W.raid[2].name = "Lowbie"
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF nnnnnnnnnnnn@nnnnnnnnn#1020nnnnnnnn", "RAID", "Lowbie")
    eq(AllPallys["Lowbie"].lesser[1].rank, 2, "Lowbie's normal Might read")
    eq(AllPallys["Lowbie"][1], nil, "no Greater Might")
    PallyPower_AutoAssign()
    local a = PallyPower_Assignments
    eq(a[W.me][0], 4, "warriors: Kings from me (only I have it)")
    eq(a["Lowbie"][0], 1, "warriors: Might from Lowbie")
    eq(a[W.me][6], 2, "mages: Salvation from me")
    eq(a["Lowbie"][6], 0, "mages: Wisdom from Lowbie")
    -- an upstream client's SELF has no normal blessings: that paladin is not given any
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF nnnnnnnnnnnn@nnnnnnnnn", "RAID", "Lowbie")
    eq(AllPallys["Lowbie"].lesser, nil, "old format: none known")
end)

--[[ fixes and extras after the normal blessings ]]--

test("battleground: sync on BATTLEGROUND, the group left outside is ignored", function()
    Paladin()
    Boot()
    StandardRaid()
    W.bg = { [2] = { status = "active", map = "Warsong Gulch" } }
    Fire("RAID_ROSTER_UPDATE")
    Tick(3)
    eq(W.sent[1] and W.sent[1].channel, "BATTLEGROUND", "SELF goes to the battleground raid")
    eq(FindSent("^SELF") ~= nil, true, "SELF sent")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 1050nnnnnnnn@nnnnnnnnn", "RAID", "Outsider")
    eq(AllPallys["Outsider"], nil, "RAID message from the group outside ignored")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 1050nnnnnnnn@nnnnnnnnn", "BATTLEGROUND", "Palatwo")
    check(AllPallys["Palatwo"] ~= nil, "BATTLEGROUND message read")
    W.chat, W.chatChannels = {}, {}
    PallyPower_Report()
    eq(W.chatChannels[1], "BATTLEGROUND", "report to the battleground raid")
    -- out of the battleground again: RAID, and BATTLEGROUND is no longer read
    W.bg = {}
    W.sent = {}
    PallyPower_SendSelf(true)
    Tick(1)
    eq(W.sent[1] and W.sent[1].channel, "RAID", "RAID after leaving")
    Fire("CHAT_MSG_ADDON", "PLPWR", "SELF 1050nnnnnnnn@nnnnnnnnn", "BATTLEGROUND", "Latecomer")
    eq(AllPallys["Latecomer"], nil, "stray BATTLEGROUND message ignored outside")
    -- "active" on a continent map is not a battleground
    W.bg = { [1] = { status = "active", map = "Kalimdor" } }
    W.sent = {}
    PallyPower_SendSelf(true)
    Tick(1)
    eq(W.sent[1] and W.sent[1].channel, "RAID", "continent map: RAID")
end)

test("Auto Self Cast on: the blessing still goes to the class, the setting is restored", function()
    CastSetup()
    W.cvars.autoSelfCast = "1"
    W.target = nil
    eq(PallyPower_CastBlessing(1, 0), "cast", "result")
    local last = W.casts[table.getn(W.casts)]
    eq(last.unit, "raid3", "aimed at the warrior, not at me")
    eq(W.cvars.autoSelfCast, "1", "Auto Self Cast back on")
    -- with a target too
    Tick(31, 1)
    W.target = "Ogre"
    eq(PallyPower_CastBlessing(1, 0), "cast", "with a target")
    eq(W.target, "Ogre", "target restored")
    eq(W.cvars.autoSelfCast, "1", "still on")
    -- a client without the setting
    W.cvars = {}
    Tick(31, 1)
    eq(PallyPower_CastBlessing(1, 0), "cast", "no such setting: casts normally")
    eq(W.cvars.autoSelfCast, nil, "nothing written")
end)

test("Toggle Buff Bar: the bar stays hidden, /pp bar brings it back", function()
    CastSetup()
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBar.shown, true, "shown")
    W.errors = {}
    PallyPower_BarToggle()
    eq(PallyPowerBuffBar.shown, false, "hidden")
    check(FindLine(W.errors, "^Buff bar hidden") ~= nil, "said so")
    Tick(3)
    ScanAll()
    eq(PallyPowerBuffBar.shown, false, "still hidden after updates")
    eq(PP_PerUser.hidebar, 1, "saved")
    PallyPower_BuffNext()
    eq(W.casts[table.getn(W.casts)].unit, "raid3", "the buff key works with the bar hidden")
    SlashCmdList["PALLYPOWER"]("bar")
    eq(PallyPowerBuffBar.shown, true, "/pp bar shows it")
    eq(PP_PerUser.hidebar, nil, "saved")
end)

test("stale timers: a blessing that is gone takes the timer with it", function()
    LowSetup()
    PallyPower_Assignments[W.me] = { [0] = 1 }
    ScanAll()
    PallyPower_BuffNext()
    local unit = W.casts[table.getn(W.casts)].unit
    local name = Member(unit).name
    Tick(1.2)
    ScanAll()
    check(PP.expiry["1:0:" .. name] ~= nil, "kept right after the cast, before the buff shows")
    Member(unit).buffs = { ICON.might }
    Tick(6, 1)
    ScanAll()
    check(PP.expiry["1:0:" .. name] ~= nil, "kept while the player has it")
    -- out of sight: nothing can be read, keep it
    Member(unit).buffs = {}
    Member(unit).visible = false
    Tick(1)
    ScanAll()
    check(PP.expiry["1:0:" .. name] ~= nil, "kept while out of sight")
    -- died: the blessing is gone
    Member(unit).visible = true
    Member(unit).dead = true
    ScanAll()
    eq(PP.expiry["1:0:" .. name], nil, "dropped when the player is seen without it")
    Tick(9 * 60, 1)
    eq(table.getn(W.warnings), 0, "no warning for a blessing that is gone")
end)

test("stale timers: the Greater timer goes when nobody of the class has it", function()
    CastSetup()
    PallyPower_CastBlessing(1, 0)
    W.raid[3].buffs = { ICON.gmight }
    Tick(12, 1)
    check(PP.expiry["1:0"] ~= nil, "kept")
    W.raid[3].buffs = {}
    W.raid[3].dead = true
    Tick(11, 1)
    eq(PP.expiry["1:0"], nil, "dropped after the wipe")
end)

test("Symbols of Kings: count only for Greater Blessings, notice when low", function()
    LowSetup()
    PallyPower_Assignments[W.me] = { [0] = 1 }
    ScanAll()
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBarTitleText.text, "Pally Buffs", "no count below level 52")
    PallyPowerFrame:Show()
    PP.gridNext = 0
    PallyPowerGrid_Update()
    eq(PallyPowerFramePlayer1Symbols.text, "", "no count in the grid")
    eq(table.getn(W.errors), 0, "no Symbol notice below level 52")
    -- level 60 with 25
    CastSetup()
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBarTitleText.text, "Pally Buffs (25)", "count shown")
    PallyPowerFrame:Show()
    PP.gridNext = 0
    PallyPowerGrid_Update()
    eq(PallyPowerFramePlayer1Symbols.text, 25, "count in the grid")
    W.errors = {}
    W.bags = { [0] = { [1] = { link = "|cffffffff|Hitem:21177:0:0:0|h[Symbol of Kings]|h|r", count = 9 } } }
    ScanAll()
    check(FindLine(W.errors, "^Only 9 Symbols of Kings left$") ~= nil, "low notice")
    W.bags[0][1].count = 8
    ScanAll()
    eq(table.getn(W.errors), 1, "said once")
    W.bags = {}
    ScanAll()
    check(FindLine(W.errors, "^No Symbols of Kings left") ~= nil, "out notice")
    eq(table.getn(W.errors), 2, "two notices in all")
    -- more bought, then low again: told again
    W.bags = { [0] = { [1] = { link = "|cffffffff|Hitem:21177:0:0:0|h[Symbol of Kings]|h|r", count = 40 } } }
    ScanAll()
    W.bags[0][1].count = 5
    ScanAll()
    eq(table.getn(W.errors), 3, "low again after buying more")
end)

test("a blessing assigned to me that I have not learned", function()
    CastSetup()
    PallyPower_Assignments[W.me] = { [0] = 5 }
    PallyPower_UpdateUI()
    local btn = PallyPowerBuffBarBuff1
    eq(btn.buffID, 5, "Sanctuary on the bar")
    eq(PallyPowerBuffBarBuff1BuffIcon.vertex and PallyPowerBuffBarBuff1BuffIcon.vertex[2], 0.35, "icon tinted")
    W.errors = {}
    local before = table.getn(W.casts)
    PallyPowerBuffButton_OnClick(btn, "LeftButton")
    eq(table.getn(W.casts), before, "nothing cast")
    check(FindLine(W.errors, "^You have not learned Blessing of Sanctuary$") ~= nil, "said why")
    PallyPower_Assignments[W.me] = { [0] = 1 }
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBarBuff1BuffIcon.vertex[2], 1, "tint gone for a known blessing")
end)

test("low level: tooltip shows each player's time", function()
    LowSetup()
    PallyPower_Assignments[W.me] = { [0] = 1 }
    ScanAll()
    PallyPower_BuffNext()
    PallyPower_BuffNext()
    W.party[1].buffs = { ICON.might }
    W.party[2].buffs = { ICON.might }
    Tick(1.2)
    ScanAll()
    PallyPower_UpdateUI()
    GameTooltip.lines = nil
    PallyPowerBuffButton_OnEnter(PallyPowerBuffBarBuff1)
    local have = FindLine(GameTooltip.lines or {}, "^Have: ")
    check(have and string.find(have, "Tankwar %(9:5%d%)") and string.find(have, "Wartwo %(9:5%d%)"), "times: " .. tostring(have))
    eq(FindLine(GameTooltip.lines or {}, "^Greater Blessing"), nil, "no Greater line")
end)

--[[ alone: the bar blesses me ]]--

local function SoloLow()
    ResetWorld()
    W.spells = LowBook()
    W.talents = {}
    Boot()
    Tick(1)
end

test("alone: the bar shows my own blessing and a click blesses me", function()
    SoloLow()
    eq(PP_PerUser.solobar, 1, "on by default")
    eq(PallyPowerBuffBar.shown, true, "bar shown out of a group")
    local btn = PallyPowerBuffBarBuff1
    eq(btn.shown, true, "one button")
    eq(btn.classID, 4, "for my class")
    eq(btn.buffID, 1, "Might first")
    eq(PallyPowerBuffBarBuff1BuffIcon.texture, ICON.might, "normal Might icon")
    eq(PallyPowerBuffBarBuff1Text.text, 1, "I need it")
    eq(PallyPowerBuffBarBuff2.shown, false, "nothing else")
    W.target = "Boar"
    W.cvars.autoSelfCast = "1"
    local t0 = W.time
    PallyPowerBuffButton_OnClick(btn, "LeftButton")
    local cast = W.casts[table.getn(W.casts) - 1]
    local aim = W.casts[table.getn(W.casts)]
    eq(cast.spell, 3, "normal Might rank 2")
    eq(aim.unit, "player", "on me")
    eq(W.target, "Boar", "target kept")
    eq(W.cvars.autoSelfCast, "1", "Auto Self Cast restored")
    Tick(1.2)
    local ends = PP.expiry["1:4:" .. W.me]
    check(ends ~= nil and math.abs(ends - (t0 + 600)) < 0.01, "10-minute timer")
    Member("player").buffs = { ICON.might }
    ScanAll()
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBarBuff1Text.text, 0, "no longer needed")
    check(string.find(PallyPowerBuffBarBuff1Time.text or "", "^9:5") ~= nil, "time " .. tostring(PallyPowerBuffBarBuff1Time.text))
    eq(table.getn(W.sent), 0, "nothing sent while alone")
end)

test("alone: /pp buff and the warning look after my own blessing", function()
    SoloLow()
    PallyPower_BuffNext()
    eq(W.casts[table.getn(W.casts)].unit, "player", "/pp buff blesses me")
    Member("player").buffs = { ICON.might }
    Tick(1.2)
    ScanAll()
    local n = table.getn(W.casts)
    W.errors = {}
    PallyPower_BuffNext()
    eq(table.getn(W.casts), n, "nothing while plenty is left")
    check(FindLine(W.errors, "^No blessing is needed") ~= nil, "said so")
    Tick(600 - 75, 1)
    eq(table.getn(W.warnings), 0, "no warning yet")
    Tick(20, 1)
    eq(table.getn(W.warnings), 1, "one warning")
    check(W.warnings[1] and string.find(W.warnings[1], "^Might on " .. W.me .. " runs out in %d+ sec$") ~= nil, "text: " .. tostring(W.warnings[1]))
    PallyPower_BuffNext()
    eq(W.casts[table.getn(W.casts)].unit, "player", "refreshed when little is left")
end)

test("alone: the mouse wheel picks my blessing, the option hides the bar", function()
    SoloLow()
    local btn = PallyPowerBuffBarBuff1
    eq(btn.wheel, 1, "mouse wheel on")
    GameTooltip.lines = nil
    PallyPowerBuffButton_OnEnter(btn)
    check(FindLine(GameTooltip.lines or {}, "^Mouse wheel: choose your blessing$") ~= nil, "tooltip says how")
    PallyPowerBuffButton_OnMouseWheel(btn, -1)
    eq(btn.buffID, 0, "wheel down: Wisdom")
    eq(PP_PerUser.soloblessing, 0, "saved")
    PallyPowerBuffButton_OnMouseWheel(btn, -1)
    eq(btn.buffID, 1, "and round to Might")
    PallyPowerBuffButton_OnMouseWheel(btn, 1)
    eq(btn.buffID, 0, "wheel up goes back")
    -- a pick I do not know (respec, other character's settings) falls back to the order
    PP_PerUser.soloblessing = 4
    PallyPower_UpdateUI()
    eq(btn.buffID, 1, "unknown pick: first known")
    PP_PerUser.soloblessing = 0
    PP_PerUser.solobar = nil
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBar.shown, false, "hidden with the option off")
    Tick(12, 1)
    eq(PallyPowerBuffBar.shown, false, "stays hidden")
    local n = table.getn(W.casts)
    PallyPower_BuffNext()
    eq(table.getn(W.casts), n, "/pp buff does nothing alone with the option off")
    PP_PerUser.solobar = 1
    PallyPower_UpdateUI()
    eq(PallyPowerBuffBar.shown, true, "back with the option on")
    eq(btn.buffID, 0, "pick kept")
    -- in a group the group's assignments count and the wheel is left to the camera
    W.party = { Unit("Tankwar", "WARRIOR", "Warrior") }
    W.partyLeader = true
    Fire("PARTY_MEMBERS_CHANGED")
    PallyPower_Assignments[W.me] = { [0] = 1 }
    ScanAll()
    PallyPower_UpdateUI()
    eq(btn.classID, 0, "group assignment on the bar")
    eq(btn.wheel, nil, "mouse wheel off in a group")
    eq(PallyPowerBuffBarBuff2.shown, false, "no button for me in a group")
    PallyPowerBuffButton_OnMouseWheel(btn, -1)
    eq(PP_PerUser.soloblessing, 0, "wheel does nothing in a group")
    -- leaving: my own blessing again
    W.party = {}
    Fire("PARTY_MEMBERS_CHANGED")
    Tick(1)
    eq(PallyPowerBuffBar.shown, true, "shown after leaving")
    eq(btn.classID, 4, "my class")
    eq(btn.buffID, 0, "my pick")
end)

test("alone at level 60: left-click Greater on me, right-click normal; nothing before the first blessing", function()
    Paladin()
    Boot()
    Tick(1)
    local btn = PallyPowerBuffBarBuff1
    eq(btn.buffID, 1, "Might")
    eq(PallyPowerBuffBarBuff1BuffIcon.texture, ICON.gmight, "Greater icon")
    PallyPowerBuffButton_OnClick(btn, "LeftButton")
    eq(W.casts[table.getn(W.casts) - 1].spell, 9, "Greater Might rank 2")
    eq(W.casts[table.getn(W.casts)].unit, "player", "on me")
    Tick(1.2)
    check(PP.expiry["1:4"] ~= nil, "30-minute timer")
    PallyPowerBuffButton_OnClick(btn, "RightButton")
    eq(W.casts[table.getn(W.casts) - 1].spell, 3, "right-click: normal Might rank 7")
    eq(W.casts[table.getn(W.casts)].unit, "player", "on me")
    ResetWorld()
    W.spells = { { name = "Holy Light", rank = "Rank 1", tex = "Interface\\Icons\\Spell_Holy_HolyBolt" } }
    Boot()
    Tick(1)
    eq(PallyPowerBuffBar.shown, false, "no blessing learned: no bar")
end)

test("XML: the solo bar option and the mouse wheel", function()
    SoloLow()
    local f = MakeFrame("x")
    f.GetChecked = function(self) return self.checked end
    f.SetChecked = function(self, v) self.checked = v end
    local xml = io.open(DIR .. "/PallyPower.xml"):read("*a")
    local scripts = {}
    for tag, body in string.gfind(xml, "<(On%a+)>(.-)</On%a+>") do
        if string.find(body, "solobar") or string.find(body, "BuffButton_OnMouseWheel") then
            scripts[tag] = loadstring(body)
        end
    end
    check(scripts.OnShow and scripts.OnClick and scripts.OnMouseWheel, "scripts found")
    this = f
    scripts.OnShow()
    eq(f.checked, true, "box ticked by default")
    f.checked = nil
    scripts.OnClick()
    eq(PP_PerUser.solobar, nil, "unticked: off")
    eq(PallyPowerBuffBar.shown, false, "bar hidden at once")
    f.checked = 1
    scripts.OnClick()
    eq(PP_PerUser.solobar, 1, "ticked: on")
    eq(PallyPowerBuffBar.shown, true, "bar back")
    this = PallyPowerBuffBarBuff1
    arg1 = -1
    scripts.OnMouseWheel()
    eq(PallyPowerBuffBarBuff1.buffID, 0, "wheel script picks Wisdom")
end)

-- our messages fed to the original PallyPower (what players who did not update run)
if UPSTREAM then
    test("upstream client accepts our messages", function()
        ResetWorld()
        W.spells = PaladinBook()
        W.talents = OctoTalents()
        StandardRaid()
        W.raid[1].name = "Oldclient"
        W.me = "Oldclient"
        W.raid[2].name = "Lightbringer"
        W.raid[2].rank = 2
        LoadAddon(UPSTREAM)
        Fire("PLAYER_LOGIN")
        Fire("PLAYER_ENTERING_WORLD")
        local msgs = {
            "SELF 2525101010nn@112222222#6575103010nn",
            "SYMCOUNT 25",
            "PPVER 1 1.066-octo1",
            "MASSIGN Oldclient 4",
            "ASSIGN Lightbringer 3 -1",
            "ASSIGN Oldclient 0 1",
            "REQ",
        }
        for i = 1, table.getn(msgs) do
            Fire("CHAT_MSG_ADDON", "PLPWR", msgs[i], "RAID", "Lightbringer")
        end
        local p = AllPallys["Lightbringer"]
        check(p ~= nil, "Lightbringer known to the old client")
        eq(p and tonumber(p[1].rank), 2, "Might rank")
        eq(p and tonumber(p[1].talent), 5, "Might talent")
        eq(p and p[5], nil, "no Sanctuary")
        eq(p and tonumber(p.symbols), 25, "symbols")
        eq(PallyPower_Assignments["Lightbringer"][0], 1, "Lightbringer warriors")
        eq(PallyPower_Assignments["Lightbringer"][3], -1, "Lightbringer druids cleared by ASSIGN -1")
        eq(PallyPower_Assignments["Lightbringer"][4], 2, "Lightbringer paladins")
        eq(PallyPower_Assignments["Oldclient"][0], 1, "old client takes ASSIGN from the leader")
        eq(PallyPower_Assignments["Oldclient"][5], 4, "old client takes MASSIGN from the leader")
        Fire("CHAT_MSG_ADDON", "PLPWR", "CLEAR", "RAID", "Lightbringer")
        eq(PallyPower_Assignments["Oldclient"][5], -1, "old client takes CLEAR from the leader")
    end)
end

print(string.format("%d checks passed, %d failed", passed, failures))
if failures > 0 then
    os.exit(1)
end
