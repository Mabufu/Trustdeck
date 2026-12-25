-- Run from the project root with Lua 5.1 or LuaJIT. The runner uses a fresh
-- writable temp folder supplied by the caller, never the installed data folder.
local root = assert(TEST_ROOT or arg[1], 'Pass an empty test folder path')
package.path = 'TrustDeck/?.lua;'..package.path
local spells = {}
if SPELL_FILE or (arg and arg[2]) then
    spells = dofile(SPELL_FILE or arg[2])
else
    for _,v in ipairs({
        {896,'Shantotto',3000},{898,'Kupipi',3002},{910,'Valaineral',3014},
        {911,'Joachim',3015},{914,'Ulmia',3018},{952,'Koru-Moru',3057},
        {980,'Yoran-Oran (UC)',3095,'Yoran-Oran'},{981,'Sylvie (UC)',3096,'Sylvie'},
        {993,'AAEV',3114,'ArkEV'},{1019,'Shantotto II',3110,'Shantotto'},
    }) do
        spells[v[1]] = {id=v[1],en=v[2],model=v[3],party_name=v[4] or v[2],type='Trust'}
    end
end
package.loaded.resources = {spells=spells}
local player = {name='Example', id=121, status=0}
local info = {zone=1, logged_in=true}
local screen = {ui_x_res=1280, ui_y_res=720}
local party, events, commands, messages, recasts, learned = {}, {}, {}, {}, {}, {}
local items = {2887,2884}
local now = 5
os.clock = function() return now end
local function exists(path)
    local f = io.open(path)
    if f then f:close(); return true end
    return false
end
local creation_order = 0
local function make_api()
    local objects = {}
    local api = {objects=objects}
    api.create = function(id)
        assert(not objects[id])
        creation_order = creation_order + 1
        objects[id] = {order=creation_order}
    end
    api.delete = function(id) assert(objects[id]); objects[id] = nil end
    for _,field in ipairs({'position','size','color','visibility','location','font','font_size',
        'bold','text','stroke_width','bg_visibility','bg_color','bg_border_size','fit_to_texture','texture'}) do
        api['set_'..field] = function(id,...) objects[id][field]={...} end
    end
    api.get_extents = function(id)
        local obj = objects[id]
        assert(not id:match('^TDK_slot_') and not id:match('^TDK_pick_'),
            'Trust name position must not depend on a synchronous extent read')
        if MEASURE_TEXT then return MEASURE_TEXT(obj.text[1],obj.font_size[1],obj.bold[1]) end
        return math.floor(#obj.text[1]*obj.font_size[1]*0.65), math.ceil(obj.font_size[1]*1.65)
    end
    return api
end
_addon = {}
-- Windower can forward movement even when the Lua event returns true.
-- Model the game-side switch separately from the callback result.
local game_keys_blocked, console_open = false, false
windower = {
    addon_path=root..'/', file_exists=exists, dir_exists=function() return true end,
    text=make_api(), prim=make_api(), to_shift_jis=function(str) return str end,
    get_windower_settings=function() return screen end,
    register_event=function(event,callback) events[event]=callback end,
    console={visible=function() return console_open end},
    send_command=function(line)
        local value = assert(line:match('^keyboard_blockinput ([01])$'),line)
        assert(game_keys_blocked ~= (value=='1'), 'Redundant keyboard command: '..line)
        game_keys_blocked = value=='1'
    end,
    add_to_chat=function(_,m) table.insert(messages,m) end,
    chat={input=function(line) table.insert(commands,line) end},
    ffxi={
        get_player=function() return player end, get_party=function() return party end,
        get_info=function() return info end, get_key_items=function() return items end,
        get_spells=function() return learned end, get_spell_recasts=function() return recasts end,
    },
}
local function frame(seconds) now = now + (seconds or 1.1); events.prerender() end
local function party_of(...)
    local ids = {...}
    party = {party1_count=#ids+1, party1_leader=player.id, p0={name=player.name}}
    for i,id in ipairs(ids) do
        local spell = spells[id]
        party['p'..i] = spell and {name=spell.party_name, mob={spawn_type=14,models={spell.model}}}
            or {name='Kupipi',mob={spawn_type=1}}
    end
end
local function shown(str)
    for _,obj in pairs(windower.text.objects) do
        if obj.visibility[1] and obj.text[1] == str then return true end
    end
    return false
end
local function check_rows(...)
    local latest = 0
    for _,box in pairs(windower.prim.objects) do
        if box.visibility[1] then latest = math.max(latest,box.order) end
    end
    for i,name in ipairs({...}) do
        local obj = assert(windower.text.objects['TDK_slot_'..i])
        assert(obj.order > latest, 'Background created over '..name)
        assert(obj.visibility[1] and obj.color[1]==255 and obj.text[1]==name, name)
        assert(obj.location[1]==48+289 and obj.location[2]==80+111+43*(i-1))
    end
end
local function click(x,y)
    assert(events.mouse(1,x+48,y+80,0,false))
    assert(events.mouse(2,x+48,y+80,0,false))
end
local function type_keys(...)
    for _,key in ipairs({...}) do
        assert(game_keys_blocked, 'Key could reach the game: '..key)
        assert(events.keyboard(key,true,0,false))
        assert(game_keys_blocked, 'Released keyboard before key up: '..key)
        assert(events.keyboard(key,false,0,false))
    end
end
local function message(str)
    assert(messages[#messages]:find(str,1,true),messages[#messages])
end
local function capture(name)
    if PREVIEW then PREVIEW(name,windower.prim.objects,windower.text.objects) end
end
dofile('TrustDeck/TrustDeck.lua')
local roster, profiles = require('roster'), require('profiles')
local summon = require('summon')
for _,entry in ipairs(roster.list) do
    learned[entry.id] = true
    party_of(entry.id)
    assert(roster.capture()[1]==entry.id,entry.name)
    party.p1.mob.spawn_type = nil
    assert(roster.capture()[1]==entry.id,'model only '..entry.name)
end
print('Party identification passed for '..#roster.list..' trusts')
assert(roster.search(learned,'korumoru')[1].id==952)
assert(roster.search(learned,'arkev')[1].id==993)
assert(#roster.search({},'')==0)
assert(roster.validate({896,1019}))
party_of(1019)
party.p1.mob.models=nil
local ids, err=roster.capture()
assert(not ids and err)
party.p1.mob.name='Shantotto II'
assert(roster.capture()[1]==1019)
party.p1.mob={models={[0]=3110,[1]=0}}
assert(roster.capture()[1]==1019)
party.p1.mob={models={3110},is_npc=false}
assert(roster.snapshot().unverified[1019])
party_of()
local cmd = events['addon command']
local function check_hidden()
    assert(not require('interface').visible and not game_keys_blocked)
    for _,api in ipairs({windower.text,windower.prim}) do
        for _,item in pairs(api.objects) do assert(not item.visibility[1]) end
    end
end
local function login_and_show()
    events.login()
    check_hidden()
    cmd()
end
-- Load after login, then load before the character is available.
events.load()
check_hidden()
cmd('scale')
message('100%')
frame()
check_hidden()
assert(creation_order==0, 'Startup rendered the panel before it was requested')
cmd('show')
message('//tdk toggles the panel')
check_hidden()
cmd()
assert(shown('Build your first set'))
cmd('hide')
message('//tdk toggles the panel')
assert(shown('Build your first set'))
cmd()
check_hidden()
events.logout()
info.logged_in=false
events.load()
frame()
check_hidden()
info.logged_in=true
frame()
events.login()
frame()
check_hidden()
cmd()
assert(shown('Build your first set'))
print('Hidden startup, delayed login, scale query, toggle and removed commands passed')
capture('welcome')
click(163,355)
message('No summoned')
-- The original release ignored every one of these trusts. Check the
-- independent party, target, ID and index paths alongside a human player.
local api = windower.ffxi
party_of(910,0,1019,980,993)
party.p1.mob = {models={'3014'},spawn_type=2}
party.p2.mob = {spawn_type=1,is_npc=false}
party.p3.mob = nil
party.p4.mob = {id=124}
party.p5.mob = {index=17}
api.get_mob_by_target = function(slot)
    if slot=='p3' then return {name='Shantotto',is_npc=true,models={3110}} end
end
api.get_mob_by_id = function(id)
    if id==124 then return {id=id,name='Yoran-Oran',is_npc=true} end
end
api.get_mob_by_index = function(index)
    if index==17 then return {name='ArkEV',spawn_type='14'} end
end
assert(table.concat(roster.capture(),',')=='910,1019,980,993')
frame()
assert(shown('Current trusts') and shown('4 / 5 trusts in party') and shown('Shantotto II'))
check_rows('Valaineral','Shantotto II','Yoran-Oran (UC)','AAEV')
assert(not shown('No summoned trusts found in your party.'))
capture('current')
-- Simulate Windower losing a label on a device reset.
windower.text.objects.TDK_slot_2.text[1] = ''
windower.text.objects.TDK_slot_2.visibility[1] = false
frame()
check_rows('Valaineral','Shantotto II','Yoran-Oran (UC)','AAEV')
cmd('plain')
for _,box in pairs(windower.prim.objects) do assert(not box.visibility[1]) end
check_rows('Valaineral','Shantotto II','Yoran-Oran (UC)','AAEV')
assert(windower.text.objects.TDK_slot_2.bg_visibility[1])
cmd('plain')
assert(not windower.text.objects.TDK_slot_2.bg_visibility[1])
check_rows('Valaineral','Shantotto II','Yoran-Oran (UC)','AAEV')
cmd('debug')
message('p5 index')
assert(messages[#messages-2]:find('p3 target',1,true))
assert(messages[#messages-5]:find('4 trusts detected',1,true))
click(163,355)
assert(shown('AAEV') and shown('Shantotto II') and not shown('Kupipi'))
check_rows('Valaineral','Shantotto II','Yoran-Oran (UC)','AAEV','Empty slot')
click(275,353)
party_of(1019)
party.p1.mob=nil
api.get_mob_by_target = function(slot)
    if slot=='p1' then return {name='Unrelated',models={3110}} end
end
assert(not roster.capture(),'stale slot must not resolve ambiguous name')
party_of()
api.get_mob_by_target = function(slot)
    if slot=='p1' then return {in_party=true,name='Valaineral',models={3014}} end
end
assert(roster.capture()[1]==910)
api.get_mob_by_target, api.get_mob_by_id, api.get_mob_by_index = nil,nil,nil
party_of(910,898)
party.p1.mob = nil
party.p2.mob = {is_npc=false}
local live = roster.snapshot()
assert(#live.ids==1 and live.unverified[910] and not live.active[898])
local error_message
summon.start({911},{910},function(m) error_message=m end)
assert(error_message:find('Cannot verify') and #commands==0)
party.p1.zone=999
assert(#roster.snapshot().ids==0)
print('Partial party records, GUI, debug, lookup fallbacks and dismissal safeguards passed')
party_of(910,0,1019,980)
click(163,355)
assert(shown('Shantotto II') and shown('Yoran-Oran (UC)') and not shown('Kupipi'))
click(287,78)
type_keys(31,24,38,24,28) -- solo
assert(not game_keys_blocked)
click(450,158) -- move Shantotto II up
click(471,355)
local b = profiles.load(player)
assert(b.sets[1].name=='solo' and table.concat(b.sets[1].ids,',')=='1019,910,980')
assert(b.delay==7 and b.original:match('^TrustDeck1|'))
click(305,25)
assert(shown('Delay 8s') and profiles.load(player).delay==8)
click(196,25)
assert(shown('Delay 7s') and profiles.load(player).delay==7)
cmd('delay','5')
message('whole number')
cmd('delay','7.5')
message('whole number')
cmd('delay','31')
message('whole number')
cmd('delay')
message('7s')
cmd('save','SOLO')
message('taken')
assert(#profiles.load(player).sets==1)
click(45,355)
click(58,75)
type_keys(37,22,25,23,25,23) -- kupipi
click(80,110)
assert(not game_keys_blocked)
assert(shown('Kupipi'))
click(433,357)
assert(profiles.load(player).sets[2].ids[1]==898)
click(271,352)
click(515,119)
click(270,353)
assert(shown('Kupipi'))
click(271,352)
click(125,363)
click(401,355)
assert(#profiles.load(player).sets==1)
print('Create, search, capture, rename, reorder, cancel, delete and reload passed')
party_of(910,1019)
party.p1.mob = {is_npc=true}
party.p2.mob = {models={3110}}
cmd('summon','solo')
assert(commands[1]=='/ma "Yoran-Oran (UC)" <me>')
frame(5)
assert(#commands==1 and summon.running())
party_of(910,1019,980)
party.p3.mob = {is_npc=true}
frame()
frame()
assert(not summon.running())
message('Set ready')
frame(2.2)
party_of()
cmd('summon')
assert(commands[2]=='/ma "Shantotto II" <me>')
frame(5)
assert(#commands==2)
party_of(1019)
frame()
frame(2.6)
assert(#commands==2,'late arrival needs three seconds of recovery')
frame(0.5)
assert(commands[3]=='/ma "Valaineral" <me>')
frame(13)
message('No party update')
assert(#commands==3 and not summon.running())
party_of(896,910,980)
cmd('summon')
message('Another version')
frame()
click(356,356)
assert(shown('Dismiss these trusts?'))
click(92,356)
assert(#commands==3)
click(356,356)
party_of(898,910,980)
click(408,355)
message('Party changed')
assert(#commands==3)
party_of(896,910,980)
click(356,356)
click(408,355)
assert(commands[4]=='/retr Shantotto')
frame(2)
assert(#commands==4)
party_of(910,980)
frame()
frame()
assert(commands[5]=='/ma "Shantotto II" <me>')
events['zone change']()
assert(not summon.running())
print('Ordered summoning, confirmation, cancellation, timeout and zoning passed')
party_of()
learned[980]=false
cmd('summon')
message('not learned')
learned[980]=true
recasts[980]=121
cmd('summon')
message('3s')
recasts[980]=0
party_of(0,0,0)
cmd('summon')
message('slots')
-- A player in the zone but out of entity range has a name and no mob.
party_of()
party.party1_count=2
party.p1={name='Bobby',zone=info.zone}
assert(not roster.snapshot().error,'distant player must not look like loading data')
party.p1.name=nil
assert(roster.snapshot().error:find('loading'))
party.p1.name='Shantotto'
assert(roster.snapshot().error,'a possible trust must still wait')
party_of(0,0,0)
party.party1_leader=111
cmd('summon')
message('leader')
party_of()
player.status=1
cmd('summon')
message('idle')
player.status=0
assert(#commands==5)
items={}
party_of(911)
cmd('summon')
message('Trust limit')
items={2884}
cmd('summon')
assert(#commands==6)
cmd('stop')
assert(not summon.running())
items={2884,2885,2886}
assert(roster.snapshot().limit==4,'Azure does not add a fifth trust')
items={2887}
assert(roster.snapshot().limit==5)
frame(10)
party_of()
cmd('summon','solo')
assert(#commands==7)
party_of(1019)
frame(2)
assert(shown('Summoning Valaineral in 5s.'))
frame(4.7)
assert(#commands==7,'second cast too early')
frame(0.4)
assert(#commands==8)
party_of(1019,910)
frame(2)
cmd('stop')
cmd('summon','solo')
frame(4.6)
assert(#commands==8,'restarting must respect cast delay')
frame(0.5)
assert(#commands==9)
party_of(1019,910,980)
frame(2)
assert(not summon.running(),'no recovery wait needed after final confirmation')
cmd('delay','15')
assert(profiles.load(player).delay==15)
frame(16)
party_of()
cmd('summon','solo')
assert(#commands==10)
party_of(1019)
frame(2)
cmd('delay','9')
message('finish summoning')
frame(12.6)
assert(summon.running() and #commands==10,'user delay must not time out or send early')
frame(0.5)
assert(#commands==11)
cmd('stop')
frame(20)
assert(#commands==11)
cmd('delay','9')
assert(profiles.load(player).delay==9)
print('Default and custom timing, late joins, restart, cancellation and old profile compatibility passed')
party_of(910,980,952,911,1019)
cmd('save','Experience')
party_of(993,981,914)
cmd('save','Boss fights')
party_of(910,898)
cmd('save','Daily quests')
cmd('save','Level sync')
cmd('save','Gathering')
party_of(910,980)
frame()
click(75,139)
assert(shown('Experience') and shown('Summon'))
frame()
capture('profiles')
assert(shown('Dismiss all'))
click(420,355)
assert(shown('Stop dismissing') and not shown('Confirm'))
assert(#commands==12 and commands[12]=='/retr Valaineral')
capture('dismiss')
events['zone change']()
frame()
assert(shown('Summon') and not summon.running() and #commands==12)
check_rows('Valaineral','Yoran-Oran (UC)','Koru-Moru','Joachim','Shantotto II')
click(272,351)
capture('editor')
check_rows('Valaineral','Yoran-Oran (UC)','Koru-Moru','Joachim','Shantotto II')
assert(windower.text.objects.TDK_pick_1.visibility[1])
click(285,353)
assert(not windower.text.objects.TDK_pick_1.visibility[1])
print('Trust label layering, visibility, position, refresh and plain mode passed')
local themes = require('themes')
local before_theme = profiles.load(player)
local function check_theme(id)
    local rgb = themes.by_id[id].colors.base
    local actual = windower.prim.objects.TrustDeck_box_1.color
    assert(actual[2]==rgb[1] and actual[3]==rgb[2] and actual[4]==rgb[3],id)
end
assert(before_theme.theme=='original' and shown('Themes'))
click(182,70)
assert(shown('Apply theme'))
click(400,89)
check_theme('crystalblue')
capture('themes')
assert(profiles.load(player).theme=='original')
click(116,354)
check_theme('original')
assert(shown('Experience'))
cmd('theme')
for i,t in ipairs(themes.list) do
    click(98+266*((i-1)%2),85+66*math.floor((i-1)/2))
    check_theme(t.id)
    assert(shown('>  '..t.name))
end
click(514,21)
assert(not shown('Apply theme'))
cmd()
check_theme('original')
cmd('theme','list')
message('Windurst')
cmd('theme','Unknown')
message('Unknown theme')
for _,t in ipairs(themes.list) do
    cmd('theme',t.name)
    check_theme(t.id)
    assert(profiles.load(player).theme==t.id)
    check_rows('Valaineral','Yoran-Oran (UC)','Koru-Moru','Joachim','Shantotto II')
    capture('theme_'..t.id)
end
cmd('theme','San',"d'Oria")
check_theme('sandoria')
cmd('plain')
cmd('theme','Chocobo')
local paper = themes.by_id.chocobo.colors.base
local background = windower.text.objects.TDK_slot_1.bg_color
assert(background[2]==paper[1] and background[3]==paper[2] and background[4]==paper[3])
cmd('plain')
check_theme('chocobo')
cmd('theme','reset')
check_theme('original')
assert(profiles.load(player).original==before_theme.original)
print('All themes, live preview, cancel, direct selection, plain display and reset passed')
assert(shown('Delete') and shown('Scale 100%'))
local count_before = #commands
click(500,74)
assert(shown('Delete Experience?') and shown('Delete profile'))
assert(shown('Yoran-Oran (UC)') and shown('Shantotto II'))
capture('delete')
click(110,353)
assert(#profiles.load(player).sets==6 and shown('Experience'))
cmd('delete','Not a profile')
message('Profile not found')
cmd('scale','69')
message('whole percentage')
cmd('scale','201')
message('whole percentage')
cmd('scale','87.5')
message('whole percentage')
click(525,403)
assert(shown('Scale 110%') and profiles.load(player).scale==110)
local function scaled_click(x,y,percent)
    click(math.floor(x*percent/100+.5),math.floor(y*percent/100+.5))
end
scaled_click(389,404,110)
assert(shown('Scale 100%') and profiles.load(player).scale==100)
cmd('scale','125')
local scaled = profiles.load(player)
assert(scaled.scale==125 and scaled.delay==9 and scaled.original:match('^TrustDeck3|'))
assert(shown('Scale 125%'))
local base = windower.prim.objects.TrustDeck_box_1
assert(base.size[1]==693 and base.size[2]==533)
assert(windower.text.objects.TDK_slot_1.font_size[1]==13)
capture('scaled')
scaled_click(180,69,125)
scaled_click(74,219,125)
scaled_click(400,353,125)
assert(profiles.load(player).theme=='windurst')
check_theme('windurst')
scaled_click(273,355,125)
assert(shown('Save profile'))
scaled_click(291,354,125)
assert(shown('Scale 125%'))
events.logout()
events.login()
cmd('scale')
message('125%')
check_hidden()
cmd()
assert(shown('Scale 125%') and shown('Delay 9s'))
check_theme('windurst')
cmd('scale','reset')
assert(shown('Scale 100%') and profiles.load(player).original:match('^TrustDeck2|'))
assert(#commands==count_before)
print('Scaled hit testing, confirmation cancel, preferences and legacy profile formats passed')
events.logout()
player.name,player.id='Other',333
login_and_show()
assert(shown('No profiles yet') and not shown('Experience') and shown('Delay 7s'))
check_theme('original')
events.logout()
player.name,player.id='Example',121
login_and_show()
assert(shown('Experience') and shown('Delay 9s'))
check_theme('windurst')
assert(exists(root..'/data/Example_121.txt.bak'))
cmd('save','Test paging')
frame()
assert(shown('Test paging') and shown('2  /  2'))
click(35,313)
assert(shown('Experience'))
click(65,131)
click(274,356)
click(493,79)
click(420,355)
assert(table.concat(profiles.load(player).sets[2].ids,',') == '910,980')
assert(events.mouse(1,110,106,0,false))
assert(events.mouse(0,270,220,0,false))
assert(events.mouse(2,270,220,0,false))
assert(profiles.load(player).x==208)
cmd()
assert(not shown('Experience'))
cmd()
assert(shown('Experience'))
-- Use a disposable character for destructive tests. Do not touch real profiles.
events.logout()
player.name,player.id='Sandbox',444
login_and_show()
cmd('save','First')
cmd('save','Second profile')
cmd('save','Third')
cmd('scale','70')
assert(shown('Scale 70%'))
scaled_click(180,69,70)
scaled_click(390,285,70)
scaled_click(380,355,70)
check_theme('shadowlord')
cmd()
cmd('delete','""')
message('Profile not found')
cmd('delete','Missing')
message('Profile not found')
assert(#profiles.load(player).sets==3)
cmd('delete','second','PROFILE')
message('Deleted Second profile.')
local function backup()
    local file = assert(io.open(root..'/data/Sandbox_444.txt.bak'))
    local data = file:read('*a')
    file:close()
    return data
end
assert(backup():find('Second profile',1,true))
require('interface').select(1)
require('interface').select(2)
assert(backup():find('Second profile',1,true),'selection must not replace the backup')
assert(not require('interface').visible and not shown('Delete Second profile?'))
local after = profiles.load(player)
assert(#after.sets==2 and after.selected==2 and after.sets[2].name=='Third')
cmd()
cmd('scale','125')
scaled_click(265,355,125)
cmd('delete','First')
message('Finish editing')
scaled_click(105,360,125)
assert(shown('Delete Third?') and #profiles.load(player).sets==2)
scaled_click(100,355,125)
assert(shown('Save profile') and #profiles.load(player).sets==2)
scaled_click(275,355,125)
scaled_click(500,74,125)
assert(shown('Delete Third?') and #profiles.load(player).sets==2)
frame()
cmd('delete','First')
message('Finish the current action')
assert(#profiles.load(player).sets==2)
scaled_click(373,354,125)
assert(shown('First') and #profiles.load(player).sets==1)
cmd('delete')
message('Deleted First.')
assert(not shown('Delete First?'))
after = profiles.load(player)
assert(#after.sets==0 and after.selected==1 and shown('No profiles yet'))
frame()
cmd('delete')
message('Profile not found')
assert(#commands==count_before)
cmd('scale','200')
assert(shown('Scale 169%') and profiles.load(player).scale==200)
assert(base.position[2]==0 and base.size[2]==720)
screen.ui_x_res,screen.ui_y_res = 1920,1080
frame()
assert(shown('Scale 200%') and base.size[1]==1108 and base.size[2]==852)
check_theme('shadowlord')
cmd('theme','crystal','blue')
check_theme('crystalblue')
local x,y = base.position[1],base.position[2]
assert(events.mouse(1,x+110,y+70,0,false))
assert(events.mouse(0,1919,1079,0,false))
assert(events.mouse(2,1919,1079,0,false))
after = profiles.load(player)
assert(after.x==812 and after.y==228)
cmd('plain')
assert(shown('Scale 200%'))
assert(events.mouse(1,after.x+778,after.y+808,0,false))
assert(events.mouse(2,after.x+778,after.y+808,0,false))
assert(shown('Scale 190%'))
cmd('plain')
events.logout()
player.name,player.id='Example',121
login_and_show()
assert(shown('Scale 100%') and shown('Experience'))
print('Deletion by name and button, last profile, screen fitting, drag and plain display passed')
events.logout()
player.name,player.id='Names',556
party_of(910,980)
login_and_show()
cmd('save','First')
cmd('save','Second')
frame()
click(285,72) -- the profile heading is also a rename shortcut
assert(shown('Second|') and shown('Done'))
capture('keyboard')
assert(game_keys_blocked)
for _,key in ipairs({17,30,31,32}) do
    assert(events.keyboard(key,128,0,true))
    assert(events.keyboard(key,0,0,true))
end
assert(shown('wasd|'))
type_keys(14,79,82)
assert(shown('was10|'))
events['lose focus']()
frame()
assert(not game_keys_blocked and not events.keyboard(17,true,0,false))
assert(shown('was10') and not shown('was10|'))
click(83,94)
assert(game_keys_blocked and shown('was10|'))
assert(not events.mouse(1,1,1,0,false))
assert(not game_keys_blocked)
click(83,94)
type_keys(1)
assert(not game_keys_blocked and shown('Second'))
click(285,72)
console_open=true
frame()
assert(not game_keys_blocked and not events.keyboard(30,true,0,false))
console_open=false
info.chat_open=true
assert(not events.keyboard(30,true,0,false))
frame()
assert(not game_keys_blocked and shown('Second'))
windower.chat.is_open=function() return false end
frame()
assert(game_keys_blocked and shown('Second|'))
assert(events.keyboard(42,true,0,0))
assert(events.keyboard(19,1,0,0))
assert(events.keyboard(19,0,0,0))
events.keyboard(42,false,0,false)
type_keys(30,23,32,57,3,28) -- Raid 2
assert(not game_keys_blocked and not events.keyboard(17,true,0,false))
assert(shown('Raid 2') and shown('Save profile'))
windower.chat.is_open=nil
info.chat_open=false
click(441,355)
events.logout()
login_and_show()
assert(shown('Raid 2') and profiles.load(player).sets[2].name=='Raid 2')
click(285,72)
assert(events.keyboard(1,true,0,false)) -- missing Esc key-up
frame(0.3)
assert(not game_keys_blocked)
click(285,72)
click(60,351) -- on-screen Cancel
assert(not game_keys_blocked)
click(285,72)
events['zone change']()
assert(not game_keys_blocked)
frame()
click(285,72)
cmd()
assert(not game_keys_blocked)
cmd()
click(285,72)
assert(game_keys_blocked)
events.logout()
assert(not game_keys_blocked)
login_and_show()
cmd('rename','FIRST')
message('taken')
cmd('rename','Invalid!')
message('1-18')
cmd('rename','Solo','Set')
assert(profiles.load(player).sets[2].name=='Solo Set')
cmd('scale','125')
scaled_click(265,355,125)
scaled_click(290,79,125)
type_keys(44,1)
assert(shown('Solo Set') and shown('Save profile'))
scaled_click(290,79,125)
scaled_click(470,306,125) -- Clear
scaled_click(402,358,125) -- reject an empty name
assert(shown('Done'))
scaled_click(48,302,125) -- Caps
scaled_click(245,186,125) -- T
scaled_click(48,302,125)
scaled_click(35,221,125) -- a
scaled_click(303,270,125) -- n
scaled_click(410,225,125) -- k
scaled_click(230,310,125) -- space
scaled_click(45,144,125) -- 1
scaled_click(485,267,125) -- Back
scaled_click(95,146,125) -- 2
assert(shown('Tank 2|'))
scaled_click(410,356,125)
assert(not game_keys_blocked)
assert(profiles.load(player).sets[2].name=='Solo Set')
scaled_click(410,356,125)
local renamed = profiles.load(player)
assert(renamed.selected==2 and renamed.sets[1].name=='First' and renamed.sets[2].name=='Tank 2')
assert(table.concat(renamed.sets[2].ids,',')=='910,980')
print('Profile naming by keyboard, mouse and command, chat focus and persistence passed')

-- Simulate a width that settles after Windower first paints the caption.
local extents = windower.text.get_extents
local stale
windower.text.get_extents = function(id)
    local item = windower.text.objects[id]
    if stale and item.text[1]=='Summon' then return 31,10 end
    return extents(id)
end
for _,percent in ipairs({70,100,125,200}) do
    stale=true
    cmd('scale',tostring(percent))
    stale=false
    frame()
    local function px(n) return math.floor(n*percent/100+0.5) end
    local centered=false
    for id,item in pairs(windower.text.objects) do
        if item.visibility[1] and item.text[1]=='Summon' then
            local w,h=extents(id)
            local left,top=item.location[1]-48, item.location[2]-80
            assert(math.abs(2*left+w-px(459)-px(538))<=1,'Summon off center horizontally')
            assert(math.abs(2*top+h-px(337)-px(374))<=1,'Summon off center vertically')
            centered=true
        end
    end
    assert(centered,'Missing Summon caption')
    capture('center_'..percent)
end
-- Other alignments must settle too, including text first measured as empty.
events.logout()
player.name,player.id='Measure',559
party_of(910)
events.login()
windower.text.get_extents=function(id) if stale then return 0,0 end return extents(id) end
stale=true
cmd('plain') -- rebuild every label
cmd('plain')
stale=false
frame()
local settled=0
for id,item in pairs(windower.text.objects) do
    local str=item.text[1]
    if item.visibility[1] and (str=='1 / 5 trusts in party' or str=='In party' or str=='TrustDeck') then
        local w,h=extents(id)
        if str~='TrustDeck' then
            assert(item.location[1]+w-48==(str=='In party' and 528 or 487),str..' not right aligned')
        end
        if str~='In party' then assert(math.abs(2*(item.location[2]-80)+h-48)<=1,str..' not centered vertically') end
        settled=settled+1
    end
end
assert(settled==3)
windower.text.get_extents=extents
print('Summon centered after delayed measurement at 70%, 100%, 125% and 200%')
-- Isolate dismissal tests on a character with no saved sets.
events.logout()
player.name,player.id='Dismiss',555
party_of(910,0,980)
login_and_show()
local sent = #commands
assert(shown('Dismiss all') and shown('No profiles yet'))
click(490,355)
assert(not shown('Confirm') and shown('Stop dismissing') and commands[sent+1]=='/retr Valaineral')
frame(3)
assert(#commands==sent+1,'must wait for departure')
party_of(0,980)
frame(0.5)
assert(#commands==sent+1)
frame(1)
assert(commands[sent+2]=='/retr Yoran-Oran')
party_of(0)
frame()
message('All trusts dismissed.')
assert(not summon.running() and not shown('Dismiss all') and #commands==sent+2)
party_of(910)
cmd('save','Tank')
cmd('scale','125')
local saved = profiles.load(player).original
local function dismiss_click() scaled_click(425,355,125) end
party_of(0)
frame()
dismiss_click()
assert(not summon.running() and #commands==sent+2)
party_of(910,980)
party.p2.mob=nil
frame()
dismiss_click()
message('Cannot verify')
party_of(910,911)
frame()
party.party1_leader=999
dismiss_click()
message('leader')
party.party1_leader=player.id
player.status=1
dismiss_click()
message('idle')
player.status=0
assert(not summon.running() and #commands==sent+2)
dismiss_click()
assert(shown('Stop dismissing') and commands[sent+3]=='/retr Valaineral')
scaled_click(300,355,125)
party_of(911)
frame(5)
assert(not summon.running() and #commands==sent+3)
party_of(910,980)
frame()
dismiss_click()
party_of(980,911)
frame(2)
message('Party changed')
assert(#commands==sent+4 and not summon.running())
dismiss_click()
frame(13)
message('No party update')
assert(#commands==sent+5 and not summon.running())
party_of(910,911,952,980,1019)
frame()
dismiss_click()
assert(shown('Stop dismissing') and not shown('Confirm'))
local lineup = {910,911,952,980,1019}
for i,id in ipairs(lineup) do
    assert(commands[sent+5+i]=='/retr '..roster.by_id[id].party)
    party_of(unpack(lineup,i+1))
    frame(1)
    frame(1)
end
message('All trusts dismissed.')
assert(#commands==sent+10 and not summon.running() and profiles.load(player).original==saved)
print('One-click Dismiss all, player exclusion, party changes, stop, timeout and profile preservation passed')
-- Chat dismissal needs neither a saved profile nor a visible panel.
events.logout()
player.name,player.id='Chat',557
party_of(0)
events.login()
check_hidden()
local before_chat = #commands
cmd('unsummon')
message('No summoned trusts')
party_of(910,0,980)
cmd('unsummon','Tank')
message('No profile name')
party.p3.mob=nil
cmd('unsummon')
message('Cannot verify')
party_of(910,0,980)
party.party1_leader=111
cmd('unsummon')
message('leader')
check_hidden()
party.party1_leader=player.id
cmd('new')
cmd('unsummon')
message('Save or cancel your draft')
cmd()
for _,name in ipairs({'unsummon','summon','new','theme'}) do
    cmd(name)
    message(name=='summon' and 'Profile not found' or 'open draft first. Use //tdk')
end
cmd()
click(275,355)
assert(#commands==before_chat and not summon.running())
cmd()
cmd('unsummon')
assert(commands[before_chat+1]=='/retr Valaineral' and summon.dismissing_all())
assert(not shown('Stop dismissing') and not shown('Dismiss all trusts?'))
cmd('unsummon')
message('Finish the current action')
party_of(0,980)
frame(1)
frame(1)
assert(commands[before_chat+2]=='/retr Yoran-Oran')
party_of(0)
frame()
message('All trusts dismissed.')
assert(not summon.running() and #commands==before_chat+2)
party_of(911,910)
cmd()
cmd('DISMISS','ALL')
frame()
assert(shown('Stop dismissing') and commands[before_chat+3]=='/retr Joachim')
cmd('stop')
party_of(910)
frame(4)
assert(#commands==before_chat+3 and not summon.running() and #profiles.load(player).sets==0)
print('Chat unsummon, hidden panel, alias, invalid arguments, party guards and stop passed')
-- Test the raw event routes as well as the normal "lua c TrustDeck" callback.
events.logout()
player.name,player.id='Macros',558
party_of(910)
events.login()
check_hidden()
assert(_addon.command=='tdk' and _addon.commands[1]=='trustdeck')
local outgoing, unhandled = events['outgoing text'], events['unhandled command']
local function line(s) assert(outgoing(s,s,false)==true,s) end
line('/console tdk')
assert(shown('Current trusts'))
frame()
local initial_messages = #messages
for _,other in ipairs({'/console tdk2','/say //tdk','/console lua c TrustDeck debug',
    '/console tdk;wait 1','/console something tdk','//trustdecks','/ma "Kupipi" <me>'}) do
    assert(outgoing(other,other,false)==nil)
end
assert(outgoing('/console tdk','/console tdk',true)==nil)
assert(outgoing('/say hello','/console tdk',false)==nil)
unhandled('other')
assert(shown('Current trusts') and #messages==initial_messages)
line('//tdk')
unhandled('tdk')
assert(not shown('Current trusts'),'the unhandled event must not toggle twice')
cmd()
assert(not shown('Current trusts'),'multiple events must toggle only once')
frame()
cmd()
assert(shown('Current trusts'))
line('/console tdk save "Boss fights"')
assert(profiles.load(player).sets[1].name=='Boss fights')
cmd('save','Temp one')
cmd('save','Temp two')
line('/console tdk delete "Temp one"')
message('Deleted Temp one.')
assert(#profiles.load(player).sets==2 and shown('Temp two') and not shown('Temp one'))
line('//tdk delete')
unhandled('tdk','delete')
cmd('delete')
line('//tdk delete')
message('Deleted Temp two.')
assert(#profiles.load(player).sets==1 and shown('Boss fights'))
unhandled('TrustDeck','rename','Boss','team')
assert(profiles.load(player).sets[1].name=='Boss team')
unhandled('tdk')
assert(not shown('Boss team'))
party_of()
frame()
local sent_before_macro = #commands
line('/console tdk summon')
unhandled('tdk','summon')
cmd('summon')
assert(#commands==sent_before_macro+1 and commands[#commands]=='/ma "Valaineral" <me>')
assert(summon.running())
cmd('delete')
message('Finish the current action')
assert(#profiles.load(player).sets==1 and summon.running())
line('/con trustdeck stop')
assert(not summon.running())
frame(10)
unhandled('TDK','summon','Boss','team')
assert(#commands==sent_before_macro+2 and summon.running())
cmd('stop')
frame(10)
line('/CONSOLE   TrustDeck SUMMON "Boss team"  ')
assert(#commands==sent_before_macro+3 and summon.running())
line('//tdk stop')
cmd('debug')
message('v'.._addon.version)
frame()
line('/console tdk debug')
message('v'.._addon.version)
assert(not summon.running())
print('Chat, macros, unhandled aliases, direct commands and duplicate event suppression passed')
events.logout()
player.name,player.id='Example',121
events.login()
check_hidden()
require('interface').edit('rename')
assert(game_keys_blocked)
events.unload()
assert(not game_keys_blocked)
assert(not next(windower.prim.objects) and not next(windower.text.objects))
print('Capacity, cooldowns, combat, leadership, logout and character isolation passed')
local test_book = profiles.load(player)
test_book.theme_path = root..'/missing/theme'
assert(profiles.set_theme(test_book,'bastok') and test_book.theme=='windurst')
local unknown = assert(io.open(root..'/data/Missing_77.theme','w'))
unknown:write('removed-theme\n')
unknown:close()
assert(profiles.load({name='Missing',id=77}).theme=='original')
test_book.path = root..'/missing/blocked.txt'
local original_count = #test_book.sets
assert(profiles.change(test_book,1,nil))
assert(#test_book.sets==original_count)
local bad = assert(io.open(root..'/data/Fault_11.txt','w'))
bad:write('bad header\n')
bad:close()
local damaged,reason = profiles.load({name='Fault',id=11})
assert(reason and damaged.readonly)
assert(profiles.change(damaged,1,{name='Test',ids={910}}))
local input = assert(io.open(damaged.path))
assert(input:read('*l')=='bad header')
input:close()
print('Paging, updating from party, dragging and write failure handling passed')
