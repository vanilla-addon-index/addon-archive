local root=(arg[1] or '.')..'/'
local f=assert(io.open(root..'mods/dark-ui-elements.lua'));local source=f:read('*a');f:close()
assert(loadstring(source))
local function Extract(first,last,suffix,prefix)
 local a=assert(string.find(source,first,1,true))
 local b=assert(string.find(source,last,a,true))
 return assert(loadstring((prefix or '')..string.sub(source,a,b-1)..suffix))()
end
local palette='local tint={r=.3,g=.3,b=.3,a=.9};local edge={r=.3,g=.3,b=.3,a=.9};'
ShaguTweaks={}
local darken=Extract('local function IsExcludedFrame','local ADDON_PREFIXES =','return DarkenFrame',
 palette..'local backgrounds,borders,regionskips={},{},{};')
local lock=Extract('local ADDON_PREFIXES =','local function LockTextureBorder','return LockBorder',palette)
local frame={stPreserveRarityColor=true,color={0,1,0,1}}
function frame:GetName() return 'MailAttachmentAudit' end
function frame:GetChildren() end
function frame:GetRegions() end
function frame:SetBackdropBorderColor(r,g,b,a) self.color={r,g,b,a} end
function frame:GetBackdropBorderColor() return unpack(self.color) end
lock(frame);assert(frame.color[2]==1)
darken(frame);assert(frame.color[1]==0 and frame.color[2]==1)
print('Recursive recoloring preserves marked rarity borders')

-- A newer client/mixin can expose non-string names during the UI tree walk.
-- A name used by another owner must not abort recoloring or module startup.
local continued = 0
local unnamed = {
 GetName=function() return {} end,
 GetChildren=function() return frame end,
 GetRegions=function() end,
 SetBackdropBorderColor=function() continued=continued+1 end,
}
darken(unnamed)
assert(continued==1 and frame.color[2]==1)
unnamed.GetName=function() return false end
darken(unnamed)
assert(continued==2)
print('Non-string frame names do not interrupt the recolor tree walk')

local excluded = Extract('local function IsExcludedFrame', '-- The Spellbook', 'return IsExcludedFrame')
local function Named(name)
 return { GetName = function() return name end }
end
for _, name in ipairs({ 'ReputationBar1AtWarCheck', 'ReputationBar15AtWarCheck' }) do
 local widget = Named(name)
 widget.GetRegions = function() error('Native artwork must be skipped') end
 assert(excluded(widget))
 darken(widget)
end
assert(not excluded(Named('ReputationBar15')))
assert(not excluded(Named('ArtisanFrame')))

local redraw=Extract('local function RedrawTitle','local function ShadeTitleBar','return RedrawTitle')
local title={text='Old title'}
function title:GetText() return self.text end
function title:SetText(text) self.text=text end
function title:SetFormattedText(format,value) self.text=string.format(format,value) end
function title:SetAlpha(value) self.alpha=value end
local holder={}
function holder:CreateFontString()
 return {SetAllPoints=function() end,SetText=function(self,text) self.text=text end}
end
local copy=redraw(holder,title)
title:SetFormattedText('New %s','title')
assert(title.text=='New title' and copy.text=='New title' and title.alpha==0)
title:SetText('Plain again');assert(copy.text=='Plain again')
print('Golden title copies track plain and formatted text')

local shadeNamedTitle, shadeMacroTitle = Extract('local function ShadeNamedTitle', 'local function ShadeTitleBars',
 'return ShadeNamedTitle, ShadeMacroTitle',
 'local STRIP_A = {72, -16, -60, -34};')
local finderTitle = {
 GetObjectType = function() return 'FontString' end,
 GetText = function() return 'Group Finder' end,
}
local finderArt = { GetObjectType = function() return 'Texture' end }
LFT_MINIMAP_TOOLTIP_LINE_1 = 'Group Finder'
LFTFrame = { GetRegions = function() return finderArt, finderTitle end }
local shadeColor = { r = .8, g = .63, b = .62 }
local shadeCount = 0
function ShadeTitleBar(window, strip, title, color)
 assert(window == LFTFrame and title == finderTitle and color == shadeColor)
 assert(strip[1] == 74 and strip[2] == -16 and strip[3] == -58 and strip[4] == -32)
 window.stTitleBar = true
 shadeCount = shadeCount + 1
end
local finderStrip = { 74, -16, -58, -32 }
shadeNamedTitle(LFTFrame, LFT_MINIMAP_TOOLTIP_LINE_1, finderStrip, shadeColor)
shadeNamedTitle(LFTFrame, LFT_MINIMAP_TOOLTIP_LINE_1, finderStrip, shadeColor)
assert(shadeCount == 1)

local macroLoaded
function HookAddonOrVariable(name, callback)
 assert(name == 'MacroFrame')
 macroLoaded = callback
end
CREATE_MACROS = 'Makros erstellen'
local macroTitle = {
 GetObjectType = function() return 'FontString' end,
 GetText = function() return CREATE_MACROS end,
}
function ShadeTitleBar(window, strip, title, color)
 assert(window == MacroFrame and title == macroTitle and color == shadeColor)
 assert(strip[1] == 72 and strip[2] == -16 and strip[3] == -60 and strip[4] == -34)
 window.stTitleBar = true
 shadeCount = shadeCount + 1
end
shadeMacroTitle(shadeColor)
assert(macroLoaded and shadeCount == 1)
MacroFrame = { GetRegions = function() return finderTitle, finderArt, macroTitle end }
macroLoaded()
shadeMacroTitle(shadeColor)
assert(shadeCount == 2)

local shadeWorldMap = Extract('local function ShadeWorldMapTitle', 'local function ShadeTitleBars',
 'return ShadeWorldMapTitle')
local mapShades, mapHooks = {}, {}
local function MakeMapShade()
 local shade = { shown = true }
 function shade:ClearAllPoints() end
 function shade:SetPoint(...) self[arg[1]] = arg end
 function shade:Hide() self.shown = false end
 function shade:Show() self.shown = true end
 table.insert(mapShades, shade)
 return shade
end
WorldMapFrame, WorldMapFrameTitle = {}, {}
function ShadeTitleBar(frame, _, nativeTitle)
 assert(frame == WorldMapFrame and nativeTitle == WorldMapFrameTitle)
 local bar = { shade = MakeMapShade(), title = { shown = true } }
 frame.stTitleBar = bar
 return bar
end
Shade = MakeMapShade
function PlaceStrip(shade, frame, strip)
 shade:SetPoint('TOPLEFT', frame, 'TOPLEFT', strip[1], strip[2])
 shade:SetPoint('BOTTOMRIGHT', frame, 'TOPRIGHT', strip[3], strip[4])
end
function ShaguTweaks.hooksecurefunc(name, callback) mapHooks[name] = callback end
function ShaguTweaks.HookScript(_, name, callback) mapHooks[name] = callback end
local function CheckMapShades(shown)
 assert(table.getn(mapShades) == 20 and WorldMapFrame.stTitleBar.title.shown)
 for index = 1, 19 do assert(mapShades[index].shown == shown) end
 assert(mapShades[20].shown == not shown)
end
WORLDMAP_WINDOWED = 1
shadeWorldMap({})
CheckMapShades(false)
assert(mapShades[20].TOPLEFT[2] == WorldMapFrame and mapShades[20].TOPLEFT[3] == 'TOPLEFT')
assert(mapShades[20].BOTTOMRIGHT[3] == 'TOPRIGHT' and mapShades[20].BOTTOMRIGHT[4] == -45)
WORLDMAP_WINDOWED = 0
mapHooks.WorldMapFrame_Maximize()
CheckMapShades(true)
WORLDMAP_WINDOWED = 1
mapHooks.WorldMapFrame_Minimize()
mapHooks.OnShow()
shadeWorldMap({})
CheckMapShades(false)
print('Golden world map shade follows maximize and minimize with the title still visible')

local restore=Extract('local function RestoreMailParchment','module.enable =','return RestoreMailParchment')
local made=0
function ShaguTweaks.HookScript(object,event,callback) object[event]=callback end
local function noop() end
InboxFrame={CreateTexture=function()
 made=made+1
 return {SetTexture=noop,SetVertexColor=noop,SetTexCoord=noop,SetWidth=noop,SetHeight=noop,SetPoint=noop}
end}
MailFrameTopLeft=nil;MailFrameTopRight=nil;MailFrameBotLeft=nil;MailFrameBotRight=nil
restore();assert(not InboxFrame.stOriginalParchment and made==0 and InboxFrame.OnShow)
local width=0
MailFrameTopLeft={GetTexture=function() return 'LateTile' end,GetWidth=function() return width end,GetHeight=function() return 256 end}
local function tile() return {GetTexture=function() return 'NativeTile' end,GetWidth=function() return 256 end,GetHeight=function() return 256 end} end
MailFrameTopRight=tile();MailFrameBotLeft=tile();MailFrameBotRight=tile()
InboxFrame.OnShow();assert(made==3 and not InboxFrame.stOriginalParchment)
local right=InboxFrame.stParchmentTiles[2]
width=256;InboxFrame.OnShow();assert(made==4 and InboxFrame.stOriginalParchment)
assert(InboxFrame.stParchmentTiles[2]==right)
restore();InboxFrame.OnShow();assert(made==4)
-- Transparent/common rarity borders must retain their exact color and alpha.
frame.color={1,1,1,.4};darken(frame);assert(frame.color[1]==1 and frame.color[4]==.4)
frame.stPreserveRarityColor=nil;darken(frame);assert(frame.color[1]==.3)
print('Mail parchment: absent/zero-size tiles retry on show, partial pieces reused, completed initialization idempotent')
local blocked=Extract('local PATH_CACHE_LIMIT =','local function AddSpecialBackground','return IsBlacklisted',
 'local blacklist={StationeryTest=true};local whitelist={};')
for _,path in ipairs({'Interface\\Stationery\\Stationery_Illidan','Interface\\Stationery\\StationeryTest1','interface\\stationery\\custom'}) do
 local paper={GetName=function() return 'Paper' end,GetTexture=function() return path end}
 assert(blocked(paper))
end
assert(blocked({GetName=function() return 'StationeryBackgroundRight' end,GetTexture=function() return 'CustomPaper' end}))
assert(blocked({GetName=function() end, GetTexture=function() return 'Interface\\FrameXML\\LFT\\images\\ui-lfg-portrait' end}))
assert(not blocked({GetName=function() end, GetTexture=function() return 'Interface\\FrameXML\\LFT\\images\\ui-lfg-frame' end}))
-- Exercise the real traversal with an already-assigned stationery texture.
IsBlacklisted=blocked
IsSlotArtwork=Extract('local function IsSlotArtwork','local function TintSlotBorder','return IsSlotArtwork')
local function Texture(path, vertexColor)
 return {
  GetName=function() end, GetTexture=function() return path end,
  GetObjectType=function() return 'Texture' end, SetVertexColor=vertexColor,
 }
end
local atlasPath = 'Interface\\FrameGeneral\\UIFrameMetal'
local function KeepFillColor() error('ClassicAPI owns its Options background fill colors') end
local settingsBackground = {
 BottomLeft = Texture(atlasPath, KeepFillColor),
 BottomRight = Texture(atlasPath, KeepFillColor),
 SetBackdropBorderColor = function() end,
}
function settingsBackground:GetRegions() return self.BottomLeft, self.BottomRight end
local trimTint
local settingsChrome = {
 BottomLeftCorner = Texture(atlasPath, function(_, r, g, b, a) trimTint = {r, g, b, a} end),
 SetBackdropBorderColor = function() end,
}
function settingsChrome:GetRegions() return self.BottomLeftCorner end
SettingsPanel = { Bg = settingsBackground, NineSlice = settingsChrome }
local settingsRoot = { GetChildren = function() return settingsBackground, settingsChrome end }
darken(settingsRoot, 1, .78, .4, 1)
assert(trimTint[2] == .78 and trimTint[4] == 1)
SettingsPanel = nil
AdvancedSettingsGUI = { Bg = settingsBackground, NineSlice = settingsChrome }
darken(settingsRoot)
assert(trimTint[1] == .3 and trimTint[4] == .9)
AdvancedSettingsGUI = nil
print('ClassicAPI Options: both palettes preserve the background corner fills and recolor the border')

local function KeepRankColor() error('Artisan owns its rank fill and background colors') end
local rankFill = Texture('Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar', KeepRankColor)
local rankBackground = Texture('Solid Texture', KeepRankColor)
local rankBorderTint
local rankBorder = Texture('Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder',
 function(_, r) rankBorderTint = r end)
local rank = Named('ArtisanRankFrame')
local rankBorderButton = Named('ArtisanRankFrameBorder')
rank.GetChildren = function() return rankBorderButton end
rank.GetRegions = function() return rankFill, rankBackground end
rankBorderButton.GetRegions = function() return rankBorder end
rank.SetBackdropBorderColor = function() end
rankBorderButton.SetBackdropBorderColor = function() end
darken(rank)
assert(rankBorderTint == .3)
local paper={GetName=function() return 'StationeryBackgroundLeft' end,
 GetTexture=function() return 'Interface\\Stationery\\Stationery_Default' end,
 GetObjectType=function() return 'Texture' end,GetBlendMode=function() return 'BLEND' end,
 SetVertexColor=function() error('Recursive recoloring must not tint stationery') end}
frame.GetRegions=function() return paper end
darken(frame);darken(frame)
for _,path in ipairs({'Interface\\QuestFrame\\UI-QuestLog-Empty-TopLeft','Interface\\QuestFrame\\UI-QuestLog-Empty-BotRight'}) do
 assert(blocked({GetName=function() return nil end,GetTexture=function() return path end}))
end
assert(not string.find(source,'["^QuestLogDetailScrollFrame$"]',1,true))
assert(not string.find(source,'["^EmptyQuestLogFrame$"]',1,true))
print('Send-mail stationery and empty quest-log artwork are excluded from tinting; replacement quest-log stationery removed')
local restoreLog=Extract('local function RestoreQuestLogParchment','local function DarkenFrame','return RestoreQuestLogParchment')
local regions={}
local textureMethods={}
function textureMethods:GetTexture() return self.path end
function textureMethods:GetWidth() return self.width end
function textureMethods:GetHeight() return self.height end
function textureMethods:SetTexture(v) self.path=v end
function textureMethods:SetWidth(v) self.width=v end
function textureMethods:SetHeight(v) self.height=v end
function textureMethods:SetPoint(...) self.point=arg end
function textureMethods:SetTexCoord(...) self.coords=arg end
function textureMethods:SetVertexColor(...) self.color=arg end
local function native(path,width,height)
 local t=setmetatable({path=path,width=width,height=height},{__index=textureMethods})
 table.insert(regions,t);return t
end
local left=native('Interface\\QuestFrame\\UI-QuestLog-Left',512,512)
local right=native('Interface\\QuestFrame\\UI-QuestLog-Right',256,512)
local log={GetName=function() return 'QuestLogFrame' end,GetRegions=function() return unpack(regions) end}
function log:CreateTexture(_,layer) assert(layer=='OVERLAY');return native() end
restoreLog(log)
assert(table.getn(regions)==5 and table.getn(left.stQuestLogCrops)==2 and table.getn(right.stQuestLogCrops)==1)
local paper=left.stQuestLogCrops[2]
assert(paper.path==left.path and paper.width==164 and paper.height==382 and paper.point[4]==348)
assert(paper.coords[1]==348/512 and paper.color[4]==1 and paper.stOriginalQuestPaper)
assert(right.stQuestLogCrops[1].width==136 and right.stQuestLogCrops[1].height==382)
assert(left.stQuestLogCrops[1].width==301 and left.stQuestLogCrops[1].height==362)
restoreLog(log);assert(table.getn(regions)==5)
print('Native Turtle quest log: original list/paper textures, torn-edge crops, white opaque fills and idempotent reuse')

local function CheckDefaultRollPalette(dark)
 local colors = dark and palette or
   'local tint={r=1,g=.78,b=.4,a=1};local edge={r=.8,g=.62,b=.32,a=1};'
 local recolor = Extract('local function RecolorDefaultRollFrames', 'local function Apply(', 'return RecolorDefaultRollFrames', colors)
 GROUP_LOOT_BACKDROP = {}
 local stock, goldBackdrop = { visible = true }, {}
 NUM_GROUP_LOOT_FRAMES, GroupLootFrame1 = 4, stock
 function stock:IsShown() return self.visible end
 function stock:SetBackdrop(value) self.backdrop = value end
 function stock:SetBackdropColor(...) self.fill = arg end
 function stock:SetBackdropBorderColor(...) self.border = arg end
 local function texture()
  return {
   SetTexture = function(self,value) self.path = value end,
   SetVertexColor = function(self,...) self.color = arg end,
   SetDesaturated = function(self,value) self.desaturated = value end,
   IsShown = function(self) return self.visible end,
  }
 end
 GroupLootFrame1Corner = texture()
 GroupLootFrame1Decoration = texture()
 GroupLootFrame1SlotTexture = texture()
 GroupLootFrame1NameFrame = texture()
 local function NativeShow(bop)
  stock.backdrop, stock.border, stock.fill = bop and goldBackdrop or GROUP_LOOT_BACKDROP, {1,1,1,1}, nil
  GroupLootFrame1Decoration.visible = bop
  GroupLootFrame1Corner.path = bop and 'GoldCorner' or 'Corner'
 end
 NativeShow(true)
 recolor(dark)
 local expected = dark and .3 or .8
 assert(stock.backdrop == GROUP_LOOT_BACKDROP and stock.border[1] == expected)
 assert(GroupLootFrame1Decoration.visible and GroupLootFrame1Decoration.desaturated)
 assert(GroupLootFrame1Corner.color[1] == expected and (stock.fill ~= nil) == dark)
 NativeShow(false)
 stock.OnShow()
 assert(stock.border[1] == expected and GroupLootFrame1Corner.path == 'Corner')
 assert(not GroupLootFrame1Decoration.visible)
 NativeShow(true)
 stock.OnShow()
 assert(stock.border[1] == expected and stock.backdrop == GROUP_LOOT_BACKDROP)
 assert(GroupLootFrame1Decoration.visible and GroupLootFrame1Decoration.color[1] == expected)
end
CheckDefaultRollPalette(false)
CheckDefaultRollPalette(true)
print('Default roll frames restore Golden and Darkened palettes after each BoE and BoP show')
