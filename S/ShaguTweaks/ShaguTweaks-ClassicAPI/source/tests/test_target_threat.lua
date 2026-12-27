local root=(arg[1] or '.')..'/'
local env,frames,module,loaded,installed,lifted,writes

local function New(provider)
 frames,loaded,installed,lifted,writes={},false,false,nil,0
 env=setmetatable({},{__index=getfenv(0)});env._G=env
 local M={}
 local function object(kind,name,parent)
  local f=setmetatable({kind=kind,name=name,parent=parent,shown=true,level=1,points={}},
   {__index=function(_,key)return M[key] end})
  table.insert(frames,f);if name then env[name]=f end;return f
 end
 function M:Show()self.shown=true end
 function M:Hide()self.shown=false end
 function M:SetWidth(v)self.width=v end
 function M:SetHeight(v)self.height=v end
 function M:SetPoint(p,rel,rp,x,y)table.insert(self.points,{p,rel,rp,x,y})end
 function M:SetFrameLevel(v)self.level=v end
 function M:GetFrameLevel()return self.level end
 function M:SetBackdrop(v)self.backdrop=v end
 function M:SetTexture(v)self.texture=v end
 function M:SetVertexColor(r,g,b)self.color={r,g,b}end
 function M:SetText(v)self.text=v;writes=writes+1 end
 function M:CreateTexture()return object('Texture',nil,self)end
 function M:CreateFontString()return object('FontString',nil,self)end
 env.CreateFrame=object
 object('Button','TargetFrame')
 env.ShaguDPS=provider
 env.IsAddOnLoaded=function(name)return name=='ShaguDPS' and loaded end
 env.GetAddOnInfo=function(name)return installed and name or nil end
 env.ShaguTweaks={T=setmetatable({},{__index=function(_,k)return k end}),
  register=function(_,m)module=m;return m end,
  LiftTargetBuffs=function(v)lifted=v end,
  DarkenFrame=function(frame)frame.darkened=true end}
 local chunk=assert(loadfile(root..'mods/unitframes-target-threat.lua'));setfenv(chunk,env);chunk()
end

local listener,registered
local function Provider()
 registered=0
 return {threat={Register=function(self,fn)
  assert(self==env.ShaguDPS.threat);registered=registered+1;listener=fn;fn(nil,nil)
 end}}
end

New()
assert(module.enabled==nil and module.category=='Unit Frames')
assert(module.unavailable()=='Install ShaguDPS for this option.')
installed=true;assert(module.unavailable()=='Enable ShaguDPS for this option.')
loaded=true;env.ShaguDPS={threat={}}
assert(module.unavailable()=='Update ShaguDPS to 4.6.5 or newer for this option.')
local count=table.getn(frames);module:enable()
assert(table.getn(frames)==count and not lifted,'nothing is built without the threat data')

New(Provider());assert(not module.unavailable())
assert(registered==0,'ShaguDPS is not asked for data while the option is off')
module:enable();module:enable()
local tag=env.ShaguTweaksTargetThreat
assert(registered==1 and lifted==10 and tag.parent==env.TargetFrame and tag.darkened and not tag.shown)
local point=tag.points[1]
assert(point[1]=='BOTTOM' and point[2]==env.TargetFrame and point[3]=='TOP')
assert(point[5]+tag.height<=-10+lifted,'the tag ends below the lifted buffs')

listener(0,false);assert(tag.shown and tag.text.text=='0%' and tag.fill.color[1]==0 and tag.fill.color[2]>.7)
listener(50,false);assert(tag.fill.color[1]>.8 and tag.fill.color[2]>.7)
local before=writes;listener(50.3,false);assert(writes==before,'an unchanged percent repaints nothing')
listener(86.6,false);assert(tag.text.text=='87%' and tag.fill.color[2]<.3)
listener(100,true);assert(tag.text.text=='100%' and tag.fill.color[1]>.8 and tag.fill.color[2]==0)
listener(131,false);assert(tag.text.text=='131%' and tag.fill.color[2]==0)
listener(nil,nil);assert(not tag.shown)
listener(131,false);assert(tag.shown)
print('Target threat: availability, registration, placement, colors, unchanged values and hiding passed')
