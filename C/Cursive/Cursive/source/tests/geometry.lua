local file=assert(io.open("ui.lua","r"));local source=file:read("*a");file:close()
Cursive={db={profile={curseiconsize=16,maxcurses=5}}}
ui={padding=2}
local first=assert(string.find(source,"local function GetAuraIconOffset",1,true))
local last=assert(string.find(source,"local function UpdateRootBarFrame",first,true))
local offset,width,gap=assert(loadstring(string.sub(source,first,last-1)..
	" return GetAuraIconOffset, GetBarThirdSectionWidth, GetAuraGap"))()
assert(offset(1)==2 and offset(5)==74 and width()==90 and gap()==0)
Cursive.db.profile.auraspacing=8
assert(offset(2)==26 and offset(5)==98 and width()==114)
Cursive.db.profile.auraspacing=0
assert(offset(2)==18 and width()==82)
Cursive.db.profile.showelitedragon=true
assert(gap()==12)
Cursive.db.profile.aurahorizontaloffset=20
assert(gap()==32)
Cursive.db.profile.invertbars=true
assert(gap()==20)
Cursive.db.profile.aurahorizontaloffset=-12
assert(gap()==-12)
print("Aura geometry tests passed")