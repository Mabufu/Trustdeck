local panel = require('panel')
local roster = require('roster')
local profiles = require('profiles')
local summon = require('summon')
local themes = require('themes')
local button, label, rect = panel.button, panel.label, panel.rect
local ui = {}
local book, current, status, draft, modal, searching, page, pages

local function selected() return book.sets[book.selected] end
local function selected_page() return math.ceil(book.selected/6) end
local function report(message, progress)
    status = message
    if not progress then windower.add_to_chat(207, '[TrustDeck] '..message) end
    ui.dirty = true
end
ui.report = report

function ui.blur() searching = false end

-- A draft survives closing the panel, so say what is blocking a macro.
local function busy()
    if draft then
        return ui.visible and 'Save or cancel your draft first.'
            or 'Save or cancel your open draft first. Use //tdk to show it.'
    end
    if modal or summon.running() then return 'Finish the current action first.' end
end

-- A true keyboard event result alone still lets movement reach FFXI with
-- chat closed (Windower/Issues#788). Only block game input during text entry.
local capturing, release_at = false, nil
local held, shifts = {}, {}
local function block_game_keys(enable)
    if capturing == enable then return end
    windower.send_command(enable and 'keyboard_blockinput 1' or 'keyboard_blockinput 0')
    capturing = enable
    if not enable then held, shifts, release_at = {}, {}, nil end
    ui.dirty = true
end

local function other_input_open()
    local console = windower.console
    local visible = console and console.visible and console.visible()
    if visible == true or visible == 1 then return true end
    local open
    if windower.chat.is_open then open = windower.chat.is_open() end
    if open == nil then open = windower.ffxi.get_info().chat_open end
    return open == true or open == 1
end

function ui.release_keyboard()
    block_game_keys(false)
    held, shifts, release_at = {}, {}, nil
    ui.blur()
    if modal and modal.name then modal.paused = true end
    ui.dirty = true
end

function ui.sync_keyboard()
    local focused = ui.visible and (searching or (modal and modal.name and not modal.paused))
    if focused then
        release_at = nil
        block_game_keys(not other_input_open())
    elseif capturing then
        -- Keep the Enter/Esc press out of the game through key-up. A missed
        -- release must never leave the keyboard locked.
        release_at = release_at or os.clock() + 0.25
        if not next(held) or os.clock() >= release_at then block_game_keys(false) end
    end
end

function ui.zone_change()
    ui.release_keyboard()
    if modal and modal.extras then
        modal = nil
        report('Zone changed. Dismissal canceled.')
    elseif modal and modal.name then
        modal = nil
        status = 'Name change canceled.'
    elseif summon.running() then
        report('Zone changed. Queue stopped.')
    end
end

function ui.show(visible)
    ui.visible = visible
    ui.blur()
    if visible then
        ui.refresh()
    else
        ui.release_keyboard()
        if modal then status = 'Canceled.' end
        modal = nil
        panel.hide()
    end
end

function ui.init(data, err)
    book, draft, modal = data, nil, nil
    page = selected_page()
    status = err or (selected() and 'Select a profile and click Summon.' or 'Create a set or copy your current trusts.')
    panel.clamp(book) -- Initialize the scale for //tdk scale before the first draw.
    ui.show(false)
end

function ui.moved()
    local err = profiles.save(book)
    if err then report(err) end
end

function ui.delay(value)
    if value == '' then return report('Minimum summon delay is '..book.delay..'s.') end
    local seconds = tonumber(value)
    if not profiles.valid_delay(seconds) then
        return report('Use //tdk delay with a whole number from '..profiles.min_delay..' to '..profiles.max_delay..'.')
    end
    if summon.running() then return report('Stop or finish summoning before changing the delay.') end
    local previous = book.delay
    book.delay = seconds
    local err = profiles.save(book)
    if err then book.delay = previous; return report(err) end
    report('Minimum summon delay set to '..seconds..'s for this character.')
end

function ui.scale(value)
    if value == '' then return report('GUI scale is '..panel.percent..'%. Use //tdk scale 125 to change it.') end
    local percent = value == 'reset' and 100 or tonumber(value)
    if not profiles.valid_scale(percent) then
        return report('Use //tdk scale with a whole percentage from 70 to 200.')
    end
    local previous, x, y = book.scale, book.x, book.y
    book.scale = percent
    panel.clamp(book)
    local err = profiles.save(book)
    if err then
        book.scale, book.x, book.y = previous, x, y
        panel.clamp(book)
        return report(err)
    end
    if panel.percent < percent then
        report('Saved '..percent..'%. Showing '..panel.percent..'% to fit the screen.')
    else
        report('GUI scale set to '..percent..'%.')
    end
    ui.draw()
end

function ui.page(step)
    if not modal then page = math.max(1, math.min(pages or 1, page+step)) end
end

local function pager(total, size, y)
    pages = math.max(1, math.ceil(total/size))
    page = math.min(page, pages)
    if pages > 1 then
        button('<',16,y,45,26,page>1 and function() ui.page(-1) end)
        label(page..'  /  '..pages,62,y,118,26,'muted',10,false,'center')
        button('>',181,y,45,26,page<pages and function() ui.page(1) end)
    end
    return (page-1)*size
end

local function home(message)
    draft, modal, page = nil, nil, selected_page()
    ui.blur()
    status = message or 'Select a profile and click Summon.'
end

function ui.select(index)
    book.selected = index
    home()
    ui.moved()
    ui.dirty = true
end

local function stop()
    summon.stop()
    report('Stopped. An action already sent may still finish.')
end

function ui.start(index)
    if busy() then return report(busy()) end
    if not index or not book.sets[index] then return report('Choose a saved profile first.') end
    if book.selected ~= index then ui.select(index) end
    summon.start(selected().ids, nil, report, book.delay)
end

function ui.unsummon()
    if busy() then return report(busy()) end
    local ids, err = roster.capture()
    if err then return report(err) end
    -- The queue verifies the live list again before sending each dismissal.
    summon.dismiss_all(ids, report)
end

local function switch_set()
    if summon.running() then return report('Finish the current action first.') end
    local live = roster.snapshot()
    if live.error then return report(live.error) end
    local extras = roster.extras(live, selected().ids)
    for _,id in ipairs(extras) do
        if live.unverified[id] then return report('Cannot verify '..roster.by_id[id].name..' as an NPC. Try //tdk debug.') end
    end
    if #extras == 0 then return ui.start(book.selected) end
    modal = {extras=extras}
    status = 'Only the listed trusts will be dismissed. Players stay in your party.'
end

local function remove_profile(index, from_command)
    local name = book.sets[index].name
    local err = profiles.change(book, index, nil)
    if err then return report(err) end
    local message = 'Deleted '..name..'.'
    home(message)
    if from_command then
        report(message)
        ui.draw()
    end
end

local function request_delete(index, from_command)
    if summon.running() or modal then return report('Finish the current action first.') end
    if not index or not book.sets[index] then return report('Profile not found. Use //tdk list.') end
    if from_command then return remove_profile(index, true) end
    modal = {delete=index}
    status = draft and 'Deleting also discards your draft.' or 'Only this saved profile will be removed.'
    ui.show(true)
end

function ui.delete(name)
    if draft then return report('Finish editing before deleting from chat.') end
    local index = name == '' and book.selected or profiles.index(book,name)
    request_delete(index, true)
end

local function confirm()
    local extras, index = modal.extras, modal.delete
    modal = nil
    if extras then
        summon.start(selected().ids, extras, report, book.delay)
    else
        remove_profile(index)
    end
end

local function next_name()
    local n = 1
    while profiles.index(book,'Set '..n) do n = n+1 end
    return 'Set '..n
end

local function focus_name()
    modal.paused = false
    status = modal.replace and 'Type or click keys to replace the name. Enter accepts. Esc cancels.'
        or 'Continue typing. Enter accepts. Esc cancels.'
end

local function begin_name()
    modal = {name=draft.name, replace=true}
    focus_name()
end

local function cancel_name()
    modal = nil
    status = 'Name unchanged.'
end

local function name_key(char)
    if char == 'Back' then
        modal.name = modal.name:sub(1,-2)
    elseif char == 'Clear' then
        modal.name = ''
    else
        if modal.replace then modal.name = '' end
        if #modal.name >= 18 then status = 'Names can have up to 18 characters.'; return end
        modal.name = modal.name..char
    end
    modal.replace = false
    status = 'Choose Done, then Save profile to keep your changes.'
end

function ui.rename(value)
    if summon.running() or (modal and not modal.name) then return report('Finish the current action first.') end
    local index = draft and draft.index or book.selected
    local name = value:match('^%s*(.-)%s*$')
    if not profiles.valid_name(name) then return report('Use 1-18 letters, digits, spaces, - or _.') end
    local other = profiles.index(book,name)
    if other and other ~= index then return report('That name is taken. Choose another name.') end
    if draft then
        ui.blur()
        draft.name, modal = name, nil
        ui.sync_keyboard()
        status = 'Click Save profile to keep the new name.'
        ui.dirty = true
    else
        if not selected() then return report('Choose a saved profile first.') end
        local err = profiles.change(book,index,{name=name,ids=selected().ids})
        report(err or 'Renamed profile to '..name..'.')
    end
end

local function name_editor()
    label('PROFILE NAME',16,54,300,24,'muted',9,true)
    label(#modal.name..' / 18',420,54,118,24,'muted',9,true,'right')
    panel.hit(16,80,522,39,focus_name)
    rect(16,80,522,39,'field')
    rect(16,117,522,2,capturing and 'primary' or 'dim')
    label(modal.name..(capturing and '|' or ''),28,80,498,39,modal.replace and 'gold' or 'bright',13,true)
    for row,letters in ipairs({'1234567890','qwertyuiop','asdfghjkl-','zxcvbnm_'}) do
        for i=1,#letters do
            local char = letters:sub(i,i)
            if modal.caps then char = char:upper() end
            button(char,18+(i-1)*52,130+(row-1)*40,48,35,function() name_key(char) end)
        end
    end
    button('Back',434,250,100,35,function() name_key('Back') end)
    button('Caps',18,290,100,35,function() modal.caps = not modal.caps end,modal.caps and 'selected' or nil)
    button('Space',122,290,308,35,function() name_key(' ') end)
    button('Clear',434,290,100,35,function() name_key('Clear') end,'danger')
    button('Cancel',18,337,204,37,cancel_name)
    button('Done',226,337,308,37,function() ui.rename(modal.name) end,'primary')
end

function ui.edit(source)
    if busy() then return report(busy()) end
    local index, name, ids = #book.sets+1, next_name(), {}
    if source == 'party' then
        local captured, err = roster.capture()
        if err then return report(err) end
        ids = captured
    elseif source == 'edit' or source == 'rename' then
        if not selected() then return report('Choose a profile first.') end
        index, name, ids = book.selected, selected().name, {unpack(selected().ids)}
    end
    draft = {index=index, name=name, ids=ids, search=''}
    page = 1
    status = 'Click the name to rename. Pick trusts on the left in summon order.'
    if source == 'rename' then begin_name() end
    ui.show(true)
end

function ui.capture(name)
    if not name or name == '' then return ui.edit('party') end
    if busy() then return report(busy()) end
    local ids, err = roster.capture()
    if err then return report(err) end
    err = profiles.change(book, #book.sets+1, {name=name,ids=ids})
    if not err then home() end
    report(err or 'Saved '..name..'.')
end

local function save()
    local name = draft.name:match('^%s*(.-)%s*$')
    local err = profiles.change(book,draft.index,{name=name,ids=draft.ids})
    if err then return report(err) end
    home('Saved '..name..'.')
end

local function party_into_draft()
    local ids, err = roster.capture()
    if err then return report(err) end
    draft.ids = ids
    status = 'Copied current trusts. Click Save to update the profile.'
end

local function add(entry)
    local ids = draft.ids
    table.insert(ids,entry.id)
    local err = roster.validate(ids)
    if err then table.remove(ids); status = err; return end
    draft.search, page = '', 1
    status = entry.name..' added. Use Up and Dn to change the order.'
end

local function picker()
    local matches = roster.search(current.known, draft.search)
    local offset = pager(#matches,7,316)
    if #matches == 0 then label('No learned trusts found.',16,151,210,36,'muted') end
    for row=1,7 do
        local entry = matches[row+offset]
        if entry then
            local y = 100+(row-1)*31
            button('+   '..entry.name,16,y,210,28,function() add(entry) end,'row','left','pick_'..row)
        end
    end
    if book.sets[draft.index] then
        button('Delete profile',16,348,210,26,function() request_delete(draft.index) end,'danger')
    end
end

local function slot(i, id, editing)
    local y = 100+(i-1)*43
    local entry = roster.by_id[id]
    rect(248,y,290,39,id and 'row' or 'top')
    label('0'..i,255,y,27,39,id and 'gold' or 'dim',9,true,'center')
    local name = entry and entry.name
    if not name or not name:find('%S') then
        name = entry and entry.party or (id and 'Unknown '..id or 'Empty slot')
    end
    label(name,289,y,editing and 144 or 155,39,id and 'white' or 'dim',10,false,'left','slot_'..i)
    if not id then return end
    if editing then
        local ids = draft.ids
        local function move(dest)
            ids[i],ids[dest] = ids[dest],ids[i]
        end
        button('Up',435,y+5,32,29,i>1 and function() move(i-1) end)
        button('Dn',470,y+5,32,29,i<#ids and function() move(i+1) end)
        button('X',505,y+5,28,29,function() table.remove(ids,i) end,'danger')
    else
        local state, color = 'Ready', 'muted'
        if current.unverified[id] then state,color = 'Unverified','gold'
        elseif current.active[id] then state,color = 'In party','primary'
        elseif not entry or not current.known[id] then state,color = 'Unavailable','red'
        elseif roster.cooldown(current,id)>0 then state,color = roster.cooldown(current,id)..'s','gold' end
        label(state,446,y,82,39,color,9,true,'right')
    end
end

local function editor()
    local typing = searching and capturing
    local query = typing and draft.search..'|' or draft.search == '' and 'Search learned trusts' or draft.search
    button(query,16,60,174,32,function()
        searching, draft.before = true, draft.search
        status = 'Type to filter learned trusts. Press Enter or click a result.'
    end,typing and 'focus' or 'field','left')
    button('X',194,60,32,32,function() draft.search, page = '', 1 end)
    button(draft.name,248,60,185,32,begin_name,'field','left')
    button('Use party',439,60,99,32,party_into_draft)
    picker()
    for i=1,5 do slot(i,draft.ids[i],true) end
    button('Cancel',248,337,105,37,function() home('Changes discarded.') end)
    button('Save profile',359,337,179,37,save,'primary')
end

local function apply_theme(theme)
    local err = profiles.set_theme(book,theme.id)
    modal = nil
    if err then report(err) else status = 'Theme saved. '..theme.name end
    ui.draw()
end

function ui.theme(value)
    if value == 'list' then
        local names = {}
        for _,t in ipairs(themes.list) do
            table.insert(names,(book.theme==t.id and '* ' or '')..t.name)
        end
        return windower.add_to_chat(207,'[TrustDeck] '..table.concat(names,' | '))
    end
    if busy() then return report(busy()) end
    if value == '' then
        modal = {preview=book.theme}
        ui.show(true)
    else
        local theme = themes.find(value)
        if not theme then return report('Unknown theme. Use //tdk theme list.') end
        apply_theme(theme)
        windower.add_to_chat(207,'[TrustDeck] '..status)
    end
end

local function theme_picker()
    for i,theme in ipairs(themes.list) do
        local x = 16 + ((i-1)%2)*266
        local y = 62 + math.floor((i-1)/2)*66
        panel.theme_card(theme,x,y,modal.preview==theme.id,function()
            modal.preview = theme.id
        end)
    end
    button('Cancel',16,337,210,37,function()
        modal = nil
        status = 'Kept '..themes.by_id[book.theme].name..'.'
    end)
    button('Apply theme',236,337,302,37,function()
        apply_theme(themes.by_id[modal.preview])
    end,'primary')
end

local function library()
    local busy = summon.running()
    local percent = panel.percent
    local maximum = math.min(profiles.max_scale, panel.fit)
    button('-',374,390,30,28,percent>profiles.min_scale and function()
        ui.scale(math.max(profiles.min_scale,percent-10))
    end)
    label('Scale '..percent..'%',405,390,102,28,'muted',10,true,'center')
    button('+',508,390,30,28,percent<maximum and function()
        ui.scale(math.min(maximum,percent+10))
    end)
    button('-',181,10,28,28,not busy and book.delay>profiles.min_delay and function() ui.delay(book.delay-1) end)
    label('Delay '..book.delay..'s',210,10,82,28,'muted',10,true,'center')
    button('+',293,10,28,28,not busy and book.delay<profiles.max_delay and function() ui.delay(book.delay+1) end)
    label('PROFILES   /   '..#book.sets,16,56,123,31,'muted',9,true)
    button('Themes',144,59,82,26,not busy and function() ui.theme('') end)
    local offset = pager(#book.sets,6,300)
    for row=1,6 do
        local i = row+offset
        local profile = book.sets[i]
        if profile then
            button(profile.name,16,89+(row-1)*35,210,32,not busy and function() ui.select(i) end,
                book.selected == i and 'selected' or 'row','left')
        end
    end
    button('+ New',16,337,81,37,not busy and function() ui.edit('new') end,'primary')
    button('From party',103,337,123,37,not busy and function() ui.edit('party') end)
    if busy then
        button(summon.dismissing_all() and 'Stop dismissing' or 'Stop summoning',248,337,290,37,stop,'danger')
    elseif selected() or #current.ids > 0 then
        if not selected() then label('From party copies this lineup.',248,337,198,37,'muted') end
        button('Dismiss all',selected() and 371 or 454,337,84,37,
            #current.ids > 0 and ui.unsummon,'danger')
    end
    if not selected() then
        label('No profiles yet',16,147,210,32,'white',12,true,'center')
        if #current.ids > 0 or busy then
            label('Current trusts',248,55,290,37,'white',13,true)
            for i,id in ipairs(current.ids) do slot(i,id,false) end
            return
        end
        label('Build your first set',248,91,290,42,'white',14,true)
        label('New',248,151,290,29,'primary',11,true)
        label('Choose up to five learned trusts.',248,180,290,26,'muted')
        label('From party',248,227,290,29,'primary',11,true)
        label('Copy your summoned trusts in order.',248,256,290,26,'muted')
        label('Name the set, then click Save profile.',248,336,290,38,'white')
        return
    end
    local profile = selected()
    local rename = not busy and panel.hit(248,55,210,37,function() ui.edit('rename') end)
    label(profile.name,248,55,210,37,rename and 'bright' or 'white',13,true)
    button('Delete',464,59,74,29,not busy and function() request_delete(book.selected) end,'danger')
    for i=1,5 do slot(i,profile.ids[i],false) end
    if not busy then
        button('Edit',248,337,38,37,function() ui.edit('edit') end)
        button('Switch set',290,337,77,37,switch_set)
        button('Summon',459,337,79,37,function() ui.start(book.selected) end,'primary')
    end
end

local function confirmation()
    local extras = modal.extras
    local title = extras and 'Dismiss these trusts?' or 'Delete '..book.sets[modal.delete].name..'?'
    label(title,30,70,494,44,'white',15,true)
    if extras then
        label('Then summon missing trusts from '..selected().name..'.',30,118,494,30,'muted')
        for i,id in ipairs(extras) do
            label('-   '..roster.by_id[id].name,30,152+(i-1)*31,494,28,'gold',10,false,'left','dismiss_'..i)
        end
    else
        label('Your current party will stay as it is.',30,114,494,28,'muted',11)
        for i,id in ipairs(book.sets[modal.delete].ids) do
            local entry = roster.by_id[id]
            local y = 151+(i-1)*33
            rect(30,y,494,30,'row')
            label('0'..i,39,y,27,30,'gold',9,true,'center')
            label(entry and entry.name or 'Unknown '..id,78,y,436,30,'white',10,false,'left','delete_'..i)
        end
    end
    local function cancel() modal = nil; status = 'Canceled.' end
    button('Cancel',30,337,200,37,cancel)
    button(extras and 'Dismiss and summon' or 'Delete profile',240,337,284,37,confirm,'danger')
end

function ui.draw()
    ui.sync_keyboard()
    ui.dirty = false
    if not ui.visible then return end
    local preview = modal and modal.preview
    local title = preview and 'Themes' or modal and modal.name and 'Profile name'
        or modal and 'Confirm' or draft and 'Edit profile'
        or (#current.ids..' / '..current.limit..' trusts in party')
    local theme = themes.by_id[preview or book.theme]
    panel.begin(book,title,function() ui.show(false) end,theme)
    if preview then theme_picker()
    elseif modal and modal.name then name_editor()
    elseif modal then confirmation()
    else
        rect(236,60,1,314,'line')
        if draft then editor() else library() end
    end
    local footer = status
    if modal and modal.paused then
        footer = 'Click the name field to resume typing.'
    elseif (searching or (modal and modal.name)) and not capturing then
        footer = 'Close game chat or the Windower console to type here.'
    elseif preview then
        footer = 'Previewing '..theme.name..'. Select a theme, then click Apply theme.'
    elseif #current.ids > 0 and status == 'No summoned trusts found in your party.' then
        footer = 'Party updated. '..#current.ids..' of '..current.limit..' trust slots occupied.'
    end
    panel.finish((not draft and not modal and current.error) or footer, not draft and not modal)
end

function ui.refresh()
    if not ui.visible then return end
    current = roster.snapshot()
    ui.draw()
end

-- DirectInput scan codes. Only capture typing while a field has focus.
local keys = {[12]='-', [57]=' ', [74]='-', [82]='0'}
for start, row in pairs({[2]='1234567890',[16]='qwertyuiop',[30]='asdfghjkl',[44]='zxcvbnm',
        [71]='789',[75]='456',[79]='123'}) do
    for i=1,#row do keys[start+i-1] = row:sub(i,i) end
end

function ui.keyboard(key, down)
    down = down == true or (type(down) == 'number' and down ~= 0)
    if key == 42 or key == 54 then shifts[key] = down end
    if not down then
        if held[key] then
            held[key] = nil
            if release_at then ui.sync_keyboard() end
            return true
        end
        return
    end
    -- Windower can flag a key as blocked while we own the input block.
    -- Focus and the chat/console checks determine who receives it.
    ui.sync_keyboard()
    if not capturing then return end
    if release_at then return true end
    held[key] = true
    if key == 42 or key == 54 then return true end
    local naming = modal and modal.name
    local char = keys[key]
    if char and (shifts[42] or shifts[54]) then char = char=='-' and '_' or char:upper() end
    local accept = key == 28 or key == 156 or key == 15
    if naming then
        if key == 1 then cancel_name()
        elseif accept then ui.rename(modal.name)
        elseif key == 14 then name_key('Back')
        elseif char then name_key(char)
        else return true end
    else
        if key == 1 then draft.search = draft.before
        elseif key == 14 then draft.search = draft.search:sub(1,-2)
        elseif char then
            if #draft.search < 18 then draft.search = draft.search..char end
        elseif not accept then return true end
        if key == 1 or accept then
            ui.blur()
            status = 'Choose trusts on the left, then click Save profile.'
        else
            page = 1
        end
    end
    ui.draw()
    return true
end

return ui
