-- Pure price calculations. Inputs are observations, never confirmed sales.
local G=Goblinomics
local P={version="m3-competitive-2",strategies={"Smart Pricing","Quick Sell","Undercut","Last Price","Market Value","Profit Margin","Fixed Price","Premium"}}
G.Pricing=P
P.defaults={strategy="Smart Pricing",lastSource="manual",undercut=1,discountBP=500,premiumBP=1000,marginBP=2000,halfLife=7,staleSeconds=86400}

function P:Value(point)
    if type(point)~="table" or not G.Auction:Integer(point.total) or not G.Auction:Integer(point.quantity,100000) or point.quantity<1 then return nil end
    local value=point.total/point.quantity
    if point.otherTotal~=nil then
        if not G.Auction:Integer(point.otherTotal) or not G.Auction:Integer(point.otherQuantity,100000) or point.otherQuantity<1 then return nil end
        value=value/2+point.otherTotal/point.otherQuantity/2
    end
    return value
end

function P:Point(row)
    return {total=row.buyout,quantity=row.quantity}
end

function P:Median(rows,first,last)
    first=first or 1; last=last or table.getn(rows)
    if last<first then return nil end
    local left=math.floor((first+last)/2)
    local result=self:Point(rows[left])
    if math.mod(last-first+1,2)==0 then result.otherTotal=rows[left+1].buyout; result.otherQuantity=rows[left+1].quantity end
    return result
end

-- Rows must already be sorted by unit buyout. No input is changed/deleted.
function P:Summary(rows)
    local n=table.getn(rows)
    if n==0 then return {count=0,excluded=0} end
    local result={count=n,low=self:Point(rows[1]),high=self:Point(rows[n]),median=self:Median(rows),excluded=0}
    local lo,hi=1,n
    if n>=5 then
        local q1=rows[math.floor((n-1)*0.25)+1].buyout/rows[math.floor((n-1)*0.25)+1].quantity
        local q3=rows[math.floor((n-1)*0.75)+1].buyout/rows[math.floor((n-1)*0.75)+1].quantity
        local spread=q3-q1
        if spread>0 then
            local left,right=1,n+1
            while left<right do local middle=math.floor((left+right)/2); if middle<=n and rows[middle].buyout/rows[middle].quantity<q1-1.5*spread then left=middle+1 else right=middle end end
            lo=left; left=1; right=n+1
            while left<right do local middle=math.floor((left+right)/2); if middle<=n and rows[middle].buyout/rows[middle].quantity<=q3+1.5*spread then left=middle+1 else right=middle end end
            hi=left-1
        else result.zeroIQR=true end
    end
    result.robust=self:Median(rows,lo,hi)
    result.excluded=n-math.max(0,hi-lo+1)
    result.isolatedLow=self:Value(result.low)<self:Value(result.median)/2
    result.wideRange=self:Value(result.high)>self:Value(result.low)*4
    if n>=5 then
        for _,fraction in ipairs({0.25,0.5,0.75}) do
            local index=math.floor(n*fraction)
            if index>=2 and n-index>=2 and rows[index+1].buyout/rows[index+1].quantity>4*rows[index].buyout/rows[index].quantity then result.splitBands=true end
        end
    end
    return result
end

function P:Historical(days,now,halfLife)
    if not G:IsFinite(now) then return nil,0 end
    local samples,total={},0
    for _,day in pairs(days or {}) do
        if type(day)=="table" and G:IsFinite(day.at) and day.at<=now and now-day.at<=31*86400 then
            local value=self:Value(day.robust)
            if value and value>0 then
                local weight=math.pow(0.5,(now-day.at)/(86400*(halfLife or 7)))
                table.insert(samples,{point=day.robust,value=value,weight=weight})
                total=total+weight
            end
        end
    end
    table.sort(samples,function(a,b) return a.value<b.value end)
    local running=0
    for _,sample in ipairs(samples) do
        running=running+sample.weight
        if running>=total/2 then return sample.point,table.getn(samples) end
    end
    return nil,0
end

function P:Total(point,quantity)
    local unit=self:Value(point)
    if not unit or not G.Auction:Integer(quantity,1000000) or quantity<1 then return nil end
    -- Splitting quotient/remainder avoids multiplying a large copper total first.
    local function scale(total,count)
        local whole=math.floor(total/count)
        local numerator=math.mod(total,count)*quantity
        return whole*quantity+math.floor(numerator/count),math.mod(numerator,count),count
    end
    local whole,remainder,denominator=scale(point.total,point.quantity)
    if not G.Auction:Integer(whole) then return nil end
    local value
    if point.otherTotal~=nil then
        local other,otherRemainder,otherDenominator=scale(point.otherTotal,point.otherQuantity)
        if not G.Auction:Integer(other) then return nil end
        value=math.floor(whole/2)+math.floor(other/2)
        local odd=math.mod(whole,2)+math.mod(other,2)
        local fractionNumerator=remainder*otherDenominator+otherRemainder*denominator
        if odd==2 then value=value+1; if fractionNumerator>0 then value=value+1 end
        elseif odd==1 then value=value+1; if fractionNumerator>denominator*otherDenominator then value=value+1 end
        elseif fractionNumerator>0 then value=value+1 end
    else value=whole; if remainder>0 then value=value+1 end end
    if G.Auction:Integer(value) then return value end
    return nil
end

function P:Options(override)
    if override~=nil and type(override)~="table" then return nil,"Unsupported pricing preferences preserved" end
    local options=G.Schema:CopyShallow(self.defaults)
    for key,value in pairs(override or {}) do options[key]=value end
    local valid=false
    for _,strategy in ipairs(self.strategies) do if options.strategy==strategy then valid=true end end
    if not valid then return nil,"Unsupported strategy" end
    if options.lastSource~="manual" and options.lastSource~="listed" then return nil,"Last Price source must be manual or listed" end
    for _,key in ipairs({"undercut","discountBP","premiumBP","marginBP","halfLife","staleSeconds"}) do
        if not G.Auction:Integer(options[key]) then return nil,"Invalid pricing option: "..key end
    end
    if options.discountBP>9999 or options.premiumBP>100000 or options.marginBP>9999 or options.halfLife<1 or options.halfLife>31 or options.staleSeconds<60 then return nil,"Pricing option out of range" end
    return options
end

function P:Cut(total,fee)
    if type(fee)~="table" or not (fee.verified==true or fee.estimate==true) or not G.Auction:Integer(fee.cutBP,9999)
        or (fee.cutRounding~="floor" and fee.cutRounding~="ceil") or not G.Auction:Integer(fee.unrecoveredFees) then return nil end
    local fraction=math.mod(total,10000)*fee.cutBP
    local cut=math.floor(total/10000)*fee.cutBP+math.floor(fraction/10000)
    if fee.cutRounding=="ceil" and math.mod(fraction,10000)>0 then cut=cut+1 end
    return cut
end

function P:Profit(total,cost,fee)
    if not G.Auction:Integer(total) or not G.Auction:Integer(cost) then return nil,"Unknown total/cost" end
    local cut=self:Cut(total,fee)
    if cut==nil then return nil,"Fee rate/rounding/unrecovered fees are unverified" end
    return total-cut-fee.unrecoveredFees-cost
end

function P:Recommend(context)
    local options,reason=self:Options(context.options)
    local result={algorithm=self.version,warnings={},confidence="low",strategy=options and options.strategy or "unknown"}
    if context.fee and context.fee.estimate then table.insert(result.warnings,"Fee assumptions supplied by owner; actual Octo fees remain unverified") end
    local function stop(message) result.reason=message; return result end
    if not options then return stop(reason) end
    if context.invalidCost then return stop("Enter a valid preview cost or leave all cost fields blank") end
    local quantity=context.quantity
    if not G.Auction:Integer(quantity,100000) or quantity<1 then return stop("Choose a valid stack quantity") end
    local sample=context.sample or {count=0}
    local now=context.now
    local age=G:IsFinite(now) and G:IsFinite(context.at) and now-context.at or nil
    local fresh=age and age>=0 and age<=options.staleSeconds
    local historical,days=self:Historical(context.days,now,options.halfLife)
    local current=sample.robust
    local strategy=options.strategy
    local base
    if strategy=="Last Price" then
        local source=context.lastSource or options.lastSource
        local memory
        if source=="listed" then memory=context.listed else memory=context.manual end
        if type(memory)~="table" or memory.quantity~=quantity or not G.Auction:Integer(memory.total) then return stop("No matching saved "..source.." stack price") end
        result.total=memory.total; result.reason="Saved "..source.." price; not a confirmed sale"
    elseif strategy=="Fixed Price" then
        if not G.Auction:Integer(context.fixedTotal) then return stop("Enter a fixed stack total in copper") end
        result.total=context.fixedTotal; result.reason="User-selected fixed stack total"
    elseif strategy=="Profit Margin" then
        local fee=context.fee
        if not G.Auction:Integer(context.cost) then return stop("Acquisition cost is unknown") end
        if self:Cut(0,fee)==nil then return stop("Verified AH cut, rounding and unrecovered fees are required") end
        local denominator=10000-fee.cutBP-options.marginBP
        if denominator<=0 then return stop("Fees and target margin leave no valid revenue") end
        result.total=self:Total({total=context.cost+fee.unrecoveredFees,quantity=denominator},10000)
        if result.total then
            local found=false
            for attempt=1,10 do
                local profit=self:Profit(result.total,context.cost,fee)
                local required=self:Total({total=result.total,quantity=10000},options.marginBP)
                if options.marginBP==0 then required=0 end
                if required and profit>=required then found=true; break end
                result.total=result.total+1
            end
            if not found then result.total=self:Total({total=context.cost+fee.unrecoveredFees+2,quantity=denominator},10000) end
        end
        result.reason="Target net revenue margin using supplied verified fees; deposit escrow is excluded"
    else
        if context.chargesUnknown or (context.charges~=nil and context.cohortCharges~=context.charges) then return stop("Compatible item charges are not verified") end
        if context.cohortQuantity~=quantity then
            if not context.scaleStackable then return stop("Select observations for this exact stack size") end
            table.insert(result.warnings,"Unit-price estimate scaled from observed stacks of "..tostring(context.cohortQuantity).." to "..quantity.."; stack-size demand may differ")
        end
        if strategy=="Market Value" then
            if not historical then return stop("No dated historical estimate") end
            base=historical; result.reason="Recency-weighted median of daily samples ("..days.." days)"
        else
            if not fresh or not current then
                if strategy=="Smart Pricing" and historical and days>=2 then base=historical; result.reason="Historical fallback; current competition unavailable"
                else return stop("Fresh comparable buyout observations are required") end
            else
                if strategy=="Smart Pricing" and sample.splitBands then return stop("Separated price bands; choose a comparable group or a manual strategy") end
                if strategy=="Smart Pricing" and historical and days>=2 then
                    local ratio=self:Value(current)/self:Value(historical)
                    if ratio>2 or ratio<0.5 then return stop("Fresh and historical prices conflict; rescan or choose a manual strategy") end
                end
                base=strategy=="Undercut" and sample.low or current
                if strategy=="Smart Pricing" and not sample.isolatedLow and self:Value(sample.low) then base=sample.low end
                result.reason=(strategy=="Undercut" or (strategy=="Smart Pricing" and base==sample.low)) and "Fresh comparable competitor low" or "Fresh comparable median; isolated lows do not set Smart Pricing"
            end
        end
        result.total=self:Total(base,quantity)
        if result.total then
            if strategy=="Quick Sell" then result.total=self:Total({total=result.total,quantity=10000},10000-options.discountBP); result.reason="Median discounted by "..(options.discountBP/100).."%; sale speed is unknown"
            elseif strategy=="Undercut" then result.total=math.max(0,result.total-options.undercut); result.reason=result.reason.." minus "..options.undercut.."c per stack"
            elseif strategy=="Premium" then result.total=self:Total({total=result.total,quantity=10000},10000+options.premiumBP); result.reason="Median plus "..(options.premiumBP/100).."%; demand is unknown" end
        end
    end
    if not G.Auction:Integer(result.total) then return stop("Price exceeds supported integer copper range") end
    result.profit=self:Profit(result.total,context.cost,context.fee)
    if context.vendor~=nil and G.Auction:Integer(context.vendor) then
        local vendorTotal=context.vendor*quantity
        if G.Auction:Integer(vendorTotal) and result.total<vendorTotal then table.insert(result.warnings,"Below known NPC sell value") end
    end
    if context.cost~=nil and G.Auction:Integer(context.cost) and result.total<context.cost then table.insert(result.warnings,"Gross price below entered cost") end
    if not fresh then table.insert(result.warnings,"Current market data is stale or unavailable") end
    if (sample.count or 0)<5 then table.insert(result.warnings,"Sparse observations; no outlier filtering") end
    if sample.isolatedLow then table.insert(result.warnings,"Isolated cheap listing retained in raw market facts") end
    if sample.zeroIQR then table.insert(result.warnings,"Zero IQR; median retained without trimming") end
    if sample.wideRange then table.insert(result.warnings,"Wide or potentially multimodal price range") end
    if context.unknownSellers and context.unknownSellers>0 then table.insert(result.warnings,"Missing sellers; own listings/concentration cannot be fully checked") end
    if context.concentrated then table.insert(result.warnings,"Seller-concentrated sample") end
    if context.partial then table.insert(result.warnings,"Partial/overlapping scan evidence; unique supply unknown") end
    if context.chargeCaveat then table.insert(result.warnings,"Charges are not exposed by scan rows; review charged items manually") end
    if result.total==0 then table.insert(result.warnings,"Zero stack price; revenue margin is undefined") end
    if fresh and (sample.count or 0)>=5 and not context.partial and not context.concentrated and (context.unknownSellers or 0)==0 then result.confidence="limited" end
    return result
end

function P:MemoryKey(market,itemKey,quantity)
    return string.len(market)..":"..market..string.len(itemKey)..":"..itemKey..":"..quantity
end

function P:SaveManual(key,total,quantity,confirmed,warnings)
    if G.Storage.readOnly or not G.Storage.db then return nil,"Storage is read-only" end
    if type(key)~="string" or string.len(key)>2048 or not G.Auction:Integer(total) or not G.Auction:Integer(quantity,100000) or quantity<1 then return nil,"Invalid manual stack price" end
    if warnings and table.getn(warnings)>0 and not confirmed then return nil,"Confirm the displayed warnings before saving" end
    local db=G.Storage.db
    local old=db.personalPriceHistory[key]
    if old==nil then local count=0; for _ in pairs(db.personalPriceHistory) do count=count+1; if count>=10000 then return nil,"Personal price memory capacity reached" end end end
    if old~=nil and not self:ValidMemory(old) then return nil,"Unknown price memory preserved" end
    if old and table.getn(old.entries)>=100 then return nil,"Manual history capacity reached; existing choices preserved" end
    local entry={total=total,quantity=quantity,at=G.Compat:Epoch(),kind="manual"}
    if not old then old={version=1,entries={}}; db.personalPriceHistory[key]=old end
    table.insert(old.entries,entry); old.manual=entry
    return true
end

function P:ValidMemory(value)
    if type(value)~="table" or value.version~=1 or type(value.entries)~="table" then return false end
    local function valid(entry)
        return type(entry)=="table" and G.Auction:Integer(entry.total) and G.Auction:Integer(entry.quantity,100000) and entry.quantity>0
    end
    for _,key in ipairs({"manual","listed","sold"}) do if value[key]~=nil and not valid(value[key]) then return false end end
    local count=0
    for index,entry in pairs(value.entries) do
        count=count+1
        if count>100 or not G.Auction:Integer(index,100) or index<1 or not valid(entry) then return false end
    end
    return count==table.getn(value.entries)
end
