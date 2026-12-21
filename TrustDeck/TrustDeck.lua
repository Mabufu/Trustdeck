_addon.name = 'TrustDeck'
_addon.author = 'Codex'
_addon.version = '1.0.1-toggle2'
_addon.command = 'tdk'
_addon.commands = {'trustdeck'}

local profiles = require('profiles')
local summon = require('summon')
local panel = require('panel')
local ui = require('interface')
local register = windower.register_event
local book, player_id
local next_poll, next_draw = 0, 0
local last_input

local function logout()
    summon.reset()
    ui.show(false)
    book, player_id = nil, nil
end

local function login()
    local player = windower.ffxi.get_player()
    if not player or not player.id or not player.name or not windower.ffxi.get_info().logged_in then
        return false
    end
    if player_id == player.id then return true end
    logout()
    local err
    book, err = profiles.load(player)
    player_id = player.id
    ui.init(book, err)
    if err then ui.report(err) end
    return true
end

register('load', login)
register('login', login)
register('logout', logout)
register('lose focus', ui.release_keyboard)
register('unload', function()
    logout()
    panel.destroy()
end)
register('zone change', function()
    ui.zone_change()
    summon.reset()
    next_draw = 0
end)

register('prerender', function()
    last_input = nil
    ui.sync_keyboard()
    local now = os.clock()
    if now < next_poll and not ui.dirty then return end
    next_poll = now + (summon.running() and 0.2 or 0.5)
    if not book then
        if windower.ffxi.get_info().logged_in then login() end
        return
    end
    if summon.running() then summon.tick(now) end
    if ui.visible and (now >= next_draw or ui.dirty) then
        ui.refresh()
        next_draw = now + 1
    else
        ui.dirty = false
    end
end)

register('mouse', function(event,x,y,delta,blocked)
    return panel.mouse(event,x,y,delta,blocked,ui)
end)
register('keyboard', ui.keyboard)

local function handle_command(cmd, name)
    if not login() then return windower.add_to_chat(207,'[TrustDeck] Log in first.') end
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
        ui.report(enabled and 'Plain display on. Use //tdk plain again to restore the panel.'
            or 'Standard display restored.')
    elseif cmd == 'debug' then require('roster').diagnose()
    elseif cmd == 'save' then ui.capture(name)
    elseif cmd == 'summon' then
        local index = book.selected
        if name ~= '' then index = profiles.index(book,name) end
        if not index or not book.sets[index] then return ui.report('Profile not found. Use //tdk list.') end
        ui.start(index)
    elseif cmd == 'unsummon' or cmd == 'dismiss' then
        if name ~= '' and name:lower() ~= 'all' then
            return ui.report('Use //tdk unsummon to dismiss all active trusts. No profile name is needed.')
        end
        ui.unsummon()
    elseif cmd == 'stop' then
        summon.stop()
        ui.report('Queue stopped. An action already sent may still finish.')
    elseif cmd == 'list' then
        if #book.sets == 0 then return ui.report('No saved profiles yet.') end
        for i,profile in ipairs(book.sets) do
            windower.add_to_chat(207, (i==book.selected and '* ' or '  ')..profile.name)
        end
    else
        windower.add_to_chat(207,'[TrustDeck] //tdk toggles the panel. //tdk reset | plain | theme [name] | scale [percent] | new | save [name] | rename <new name> | delete [name] | list | summon [name] | unsummon | delay [seconds] | stop | debug')
    end
end

-- Windower passes the arguments of "lua c TrustDeck" without the prefix.
-- A console command that reaches the unhandled event still includes its alias.
local function split(line)
    return line:match('^%s*(%S*)%s*(.-)%s*$')
end

local function dispatch(source, line)
    local command, name = split(line)
    command = command:lower()
    -- An explicitly empty quoted name must not mean "delete the selection".
    if command ~= 'delete' or name ~= '""' then name = name:match('^"(.*)"$') or name end
    -- A single input can reach more than one event in the same frame.
    -- In particular, a second toggle would immediately hide the panel again.
    if last_input and last_input.command == command and last_input.name == name
        and (last_input.source ~= source or command == 'delete') then return end
    last_input = {source=source, command=command, name=name}
    handle_command(command, name)
end

local function is_shortcut(word)
    word = word:lower()
    return word == 'tdk' or word == 'trustdeck'
end

register('addon command', function(...)
    dispatch('addon', table.concat({...}, ' '))
end)

register('unhandled command', function(command, ...)
    if type(command) ~= 'string' then return end
    local alias, rest = split(command)
    if is_shortcut(alias) then dispatch('console', rest..' '..table.concat({...}, ' ')) end
end)

-- Some chat and macro paths deliver the original slash command as text.
-- Consume only our own complete commands, leaving blocked or rewritten lines alone.
register('outgoing text', function(original, modified, blocked)
    if blocked or (modified and modified ~= original) or original:sub(1,1) ~= '/' then return end
    local prefix, line = split(original)
    local alias
    if prefix:sub(1,2) == '//' then
        alias = prefix:sub(3)
    elseif prefix:lower() == '/console' or prefix:lower() == '/con' then
        alias, line = split(line)
    else
        return
    end
    if not is_shortcut(alias) or line:find('[;\r\n]') then return end
    dispatch('text', line)
    return true
end)
