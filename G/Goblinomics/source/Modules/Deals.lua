-- Explicit scenarios use observed prices. No inferred demand, fees or DE database.
local G=Goblinomics
local D={}
G.Deals=D
function D:Settings(create)
 local db=G.Storage.db; if not db or G.Storage.readOnly then return nil,"Deal storage unavailable" end
 local value=db.pricePreferences.deals
 if not value and create then value={version=1,disenchant={}}; db.pricePreferences.deals=value end
 if value~=nil and (type(value)~="table" or value.version~=1 or type(value.disenchant)~="table") then return nil,"Unsupported deal settings preserved" end
 return value
end
function D:SetFees(percent,rounding,unrecovered,approved)
 if approved~=true or type(percent)~="string" or not string.find(percent,"^%d+%.?%d?%d?$") then return nil,"Enter a percentage with up to two decimals" end
 local number=tonumber(percent); local bp=number and math.floor(number*100+0.5)
 if not G.Auction:Integer(bp,10000) or (rounding~="floor" and rounding~="ceil") or not G.Auction:Integer(unrecovered) then return nil,"Invalid fee assumptions" end
 local settings,why=self:Settings(true); if not settings then return nil,why end
 settings.fee={cutBps=bp,rounding=rounding,unrecovered=unrecovered,estimate=true,source="Explicit owner assumptions; not a verified Octo fee schedule"}; return true
end
function D:SetDisenchant(key,net,approved)
 if approved~=true or G.Compat:TooltipItemString(key)~=key or not G.Auction:Integer(net) then return nil,"Confirm expected net material value per item" end
 local settings,why=self:Settings(true); if not settings then return nil,why end
 local count=0; for _ in pairs(settings.disenchant) do count=count+1 end
 if not settings.disenchant[key] and count>=1000 then return nil,"Disenchant estimate capacity reached" end
 settings.disenchant[key]={net=net,at=G.Compat:Epoch(),source="Owner estimate of net material proceeds; speculative, not a measured distribution"}; return true
end
function D:Enrich(row,context)
 local settings=self:Settings(false)
 if settings then
  context.fee=settings.fee
  local de=settings.disenchant[row.itemKey]
  if type(de)=="table" and G.Auction:Integer(de.net) and G.Auction:Integer(row.quantity) and G.Auction:Integer(de.net*row.quantity) then context.deNet=de.net*row.quantity; context.deSource=de.source end
 end
 return context
end

function D:PricingFees()
 local settings=self:Settings(false); local fee=settings and settings.fee
 if type(fee)~="table" then return nil end
 return {cutBP=fee.cutBps,cutRounding=fee.rounding,unrecoveredFees=fee.unrecovered,estimate=fee.estimate,source=fee.source}
end
