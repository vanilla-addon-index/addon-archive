-- Static, item-ID-based NPC sell values. No merchant/event scanning or history.
local G=Goblinomics
local V={negative={},negativeCount=0,positive={}}
G.Vendor=V

function V:Known(itemID)
    if not G.Auction:Integer(itemID) or itemID<1 then return nil,"Invalid item ID" end
    local entry=G.Storage.db and G.Storage.db.vendorPrices[itemID]
    if entry==nil then
        local seed=G.VendorSeed
        if type(seed)=="table" and seed.version==1 and type(seed.prices)=="table" then
            local value=seed.prices[itemID]
            if value~=nil and G.Auction:Integer(value) then return value,seed.source end
        end
        return nil,"Unknown static NPC value"
    end
    if type(entry)~="table" or entry.version~=1 or not G.Auction:Integer(entry.copper) then return nil,"Unsupported static entry preserved" end
    return entry.copper,entry.source
end

function V:Set(itemID,copper)
    if G.Storage.readOnly or not G.Storage.db then return nil,"Storage is read-only" end
    if not G.Auction:Integer(itemID) or itemID<1 or not G.Auction:Integer(copper) then return nil,"Enter an item ID and unit copper value; zero is allowed" end
    local old=G.Storage.db.vendorPrices[itemID]
    if old~=nil and (type(old)~="table" or old.version~=1) then return nil,"Unknown static entry preserved" end
    G.Storage.db.vendorPrices[itemID]={version=1,copper=copper,source="owner supplied static value"}
    self.negative[itemID]=nil; self.positive[itemID]=nil
    return true
end

-- An enhanced getter cannot be enabled merely by finding a symbol. No guessed
-- C_Item tuple is called. A verified adapter can be registered after live review.
function V:RegisterProvider(getter,evidence)
    if type(getter)~="function" or type(evidence)~="table" or evidence.verified~=true
        or evidence.unit~="copper/item" or evidence.zeroMeansUnsellable~=true
        or type(evidence.source)~="string" then return nil,"Vendor getter semantics are unverified" end
    self.provider=getter; self.evidence=evidence; self.negative={}; self.positive={}; self.negativeCount=0
    return true
end

function V:Lookup(itemID)
    local known,source=self:Known(itemID)
    if known~=nil then return known,source end
    if not G.Auction:Integer(itemID) or itemID<1 then return nil,source end
    if G.Storage.db and G.Storage.db.vendorPrices[itemID]~=nil then return nil,source end
    if not self.provider then return nil,"Unknown; ClassicAPI vendor semantics are not verified" end
    if self.positive[itemID]~=nil then return self.positive[itemID],self.evidence.source end
    if self.negative[itemID] or self.negativeCount>=1000 then return nil,"Missing vendor value cached for this session" end
    local ok,value=pcall(self.provider,itemID)
    if ok and G.Auction:Integer(value) then
        if G.Storage.db and not G.Storage.readOnly then G.Storage.db.vendorPrices[itemID]={version=1,copper=value,source=self.evidence.source} end
        self.positive[itemID]=value; self.negativeCount=self.negativeCount+1
        return value,self.evidence.source
    end
    self.negative[itemID]=true; self.negativeCount=self.negativeCount+1
    return nil,"Verified getter returned no supported value"
end

function V:Stack(itemID,quantity)
    if not G.Auction:Integer(quantity,100000) or quantity<1 then return nil,"Invalid quantity" end
    local unit,reason=self:Lookup(itemID)
    if unit==nil then return nil,reason end
    local total=unit*quantity
    if G.Auction:Integer(total) then return total,reason end
    return nil,"Vendor stack total exceeds supported range"
end

-- Explicit owner observations replace one current value; never build a price history.
function V:SetManual(itemID,copper,approved)
    if approved~=true or not G.Auction:Integer(itemID) or itemID<1 or not G.Auction:Integer(copper) then return nil,"Confirm a non-negative NPC sell value per item" end
    if G.Storage.readOnly or not G.Storage.db then return nil,"Vendor storage is read-only" end
    local old=G.Storage.db.vendorPrices[itemID]
    if old~=nil and self:Known(itemID)==nil then return nil,"Unsupported vendor entry preserved" end
    local count=0; for _ in pairs(G.Storage.db.vendorPrices) do count=count+1 end
    if not old and count>=10000 then return nil,"Static vendor capacity reached" end
    G.Storage.db.vendorPrices[itemID]={version=1,copper=copper,source="Explicit owner NPC observation; not independently verified"}
    G.Finance:Notify("Static NPC value saved for this item ID; no price history or scan created"); return true
end

-- Independently implemented adapter for the documented ClassicAPI ByID getter.
-- Upstream source contract is not proof of the installed binary's semantics:
-- enable only after explicit positive + genuine-zero sample agreement.
function V:ClassicCandidate()
 local api=G.globals.C_Item
 if type(api)=="table" and type(api.GetItemSellPriceByID)=="function" then return api.GetItemSellPriceByID end
 return nil,"C_Item.GetItemSellPriceByID is unavailable; manual static values still work"
end
function V:ClassicProfile()
 local version,build=G.Compat:SafeCall("GetBuildInfo"); return tostring(version).."|"..tostring(build)
end
function V:VerifyClassic(positiveID,zeroID,approved)
 if approved~=true or not G.Finance:Writable() then return nil,"Confirm two independently observed NPC samples first" end
 local positive=self:Known(positiveID); local zero=self:Known(zeroID)
 if positiveID==zeroID or not positive or positive<=0 or zero~=0 then return nil,"Save a positive NPC value and a genuine zero-value item first, then enter their two different item IDs" end
 local getter,why=self:ClassicCandidate(); if not getter then return nil,why end
 self.provider=nil; self.evidence=nil
 local ok,a=pcall(getter,positiveID); local yes,b=pcall(getter,zeroID)
 if not ok or not yes or a~=positive or b~=0 then return nil,"ClassicAPI samples are missing or differ. Adapter remains disabled; no value was substituted." end
 local settings=G.Storage.db.pricePreferences.classicVendor
 if settings~=nil and (type(settings)~="table" or settings.version~=1) then return nil,"Unsupported vendor adapter settings preserved" end
 local source="ClassicAPI C_Item.GetItemSellPriceByID; positive/zero NPC samples owner-verified for client "..self:ClassicProfile()
 local ready,reason=self:RegisterProvider(getter,{verified=true,unit="copper/item",zeroMeansUnsellable=true,source=source})
 if not ready then return nil,reason end
 G.Storage.db.pricePreferences.classicVendor={version=1,enabled=true,profile=self:ClassicProfile(),positiveID=positiveID,zeroID=zeroID}
 self.status="ClassicAPI static missing-value fallback verified against owner NPC samples"; G.Finance:Notify(self.status); return true
end
function V:DisableClassic(approved)
 if approved~=true or not G.Finance:Writable() then return nil,"Explicit approval required" end
 local old=G.Storage.db.pricePreferences.classicVendor
 if old and (type(old)~="table" or old.version~=1) then return nil,"Unsupported vendor adapter settings preserved" end
 G.Storage.db.pricePreferences.classicVendor={version=1,enabled=false}; self.provider=nil; self.evidence=nil
 self.status="ClassicAPI fallback disabled; existing static values retained"; return true
end
function V:Initialize()
 if self.initialized then return end; self.initialized=true
 local old=G.Storage.db and G.Storage.db.pricePreferences.classicVendor
 if type(old)=="table" and old.version==1 and old.enabled==true and old.profile==self:ClassicProfile() then
  local ok,why=self:VerifyClassic(old.positiveID,old.zeroID,true); if not ok then self.status=why end
 end
 G.Events:Subscribe("GET_ITEM_INFO_RECEIVED",function(event,id,success)
  if V.provider and V.negative[id] and (success==true or success==1) then V.negative[id]=nil; V.negativeCount=math.max(0,V.negativeCount-1) end
 end,true)
end
