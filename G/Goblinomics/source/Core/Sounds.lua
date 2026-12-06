-- Cosmetic notifications use the client's own sounds; no audio assets bundled.
local G=Goblinomics
local N={full={},gap=2.4}
G.Sounds=N
local paths={AuctionWindowOpen="Sound\\interface\\AuctionWindowOpen.wav",LOOTWINDOWCOINSOUND="Sound\\interface\\LootCoinSmall.wav"}
function N:Play(name)
 local fn=G.globals.PlaySound
 if type(fn)=="function" then local ok,result=pcall(fn,name); if ok and result~=false then return true end end
 fn=G.globals.PlaySoundFile
 if type(fn)=="function" and paths[name] then return pcall(fn,paths[name]) end
 return false
end
function N:ExpectFull(record)
 if type(record)~="table" or record.mode~="full" or record.state~="Complete" then return end
 local count=0; for _ in pairs(self.full) do count=count+1 end
 if count<20 then self.full[record.id]=record end
end
function N:MarketReady(scope)
 local db=G.Storage.db; if not db then return end
 for id,record in pairs(self.full) do
  if db.scanSessions[id]~=record or record.mode~="full" or record.state~="Complete" then self.full[id]=nil
  elseif record.market==scope and record.archived==true then
   self.full[id]=nil
   if self:Play("AuctionWindowOpen") then G.Work:After(self.gap,function() N:Play("AuctionWindowOpen") end) end
  end
 end
end
function N:Purchase(record)
 if type(record)~="table" or record.operation~="buy" or record.purchaseSound or record.clientAccepted~=true or record.clientError or record.callError or record.callInProgress or self.checkingPurchase then return end
 if not G.Auction:Integer(record.moneyBefore) or not G.Auction:Integer(record.amount) or record.amount<1 then return end
 self.checkingPurchase=true
 local money=G.Compat:Money()
 self.checkingPurchase=false
 if not G.Auction:Integer(money) or record.moneyBefore-money~=record.amount then return end
 record.purchaseSound=true
 -- Acceptance + cash outflow is a notification, never a delivery/ledger fact.
 self:Play("LOOTWINDOWCOINSOUND")
end
