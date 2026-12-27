local f=assert(io.open((arg[1] or '.') .. '/mods/dark-ui-elements.lua','r'))
local source=f:read('*a'); f:close(); assert(loadstring(source))
local first=assert(string.find(source,'local ADDON_PREFIXES =',1,true))
local last=assert(string.find(source,'local function LockTextureBorder',first,true))
edge={r=.8,g=.62,b=.32}
local names,lock=assert(loadstring(string.sub(source,first,last-1)..'return {IsAddonFrameName, LockBorder}'))()
local matches=names[1]; local lock=names[2]
assert(not matches({}) and not matches(false) and not matches(123))
assert(matches('MailAttachment1')); assert(matches('MailAttachment21')); assert(matches('SendMailPackageButton')); assert(matches('aux_frame')); assert(matches('aux_frameBorder')); assert(matches('AuxCraftWindow')); assert(matches('AuxCraftDragOutline')); assert(matches('AuxDragOutline')); assert(not matches('UnrelatedWindow'))
local frame={r=.6,g=.6,b=.6,a=1}
function frame:SetBackdropBorderColor(r,g,b,a) self.r,self.g,self.b,self.a=r,g,b,a end
function frame:GetBackdropBorderColor() return self.r,self.g,self.b,self.a end
function frame:SetBackdrop(b) self.backdrop=b end
lock(frame); assert(frame.r==edge.r and frame.g==edge.g and frame.b==edge.b)
frame:SetBackdropBorderColor(0,1,0,1); assert(frame.r==0 and frame.g==1 and frame.b==0)
frame:SetBackdrop({edgeFile='border'}); assert(frame.r==edge.r)
frame:SetBackdropBorderColor(.6,.6,.6,.5); assert(frame.r==edge.r and frame.a==.5)
print('Lua 5.0: syntax, aux/AuxCraft recognition, palette persistence and quality colors passed')
-- Preserve an item's exact rarity color, including common white and alpha,
-- when another addon reapplies its backdrop after our palette hook.
frame.stPreserveRarityColor=true
frame:SetBackdropBorderColor(1,1,1,.8)
frame:SetBackdrop({edgeFile='replacement'})
assert(frame.r==1 and frame.g==1 and frame.b==1 and frame.a==.8)
frame:SetBackdropBorderColor(0,1,0,.6)
frame:SetBackdrop({edgeFile='replacement'})
assert(frame.r==0 and frame.g==1 and frame.b==0 and frame.a==.6)
print('Rarity preservation across backdrop resets passed')
-- Loading the palette module with both options disabled must not install
-- border hooks, create frames, or alter TrinketMenu's own gray frame border.
local paletteModules={}
ShaguTweaks={T=setmetatable({},{__index=function(t,k) return k end})}
function ShaguTweaks.GetGlobalEnv() return _G end
function ShaguTweaks.GetExpansion() return 'vanilla' end
function ShaguTweaks:register(module) paletteModules[module.title]=module; return module end
QuestLogDetailScrollChildFrame={GetWidth=function() return 100 end,GetHeight=function() return 100 end}
local writes=0
local originalSetter=function() writes=writes+1 end
TrinketMenu_MainFrame={SetBackdropBorderColor=originalSetter}
function CreateFrame() error('Disabled palettes must not create a frame') end
function ShaguTweaks.HookAddonOrVariable() error('Disabled palettes must not install addon hooks') end
ShaguTweaks_config={['Bronze']=0,['Dark']=0}
dofile((arg[1] or '.')..'/mods/dark-ui-elements.lua')
assert(paletteModules.Bronze and paletteModules.Dark)
local bronze = paletteModules.Bronze.config
for _, key in ipairs({ "goldmode.color", "goldmode.border" }) do
  local color = bronze[key]
  assert(color.r == .95 and color.g == .68 and color.b == .35 and color.a == 1)
end
local minimap = bronze["goldmode.minimap"]
assert(minimap.r == 1 and minimap.g == .71 and minimap.b == .34 and minimap.a == 1)
assert(not ShaguTweaks.UIBorder and not ShaguTweaks.UITint and not ShaguTweaks.MinimapBorderColor)
assert(writes==0 and TrinketMenu_MainFrame.SetBackdropBorderColor==originalSetter)
print('Default UI: disabled palettes leave TrinketMenu border setters and colors untouched')
-- An enabled palette must also skip TrinketMenu, including anonymous children
-- reached by recursive scanning and generic minimap recoloring.
local start=assert(string.find(source,'local function IsExcludedFrame',1,true))
local finish=assert(string.find(source,'local function LockAddonFrames',start,true))
local prefix='local tint={r=1,g=.78,b=.4,a=1}; local edge={r=.8,g=.62,b=.32,a=1}; local backgrounds,borders={},{}; '
local helpers=assert(loadstring(prefix..string.sub(source,start,finish-1)..'return {DarkenFrame,LockTree,FindAddonFrames,TintMinimapButton}'))()
local probe={GetName=function() return 'TrinketMenu_MainFrame' end}
function probe:GetChildren() error('TrinketMenu descendants must not be scanned') end
function probe:GetRegions() error('TrinketMenu textures must not be scanned') end
function probe:SetBackdropBorderColor() error('TrinketMenu border must not be recolored') end
local parent={GetName=function() return 'UIParent' end,GetChildren=function() return probe end}
helpers[1](parent)
helpers[2](probe)
helpers[3](parent)
helpers[4](probe)
assert(not matches('TrinketMenu_MainFrame'))
print('Active palettes: TrinketMenu recursive, persistent-hook and minimap recoloring paths are excluded')

local function texture(path)
  return { GetTexture = function() return path end,
    SetVertexColor = function(self, r, g, b) self.color = {r, g, b} end }
end
ShaguTweaks.MinimapBorderColor = minimap
local function AssertMinimapTint(color)
  assert(color[1] == minimap.r and color[2] == minimap.g and color[3] == minimap.b)
end

MinimapBorder = texture("Interface\\Minimap\\UI-Minimap-Border")
MinimapBorder.GetObjectType = function() return "Texture" end
local squareBorder = {
  GetRegions = function() return MinimapBorder end,
  SetBackdropBorderColor = function(self, r, g, b) self.color = {r, g, b} end,
}
Minimap = { border = squareBorder }
helpers[1](squareBorder)
AssertMinimapTint(MinimapBorder.color)
AssertMinimapTint(squareBorder.color)

for _, name in ipairs({"ActionBarProfiles_IconFrame", "TrinketMenu_IconFrame", "OutfitterMinimapButton"}) do
  local normal, pressed = texture("AddonIcon"), texture("AddonIconPressed")
  local overlay, created = texture(), 0
  overlay.SetTexture = function(self, path) self.path = path end
  overlay.SetPoint = function() end
  overlay.SetTexCoord = function(self, ...) self.coords = arg end
  overlay.SetWidth = function(self, value) self.width = value end
  overlay.SetHeight = function() end
  local button = {
    GetName = function() return name end,
    GetNormalTexture = function() return normal end,
    GetPushedTexture = function() return pressed end,
    GetRegions = function() return normal, pressed end,
    CreateTexture = function(_, _, layer)
      assert(layer == "OVERLAY")
      created = created + 1
      return overlay
    end,
  }
  if name == "ActionBarProfiles_IconFrame" then
    normal.GetParent = function() return button end
    normal.SetDrawLayer = function(self, layer) self.layer = layer end
    ActionBarProfiles_IconTexture = normal
  end
  helpers[1](button)
  helpers[4](button)
  helpers[4](button)
  assert(not normal.color and not pressed.color and created == 1)
  assert(overlay.path == "Interface\\Minimap\\MiniMap-TrackingBorder")
  AssertMinimapTint(overlay.color)
  if name == "ActionBarProfiles_IconFrame" then
    assert(normal.layer == "ARTWORK" and overlay.width == 32 and overlay.coords[2] == 40/64)
  end
end
for _, name in ipairs({"DucielPerfMinimapButton", "AtlasCFMMinimapButton"}) do
  local icon = texture("Interface\\Icons\\INV_Misc_Gear_01")
  local rim = texture("Interface\\Minimap\\MiniMap-TrackingBorder")
  helpers[4]({GetName = function() return name end, GetRegions = function() return icon, rim end})
  assert(not icon.color)
  AssertMinimapTint(rim.color)
end
print("Bronze: minimap rims use the minimap tint for native, square, and addon button borders")


local function CheckReadoutBorders(config, palette, r, g, b, a)
  local root = (arg[1] or ".") .. "/"
  local env = dofile(root .. "tests/fixtures/module_mock.lua")()
  local modules = {}
  function env.ShaguTweaks:register(module)
    modules[module.title] = module
    return module
  end
  local createFrame = env.CreateFrame
  function env.CreateFrame(kind, name, parent)
    local frame = createFrame(kind, name, parent)
    frame.CreateFontString = function() return createFrame("FontString") end
    frame.SetBackdropBorderColor = function(self, red, green, blue, alpha)
      self.border = { red, green, blue, alpha }
    end
    return frame
  end
  env.ShaguTweaks_config, env.ShaguTweaks.UIBorder = config, palette
  env.TOOLTIP_DEFAULT_COLOR = { r = .6, g = .6, b = .6 }
  env.GetFramerate = function() return 60 end
  env.GetNetStats = function() return 0, 0, 30 end
  env.floor, env.mod, env.format, env.date = math.floor, math.mod, string.format, os.date
  env.C_Timer = { After = function() end, NewTicker = function() return {} end }
  env.Load(root .. "mods/minimap-clock.lua")
  env.Load(root .. "mods/minimap-framerate-latency.lua")
  modules["Minimap Clock"]:enable()
  modules["Minimap Framerate & Latency"]:enable()

  for _, readout in ipairs({ env.MinimapClock, env.MinimapTimer, env.ShaguTweaksMinimapFPS, env.ShaguTweaksMinimapLatency }) do
    local border = readout.border
    assert(border[1] == r and border[2] == g and border[3] == b and border[4] == a)
  end
end
CheckReadoutBorders({}, nil, .9, .8, .5, 1)
CheckReadoutBorders({ ["Minimap Silver Border"] = 1 }, nil, .6, .6, .6, 1)
CheckReadoutBorders({ Dark = 1 }, paletteModules.Dark.config["darkmode.color"], .3, .3, .3, .9)
CheckReadoutBorders({ Bronze = 1 }, bronze["goldmode.border"], .95, .68, .35, 1)
print("Minimap readouts: clock, timer, FPS, and latency share the selected border palette")


local function CheckBorderOverride(theme, choice, expected, expectedTint)
  local root = (arg[1] or ".") .. "/"
  local env = dofile(root .. "tests/fixtures/module_mock.lua")()
  local modules = {}
  function env.ShaguTweaks:register(module)
    modules[module.title] = module
    return module
  end
  env.ShaguTweaks.GetExpansion = function() return "vanilla" end
  env.ShaguTweaks.HookAddonOrVariable = function() end
  env.ShaguTweaks.libnameplate = { OnInit = {}, OnShow = {} }
  env.NUM_ACTIONBAR_BUTTONS = 0
  env.TOOLTIP_DEFAULT_COLOR = { r = .7, g = .7, b = .7 }
  env.TOOLTIP_DEFAULT_BACKGROUND_COLOR = {}
  env.RAID_CLASS_COLORS = { PALADIN = { r = .96, g = .55, b = .73 } }
  env.UnitClass = function(unit) assert(unit == "player"); return "Paladin", "PALADIN" end
  env.UIParent = env.CreateFrame("Frame", "UIParent")
  env.Minimap = env.CreateFrame("Frame", "Minimap")
  local artwork = texture("Interface\\FrameXML\\PanelArt")
  local castRim = texture("Interface\\CastingBar\\UI-CastingBar-Border")
  local rarityGlow = texture("Interface\\CastingBar\\UI-CastingBar-Border")
  rarityGlow.stLootQualityHighlight = true
  local playerRim = texture("Interface\\TargetingFrame\\UI-TargetingFrame")
  local targetRim = texture("Interface\\TargetingFrame\\UI-TargetingFrame-Elite.blp")
  local partyRim = texture("Interface\\TargetingFrame\\UI-PartyFrame")
  local petRim = texture("Interface\\TargetingFrame\\UI-SmallTargetingFrame")
  local smallRim = texture("Interface\\TargetingFrame\\UI-TargetofTargetFrame")
  local healthFill = texture("Interface\\TargetingFrame\\UI-StatusBar")
  function healthFill:SetVertexColor() error("The health fill must keep its own color") end
  local regions = { artwork, castRim, rarityGlow, playerRim, targetRim, partyRim, petRim, smallRim, healthFill }
  for _, region in ipairs(regions) do
    region.GetObjectType = function() return "Texture" end
    region.GetName = function() end
    region.SetDesaturated = function(self, value) self.desaturated = value end
  end
  env.PlayerFrameTexture, env.TargetFrameTexture = playerRim, targetRim
  function targetRim:GetTexture() return self.path end
  function targetRim:SetTexture(path)
    self.path, self.color, self.desaturated = path, nil, nil
  end
  targetRim.path = "Interface\\TargetingFrame\\UI-TargetingFrame-Elite.blp"
  function env.ShaguTweaks.hooksecurefunc(object, key, callback)
    if not object or type(object[key]) ~= "function" then return end
    local original = object[key]
    object[key] = function(self, value) original(self, value); callback(self, value) end
  end
  env.UIParent.GetRegions = function() return unpack(regions) end
  env.UIParent.SetBackdropBorderColor = function(self, r, g, b, a) self.border = { r, g, b, a } end

  env.Load(root .. "mods/dark-ui-elements.lua")
  env.ShaguTweaks.ModernClassColors = { PALADIN = { r = .2, g = .3, b = .4 } }
  env.RAID_CLASS_COLORS.PALADIN.g = .1
  env.ShaguTweaks_config = { uiBorder = choice, [theme] = 1 }
  modules["UI Border"]:enable()
  if modules[theme] then modules[theme]:enable() end

  local color = env.ShaguTweaks.UIBorder
  if not expected then assert(not color and not artwork.color); return end
  assert(color.r == expected[1] and color.g == expected[2] and color.b == expected[3])
  assert(env.UIParent.border[2] == expected[2] and env.TOOLTIP_DEFAULT_COLOR.g == expected[2])
  assert(not rarityGlow.color)
  if choice ~= "disabled" then
    assert(env.ShaguTweaks.MinimapBorderColor == color and castRim.desaturated and castRim.color[2] == expected[2])
    for _, rim in ipairs({ playerRim, targetRim, partyRim, petRim, smallRim }) do
      assert(rim.desaturated and rim.color[2] == expected[2])
    end
    targetRim:SetTexture("Interface\\AddOns\\ShaguTweaks-master\\img\\UI-TargetingFrame-Rare.tga")
    assert(targetRim.desaturated and targetRim.color[2] == expected[2])
    targetRim:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame")
    assert(targetRim.desaturated and targetRim.color[2] == expected[2])
    targetRim:SetTexture("Interface\\AddOns\\CustomFrames\\Portrait")
    assert(not targetRim.desaturated and not targetRim.color)
  else
    assert(not targetRim.desaturated and not targetRim.color)
  end
  if expectedTint then assert(artwork.color[2] == expectedTint)
  else assert(not artwork.color and not env.ShaguTweaks.UITint) end
  if theme == "Dark" then assert(env.TOOLTIP_DEFAULT_BACKGROUND_COLOR.g == .3) end
end

CheckBorderOverride("Default", "disabled")
CheckBorderOverride("Default", "silver", { .7, .7, .7 })
CheckBorderOverride("Default", "dark", { .3, .3, .3 })
CheckBorderOverride("Default", "bronze", { .95, .68, .35 })
CheckBorderOverride("Default", "gold", { .88, .74, .30 })
CheckBorderOverride("Dark", "class", { .96, .55, .73 }, .3)
CheckBorderOverride("Bronze", "silver", { .7, .7, .7 }, .68)
CheckBorderOverride("Bronze", "disabled", { .95, .68, .35 }, .68)
print("UI Border: independent palettes preserve frame artwork and use the original player class color")
