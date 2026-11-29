-- Lua 5.0: compare actual tooltip assembly to the original string algorithm.
local function noop() end
Bagshui={components={},environment={},LoadComponent=function(self,f) f() end,
  AddConstants=function(self,t) for k,v in pairs(t) do _G[k]=v end end,RegisterEvent=noop}
BS_ITEM_SKELETON={lockPickable=0,openable=0}
BS_INVENTORY_TOOLTIP_JOIN_CHARACTERS={Left="\n",Right=" "}
L={TooltipIdentifier_Openable="Openable",TooltipIdentifier_Locked="Locked",TooltipParse_Charges="(%d+) Charges"}
BsUtil={Trim=function(s) return (string.gsub(string.gsub(s,"^%s+",""),"%s+$","")) end}
local lines={}
BsHiddenTooltip={SetOwner=noop,NumLines=function() return table.getn(lines)+1 end,
  bagshuiData={name="Test",textFieldsPerLine={"Left","Right"}}}
assert(loadfile("Components/ItemInfo.lua"))()
local info=Bagshui.components.ItemInfo
info.LoadTooltip=noop
local usable=0
info.CacheUsableStatusFromHiddenTooltip=function() usable=usable+1 end
local function setLines(values)
  for i=1,20 do _G["TestTextLeft"..i]=nil; _G["TestTextRight"..i]=nil end
  lines=values
  for i,row in ipairs(values) do
    for side,value in pairs(row) do
      local text=value
      _G["TestText"..side..(i+1)]={IsVisible=function() return true end,GetText=function() return text end}
    end
  end
end
local function original(values)
  local text=""
  for _,row in ipairs(values) do
    for _,side in ipairs({"Left","Right"}) do
      if row[side] then text=text..BS_INVENTORY_TOOLTIP_JOIN_CHARACTERS[side]..string.gsub(row[side],"^%s+$","") end
    end
  end
  return BsUtil.Trim(text)
end
local cases={
  {{Left="  First",Right="Right"},{Left="  "},{Left="|cffff0000Red|r",Right="7 Charges"},{Left="Openable"},{Left="Locked"}},
  {{Right="Right only"},{Left="Short"}}, {},
}
for _,values in ipairs(cases) do
  setLines(values); local item={charges=99}
  info:GetTooltip(item)
  assert(item.tooltip==original(values),"tooltip text changed")
  if table.getn(values)==5 then assert(item.charges==7 and item.openable==1 and item.lockPickable==1) end
end
-- Exercise a nested call while the outer fragment buffer is already in use.
setLines({{Left="First"},{Left="Second"}})
local nested=false
TestTextLeft3.GetText=function()
  if not nested then
    nested=true
    local inner={}; info:GetTooltip(inner)
    assert(inner.tooltip=="First\nSecond")
  end
  return "Second"
end
local outer={}; info:GetTooltip(outer); assert(outer.tooltip=="First\nSecond")
BS_SUPER_WOW_LOADED=true
setLines({{Left="7 Charges"}})
local item={charges=12}; info:GetTooltip(item); assert(item.charges==12)
assert(usable==6)
print("PASS: tooltip byte equivalence, separators/whitespace/colors, charges, open/locked flags, empty/short reuse, nested buffers, SuperWoW charges")
