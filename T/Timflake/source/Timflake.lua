-- Timflake: hands in the repeatable quest "Winterveil Magic" at Tiny Timflake over and over until a world buff shows up,
-- the snowballs run out, combat starts or he stops answering. One right click on him starts it; talking to him again after
-- each reward needs ClassicAPI's InteractUnit (without it every click hands in one snowball). A right click after a stop
-- goes on. At a merchant that sells Snowballs it offers to fill up to 1000 (see below). No slash commands, no saved state.

local QUEST = "Winterveil Magic"
local NPC = "Tiny Timflake"
local SNOWBALL = "item:17202:"
local MIN_BUFF_S = 30 * 60          -- a new buff with at least this much time left counts as the world buff
local REPLY_S = 2.5                 -- no server answer this long after a request: out of reach, the run stops
local TALK_S = 1.0                  -- InteractUnit gets his window in ~0.1 s; none this long: no answer
local HOLD_S = 2.0                  -- after a stop his windows still on their way are left alone this long

local WORLDBUFFS = {
  "Rallying Cry of the Dragonslayer", "Spirit of Zandalar", "Warchief's Blessing", "Songflower Serenade",
  "Fengus' Ferocity", "Mol'dar's Moxie", "Slip'kik's Savvy", "Sayge's Dark Fortune", "Traces of Silithyst",
}

-- run: a loop is going; n: rewards in this run; step / reply: request in flight and its deadline (GetTime);
-- before: buffs before the last reward; works: InteractUnit got his window once; fast: reward, CloseQuest and InteractUnit
-- go out together (live 09.12.: 5.4 hand-ins/s; an early CompleteQuest is dropped by the server)
local S = { before = {}, run = false, step = nil, reply = nil, count = 0, n = 0, works = false, fast = true }
Timflake = S                        -- for the offline test and /dump

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff9cd6ffTimflake|r: " .. msg)
end

local tip = CreateFrame("GameTooltip", "TimflakeTip", nil, "GameTooltipTemplate")
tip:SetOwner(WorldFrame, "ANCHOR_NONE")

local function buffName(idx)
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  tip:ClearLines()
  tip:SetPlayerBuff(idx)
  local fs = getglobal("TimflakeTipTextLeft1")
  return fs and fs:GetText() or nil
end

-- name -> seconds left of the current player buffs
local function snapshot(into)
  for k in pairs(into) do into[k] = nil end
  for i = 0, 31 do
    local idx = GetPlayerBuff(i, "HELPFUL")
    if idx < 0 then break end
    local n = buffName(idx)
    if n then into[n] = GetPlayerBuffTimeLeft(idx) or 0 end
  end
  return into
end

local function isWorldBuff(name, left)
  for i = 1, table.getn(WORLDBUFFS) do
    if string.find(name, WORLDBUFFS[i], 1, true) then return true end
  end
  return left >= MIN_BUFF_S
end

function S.newWorldBuff(before, current)
  for n, left in pairs(current) do
    if not before[n] and isWorldBuff(n, left) then return n, left end
  end
  return nil
end

function S.snowballs()
  local n = 0
  for bag = 0, 4 do
    for slot = 1, GetContainerNumSlots(bag) do
      local link = GetContainerItemLink(bag, slot)
      if link and string.find(link, SNOWBALL, 1, true) then
        local _, c = GetContainerItemInfo(bag, slot)
        n = n + (c or 1)
      end
    end
  end
  return n
end

local f = CreateFrame("Frame", "TimflakeFrame")
f:Hide()                              -- shown only while a request waits for its answer

local function stop(why)
  if S.run then
    local dt = GetTime() - S.t0
    local rate = dt > 0 and string.format("%.1f", S.n / dt) or "-"
    say(string.format("%s (%d handed in, %d:%02d, %s/s)", why, S.n, math.floor(dt / 60), math.mod(math.floor(dt), 60), rate))
  end
  S.run, S.step, S.reply, S.retried, S.suspect = false, nil, nil, nil, nil
  S.hold = GetTime() + HOLD_S
  f:Hide()
end

local function start()
  if not S.run then S.run, S.n, S.t0 = true, 0, GetTime() end
end

-- step: what was just sent and what answer we wait for
--   "accept"   AcceptQuest            -> a quest window of his
--   "complete" CompleteQuest          -> QUEST_COMPLETE (reward window)
--   "reward"   GetQuestReward         -> QUEST_FINISHED (the window closes)
--   "talk"     InteractUnit           -> a quest window of his
--   "fast"     reward + CloseQuest + InteractUnit -> a quest window of his
local function await(step, s)
  S.step, S.reply = step, GetTime() + s
  f:Show()
end

local function nextSnowball()
  if S.snowballs() < 1 then stop("no Snowballs left") return end
  if not InteractUnit then S.step, S.reply = nil, nil return end   -- no ClassicAPI: the next click goes on
  InteractUnit(NPC, true)
  await("talk", TALK_S)
end

local function heard()                -- a quest window of his opened: the last request got its answer
  if S.step == "talk" then
    S.works = true
    if S.suspect then                 -- plain InteractUnit works, the one sent with the reward did not
      S.suspect, S.fast = nil, false
      say("slow mode (no window right after the hand-in)")
    end
  end
  S.step, S.reply, S.retried = nil, nil, nil
end

local now = {}
local function checkBuff()
  local name, left = S.newWorldBuff(S.before, snapshot(now))
  if not name then return false end
  stop("|cff7fd38aWorldbuff: " .. name .. "|r (" .. math.floor(left / 60) .. " min). Stopped; right-click " .. NPC ..
       " to go on")
  return true
end

local function reward()
  if S.n > 0 and checkBuff() then return end   -- the buff came in since the last reward: keep this snowball
  snapshot(S.before)
  GetQuestReward(GetNumQuestChoices())
  S.count, S.n = S.count + 1, S.n + 1
  if S.works and S.fast and InteractUnit then
    CloseQuest()                      -- live: without it the InteractUnit right after the reward got no window
    InteractUnit(NPC, true)
    await("fast", TALK_S)
    return
  end
  await("reward", REPLY_S)
end

local function onProgress()
  if GetTitleText() ~= QUEST then return end
  if not IsQuestCompletable() then stop("no Snowballs left") return end
  start()
  CompleteQuest()
  await("complete", REPLY_S)
end

local function onComplete()
  if GetTitleText() ~= QUEST or GetNumQuestChoices() > 1 then return end
  start()
  reward()
end

-- live 09.12. 17:04: his progress window opened but its event never came, and InteractUnit is refused while it is open:
-- on a timeout go on from the window that is on screen
local function recover()
  if not (QuestFrame and QuestFrame:IsVisible()) or UnitName("npc") ~= NPC then return false end
  if QuestFrameProgressPanel and QuestFrameProgressPanel:IsVisible() then heard() onProgress() return true end
  if QuestFrameRewardPanel and QuestFrameRewardPanel:IsVisible() then heard() onComplete() return true end
  return false
end

f:SetScript("OnUpdate", function()
  if not S.reply then f:Hide() return end
  if GetTime() < S.reply then return end
  if recover() then return end
  local step = S.step
  S.step, S.reply = nil, nil
  if step == "fast" then              -- no window: try plain InteractUnit; if that answers, stay slow from now on
    S.suspect = true
    nextSnowball()
  elseif step == "talk" and not S.retried then
    nextSnowball()
    S.retried = true
  elseif step == "talk" then
    stop(NPC .. " does not answer any more (too far away?)")
  else
    stop("no answer from the server (too far away?)")
  end
end)

local function pickGossip()
  local act = { GetGossipActiveQuests() }          -- name, level, name, level, ...
  for i = 1, table.getn(act), 2 do
    if act[i] == QUEST then SelectGossipActiveQuest((i + 1) / 2) return true end
  end
  local av = { GetGossipAvailableQuests() }
  for i = 1, table.getn(av), 2 do
    if av[i] == QUEST then SelectGossipAvailableQuest((i + 1) / 2) return true end
  end
  return false
end

local function pickGreeting()
  for i = 1, GetNumActiveQuests() do
    if GetActiveTitle(i) == QUEST then SelectActiveQuest(i) return true end
  end
  for i = 1, GetNumAvailableQuests() do
    if GetAvailableTitle(i) == QUEST then SelectAvailableQuest(i) return true end
  end
  return false
end

f:RegisterEvent("GOSSIP_SHOW")
f:RegisterEvent("QUEST_GREETING")
f:RegisterEvent("QUEST_DETAIL")
f:RegisterEvent("QUEST_PROGRESS")
f:RegisterEvent("QUEST_COMPLETE")
f:RegisterEvent("QUEST_FINISHED")
f:RegisterEvent("PLAYER_AURAS_CHANGED")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:SetScript("OnEvent", function()
  if event == "QUEST_FINISHED" then
    if S.run and S.step == "reward" then nextSnowball() end
    return
  end
  if event == "PLAYER_AURAS_CHANGED" then
    if S.run and S.n > 0 then checkBuff() end
    return
  end
  if event == "PLAYER_REGEN_DISABLED" then stop("combat") return end
  local who = UnitName("npc")
  if who ~= NPC and not (S.run and who == nil) then  -- windows opened by our own requests may come without a gossip target
    if S.run then stop("another NPC") end
    return
  end
  if not S.run and S.hold and GetTime() < S.hold then return end   -- answers to requests sent before the stop
  if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
    heard()
    local ok
    if event == "GOSSIP_SHOW" then ok = pickGossip() else ok = pickGreeting() end
    if ok then start() elseif S.run then stop("quest not offered") end
  elseif event == "QUEST_DETAIL" then
    heard()
    if GetTitleText() ~= QUEST then return end
    start()
    AcceptQuest()
    await("accept", REPLY_S)
  elseif event == "QUEST_PROGRESS" then
    heard()
    onProgress()
  elseif event == "QUEST_COMPLETE" then
    heard()
    onComplete()
  end
end)

-- Snowball refill at the vendor (Quark, Winter Veil Vale: 5 Snowballs for 1s per buy, stacks of 20). When a merchant that
-- sells Snowballs opens, a native confirm popup shows how many it buys to reach SHOP_TARGET (or as many as fit in the normal
-- bags / as the money allows) and what that costs; after "Buy" it buys and checks the bag count after every buy. The server
-- takes BuyMerchantItem's quantity as bundles (Player::BuyItemFromVendor: BuyCount * count); the first buy is a single bundle
-- so the real yield per unit is measured before any bigger buy, and nothing past the shown amount is ever bought.
local SHOP_TARGET = 1000
local SHOP_STACK = 20
local SHOP_PER_CALL = 10            -- bundles per BuyMerchantItem once the yield is known (50 Snowballs)
local SHOP_WAIT_S = 1.5             -- no new Snowball this long after a buy: the buy failed
local SHOP_SETTLE_S = 0.3           -- count unchanged this long after it moved: that buy is complete
local shop = { on = false }
S.shop = shop

function S.shopRow()
  for i = 1, (GetMerchantNumItems() or 0) do
    local link = GetMerchantItemLink(i)
    if link and string.find(link, SNOWBALL, 1, true) then return i end
  end
  return nil
end

local SPECIAL_BAG = { ["Quiver"] = true, ["Ammo Pouch"] = true, ["Soul Bag"] = true, ["Herb Bag"] = true,
  ["Enchanting Bag"] = true, ["Engineering Bag"] = true, ["Mining Bag"] = true, ["Gem Bag"] = true, ["Leatherworking Bag"] = true }
local function normalBag(bag)
  if bag == 0 then return true end
  local link = GetInventoryItemLink("player", ContainerIDToInventoryID(bag))
  if not link then return false end
  local _, _, id = string.find(link, "item:(%d+)")
  -- type/subtype sit at 5/6 (some 1.12 builds 6/7): look at all three, special bags take no Snowballs
  local _, _, _, _, a, b, c = GetItemInfo(tonumber(id or 0) or 0)
  return not (SPECIAL_BAG[a or ""] or SPECIAL_BAG[b or ""] or SPECIAL_BAG[c or ""])
end

function S.shopRoom()                   -- Snowballs that still fit into the normal bags
  local room = 0
  for bag = 0, 4 do
    if normalBag(bag) then
      for slot = 1, GetContainerNumSlots(bag) do
        local link = GetContainerItemLink(bag, slot)
        if not link then room = room + SHOP_STACK
        elseif string.find(link, SNOWBALL, 1, true) then
          local _, c = GetContainerItemInfo(bag, slot)
          room = room + SHOP_STACK - (c or 1)
        end
      end
    end
  end
  return room
end

-- returns the number of bundles to buy, or nil and why not
function S.shopPlan()
  local row = S.shopRow()
  if not row then return nil end
  local _, _, price, qty = GetMerchantItemInfo(row)
  qty = (qty and qty > 0) and qty or 1
  price = price or 0
  local have = S.snowballs()
  if have >= SHOP_TARGET then return nil, "full" end
  local n = math.ceil((SHOP_TARGET - have) / qty)
  local fit = math.floor(S.shopRoom() / qty)
  if fit < n then n = fit end
  if n < 1 then return nil, "no bag space" end
  if price > 0 and math.floor(GetMoney() / price) < n then n = math.floor(GetMoney() / price) end
  if n < 1 then return nil, "not enough money" end
  shop.row, shop.bundle, shop.price, shop.n = row, qty, price, n
  shop.goal = have + n * qty
  shop.start = have
  return n
end

local sf = CreateFrame("Frame", "TimflakeShopFrame")
sf:Hide()

local function shopStop(msg)
  if shop.on then
    local got = S.snowballs() - shop.start
    say(msg .. ": bought " .. got .. " Snowballs, now " .. S.snowballs() .. ".")
  end
  shop.on, shop.wait, shop.moved = false, nil, nil
  sf:Hide()
end
S.shopStop = shopStop

local function shopBuy()
  local have = S.snowballs()
  local left = shop.goal - have
  local q = 1
  if shop.unit then
    q = math.floor(left / shop.unit)
    if q > shop.cap then q = shop.cap end
  elseif left < shop.bundle then
    q = 0
  end
  if q < 1 then shopStop("Done") return end
  local link = GetMerchantItemLink(shop.row)
  if not link or not string.find(link, SNOWBALL, 1, true) then shopStop("Vendor list changed, stopped") return end
  shop.have, shop.q, shop.wait, shop.moved, shop.seen = have, q, GetTime() + SHOP_WAIT_S, nil, have
  BuyMerchantItem(shop.row, q)
  sf:Show()
end

function S.shopStart()
  if not shop.n or shop.on then return end
  shop.on, shop.unit, shop.cap = true, nil, SHOP_PER_CALL
  shopBuy()
end

local shopNext = 0
sf:SetScript("OnUpdate", function()
  if not shop.on then sf:Hide() return end
  local t = GetTime()
  if t < shopNext then return end
  shopNext = t + 0.05
  local have = S.snowballs()
  if have ~= shop.seen then shop.seen, shop.moved = have, t end
  local got = have - shop.have
  local done = shop.unit and got >= shop.q * shop.unit
  if not done and shop.moved and got > 0 and t - shop.moved >= SHOP_SETTLE_S then done = true end
  if done then
    if not shop.unit then shop.unit = got
    elseif got < shop.q * shop.unit then shop.cap = 1 end     -- the client cut the quantity: one unit per buy from now on
    shopBuy()
    return
  end
  if t >= shop.wait then shopStop("Vendor does not answer, stopped") end   -- no retry: a late answer must not buy twice
end)

StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs["TIMFLAKE_SNOWBALLS"] = {
  text = "Fill up Snowballs: buy %d, then %d in your bags.",
  button1 = "Buy",
  button2 = "Cancel",
  OnShow = function() MoneyFrame_Update(this:GetName() .. "MoneyFrame", shop.n * shop.price) end,
  OnAccept = function() S.shopStart() end,
  hasMoneyFrame = 1,
  timeout = 0,
  hideOnEscape = 1,
}

function S.shopOffer()
  if shop.on then return end
  local n, why = S.shopPlan()
  if n then StaticPopup_Show("TIMFLAKE_SNOWBALLS", n * shop.bundle, shop.goal)
  elseif why and why ~= "full" then say("Cannot fill up Snowballs: " .. why .. ".") end
end

sf:RegisterEvent("MERCHANT_SHOW")
sf:RegisterEvent("MERCHANT_CLOSED")
sf:RegisterEvent("UI_ERROR_MESSAGE")
sf:SetScript("OnEvent", function()
  if event == "MERCHANT_SHOW" then S.shopOffer()
  elseif event == "MERCHANT_CLOSED" then
    StaticPopup_Hide("TIMFLAKE_SNOWBALLS")
    if shop.on then shopStop("Vendor closed") end
  elseif event == "UI_ERROR_MESSAGE" and shop.on then
    shopStop("Stopped (" .. tostring(arg1) .. ")")
  end
end)
