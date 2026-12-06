-- Bounded, non-executable filter grammar. Unknown is a third truth value.
local G=Goblinomics
local F={limit=100,fields={name="string",exact="string",seller="string",item="number",quality="number",level="number",
    stack="number",unit="number",total="number",bid="number",buyout="number",time="number",affordable="boolean",
    usable="boolean",recipe="boolean",tooltip="string",profit="number",vendorprofit="number",deprofit="number",percent="number"}}
G.Search=F
local function trim(s) return (string.gsub(string.gsub(s,"^%s+",""),"%s+$","")) end
function F:Compile(source)
    if type(source)~="string" or string.len(source)>1024 then return nil,"Filter limit: 1024 characters" end
    if trim(source)=="" then return {op="all"} end
    local tokens={}; local i=1
    while i<=string.len(source) do
        local c=string.sub(source,i,i)
        if string.find(c,"%s") then i=i+1
        elseif c=='"' then
            local j=string.find(source,'"',i+1,true)
            if not j then return nil,"Close the quoted filter value" end
            table.insert(tokens,{value=string.sub(source,i+1,j-1),quoted=true}); i=j+1
        elseif c=="(" or c==")" then table.insert(tokens,{value=c}); i=i+1
        elseif c=="<" or c==">" or c=="=" or c=="!" or c=="~" then
            local op=c; if string.sub(source,i+1,i+1)=="=" then op=op.."="; i=i+1 end
            table.insert(tokens,{value=op}); i=i+1
        else
            local j=i
            while j<=string.len(source) and not string.find(string.sub(source,j,j),'[%s%(%)<>=!~"]') do j=j+1 end
            table.insert(tokens,{value=string.sub(source,i,j-1)}); i=j
        end
        if table.getn(tokens)>100 then return nil,"Filter limit: 100 tokens" end
    end
    local pos=1; local parseOr,parseAnd,parseAtom
    local function take(v)
        if tokens[pos] and not tokens[pos].quoted and string.upper(tokens[pos].value)==v then pos=pos+1; return true end
    end
    parseAtom=function(depth)
        if depth>12 then return nil,"Filter nesting limit: 12" end
        if take("NOT") then local n,e=parseAtom(depth+1); return n and {op="not",child=n},e end
        if take("(") then
            local n,e=parseOr(depth+1); if not n then return nil,e end
            if not take(")") then return nil,"Missing closing parenthesis" end
            return n
        end
        local field,op,value=tokens[pos],tokens[pos+1],tokens[pos+2]
        if not field or field.quoted or not F.fields[field.value] or not op or op.quoted or not value then return nil,"Use a field, comparison and value" end
        local allowed={['=']=true,['!=']=true,['<']=true,['<=']=true,['>']=true,['>=']=true,['~']=true}
        if not allowed[op.value] then return nil,"Unsupported comparison" end
        local kind=F.fields[field.value]; local v=value.value
        if not value.quoted and (v=="(" or v==")" or v=="AND" or v=="OR") then return nil,"Missing comparison value" end
        if kind=="number" then
            if not string.find(v,"^%d+%.?%d*$") or not G:IsFinite(tonumber(v)) or tonumber(v)>9007199254740991 or op.value=="~" then return nil,"Numeric filters use nonnegative copper or counts" end
            v=tonumber(v)
        elseif kind=="boolean" then
            if (v~="true" and v~="false") or (op.value~="=" and op.value~="!=") then return nil,"Boolean filters use = true or = false" end
            v=v=="true"
        elseif op.value~="=" and op.value~="!=" and op.value~="~" then return nil,"Text filters use =, != or ~ (contains)" end
        pos=pos+3; return {op="predicate",field=field.value,compare=op.value,value=v}
    end
    parseAnd=function(depth)
        local n,e=parseAtom(depth); if not n then return nil,e end
        while take("AND") do local r,why=parseAtom(depth); if not r then return nil,why end; n={op="and",left=n,right=r} end
        return n
    end
    parseOr=function(depth)
        local n,e=parseAnd(depth); if not n then return nil,e end
        while take("OR") do local r,why=parseAnd(depth); if not r then return nil,why end; n={op="or",left=n,right=r} end
        return n
    end
    local tree,reason=parseOr(1)
    if tree and pos<=table.getn(tokens) then return nil,"Separate comparisons with AND / OR" end
    return tree,reason
end
function F:Deal(row,context)
    context=context or {}; local r={capital=row.buyout,uncertainty="Listing prices do not prove demand or a sale"}
    if not G.Auction:Integer(row.buyout) or row.buyout==0 or not G.Auction:Integer(row.quantity) or row.quantity==0 then return r end
    local vendor=G.Vendor:Lookup(row.itemID)
    if G.Auction:Integer(vendor) and G.Auction:Integer(vendor*row.quantity) then r.vendorRevenue=vendor*row.quantity; r.vendorProfit=r.vendorRevenue-row.buyout end
    local gross=context.resaleTotal; local fee=context.fee
    if G.Auction:Integer(gross) and type(fee)=="table" and (fee.verified==true or fee.estimate==true) and G.Auction:Integer(fee.cutBps,10000)
        and (fee.rounding=="floor" or fee.rounding=="ceil") and G.Auction:Integer(fee.unrecovered) then
        -- Avoid an imprecise gross*bps product above the exact-integer range.
        local cut=math.floor(gross/10000)*fee.cutBps+math.floor(math.mod(gross,10000)*fee.cutBps/10000)
        if fee.rounding=="ceil" and math.mod(math.mod(gross,10000)*fee.cutBps,10000)>0 then cut=cut+1 end
        local net=gross-cut-fee.unrecovered
        if G.Auction:Integer(net) then
            r.resaleRevenue=gross; r.resaleNet=net; r.resaleProfit=net-row.buyout; r.margin=gross>0 and r.resaleProfit/gross or nil; r.markup=r.resaleProfit/row.buyout
        end
    end
    if G.Auction:Integer(context.deNet) then r.deRevenue=context.deNet; r.deProfit=context.deNet-row.buyout; r.deSource=context.deSource; r.speculative=true end
    r.assumedFees=type(fee)=="table" and fee.estimate==true
    -- Unprovided DE values remain unknown; no bundled distribution is assumed.
    if G:IsFinite(context.marketUnit) and context.marketUnit>0 then r.percent=row.buyout/row.quantity/context.marketUnit*100 end
    return r
end
function F:Values(row,context)
    context=context or {}; local deal=self:Deal(row,context)
    local bid=row.bid and row.bid>0 and row.increment and row.bid+row.increment or row.minBid
    local values={name=row.name,exact=row.name,seller=row.owner,item=row.itemID,quality=row.quality,level=row.level,stack=row.quantity,
        total=row.buyout,buyout=row.buyout,bid=bid,time=row.timeBucket,usable=row.usable,recipe=context.recipe,tooltip=context.tooltip,
        vendorprofit=deal.vendorProfit,profit=deal.resaleProfit,deprofit=deal.deProfit,percent=deal.percent}
    if row.buyout and row.buyout>0 and row.quantity and row.quantity>0 then values.unit=row.buyout/row.quantity end
    if row.buyout and row.buyout>0 and G.Auction:Integer(context.money) then values.affordable=row.buyout<=context.money end
    if values.usable==1 then values.usable=true end
    return values
end
function F:Evaluate(tree,values)
    if tree.op=="all" then return true end
    if tree.op=="not" then local v=self:Evaluate(tree.child,values); if v==nil then return nil end; return not v end
    if tree.op=="and" or tree.op=="or" then
        local a,b=self:Evaluate(tree.left,values),self:Evaluate(tree.right,values)
        if tree.op=="and" then if a==false or b==false then return false elseif a==nil or b==nil then return nil else return true end end
        if a==true or b==true then return true elseif a==nil or b==nil then return nil else return false end
    end
    local a,b=values[tree.field],tree.value
    if a==nil or type(a)~=type(b) then return nil end
    if type(a)=="string" then a=string.lower(a); b=string.lower(b) end
    local op=tree.compare
    if op=="=" then return a==b elseif op=="!=" then return a~=b elseif op=="~" then return string.find(a,b,1,true)~=nil
    elseif op=="<" then return a<b elseif op=="<=" then return a<=b elseif op==">" then return a>b elseif op==">=" then return a>=b end
end
function F:Save(name,query,expression,shopping,server)
    local db=G.Storage.db
    if G.Storage.readOnly or not db then return nil,"Storage is read-only" end
    if type(name)~="string" or trim(name)=="" or string.len(name)>64 then return nil,"Saved name: 1-64 characters" end
    local tree,reason=self:Compile(expression); if not tree then return nil,reason end
    if type(query)~="string" or string.len(query)>(shopping and 4096 or 128) then return nil,"Invalid saved query" end
    if shopping then local plan,why=G.Scan:Plan("shopping",query); if not plan then return nil,why end end
    local spec={}
    for field,max in pairs({class=16,subclass=32,minLevel=1000,maxLevel=1000,quality=6}) do
        if server and server[field]~=nil then
            if not G.Auction:Integer(server[field],max) or ((field=="class" or field=="subclass") and server[field]<1) then return nil,"Invalid server filter" end
            spec[field]=server[field]
        end
    end
    if spec.subclass and not spec.class then return nil,"A subcategory requires a parent category" end
    if server and server.usable~=nil then
        if type(server.usable)~="boolean" then return nil,"Invalid usable-items filter" end
        spec.usable=server.usable
    end
    if spec.minLevel and spec.maxLevel and spec.minLevel>spec.maxLevel then return nil,"Contradictory level range" end
    local container=db.pricePreferences.searches
    if container~=nil and (type(container)~="table" or container.version~=1 or type(container.entries)~="table") then return nil,"Unsupported search data preserved" end
    container=container or {version=1,entries={}}
    local count=0; for _ in pairs(container.entries) do count=count+1 end
    if not container.entries[name] and count>=self.limit then return nil,"Saved search limit reached (100); no entries deleted" end
    container.entries[name]={query=query,expression=expression,shopping=shopping==true,server=spec}
    db.pricePreferences.searches=container; return true
end
function F:Context(row,metadata)
    local context={money=G.Compat:Money()}
    if not row.itemKey or not row.quantity then return context end
    local scope=G.Market:Scope()
    local db=G.Storage.db; local market=db and db.markets[scope]; local cohort=row.itemKey.."/stack:"..row.quantity
    local entry=type(market)=="table" and market.priceVersion==1 and type(market.series)=="table" and market.series[cohort]
    local now=G.Compat:Epoch()
    if type(entry)=="table" and entry.version==1 and entry.itemKey==row.itemKey and entry.quantity==row.quantity
        and type(entry.days)=="table" and type(entry.latest)=="table"
        and G:IsFinite(now) and G:IsFinite(entry.latest.at) and now>=entry.latest.at and now-entry.latest.at<=86400 then
        local count=0; for _ in pairs(entry.days) do count=count+1; if count>31 then return context end end
        local history=G.Pricing:Historical(entry.days,now,7); context.marketUnit=G.Pricing:Value(history)
        local quote=G.Pricing:Recommend({quantity=row.quantity,cohortQuantity=row.quantity,sample=entry.latest.sample,at=entry.latest.at,now=now,days=entry.days,partial=entry.latest.partial,options={strategy="Smart Pricing"}})
        context.resaleTotal=quote.total; context.confidence=quote.confidence; context.observedAt=entry.latest.at
    end
    if metadata and G.Metadata then local data=G.Metadata:Request(row); if data then context.recipe=data.recipe; context.tooltip=data.tooltip end end
    if G.Deals then G.Deals:Enrich(row,context) end
    return context
end
function F:NeedsMetadata(tree)
 if type(tree)~="table" then return false end
 if tree.field=="recipe" or tree.field=="tooltip" then return true end
 return self:NeedsMetadata(tree.left) or self:NeedsMetadata(tree.right) or self:NeedsMetadata(tree.child)
end
function F:Saved()
    local db=G.Storage.db; local c=db and db.pricePreferences.searches; local result={}
    if type(c)~="table" or c.version~=1 or type(c.entries)~="table" then return result end
    local visited=0
    for name,value in pairs(c.entries) do
        visited=visited+1; if visited>100 then break end
        if type(name)=="string" and string.len(name)<=64 and type(value)=="table" and type(value.query)=="string" and string.len(value.query)<=4096
            and type(value.expression)=="string" and self:Compile(value.expression) then table.insert(result,{name=name,value=value}) end
    end
    table.sort(result,function(a,b) return a.name<b.name end); return result
end
