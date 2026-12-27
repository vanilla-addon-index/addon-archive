local root=(arg[1] or '.')..'/'
local methods={}
local frames={}
local function object()
 local f=setmetatable({scripts={}}, {__index=function(t,k) return methods[k] or (string.find(k,'^[A-Z]') and function() end or nil) end})
 table.insert(frames,f);return f
end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:CreateTexture() return object() end
function methods:CreateFontString() return object() end
function methods:SetPoint(...) self.point=arg end
function methods:ClearAllPoints() self.point=nil end
function methods:SetVertexColor(...)self.tint=arg end
function methods:GetWidth()return 195 end
function methods:GetHeight()return 13 end
function methods:GetFrameLevel()return 1 end
function methods:GetTexture()return self.path end
function methods:SetTexture(path)self.path=path end
function methods:Hide()self.hidden=true end
function methods:GetRegions()return unpack(self.regions or {})end
function methods:SetBackdropBorderColor(...)self.rimTint=arg end
UIParent=object();CastingBarFrame=object()
CreateFrame=function(_,name) local f=object();if name then _G[name]=f end;return f end
ShaguTweaks={T=setmetatable({},{__index=function(t,k) return k end}),GetGlobalEnv=function() return _G end}
dofile(root..'api.lua')
local keys=false
ShaguTweaks.API.AreMoveModifiersDown=function()return keys end
function ShaguTweaks:register(module) if module.key=='castbarStyle' then return module end;error('Cast-bar checkbox must not be registered') end
ShaguTweaks_config={['Movable Cast Bar']=0,CastBarPosition={123,234}}
local f=assert(io.open(root..'main.lua'));local source=f:read('*a');f:close();assert(loadstring(source))
local a=assert(string.find(source,'  if expansion == "vanilla" and ShaguTweaks.EnableCastBarMover then',1,true))
local b=assert(string.find(source,'\n  end',a,true))
local initialize=assert(loadstring('local expansion="vanilla"\n'..string.sub(source,a,b+5)))
dofile(root..'mods/castbar-style.lua')
dofile(root..'mods/castbar-move.lua')
initialize()
assert(ShaguTweaksCastBarMover)
assert(CastingBarFrame.point[4]==123 and CastingBarFrame.point[5]==234)
CastingBarFrame:SetPoint('BOTTOM',UIParent,'BOTTOM',1,2)
assert(CastingBarFrame.point[4]==123)
local mover=ShaguTweaksCastBarMover
local listener
for _,frame in ipairs(frames)do if frame~=mover and frame.scripts.OnEvent then listener=frame end end
for _,palette in ipairs({{r=.3,g=.3,b=.3,a=.9},{r=1,g=.78,b=.4,a=1},{r=1,g=1,b=1,a=1}})do
 ShaguTweaks.UITint=palette
 event='MODIFIER_STATE_CHANGED';keys=true;listener.scripts.OnEvent()
 assert(mover.border.tint[1]==palette.r and mover.border.tint[2]==palette.g and mover.border.tint[4]==palette.a)
 keys=false;listener.scripts.OnEvent()
end
initialize();assert(ShaguTweaksCastBarMover==mover)
arg1='RightButton';mover.scripts.OnMouseUp()
assert(not ShaguTweaks_config.CastBarPosition and CastingBarFrame.point[5]==60)
local stockBorder,stockText=object(),object()
stockBorder.path='Interface\\CastingBar\\UI-CastingBar-Border'
CastingBarFrame=object();CastingBarFrame.regions={stockText,stockBorder}
CastingBarText,CastingBarFlash=stockText,object();CastingBarFlash.path='flash'
CastingBarSpark=object();function CastingBarSpark:SetWidth(v)self.width=v end;function CastingBarSpark:SetHeight(v)self.height=v end
ShaguTweaks_config.castbarStyle='tooltip';ShaguTweaks.UIBorder={r=.2,g=.3,b=.4,a=1}
dofile(root..'mods/castbar-move.lua');initialize()
assert(stockBorder.hidden and not stockText.hidden and not CastingBarFlash.path and CastingBarSpark.width==26 and CastingBarSpark.height==26)
assert(CastingBarFrame.rim.rimTint[1]==.2 and stockText.point[5]==0)
assert(ShaguTweaksCastBarMover.rim and not ShaguTweaksCastBarMover.border)
print('Always-on cast-bar mover: old disabled flag ignored, no checkbox, saved position, idempotent initialization and reset passed')
