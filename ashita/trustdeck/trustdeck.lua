addon.name='trustdeck'
addon.author='Codex'
addon.version='1.0.1-ashita-test2'
addon.desc='Manage and summon ordered trust profiles.'
require('common')
local bit=require('bit')
local imgui=require('imgui')
local game=require('tdk_game')
local profiles=require('tdk_profiles')
local summon=require('tdk_summon')
local panel=require('tdk_panel')
local ui=require('tdk_interface')
local book,player_id,zone
local poll,refresh=0,0
-- Player data disappears while zoning. Only a longer absence is a logout.
local away,logout_after=nil,60
local function clock() return tonumber(ashita.time.get_tick64()) / 1000 end
local function logout()
    ui.show(false)
    game.block(false)
    summon.reset()
    book,player_id,zone,away=nil,nil,nil,nil
end
local function login()
    local player=game.get_player()
    if not player then
        if book and not away then
            away=clock()
            ui.zone_change()
            summon.reset()
        elseif book and clock()-away>=logout_after then logout() end
        return false
    end
    if away then
        if clock()-away>=logout_after then logout() end
        away=nil
        ui.dirty=true
    end
    local here=game.get_info().zone
    if player.id~=player_id then
        logout()
        local err
        book,err=profiles.load(player)
        player_id,zone=player.id,here
        ui.init(book,err)
        if err then ui.report(err) end
    elseif here~=zone then
        zone=here
        ui.zone_change()
        summon.reset()
        ui.dirty=true
    end
    return true
end
local function handle_command(cmd, name)
    if not login() then return game.log('Log in first.') end
    if cmd == '' or cmd == 'toggle' then ui.show(not ui.visible)
    elseif cmd == 'reset' then
        book.x, book.y = 16, 16
        ui.show(true)
        ui.moved()
    elseif cmd == 'new' then ui.edit('new')
    elseif cmd == 'delay' then ui.delay(name)
    elseif cmd == 'scale' then ui.scale(name:lower())
    elseif cmd == 'theme' or cmd == 'themes' then ui.theme(name:lower())
    elseif cmd == 'delete' then ui.delete(name)
    elseif cmd == 'rename' then ui.rename(name)
    elseif cmd == 'plain' then
        local enabled = panel.toggle_plain()
        ui.show(true)
        ui.report(enabled and 'Plain display on. Use /tdk plain again to restore the panel.'
            or 'Standard display restored.')
    elseif cmd == 'debug' then require('tdk_roster').diagnose()
    elseif cmd == 'save' then ui.capture(name)
    elseif cmd == 'summon' then
        local index = book.selected
        if name ~= '' then index = profiles.index(book,name) end
        if not index or not book.sets[index] then return ui.report('Profile not found. Use /tdk list.') end
        ui.start(index)
    elseif cmd == 'unsummon' or cmd == 'dismiss' then
        if name ~= '' and name:lower() ~= 'all' then
            return ui.report('Use /tdk unsummon to dismiss all active trusts. No profile name is needed.')
        end
        ui.unsummon()
    elseif cmd == 'stop' then
        summon.stop()
        ui.report('Queue stopped. An action already sent may still finish.')
    elseif cmd == 'list' then
        if #book.sets == 0 then return ui.report('No saved profiles yet.') end
        for i,profile in ipairs(book.sets) do
            game.log((i==book.selected and '* ' or '  ')..profile.name)
        end
    else
        game.log('/tdk toggles the panel. /tdk reset | plain | theme [name] | scale [percent] | new | save [name] | rename <new name> | delete [name] | list | summon [name] | unsummon | delay [seconds] | stop | debug')
    end
end

local function on(event,fn)
    ashita.events.register(event,'trustdeck_'..event,fn)
end
on('unload',logout)
on('command',function(e)
    if e.blocked then return end
    local alias,rest=e.command:match('^%s*/(%S+)%s*(.-)%s*$')
    if not alias or (alias:lower()~='tdk' and alias:lower()~='trustdeck') then return end
    e.blocked=true
    local cmd,name=rest:match('^(%S*)%s*(.-)%s*$')
    handle_command(cmd:lower(),name:match('^"(.+)"$') or name)
end)
on('mouse',function(e)
    local kind=({[512]=0,[513]=1,[514]=2,[522]=10})[e.message]
    -- A release can arrive just after its click closed or suspended the panel.
    if kind~=2 and (not ui.visible or away) then return end
    if kind and panel.mouse(kind,e.x,e.y,e.delta or 0,e.blocked,ui) then e.blocked=true end
end)
on('key',function(e)
    if not ui.visible or away or (e.blocked and not ui.typing()) then return end
    local key=bit.band(bit.rshift(e.lparam,16),255)
    if bit.band(e.lparam,0x1000000)~=0 then key=key+128 end
    local down=bit.band(e.lparam,0x80000000)==0
    if down and e.wparam==9 and bit.band(e.lparam,0x20000000)~=0 then
        ui.release_keyboard()
        return
    end
    if ui.keyboard(key,down) then e.blocked=true end
end)
on('d3d_present',function()
    local size=imgui.GetIO().DisplaySize
    if size.x>0 and size.y>0 then panel.screen(size.x,size.y,ui) end
    local now=clock()
    ui.sync_keyboard()
    if now>=poll or ui.dirty then
        poll=now+(summon.running() and 0.15 or 0.5)
        if not login() then return end
        if summon.running() then summon.tick(now) end
        if ui.visible and (ui.dirty or now>=refresh) then
            ui.refresh()
            refresh=now+1
        else ui.dirty=false end
    end
    if ui.visible and not away then panel.render() end
end)
