-- Independent accounting primitives. No game mutations and no inferred zero costs.
local G=Goblinomics
local F={maximum=9007199254740991,limit=10000}
G.Finance=F
function F:Int(n,max) return G:IsFinite(n) and n>=0 and n<= (max or self.maximum) and math.floor(n)==n end
function F:Signed(n) return G:IsFinite(n) and math.abs(n)<=self.maximum and math.floor(n)==n end
function F:Text(s,max) return type(s)=="string" and string.len(s)>0 and string.len(s)<=(max or 256) and not string.find(s,"[%c]") end
function F:Array(t,limit)
 if type(t)~="table" then return nil end
 local n=0; for k in pairs(t) do if not self:Int(k,limit or self.limit) or k==0 then return nil end; n=n+1 end
 if n>(limit or self.limit) then return nil end
 for i=1,n do if rawget(t,i)==nil then return nil end end
 return n
end
function F:Add(a,b) if not self:Signed(a) or not self:Signed(b) or (b>0 and a>self.maximum-b) or (b<0 and a< -self.maximum-b) then return nil end; return a+b end
function F:Date(day)
 if type(day)~="string" then return nil end
 local _,_,y,m,d=string.find(day,"^(%d%d%d%d)%-(%d%d)%-(%d%d)$"); y=tonumber(y); m=tonumber(m); d=tonumber(d)
 if not y or y<1970 or m<1 or m>12 or d<1 then return nil end
 local months={31,28,31,30,31,30,31,31,30,31,30,31}
 if math.mod(y,4)==0 and (math.mod(y,100)~=0 or math.mod(y,400)==0) then months[2]=29 end
 return d<=months[m] and day or nil
end
function F:Day(at)
 if not self:Int(at) or type(G.globals.date)~="function" then return nil end
 local ok,value=pcall(G.globals.date,"%Y-%m-%d",at); if ok then return self:Date(value) end
end
function F:ID(prefix)
 local db=G.Storage.db
 if G.Storage.readOnly or not db or not self:Int(db.meta.nextLocalSequence,self.maximum-1) then return nil,"Accounting sequence unavailable" end
 local id=prefix..string.format("%.0f",db.meta.nextLocalSequence); db.meta.nextLocalSequence=db.meta.nextLocalSequence+1; return id
end
function F:Writable()
 if G.Storage.readOnly or not G.Storage.db or not G.Storage.identity then return false end
 local actual=G.Compat:Identity(); return actual and actual.key==G.Storage.identity.key
end
function F:Notify(reason)
 if G.Status then G.Status:Record("System",reason) end
 if G.FinanceUI then G.FinanceUI:Schedule() end
end
-- Exact floor(total*part/quantity) without a potentially overflowing money product.
function F:Allocate(total,part,quantity)
 if not self:Int(total) or not self:Int(quantity,1000000) or quantity<1 or not self:Int(part,quantity) then return nil end
 return math.floor(total/quantity)*part+math.floor(math.mod(total,quantity)*part/quantity)
end
