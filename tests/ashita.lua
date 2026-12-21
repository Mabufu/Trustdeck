-- Run with LuaJIT, a temporary TEST_ROOT containing addons/trustdeck/data,
-- and SPELL_FILE pointing at a trusted Windower spell table for test data.
local TEST_ROOT=assert(TEST_ROOT or arg[1], 'Pass a temporary test directory')
local SPELL_FILE=assert(SPELL_FILE or arg[2], 'Pass the spell table path')
local path=TEST_ROOT..'/addons/trustdeck/'
package.path=path..'?.lua;'..package.path
local spells=dofile(SPELL_FILE)
local events,log,sent,shown={},{},{},{}
local tick,zone,blocked,leader,status,chat=10000,1,false,101,0,0
local members,zoning={},false
local function party(...)
    members={{name='Example',player=true}}
    for _,id in ipairs({...}) do
        if id==0 then table.insert(members,{name='Kupipi',player=true})
        else table.insert(members,{name=spells[id].party_name,model=spells[id].model}) end
    end
end
party()
addon={}
ashita={events={register=function(name,_,fn) events[name]=fn end},
    fs={exists=function(p)
        if p==path..'data/' then return true end
        local f=io.open(p,'r'); if f then f:close();return true end
        return false
    end},time={get_tick64=function() return tick end}}
local p={
    GetMemberTargetIndex=function(_,i) return zoning and 0 or i+1 end,
    GetMemberServerId=function(_,i) return 101+i end,
    GetMemberName=function(_,i) return members[i+1].name end,
    GetMemberHP=function() return 500 end,
    GetMemberZone=function() return zone end,
    GetMemberIsActive=function(_,i) return members[i+1] and 1 or 0 end,
    GetAlliancePartyMemberCount1=function() return #members end,
    GetAlliancePartyLeaderServerId1=function() return leader end}
local entity={
    GetServerId=function(_,i) return members[i] and members[i].far and 0 or 100+i end,
    GetStatus=function() return status end,
    GetName=function(_,i) return members[i].name end,
    GetSpawnFlags=function(_,i) return members[i].player and 525 or 4366 end,
    GetTrustOwnerTargetIndex=function(_,i) return members[i].player and 0 or 1 end,
    GetLookHair=function(_,i) return members[i].model or 0 end,
    GetLookHead=function() return 0 end}
local timer=0
local items={[2884]=true,[2887]=true}
local mm={GetParty=function() return p end,GetEntity=function() return entity end,
    GetPlayer=function() return {HasSpell=function() return true end,HasKeyItem=function(_,id) return items[id] end} end,
    GetRecast=function() return {GetSpellTimer=function() return timer end} end}
local keyboard={GetBlockInput=function() return blocked end,SetBlockInput=function(_,b) blocked=b end}
AshitaCore={
    GetInstallPath=function() return TEST_ROOT end,
    GetMemoryManager=function() return mm end,
    GetInputManager=function() return {GetKeyboard=function() return keyboard end} end,
    GetResourceManager=function() return {GetSpellById=function(_,id) return {Name={[1]=spells[id].en}} end} end,
    GetChatManager=function() return {
        AddChatMessage=function(_,_,_,msg) table.insert(log,msg) end,
        IsInputOpen=function() return chat end,
        QueueCommand=function(_,mode,line) assert(mode==1);table.insert(sent,line) end} end}
package.loaded.common={}
local function noop() end
local dl={AddRectFilled=noop,AddText=function(_,_,_,s) shown[s]=true end}
ImGuiWindowFlags_NoDecoration,ImGuiWindowFlags_NoInputs,ImGuiWindowFlags_NoSavedSettings=1,2,4
ImGuiWindowFlags_NoBackground,ImGuiWindowFlags_NoFocusOnAppearing,ImGuiCond_Always=8,16,1
package.loaded.imgui={GetIO=function() return {DisplaySize={x=1280,y=720}} end,
 SetNextWindowPos=noop,SetNextWindowSize=noop,Begin=function() return true end,End=noop,
 GetWindowDrawList=function() return dl end,GetFontSize=function() return 14 end,
 CalcTextSize=function(s) return #s*7,14 end,SetWindowFontScale=noop}
local function frame(ms)
    tick=tick+(ms or 1100)
    shown={}
    events.d3d_present()
end
local function cmd(line)
    local e={command='/tdk'..(line and ' '..line or '')}
    events.command(e);assert(e.blocked)
end
local function click(x,y)
    for _,m in ipairs({513,514}) do
        local e={x=x+48,y=y+80,message=m}
        events.mouse(e);assert(e.blocked)
    end
    frame()
end
dofile(path..'trustdeck.lua')
frame()
assert(not next(shown))
local other={command='/tdk2'}
events.command(other);assert(not other.blocked)
local roster=require('tdk_roster')
assert(#roster.list==122)
for _,entry in ipairs(roster.list) do
    party(entry.id,0)
    local ids=assert(roster.capture())
    assert(#ids==1 and ids[1]==entry.id,entry.name)
end
party(910,0,1019)
cmd('save "Boss fights"')
cmd('list')
assert(log[#log]:find('Boss fights'))
cmd();frame()
assert(shown['Valaineral'] and shown['Shantotto II'] and shown['Summon'])
click(300,73)
assert(blocked)
for _,key in ipairs({17,30,31,32,28}) do
    for _,flag in ipairs({0,2147483648}) do
        local e={lparam=flag+key*65536}
        events.key(e);assert(e.blocked)
    end
end
frame()
assert(not blocked and shown.wasd)
click(441,355)
click(500,73)
assert(shown['Delete wasd?'])
click(110,355)
cmd('theme windurst')
cmd('scale 125')
cmd('delay 9')
cmd();frame()
assert(not next(shown))
party(0)
leader=200;cmd('summon');assert(#sent==0)
leader=101;status=1;cmd('summon');assert(#sent==0)
status=0;timer=60;cmd('summon');assert(#sent==0)
timer=0;cmd('summon')
assert(sent[1]=='/ma "Valaineral" <me>')
party(0,910);frame(3000);frame(5800);assert(#sent==1)
frame(300);assert(sent[2]=='/ma "Shantotto II" <me>')
party(0,910,1019);frame()
cmd('unsummon');assert(sent[3]=='/retr Valaineral')
party(0,1019);frame(1800);assert(#sent==3);frame(1000);assert(sent[4]=='/retr Shantotto')
party(0);frame()
cmd('summon');zone=2;frame();assert(not require('tdk_summon').running())
cmd('debug');cmd('delete wasd')
local book=require('tdk_profiles').load({name='Example',id=101})
assert(#book.sets==0 and book.scale==125 and book.theme=='windurst' and book.delay==9)
cmd();frame();assert(shown['No profiles yet'])
items={[2884]=true,[2886]=true};assert(roster.snapshot().limit==4)
items={[2887]=true};assert(roster.snapshot().limit==5)
members={{name='Example',player=true},{name='Bobby',player=true,far=true}}
assert(not roster.snapshot().error,'distant player must not look like loading data')
-- Zoning hides the player for a while but must keep the panel and draft.
party(910);cmd('new');frame();assert(shown['Save profile'])
click(375,94);assert(blocked) -- the panel is at 125%
zoning=true;frame();assert(not next(shown) and not blocked)
local move={x=100,y=100,message=513};events.mouse(move);assert(not move.blocked)
frame(20000);zoning=false;zone=3;frame()
assert(shown['Save profile'] and shown['Set 1'],'draft lost while zoning')
-- A long absence is a logout, whether or not a frame ran in between.
zoning=true;frame();frame(61000);zoning=false;frame()
assert(not next(shown));cmd();frame();assert(shown['No profiles yet'])
zoning=true;frame();tick=tick+61000;zoning=false;frame();assert(not next(shown));cmd();frame()
click(650,30);assert(not next(shown)) -- both halves of the closing click
local up={x=698,y=110,message=514};events.mouse(up);assert(not up.blocked)
events.unload();assert(not blocked)
print('Ashita simulation passed for 122 trusts, GUI, profile persistence, commands, queue and party guards')
