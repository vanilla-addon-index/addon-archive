local root=(arg[1] or '.') .. '/'
local function noop() end
local methods={}
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:GetScript(k) return self.scripts[k] end
function methods:SetText(v) self.text=v; if self.scripts.OnTextChanged then local old=this; this=self; self.scripts.OnTextChanged(); this=old end end
function methods:GetText() return self.text or '' end
function methods:GetStringWidth() return string.len(self:GetText()) * 6 end
function methods:Show() self.visible=true end
function methods:Hide() self.visible=false end
function methods:IsShown() return self.visible end
function methods:SetWidth(v) self.width=v end
function methods:SetHeight(v) self.height=v end
function methods:SetPoint(...) self.point=arg end
function methods:GetWidth() return self.width or 500 end
function methods:GetHeight() return self.height or 900 end
function methods:GetScale() return 1 end
function methods:GetFrameLevel() return 1 end
function methods:SetFocus() self.focused=true end
function methods:ClearFocus() self.focused=false end
function methods:HighlightText() self.selected=true end
function methods:SetVertexColor(r,g,b,a) self.color={r,g,b,a} end
function methods:SetTexCoord(...) self.texCoord=arg end
local atlasTextures={}
function methods:SetAtlas(atlas, useAtlasSize)
 self.atlas=atlas; self.useAtlasSize=useAtlasSize
 atlasTextures[atlas]=self
end
function methods:SetVerticalScroll(value) self.scrollOffset=value end
function methods:GetVerticalScroll() return self.scrollOffset or 0 end
function methods:SetScrollPercentage(value) self.scrollPercentage=value; if self.scrollCallback then self.scrollCallback() end end
function methods:GetScrollPercentage() return self.scrollPercentage or 0 end
function methods:RegisterCallback(event, callback) assert(event=='OnScroll'); self.scrollCallback=callback end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
function methods:SetValue(v) self.value=v; if self.scripts.OnValueChanged then local old=this; this=self; self.scripts.OnValueChanged(); this=old end end
function methods:GetValue() return self.value end
function methods:CreateFontString(_, _, font)
 local label=CreateFrame()
 label.font=font
 return label
end
function methods:CreateTexture() return CreateFrame() end
local made, modernBar, nativeSearchChanges, nativeTab=0,nil,0,nil
function CreateFrame(kind,name,parent,template)
 made=made+1
 local f=setmetatable({scripts={},visible=true,template=template},{__index=function(t,k) if methods[k] then return methods[k] elseif string.find(k,'^[A-Z]') then return noop end end})
 if name then _G[name]=f end
 if name and template=='OptionsCheckButtonTemplate' then _G[name..'Text']=CreateFrame() end
 if name and template=='OptionsSliderTemplate' then
  for _,suffix in ipairs({'Text','High','Low'}) do _G[name..suffix]=CreateFrame() end
 end
 if template=='MinimalSliderWithSteppersTemplate' then
  f.Slider=CreateFrame('Slider'); f.RightText=CreateFrame()
  f.RegisterCallback=function(self,key,callback,owner)
   assert(key=='OnValueChanged'); self.callback,self.owner=callback,owner
  end
  f.SetValue=function(self,value)
   self.value=value; self.RightText:SetText(self.formatters[1](value))
   if self.callback then self.callback(self.owner,value) end
  end
  f.Init=function(self,value,min,max,steps,formatters)
   self.min,self.max,self.steps,self.formatters=min,max,steps,formatters
   self:SetValue(value)
  end
 end
 if name and template=='UIPanelScrollFrameTemplate' then _G[name..'ScrollBar']=CreateFrame() end
 if template=='MinimalScrollBar' then modernBar=f end
 if template=='SettingsFrameTemplate' then
  f.NineSlice={ Text=CreateFrame() }
  f.ClosePanelButton=CreateFrame()
 end
 if template=='MinimalTabTemplate' then
  nativeTab=f
  f.Text=CreateFrame()
  f.SetSelected=function(self, selected) self.selected=selected end
 end
 if template=='ClassicAPISearchBoxTemplate' then
  f:SetScript('OnTextChanged', function(self)
   assert(self==f)
   nativeSearchChanges=nativeSearchChanges+1
  end)
 end
 if template=='SettingsDropdownWithButtonsTemplate' then
  local dropdown=CreateFrame()
  f.Dropdown=dropdown
  f.UpdateSteppers=function(self)
   self.canDecrement=dropdown.selected>1
   self.canIncrement=dropdown.selected<table.getn(dropdown.description.options)
  end
  function dropdown:SetupMenu(build)
   local menu={options={}}
   function menu:CreateHighlightRadio(label, isSelected, select, value)
    self.options[value]={label=label, isSelected=isSelected, select=select}
   end
   build(self,menu)
   self.description=menu
  end
  function dropdown:GetMenuDescription() return self.description end
  function dropdown:UpdateToMenuSelections(menu)
   for value, option in ipairs(menu.options) do
    if option.isSelected(value) then self.selected=value; self.text=option.label; return end
   end
  end
  function dropdown:SignalUpdate()
   self:UpdateToMenuSelections(self.description)
   f:UpdateSteppers()
  end
  local function pick(value)
   dropdown.description.options[value].select(value)
   dropdown:UpdateToMenuSelections(dropdown.description)
  end
  f.IncrementButton=CreateFrame()
  f.IncrementButton:SetScript('OnClick', function()
   if f.canIncrement then pick(dropdown.selected+1) end
  end)
  f.DecrementButton=CreateFrame()
  f.DecrementButton:SetScript('OnClick', function()
   if f.canDecrement then pick(dropdown.selected-1) end
  end)
 end
 if name and template=='UIDropDownMenuTemplate' then
  for _,suffix in ipairs({'Left','Middle','Right','Button'}) do _G[name..suffix]=CreateFrame() end
 end
 return f
end
UIParent=CreateFrame(); GameMenuFrame=CreateFrame(); GameMenuButtonUIOptions=CreateFrame(); GameMenuButtonKeybindings=CreateFrame(); GameTooltip=CreateFrame()
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:IsOwned(owner) return self.owner==owner end
function GameTooltip:AddLine(text) self.description=text end
UIParent:SetWidth(1024)
UISpecialFrames={}; DEFAULTS='Defaults'; OKAY='Okay'; CANCEL='Cancel'; CLOSE='Close'
ShowUIPanel=noop; HideUIPanel=noop; UpdateMicroButtons=noop
local reloaded=false
function ReloadUI() reloaded=true end
Minimap=CreateFrame()
MinimalSliderWithSteppersMixin={Label={Right=1},Event={OnValueChanged='OnValueChanged'}}
ShaguTweaks={T=setmetatable({},{__index=function(t,k) return k end}),mods={}}
function ShaguTweaks.GetGlobalEnv() return _G end
function ShaguTweaks:GetExpansion() return 'vanilla' end
function ShaguTweaks.HookScript(frame, name, callback)
 local previous=frame:GetScript(name)
 frame:SetScript(name, function()
  if previous then previous() end
  callback()
 end)
end
local helpers=assert(io.open(root..'helpers.lua'))
local source=helpers:read('*a');helpers:close()
local first=assert(string.find(source,'local function __genOrderedIndex',1,true))
local last=assert(string.find(source,'local function LegacyItemIDFromLink',first,true))
assert(loadstring(string.sub(source,first,last-1)))()
local function add(title,category,description,sliders)
 ShaguTweaks.mods[title]={title=title,category=category,description=description,sliders=sliders,expansions={vanilla=true}}
end
add('Other Interface','Interface','Another interface feature')
add('Hide Player Frame Resources','Unit Frames','Hides native resources')
add('Hide Player Name','Unit Frames','Hides native name')
ShaguTweaks.mods['Hide Player Name'].requires={'Hide Player Frame Resources'}
add('Item Rarity Borders','Loot & Items','Colors mail and trade items')
add('Range Color','Action Bar','Shows distance',{{key='range.delay',label='Update interval',min=1,max=10,default=3}})
add('General Option','General','First category')
add('Z Minimap Option','Minimap & World Map','Minimap setting')
ShaguTweaks.mods['Z Minimap Option'].section='Minimap'
add('A World Map Option','Minimap & World Map','World map setting')
ShaguTweaks.mods['A World Map Option'].section='World Map'
for i=1,40 do add('Other '..i,'Other','Another feature') end
ShaguTweaks_config={overwrites={['minimap.scaleSize']=173}}
GetAddOnMetadata=function(addon,key) assert(addon=='ShaguTweaks' and key=='Version');return '3.8.5' end
local menu={}
function UIDropDownMenu_Initialize(dropdown,callback) dropdown.initialize=callback end
function UIDropDownMenu_SetWidth(width,dropdown) dropdown.width=width end
function UIDropDownMenu_SetSelectedID(dropdown,id) dropdown.selected=id end
function UIDropDownMenu_SetText(text,dropdown) dropdown.text=text end
function UIDropDownMenu_AddButton(info) table.insert(menu,info) end
local function choose(dropdown,id,count)
 menu={};dropdown.initialize();assert(table.getn(menu)==(count or 3));menu[id].func()
end
ShaguTweaks.API = {}
function ShaguTweaks:register(module) self.mods[module.title]=module; return module end
dofile(root..'mods/dark-ui-elements.lua')
dofile(root..'mods/move-unitframes.lua')
dofile(root..'mods/error-messages.lua')
dofile(root..'mods/superwow.lua')
dofile(root..'mods/hide-combat-tooltip.lua')
dofile(root..'mods/castbar-style.lua')
add('Error Messages Other','Interface','Sorts after the cast bar style')
dofile(root..'mods/actionbar-extra.lua')
dofile(root..'mods/reduced-actionbar.lua')
dofile(root..'mods/reduced-actionbar-bags.lua')
dofile(root..'mods/reduced-actionbar-micromenu.lua')
dofile(root..'mods/actionbar-df-gryphon.lua')
dofile(root..'mods/minimap-clock.lua')
dofile(root..'mods/minimap-zoom.lua')
dofile(root..'mods/worldmap-tweaks.lua')
ShaguTweaks.mods['Minimap Scale'].config['minimap.scaleSize']=173
GetAddOnInfo=function() return nil end
local standaloneMagnify, standaloneCartographer
IsAddOnLoaded=function(name)
 return (name=='Magnify' and standaloneMagnify) or (name=='Cartographer' and standaloneCartographer)
end
dofile(root..'mods/worldmap-magnify.lua')
dofile(root..'mods/worldmap-notes.lua')
dofile(root..'mods/unitframes-bighealth.lua')
dofile(root..'mods/unitframes-classcolor.lua')
dofile(root..'mods/unitframes-classportrait.lua')
dofile(root..'mods/aura-common.lua')
dofile(root..'mods/unitframes-target-auras.lua')
dofile(root..'config.lua')
local gui=AdvancedSettingsGUI
assert(GameMenuButtonAdvancedOptions:GetText()=='ShaguTweaks')
assert(gui.okay:GetText()=='Apply')
assert(gui.version:GetText()=='v3.8.5')
this=gui.version;gui.version.scripts.OnClick();this=nil
assert(gui.projectLink.visible and gui.projectLink.edit.focused and gui.projectLink.edit.selected)
assert(gui.projectLink.edit:GetText()=='https://octowow.st/git/OEVG/ShaguTweaks-ClassicAPI')
gui.projectLink.close.scripts.OnClick();assert(not gui.projectLink.visible)
this=gui; gui.scripts.OnShow(); this=nil
assert(gui.selectedCategory=='General' and gui.category.General.visible)
assert(gui.categoryButtons.General.selection.visible and not gui.categoryButtons.Interface.selection.visible)
assert(gui.categoryButtons.General.point[5]==0 and gui.categoryButtons.Interface.point[5]==-22)
local superwow=gui.entries.SuperWoW
assert(superwow.label:GetText()=='SuperWoW' and superwow.status:GetText()=='|cff808080Not Detected|r')
assert(not superwow.scripts.OnClick and gui.entries.luaErrors.visible)
assert(gui.entries.ClassicAPI.status:GetText()=='|cff808080Not Detected|r')
assert(gui.category.General.sectionHeadings['Client Mods'].visible)
gui.search:SetText('client mods')
assert(superwow.visible and gui.entries.ClassicAPI.visible and not gui.entries.luaErrors.visible)
gui.search:SetText('')
local function click(button)
 this=button;button.scripts.OnClick();this=nil
end
local function selectCategory(name) click(gui.categoryButtons[name]) end
selectCategory('Minimap & World Map')
local mapPanel=gui.category['Minimap & World Map']
local scaleSlider=gui.entries['slider:minimap.scaleSize']
assert(scaleSlider.template=='MinimalSliderWithSteppersTemplate' and not gui.entries['Minimap Scale'])
assert(scaleSlider.label:GetText()=='Minimap Scale' and scaleSlider.RightText:GetText()=='173')
assert(scaleSlider.min==100 and scaleSlider.max==250 and scaleSlider.steps==150)
scaleSlider:SetValue(201)
assert(scaleSlider.RightText:GetText()=='201' and ShaguTweaks_config.overwrites['minimap.scaleSize']==173)
gui.search:SetText('Minimap Scale')
assert(scaleSlider.visible and scaleSlider:GetValue()==201)
gui.search:SetText('')
local minimapHeading, worldMapHeading=mapPanel.sectionHeadings.Minimap, mapPanel.sectionHeadings['World Map']
assert(mapPanel.heading:GetText()=='Minimap & World Map')
assert(minimapHeading:GetText()=='Minimap' and worldMapHeading:GetText()=='World Map')
local minimapOption, worldMapOption=gui.entries['Z Minimap Option'],gui.entries['A World Map Option']
local zoneCrossings=gui.entries['World Map Zone Crossings']
local worldMapTweaks=gui.entries['World Map Tweaks']
local worldMapNotes=gui.entries['World Map Notes']
assert(zoneCrossings.visible and worldMapTweaks.visible and not zoneCrossings.checked and not worldMapTweaks.checked)
assert(worldMapNotes.visible and not worldMapNotes.checked)
standaloneCartographer=true;gui:load()
assert(worldMapNotes.dependencyMet==false and worldMapNotes.enabled==false)
standaloneCartographer=false;gui:load()
assert(worldMapNotes.enabled and not worldMapNotes.checked)
zoneCrossings:SetChecked(true);this=zoneCrossings;zoneCrossings.scripts.OnClick();this=nil
assert(zoneCrossings.checked and not worldMapTweaks.checked)
local magnify=gui.entries.magnifyMode
local yellowPulse=gui.entries['World Map Disable Yellow Pulse']
assert(magnify.visible and yellowPulse.visible and magnify.dropdown.text=='Disabled')
choose(magnify.dropdown,3)
assert(magnify.dropdown.text=='Pan towards player')
standaloneMagnify=true;gui:load()
assert(magnify.toggle.enabled==false and yellowPulse.enabled~=false)
choose(magnify.dropdown,1)
assert(magnify.dropdown.text=='Pan towards player')
standaloneMagnify=false;gui:load()
assert(magnify.toggle.enabled)
yellowPulse:SetChecked(true);this=yellowPulse;yellowPulse.scripts.OnClick();this=nil
local silverBorder=gui.entries['Minimap Silver Border']
assert(silverBorder.enabled and not silverBorder.checked)
silverBorder:SetChecked(true);click(silverBorder)
assert(minimapHeading.point[5] > minimapOption.point[5])
assert(minimapOption.point[5] > worldMapHeading.point[5] and worldMapHeading.point[5] > worldMapOption.point[5])
local luaErrorsRow=gui.entries.luaErrors
local clientModsHeading=gui.category.General.sectionHeadings['Client Mods']
assert(luaErrorsRow.point[5] - luaErrorsRow.height / 2 - clientModsHeading.point[5]
    == minimapOption.point[5] - minimapOption.height / 2 - worldMapHeading.point[5])
gui.search:SetText('A World Map Option')
assert(worldMapHeading.visible and worldMapOption.visible and not minimapHeading.visible and not minimapOption.visible)
gui.search:SetText('')
assert(minimapHeading.visible and worldMapHeading.visible)
do
 local parent,child=gui.categoryButtons['Unit Frames'],gui.categoryButtons['Target Auras']
 assert(child.point[5]==parent.point[5]-22 and gui.categoryButtons.Other.point[5]>parent.point[5])
 assert(child.label.point[4]==39 and parent.label.point[4]==25)
end
selectCategory('Target Auras')
do
 local panel=gui.category['Target Auras']
 local main,limit,mine=gui.entries['Target Auras'],gui.entries['slider:targetauras.maxBuffs'],gui.entries['Target Debuffs Only Mine']
 local preview
 ShaguTweaks.PreviewSettings=function(config) preview=config end
 assert(panel.sectionHeadings.Buffs.visible and panel.sectionHeadings.Debuffs.visible)
 assert(main.point[5]>gui.entries['Target Auras Cooldown Sweeps'].point[5])
 local lowest={}
 for title,module in pairs(ShaguTweaks.mods) do
  if module.category=='Target Auras' and not module.slider then
   local section=module.section or ''
   lowest[section]=math.min(lowest[section] or 0,gui.entries[title].point[5])
  end
 end
 for _,module in pairs(ShaguTweaks.mods) do
  if module.category=='Target Auras' and module.slider then
   assert(gui.entries['slider:'..module.slider.key].point[5]<lowest[module.section or ''],module.title)
  end
 end
 assert(limit.RightText:GetText()=='32' and mine.enabled==false)
 for _,names in ipairs({{'maxBuffs','buffSize','ownBuffSize'},{'maxDebuffs','debuffSize','ownDebuffSize'}}) do
  local above,size,own=gui.entries['slider:targetauras.'..names[1]],gui.entries['slider:targetauras.'..names[2]],gui.entries['slider:targetauras.'..names[3]]
  assert(above.point[5]-size.point[5]==35 and size.point[5]-own.point[5]==35)
 end
 main:SetChecked(true);click(main)
 assert(mine.enabled and preview['Target Auras']==1 and ShaguTweaks_config['Target Auras']==nil)
 limit:SetValue(8)
 assert(preview.overwrites['targetauras.maxBuffs']==8 and ShaguTweaks_config.overwrites['targetauras.maxBuffs']==nil)
 gui.scripts.OnHide()
 assert(preview==ShaguTweaks_config)
 local test,module=gui.entries['Target Auras Test Mode'],ShaguTweaks.mods['Target Auras Test Mode']
 assert(test.enabled==false and test.unavailableReason)
 local unavailable,state,on=module.unavailable,module.state,false
 module.unavailable=function() end
 module.state={get=function() return on end,set=function(value) on=value end}
 gui:load();assert(test.enabled and test:GetText()=='Start Test' and test.checked==nil and test.template=='UIPanelButtonTemplate')
 assert(main.point[5]>test.point[5] and test.point[5]>gui.entries['Target Auras Cooldown Sweeps'].point[5])
 preview=nil;click(test);assert(on and preview['Target Auras']==1 and test:GetText()=='Stop Test' and preview['Target Auras Test Mode']==nil)
 on=false;gui:UpdateOptionAvailability();assert(test:GetText()=='Start Test' and test.checked==nil)
 module.state.start,module.state.stop='Show List','Hide List'
 gui:UpdateOptionAvailability();assert(test:GetText()=='Show List');click(test);assert(test:GetText()=='Hide List')
 module.unavailable,module.state=unavailable,state;gui:load()
 main:SetChecked(false);click(main)
 limit:SetValue(32)
 ShaguTweaks.PreviewSettings=nil
end
selectCategory('Tooltip')
local combatTooltip = gui.entries.combatTooltip.dropdown
assert(combatTooltip:GetText()=="Don't Hide" and not gui.entries['Hide Tooltip in Combat'])
gui.entries.combatTooltip.scripts.OnEnter()
assert(GameTooltip.visible and GameTooltip:GetText()=='Hide Tooltip in Combat' and GameTooltip.description)
AdvancedSettingsGUIcombatTooltipButton.scripts.OnEnter()
gui.entries.combatTooltip.scripts.OnLeave()
assert(GameTooltip.visible and GameTooltip.owner==AdvancedSettingsGUIcombatTooltipButton)
AdvancedSettingsGUIcombatTooltipButton.scripts.OnLeave()
assert(not GameTooltip.visible)
choose(combatTooltip,2,5)
assert(combatTooltip:GetText()=='Always Hide')
choose(combatTooltip,3,5)
assert(combatTooltip:GetText()=='Hold Shift to Show')
choose(combatTooltip,5,5)
assert(combatTooltip:GetText()=='Hold Alt to Show')
choose(combatTooltip,4,5)
assert(combatTooltip:GetText()=='Hold Ctrl to Show')
selectCategory('Action Bar')
local reducedSize = gui.entries['Reduced Action Bar Size']
local showBags = gui.entries['Show Bags']
local showMicro = gui.entries['Show Micro Buttons']
assert(reducedSize.visible and not showBags.enabled and not showMicro.enabled)
reducedSize:SetChecked(true);click(reducedSize)
assert(showBags.enabled and showMicro.enabled)
reducedSize:SetChecked(false);click(reducedSize)
assert(not showBags.enabled and not showMicro.enabled)
local gryphons=gui.entries.gryphonStyle.dropdown
assert(gryphons:GetText()=='Default')
for id, label in ipairs({'Default','Dragonflight','Hidden'}) do
 choose(gryphons,id,3)
 assert(gryphons:GetText()==label)
end
local actionBarUnlock = gui.entries.actionBarUnlock.dropdown
assert(actionBarUnlock:GetText()=='Hold Shift' and not gui.entries['Hold to Unlock Action Bars'])
choose(actionBarUnlock,4,4)
assert(actionBarUnlock:GetText()=='Hold Alt')
selectCategory('Unit Frames')
local portraitStyle=gui.entries.unitFramePortraitStyle.dropdown
assert(portraitStyle:GetText()=='Default')
for id, label in ipairs({'Default','Animated','Class Icons'}) do
 choose(portraitStyle,id,3)
 assert(portraitStyle:GetText()==label)
end
local classColors=gui.entries.unitFrameClassColors.dropdown
assert(classColors:GetText()=='Disabled')
for id, label in ipairs({'Disabled','Name','Health Bar'}) do
 choose(classColors,id,3)
 assert(classColors:GetText()==label)
end
local bigHealth=gui.entries.unitFrameBigHealth.dropdown
assert(bigHealth:GetText()=='Disabled')
for id, label in ipairs({'Disabled','Target','Player','Both'}) do
 choose(bigHealth,id,4)
 assert(bigHealth:GetText()==label)
end
local hideName=gui.entries['Hide Player Name']
local hideResources=gui.entries['Hide Player Frame Resources']
assert(not hideName.enabled)
hideName:SetChecked(true);this=hideName;hideName.scripts.OnClick();assert(not hideName.checked)
hideResources:SetChecked(true);this=hideResources;hideResources.scripts.OnClick();assert(hideName.enabled)
hideName:SetChecked(true);this=hideName;hideName.scripts.OnClick()
gui.search:SetText('Hide Player Name');assert(hideName.enabled and hideName.checked)
gui.search:SetText('')
hideResources:SetChecked(false);this=hideResources;hideResources.scripts.OnClick()
assert(not hideName.enabled and hideName.checked) -- retain dependent choice while dormant
selectCategory('Interface')
assert(gui.entries.errorMessages.point[5]-gui.entries.castbarStyle.point[5]==35)
assert(gui.entries['Error Messages Other'].point[5]<gui.entries.castbarStyle.point[5])
assert(gui.entries['Movable Interface'].visible and ShaguTweaks.mods['Movable Interface'].enabled)
assert(not gui.entries['Movable Loot Frames'] and not gui.entries['Movable Unit Frames'])
local checkbox=gui.entries['ui-mode'];local dropdown=gui.modeDropdown
local gameErrors=gui.entries.errorMessages.dropdown
local luaErrors=gui.entries.luaErrors.dropdown
assert(not gui.entries.luaErrors.visible and not superwow.visible)
assert(gameErrors:GetText()=='All Lines' and gameErrors.selected==1)
assert(luaErrors:GetText()=='Print to Chat' and luaErrors.selected==1)
choose(gameErrors,2);choose(luaErrors,2)
assert(gameErrors:GetText()=='Single Line' and luaErrors:GetText()=='Error Window or BugSack')
assert(not ShaguTweaks_config.errorMessages and not ShaguTweaks_config.luaErrors)
assert(checkbox.point[2]==gui.category.Interface and checkbox.visible)
assert(not gui.entries['Bronze'] and not gui.entries['Dark'])
assert(dropdown.selected==1)
local border=gui.entries.uiBorder
assert(border.dropdown.selected==1 and border.dropdown.text=='Disabled')
assert(border.point[5]==checkbox.point[5]-35)
choose(border.dropdown,6,6)
assert(border.dropdown.text=='Class Based' and not silverBorder.enabled)
assert(ShaguTweaks_config.uiBorder==nil)
gui.search:SetText('class based')
assert(border.visible and not checkbox.visible)
gui.search:SetText('')
choose(border.dropdown,1,6)
assert(silverBorder.enabled and silverBorder.checked)
choose(dropdown,2);assert(dropdown.text=='Dark')
assert(not silverBorder.enabled and not silverBorder.checked)
choose(dropdown,3);assert(dropdown.text=='Bronze')
assert(not silverBorder.enabled and not silverBorder.checked)
choose(dropdown,1)
assert(silverBorder.enabled and silverBorder.checked)
choose(dropdown,3)
choose(border.dropdown,6,6)
gui.search:SetText('  BRONZE  ')
assert(checkbox.visible and dropdown.selected==3 and not hideName.visible)
assert(not gui.categoryButtons.Interface.selection.visible and not gui.empty.visible)
assert(not ShaguTweaks_config['Bronze'])
gui.search:SetText('general client mods'); assert(gui.entries.SuperWoW.visible)
gui.search:SetText('target auras buffs'); assert(gui.entries['Target Buffs Resize Mine'].visible)
gui.search:SetText('mail'); assert(gui.entries['Item Rarity Borders'].visible and not checkbox.visible)
gui.search:SetText('update interval'); assert(gui.entries['Range Color'].visible and gui.entries['slider:range.delay'].visible)
local slider=gui.entries['slider:range.delay']
slider:SetValue(6)
gui.search:SetText('  ')
selectCategory('Action Bar')
assert(gui.search:GetText()=='' and gui.selectedCategory=='Action Bar' and slider:GetValue()==6)
assert(not gui.category.Interface.visible and not gui.entries['Other Interface'].visible)
selectCategory('Other')
assert(gui.container:GetHeight() > gui:GetHeight())
this=gui.scrollframe;arg1=-1;gui.scrollframe.scripts.OnMouseWheel();this=nil
assert(AdvancedSettingsGUIScrollframeScrollBar:GetValue()==35)
local firstCount=made
gui.search:SetText('[.*'); assert(gui.empty.visible) -- literal, not Lua pattern matching
this=gui.searchClear; gui.searchClear.scripts.OnClick(); this=nil
assert(not gui.empty.visible and gui.selectedCategory=='Other' and gui.category.Other.visible)
assert(made==firstCount) -- subsequent searches reuse all widgets
this=gui.okay; gui.okay.scripts.OnClick(); this=nil
assert(ShaguTweaks_config['Bronze']==1 and ShaguTweaks_config['Dark']==0 and reloaded)
assert(ShaguTweaks_config['Minimap Silver Border']==1 and ShaguTweaks_config.uiBorder=='class')
assert(ShaguTweaks_config.overwrites['minimap.scaleSize']==201)
assert(ShaguTweaks_config['World Map Zone Crossings']==1 and not ShaguTweaks_config['World Map Tweaks'])
assert(ShaguTweaks_config.magnifyMode=='player' and ShaguTweaks_config['World Map Disable Yellow Pulse']==1)
assert(ShaguTweaks_config.errorMessages=='single' and ShaguTweaks_config.luaErrors=='window')
assert(ShaguTweaks_config.combatTooltip=='ctrl' and ShaguTweaks_config.actionBarUnlock=='alt')
assert(ShaguTweaks_config.unitFrameBigHealth=='both')
assert(ShaguTweaks_config.unitFrameClassColors=='health')
assert(ShaguTweaks_config.gryphonStyle=='hidden')
assert(ShaguTweaks_config.unitFramePortraitStyle=='class')
-- Defaults and Cancel change only the temporary selection.
this=gui;gui.scripts.OnShow();this=nil
selectCategory('Interface')
gui:defaults();assert(dropdown.selected==1 and ShaguTweaks_config['Bronze']==1)
assert(border.dropdown.text=='Disabled' and ShaguTweaks_config.uiBorder=='class')
selectCategory('Minimap & World Map')
assert(scaleSlider:GetValue()==144 and ShaguTweaks_config.overwrites['minimap.scaleSize']==201)
selectCategory('General')
assert(gameErrors:GetText()=='All Lines' and luaErrors:GetText()=='Print to Chat')
selectCategory('Tooltip')
assert(combatTooltip:GetText()=="Don't Hide")
selectCategory('Action Bar')
assert(actionBarUnlock:GetText()=='Hold Shift')
selectCategory('Interface')
this=gui.cancel;gui.cancel.scripts.OnClick();this=nil
this=gui;gui.scripts.OnShow();this=nil;assert(dropdown.selected==3)
assert(border.dropdown.text=='Class Based')
selectCategory('General')
assert(gameErrors:GetText()=='Single Line' and luaErrors:GetText()=='Error Window or BugSack')
selectCategory('Interface')
ShaguTweaks_config['Dark']=1
this=gui;gui.scripts.OnShow();this=nil;assert(dropdown.selected==2)
assert(ShaguTweaks_config['Bronze']==1) -- opening does not alter saved config
choose(dropdown,1);this=gui.okay;gui.okay.scripts.OnClick();this=nil
assert(ShaguTweaks_config['Bronze']==0 and ShaguTweaks_config['Dark']==0)
for _,color in ipairs({{r=.3,g=.3,b=.3},{r=.8,g=.62,b=.32}}) do
 ShaguTweaks.UIBorder=color;gui:load()
 for _,suffix in ipairs({'Left','Middle','Right'}) do
  local c=_G['AdvancedSettingsGUIUIMode'..suffix].color
  assert(c[1]==color.r and c[2]==color.g and c[3]==color.b and c[4]==1)
 end
end

-- ClassicAPI installations with the modern search box and scrollbar use their
-- template callbacks as well as the menu's own filter and scroll handling.
AddonList={ScrollBar={}};MinimalScrollBarThumbScriptsMixin={}
SettingsPanel={NineSlice={Text={}},ClosePanelButton={},GameTab={}}
GameFontHighlightHuge={}
C_Texture={GetAtlasInfo=function() return {} end}
MinimalTabMixin={}
SettingsCheckboxMixin={};SettingsDropdownControlMixin={};DropdownWithSteppersAndLabelMixin={}
SearchBoxTemplate_OnTextChanged=noop
SUPERWOW_VERSION='2.2'
ShaguTweaks.API.classicapi_version=12301
dofile(root..'mods/superwow.lua')
dofile(root..'config.lua')
gui=AdvancedSettingsGUI
local verticalDivider=atlasTextures.Options_HorizontalDivider
assert(verticalDivider.width==1 and table.getn(verticalDivider.texCoord)==8)
assert(verticalDivider.texCoord[2]==1 and verticalDivider.texCoord[6]==0)
this=gui;gui.scripts.OnShow();this=nil
assert(atlasTextures.Options_InnerFrame.point[2]==gui and atlasTextures.Options_InnerFrame.point[4]==-17)
assert(gui.NineSlice.Text:GetText()=='ShaguTweaks Options' and gui.ClosePanelButton.scripts.OnClick)
assert(nativeTab.Text:GetText()=='ShaguTweaks' and nativeTab.selected)
assert(gui.selectedCategory=='General' and gui.entries['General Option'].visible)
assert(gui.entries.SuperWoW.status:GetText()=='|cff40ff402.2|r')
assert(not gui.entries.SuperWoW.scripts.OnClick)
local classicAPI=gui.entries.ClassicAPI
local clientMods=gui.category.General.sectionHeadings['Client Mods']
assert(classicAPI.label:GetText()=='ClassicAPI' and classicAPI.status:GetText()=='|cff40ff401.23.1|r')
assert(not classicAPI.scripts.OnClick and clientMods.visible)
assert(clientMods.point[5]>classicAPI.point[5] and classicAPI.point[5]>gui.entries.SuperWoW.point[5])
assert(gui.search.template=='ClassicAPISearchBoxTemplate' and gui.search.width==350 and gui.search.height==22)
local general=gui.entries['General Option']
assert(general.template=='SettingsCheckboxTemplate' and general.width==30 and general.height==29)
assert(general.label.font=='GameFontNormal')
assert(gui.category.General.heading.font=='GameFontHighlightHuge')
local active=gui.categoryButtons.General.selection
assert(active.atlas=='Options_List_Active' and active.useAtlasSize and active.visible)
local otherCategory=gui.categoryButtons.Other
this=otherCategory;otherCategory.scripts.OnEnter();this=nil
assert(otherCategory.hover.atlas=='Options_List_Hover' and otherCategory.hover.visible)
this=otherCategory;otherCategory.scripts.OnLeave();this=nil
assert(not otherCategory.hover.visible)
selectCategory('Minimap & World Map')
local nativeMapPanel=gui.category['Minimap & World Map']
local nativeMagnify=gui.entries.magnifyMode
standaloneMagnify=true;gui:load()
assert(nativeMagnify.dropdown.enabled==false)
assert(nativeMagnify.control.DecrementButton.enabled==false and nativeMagnify.control.IncrementButton.enabled==false)
nativeMagnify.dropdown.description.options[2].select(2)
assert(nativeMagnify.dropdown.text=='Pan towards player')
standaloneMagnify=false;gui:load()
nativeMagnify.dropdown.description.options[2].select(2)
assert(nativeMagnify.dropdown.enabled and nativeMagnify.dropdown.text=='Pan towards cursor')
assert(nativeMapPanel.sectionHeadings.Minimap.font=='GameFontHighlightLarge')
assert(nativeMapPanel.sectionHeadings['World Map'].font=='GameFontHighlightLarge')
assert(nativeMapPanel.rule.atlas=='Options_HorizontalDivider' and nativeMapPanel.rule.width<=630)
local originalBorder=ShaguTweaks.UIBorder
for _,mode in ipairs({{}, {r=.3,g=.3,b=.3}, {r=.8,g=.62,b=.32}}) do
 ShaguTweaks.UIBorder=mode.r and mode or nil
 gui:load()
 for _, rule in ipairs({verticalDivider,nativeMapPanel.rule}) do
  assert(rule.color[1]==(mode.r or 1) and rule.color[2]==(mode.g or 1) and rule.color[3]==(mode.b or 1))
 end
end
ShaguTweaks.UIBorder=originalBorder
selectCategory('General')
assert(modernBar and not modernBar.visible)
selectCategory('Other')
assert(modernBar.visible)
this=gui.scrollframe;arg1=-1;gui.scrollframe.scripts.OnMouseWheel();this=nil
assert(gui.scrollframe:GetVerticalScroll()>34 and gui.scrollframe:GetVerticalScroll()<36)
gui.search:SetText('general option')
assert(nativeSearchChanges==1 and not modernBar.visible and gui.scrollframe:GetVerticalScroll()==0)
assert(gui.entries['General Option'].visible)
selectCategory('Interface')
local selector=gui.entries['ui-mode'].control
dropdown=gui.modeDropdown
assert(selector.template=='SettingsDropdownWithButtonsTemplate' and dropdown.text=='Default')
local nativeBorder=gui.entries.uiBorder
assert(nativeBorder.control.template=='SettingsDropdownWithButtonsTemplate' and nativeBorder.dropdown.text=='Class Based')
nativeBorder.dropdown.description.options[2].select(2)
assert(nativeBorder.dropdown.text=='Silver' and ShaguTweaks_config.uiBorder=='class')
assert(selector.canIncrement and not selector.canDecrement)
dropdown.scripts.OnEnter()
assert(GameTooltip.visible and GameTooltip:GetText()=='UI Palette' and string.find(GameTooltip.description,'Dark'))
dropdown.scripts.OnHide()
assert(not GameTooltip.visible)
selector.IncrementButton.scripts.OnEnter()
assert(GameTooltip.visible and GameTooltip:GetText()=='UI Palette')
selector.IncrementButton.scripts.OnLeave()
assert(not GameTooltip.visible)
dropdown.description.options[3].select(3)
assert(dropdown.text=='Bronze' and selector.canDecrement and not selector.canIncrement)
click(selector.IncrementButton)
assert(dropdown.text=='Bronze')
click(selector.DecrementButton)
assert(dropdown.text=='Dark' and selector.canDecrement and selector.canIncrement)
click(selector.DecrementButton)
assert(dropdown.text=='Default' and not selector.canDecrement and selector.canIncrement)
click(selector.DecrementButton)
assert(dropdown.text=='Default')
click(selector.IncrementButton)
click(selector.IncrementButton)
assert(dropdown.text=='Bronze' and selector.canDecrement and not selector.canIncrement)
assert(ShaguTweaks_config['Bronze']==0)
click(gui.okay)
assert(ShaguTweaks_config['Bronze']==1 and ShaguTweaks_config.uiBorder=='silver')
local nativeGameErrors=gui.entries.errorMessages.dropdown
selectCategory('General')
local nativeLuaErrors=gui.entries.luaErrors.dropdown
assert(nativeGameErrors.text=='Single Line' and nativeLuaErrors.text=='Error Window or BugSack')
nativeGameErrors.description.options[3].select(3)
assert(nativeGameErrors.text=='Hide' and nativeLuaErrors.text=='Error Window or BugSack')
gui.search:SetText('bugsack')
assert(gui.entries.luaErrors.visible and not gui.entries.errorMessages.visible)
-- Defaults removes a stale overwrite instead of copying it back into the save.
ShaguTweaks_config.overwrites['old.unused'] = 7
this=gui;gui.scripts.OnShow();this=nil
gui:defaults()
assert(ShaguTweaks_config.overwrites['old.unused']==7)
click(gui.okay)
assert(not ShaguTweaks_config.overwrites['old.unused'])
print('Settings: category navigation, search, ClassicAPI controls, error dropdowns, and saved settings passed')
