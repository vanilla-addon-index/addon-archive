local root=(arg[1] or '.') .. '/'
for _,p in ipairs({'mods/item-colors.lua','mods/loot-quality.lua','mods/dark-ui-elements.lua'}) do assert(loadfile(root..p)) end
local f=assert(io.open(root..'mods/item-colors.lua','r')); local source=f:read('*a'); f:close()
ShaguTweaks={T={},API={}}
function ShaguTweaks.GetGlobalEnv() return _G end
function ShaguTweaks:register(t) return t end
function ShaguTweaks.API.GetItemQualityByID(id) return id end
function ShaguTweaks.API.GetItemInfoInstant() return nil,nil,nil,nil,nil,0 end
function GetItemQualityColor(q) return q/10,.5,1-q/10 end
function ShaguTweaks.AddBorder(button,inset)
 if not button.ShaguTweaks_border then
  button.ShaguTweaks_border={inset=inset}
  function button.ShaguTweaks_border:SetBackdropBorderColor(r,g,b,a) self.r,self.g,self.b,self.a=r,g,b,a end
  function button.ShaguTweaks_border:SetFrameLevel(level) self.level=level end
  function button.ShaguTweaks_border:Show() self.shown=true end
  function button.ShaguTweaks_border:Hide() self.shown=false end
 end
 return button.ShaguTweaks_border
end
local cut=assert(string.find(source,'function Engine:Install()',1,true))
local result=assert(loadstring(string.sub(source,1,cut-1)..'return { SetVisualColor, mailTradeOptions, mailTradeOptions, Engine }'))()
local paint,opts,fallback,engine=result[1],result[2],result[3],result[4]
engine.borders=true
local button={}
for q=0,5 do
 paint(button,q,opts)
 local b=button.ShaguTweaks_border
 assert(b.r==q/10 and b.g==.5 and b.b==1-q/10 and b.a==1)
 assert(b.stPreserveRarityColor)
end
paint(button,nil,opts); assert(button.ShaguTweaks_border.a==0)
paint(button,nil,opts,3); assert(button.ShaguTweaks_border.r==.3)
engine.borders=false; paint(button,3,fallback); assert(button.ShaguTweaks_border.a==0 and not button.ShaguTweaks_border.stPreserveRarityColor)
engine.borders=true; local otherButton={}; paint(otherButton,3,{quest=false}); assert(otherButton.ShaguTweaks_border.a==1)
-- Exercise the actual outgoing-mail reader for base mail and TurtleMail.
local first=assert(string.find(source,'  local function RefreshSendMail()',1,true))
local last=assert(string.find(source,'  local function RefreshTrade()',first,true))
Engine=engine; engine.borders=true
mailTradeOptions=opts; mailTradeFallbackOptions=fallback
API={GetItemIDFromLink=function() return 9 end, GetContainerItemID=function(b,s) return b*100+s end}
function GetSendMailItemLink() return 'item:9' end
function GetSendMailItem() return 'Item','icon',1,2 end
SendMailPackageButton={}; MailAttachment1={item={2,7}}; MailAttachment2={}
local seen={}
function SetVisualColor(b,id,o,q) seen[b]={id=id,quality=q} end
local refresh=assert(loadstring(string.sub(source,first,last-1)..'return RefreshSendMail'))()
refresh(); assert(seen[SendMailPackageButton].id==9 and seen[SendMailPackageButton].quality==2)
assert(seen[MailAttachment1].id==207 and seen[MailAttachment2].id==nil)
MailAttachment1.item=nil; refresh(); assert(seen[MailAttachment1].id==nil)
print('Lua 5.0: all changed files parse; rarity 0-5, empty-slot cleanup, option disable and native/TurtleMail item data passed')
-- Exercise the real per-button hooks with the global refresh absent/replaced.
local start=assert(string.find(source,'  local function RefreshAttachmentTexture',1,true))
local finish=assert(string.find(source,'  local function RefreshTradeSkill',start,true))
local installed=0
function hooksecurefunc(button,name,callback)
 installed=installed+1
 local old=button[name]
 button[name]=function(self,texture) old(self,texture); callback(self,texture) end
end
MailAttachment1={}; MailAttachment2={}
function MailAttachment1:SetNormalTexture(texture) self.texture=texture end
MailAttachment2.SetNormalTexture=MailAttachment1.SetNormalTexture
local hook=assert(loadstring(string.sub(source,start,finish-1)..'return HookAttachmentTextures'))()
hook(); hook(); assert(installed==2)
function SetVisualColor(button,id,o,q) paint(button,id,o,q) end
MailAttachment1.item={0,3}; MailAttachment1:SetNormalTexture('icon')
assert(MailAttachment1.ShaguTweaks_border.a==1 and MailAttachment1.ShaguTweaks_border.r==.3)
-- TurtleMail clears .item AFTER SetNormalTexture(nil); this must still clear.
MailAttachment1:SetNormalTexture(nil)
assert(MailAttachment1.ShaguTweaks_border.a==0)
MailAttachment1.item=nil
MailAttachment2.item={0,4}; MailAttachment2:SetNormalTexture('icon')
assert(MailAttachment2.ShaguTweaks_border.a==1 and MailAttachment2.ShaguTweaks_border.r==.4)
MailAttachment2.item=nil; MailAttachment2:SetNormalTexture(nil)
assert(MailAttachment2.ShaguTweaks_border.a==0)
print('Direct texture hooks: immediate add/remove, both item-clear orderings and idempotent install passed')
-- Read each trade column's own displayed item metadata, with asymmetric offers.
function API.GetItemIDFromLink(link) local _,_,id=string.find(link or '', 'item:(%d+)'); return id and tonumber(id) end
function GetItemInfo() return nil end
local a=assert(string.find(source,'  local function PaintTradeSlot',1,true))
local b=assert(string.find(source,'  -- TurtleMail replaces',a,true))
local offeredPlayer,offeredTarget={},{}
function GetItemInfo(link) local quality=({['item:3']=3,['item:2']=2,['item:4']=4})[link]; return nil,link,quality end
function GetTradePlayerItemLink(i) return ({Blue='item:3',Green='item:2',Purple='item:4'})[offeredPlayer[i]] end
function GetTradeTargetItemLink(i) return ({Blue='item:3',Green='item:2',Purple='item:4'})[offeredTarget[i]] end
function GetTradePlayerItemInfo(i) return offeredPlayer[i] end
function GetTradeTargetItemInfo(i) return offeredTarget[i] end
for i=1,7 do _G['TradePlayerItem'..i..'ItemButton']={}; _G['TradeRecipientItem'..i..'ItemButton']={} end
local funcs=assert(loadstring(string.sub(source,a,b-1)..'return { RefreshTrade, RefreshPlayerTradeSlot, RefreshTargetTradeSlot, PaintTradeSlot }'))()
local refreshAll,refreshPlayer,refreshTarget=funcs[1],funcs[2],funcs[3]
offeredTarget[1]='Blue'; offeredTarget[2]='Green'
refreshAll()
assert(TradePlayerItem1ItemButton.ShaguTweaks_border.a==0)
assert(TradeRecipientItem1ItemButton.ShaguTweaks_border.r==.3 and TradeRecipientItem2ItemButton.ShaguTweaks_border.r==.2)
offeredPlayer[1]='Purple'; refreshPlayer(1)
assert(TradePlayerItem1ItemButton.ShaguTweaks_border.r==.4 and TradeRecipientItem1ItemButton.ShaguTweaks_border.r==.3)
offeredTarget[1]=nil; refreshTarget(1)
assert(TradeRecipientItem1ItemButton.ShaguTweaks_border.a==0 and TradePlayerItem1ItemButton.ShaguTweaks_border.a==1)
funcs[4](TradePlayerItem1ItemButton,nil); assert(TradePlayerItem1ItemButton.ShaguTweaks_border.a==0)
print('Trade: asymmetric offers, correct columns, independent add/remove and close cleanup passed')

local function Extract(startText, endText, result)
 local start=assert(string.find(source,startText,1,true))
 local finish=assert(string.find(source,endText,start,true))
 return assert(loadstring(string.sub(source,start,finish-1)..'return '..result))()
end

lootOptions={defaultAlpha=0,quest=false,preserveRarity=true}
API.GetLootSlotItemID=function() return nil end
LootFrame={page=1,IsShown=function() return true end}
function GetNumLootItems() return 5 end
function LootSlotIsItem(slot) return slot~=1 end
function GetLootSlotInfo(slot) return 'icon','Loot',1,slot-1 end
for index=1,4 do _G['LootButton'..index]={} end
local refreshLoot=Extract('  local function RefreshLoot()', '  self.RefreshAll =', 'RefreshLoot')
refreshLoot()
assert(LootButton1.ShaguTweaks_border.a==0 and LootButton4.ShaguTweaks_border.a==0)
assert(LootButton2.ShaguTweaks_border.r==.1 and LootButton3.ShaguTweaks_border.r==.2)
assert(LootButton3.ShaguTweaks_border.stPreserveRarityColor)
LootFrame.page=2
refreshLoot()
assert(LootButton1.ShaguTweaks_border.r==.3 and LootButton2.ShaguTweaks_border.r==.4)
assert(LootButton3.ShaguTweaks_border.a==0)

rollOptions={borderInset=4,defaultAlpha=0,quest=false,preserveRarity=true,borderOnly=true}
local stock=Extract('local function RefreshStockRollBorder()', 'local function RecolorRollForItem', 'RefreshStockRollBorder')
function GetLootRollItemInfo(id) return 'icon','Roll',1,id end
this={rollID=1,GetName=function() return 'GroupLootFrame1' end}
GroupLootFrame1IconFrame={}
stock()
assert(GroupLootFrame1IconFrame.ShaguTweaks_border.r==.1 and GroupLootFrame1IconFrame.ShaguTweaks_border.stPreserveRarityColor)
this.rollID=4
stock()
assert(GroupLootFrame1IconFrame.ShaguTweaks_border.r==.4)

local function MakeIconTexture()
 return {
  SetVertexColor=function(self,...) self.color=arg end,
  SetTexture=function(self,path) self.path=path end,
  SetPoint=function(self,...) self.point=arg end,
  SetWidth=function(self,width) self.width=width end,
  SetHeight=function(self,height) self.height=height end,
  SetTexCoord=function(self,...) self.coords=arg end,
  SetBlendMode=function(self,mode) self.blend=mode end,
  Show=function(self) self.shown=true end,
  Hide=function(self) self.shown=false end,
 }
end
local addonIcon={texture=MakeIconTexture()}
function addonIcon:SetBackdropBorderColor(...) self.color=arg end
function addonIcon:CreateTexture(_,layer)
 assert(layer=='OVERLAY')
 return MakeIconTexture()
end
local row={icon=addonIcon,SetItem=function(self,item) self.item=item end}
local function MakeBody()
 return {add_line=function(kind, configure, padding) configure(kind,row,{}); return padding end}
end
function hooksecurefunc(object,key,callback)
 local original=object[key]
 object[key]=function(a,b,c)
  local result=original(a,b,c)
  callback(a,b,c)
  return result
 end
end
RollFor={LootFrame={new=function() RollForLootFrame=MakeBody(); return 'new loot window' end}}
RollForLootFrame=MakeBody()
ITEM_QUALITY_COLORS={[1]={r=1,g=1,b=1},[2]={r=0,g=1,b=0}}
local slotArt={
 GetTexture=function() return 'Interface\\Buttons\\UI-Quickslot2' end,
 GetWidth=function() return 64 end,
 GetHeight=function() return 64 end,
 GetPoint=function() return 'CENTER',LootButton1,'CENTER',0,-1 end,
 GetTexCoord=function() return 0,0,0,1,1,0,1,1 end,
}
LootButton1.GetNormalTexture=function() return slotArt end
rollForGlowOptions={quest=false,glowOnly=true}
local hookRollFor=Extract('local function CreateRollForSlotRim', 'function Engine:Install()', 'HookRollForLoot')
hookRollFor(); hookRollFor()
local function Display(item, kind)
 return RollForLootFrame.add_line(kind or 'dropped_item',function(_,frame) frame:SetItem(item) end,3)
end
assert(Display({quality=1,link='item:1'})==3)
local rim=addonIcon.stRollForSlotRim
assert(rim.path==slotArt:GetTexture() and rim.width==64 and rim.height==64)
assert(rim.point[2]==addonIcon and rim.point[5]==-1 and rim.coords[8]==1)
assert(rim.color[1]==.1 and rim.shown and rim.stLootItemArtwork and not addonIcon.ShaguTweaks_border)
assert(not addonIcon.ShaguTweaks_itemRarityGlow)
assert(RollFor.LootFrame.new()=='new loot window' and RollForLootFrame.stItemBorders)
engine.glows=true
Display({quality=2})
local glow=addonIcon.ShaguTweaks_itemRarityGlow
assert(glow and glow.shown and glow.blend=='ADD' and glow.color[1]==.2 and row.item.quality==2)
assert(rim.shown and rim.color[1]==.2)
function LootSlotIsCoin(slot) return slot==5 end
addonIcon.texture:SetVertexColor(1,.7,.3,1)
Display({quality=2,slot=5})
assert(not glow.shown and addonIcon.texture.color[2]==1 and addonIcon.color[1]==0)
assert(rim.shown and rim.color[1]==1 and rim.color[2]==1 and rim.color[3]==1)
engine.borders=false
Display({quality=2,link='item:2'})
assert(glow.shown and not rim.shown)
engine.borders=true
engine.glows=false
print('Loot rarity: native loot paging, native roll reuse and RollFor item rows keep their own item borders')

-- Loot Quality must neither enable nor disable Item Rarity Borders.
local registered={}
function ShaguTweaks:register(module) registered[module.title]=module; return module end
setmetatable(ShaguTweaks.T,{__index=function(t,k) return k end})
local dummy={}
function dummy:SetTexture() end
function dummy:SetPoint() end
function dummy:SetAllPoints() end
function dummy:SetDrawLayer() end
function dummy:SetBlendMode() end
function dummy:Hide() end
function dummy:UnregisterAllEvents() end
function dummy:RegisterEvent() end
function dummy:SetScript() end
LootFrame={}
function LootFrame:CreateTexture() return dummy end
function LootFrame:GetRegions() end
function CreateFrame() return dummy end
dofile(root..'mods/loot-quality.lua')
local loot=registered['Loot Quality']; assert(loot)
engine.borders=false; loot:enable(); assert(not engine.borders); loot:disable(); assert(not engine.borders)
engine.borders=true; loot:enable(); assert(engine.borders); loot:disable(); assert(engine.borders)
print('Option independence: toggling Loot Quality leaves Item Rarity Borders on/off state unchanged')

local function Texture(path, y0, y1)
 return {
  path=path, uv={0,y0,0,y1,.3,y0,.3,y1}, color={.8,.62,.32,1},
  GetWidth=function() return 150 end,
  GetHeight=function() return (y1-y0)*512 end,
  GetObjectType=function() return 'Texture' end,
  GetTexture=function(self) return self.path end,
  GetTexCoord=function(self) return unpack(self.uv) end,
  SetTexCoord=function(self,...) self.uv=arg end,
  SetTexture=function(self,value) self.path=value end,
  ClearAllPoints=function(self) self.points={} end,
  SetPoint=function(self,point,...) self.points[point]=arg end,
  SetVertexColor=function(self,...) self.color=arg end,
  GetVertexColor=function(self) return unpack(self.color) end,
  Show=function(self) self.shown=true end,
  Hide=function(self) self.shown=false end,
 }
end
local function WithRegions(...)
 local regions=arg
 return {
  GetRegions=function() return unpack(regions) end,
  IsShown=function(self) return not self.hidden end,
  CreateTexture=function(_,_,layer)
   assert(layer=='BORDER')
   local overlay=Texture()
   table.insert(regions,overlay)
   return overlay
  end,
 }
end
local artPath='Interface\\AddOns\\RollFor\\assets\\og-loot-frame.tga'
local top,side,foot=Texture(artPath,0,73/512),Texture(artPath,261/512,303/512),Texture(artPath,501/512,1)
local portrait=Texture('Interface\\TargetingFrame\\TargetDead')
local title={
 color={1,.82,0,1},GetObjectType=function() return 'FontString' end,
 GetText=function() return 'Items' end,
 GetTextColor=function(self) return unpack(self.color) end,
 SetTextColor=function(self,...) self.color=arg end,
}
local row=WithRegions(side)
RollForLootFrameHeader=WithRegions(top,portrait,title)
RollForLootFrameFooter=WithRegions(foot)
RollForLootFrame={GetChildren=function() return row end,SetHeight=function() end}
local deferred
ShaguTweaks.hooksecurefunc=hooksecurefunc
ShaguTweaks.QueueFunction=function(callback) assert(not deferred); deferred=callback end
local function AfterLayout()
 local callback=assert(deferred)
 deferred=nil
 callback()
end
dummy.SetVertexColor=function() end
dummy.Show=function() end
dummy.SetScript=function(self,_,callback) self.event=callback end
local windowQuality=2
function GetNumLootItems() return 2 end
function LootSlotIsItem(slot) return slot==2 end
function GetLootSlotInfo(slot) assert(slot==2); return 'icon','Item',1,windowQuality end
loot:enable()
event='LOOT_OPENED'; dummy.event()
RollForLootFrame:SetHeight(60)
AfterLayout()
local overlay=top.stLootQualityOverlays[1]
assert(overlay.points.TOPLEFT[1]==top and overlay.stLootQualityHighlight and overlay.color[2]==1)
assert(overlay.uv[1]==65/512 and overlay.uv[3]==9/512 and overlay.uv[4]==14/512)
local portraitTop=top.stLootQualityOverlays[4]
local portraitBase=top.stLootQualityOverlays[11]
assert(portraitTop.shown and portraitTop.color[2]==1 and portraitTop.uv[2]==66/512)
assert(portraitBase.shown and portraitBase.uv[1]==19/512 and portraitBase.uv[2]==49/512)
assert(side.stLootQualityOverlays[1].shown and foot.stLootQualityOverlays[1].shown and title.color[2]==1)
assert(top.color[1]==.8 and top.color[2]==.62 and not portrait.stLootQualityOverlays)
top.uv[5]=.25
row.hidden=true
RollForLootFrame:SetHeight(30)
AfterLayout()
assert(top.stLootQualityOverlays[1]==overlay and overlay.uv[2]==.25 and not side.stLootQualityOverlays[1].shown)
windowQuality=1
event='LOOT_SLOT_CLEARED'; dummy.event()
assert(not overlay.shown and not portraitTop.shown and not portraitBase.shown)
assert(not foot.stLootQualityOverlays[1].shown and title.color[2]==.82)
assert(top.color[1]==.8 and top.color[2]==.62)
loot:disable()
RollForLootFrame:SetHeight(30)
assert(not deferred)
print('RollFor Loot Quality: cropped border overlays and the title follow rarity while the original artwork keeps its color')

-- Coalesce bursts through the native timer, with an idle fallback queue.
local x=assert(string.find(source,'  local sendMailRefreshPending',1,true))
local y=assert(string.find(source,'  local function PaintTradeSlot',x,true))
local calls,runs=0,0
local scheduled
API.timer=true
function API.Defer(callback) calls=calls+1; scheduled=callback end
function ShaguTweaks.QueueFunction(callback) calls=calls+1; scheduled=callback end
function RefreshSendMail() runs=runs+1 end
local visible=true
MailFrame={IsShown=function() return visible end}
local queue=assert(loadstring(string.sub(source,x,y-1)..'return QueueSendMailRefresh'))()
queue(); queue(); queue(); assert(calls==1 and runs==0)
scheduled(); assert(runs==1)
API.timer=false
queue(); queue(); assert(calls==2)
visible=false; scheduled(); assert(runs==1)
visible=true; queue(); scheduled(); assert(calls==3 and runs==2)
print('Mail refresh batching, native timer/fallback and hidden-window skip passed')

do
 local x=assert(string.find(source,'local enchantingItems',1,true))
 local y=assert(string.find(source,'local function Quality',x,true))
 local first=assert(string.find(source,'  local function RefreshCraft()',1,true))
 local last=assert(string.find(source,'  local function RefreshLoot()',first,true))
 local selected,painted=1
 local spells={7421,13380}
 CraftFrame={IsShown=function() return true end}
 CraftIcon={}
 function GetCraftSelectionIndex() return selected end
 function GetCraftSpellID(index) return spells[index] end
 function GetCraftNumReagents() return 0 end
 function SetVisualColor(button,id) assert(button==CraftIcon);painted=id end
 local craft=assert(loadstring('local _G=getfenv(0) '..string.sub(source,x,y-1)..string.sub(source,first,last-1)..'return RefreshCraft'))()
 craft();assert(painted==6218)
 selected=2;craft();assert(painted==nil)
 assert(not string.find(source,'GetItemLinkByName',1,true))
 print('Enchanting: recipes that make an item keep their rarity color and enchants look nothing up')
end
