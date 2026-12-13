local panel = require('panel')
local roster = require('roster')
local profiles = require('profiles')
local summon = require('summon')
local themes = require('themes')
local button, label, rect = panel.button, panel.label, panel.rect
local ui = {}
local book, current, status, draft, modal, focus, replace, page, pages

local function selected() return book.sets[book.selected] end
local function selected_page() return math.ceil(book.selected/6) end
local function report(message, progress)
    status = message
    if not progress then windower.add_to_chat(207, '[TrustDeck] '..message) end
    ui.dirty = true
end
ui.report = report

function ui.blur() focus, replace = nil, nil end

function ui.zone_change()
    ui.blur()
    if modal and modal.extras then
        modal = nil
        report('Zone changed. Dismissal canceled.')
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
        if modal then status = 'Canceled.' end
        modal = nil
        panel.hide()
    end
end

function ui.init(data, err)
    book, draft, modal = data, nil, nil
    page = selected_page()
    status = err or (selected() and 'Select a profile and click Summon.' or 'Create a set or copy your current trusts.')
    ui.show(true)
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
    if draft or modal or summon.running() then return report('Finish the current action first.') end
    if not index or not book.sets[index] then return report('Choose a saved profile first.') end
    if book.selected ~= index then ui.select(index) end
    summon.start(selected().ids, nil, report, book.delay)
end

local function review_dismissals(all)
    if summon.running() then return report('Finish the current action first.') end
    local live = roster.snapshot()
    if live.error then return report(live.error) end
    local extras = all and live.ids or roster.extras(live, selected().ids)
    for _,id in ipairs(extras) do
        if live.unverified[id] then return report('Cannot verify '..roster.by_id[id].name..' as an NPC. Try //tdk debug.') end
    end
    if all and #extras == 0 then return report('No summoned trusts found in your party.') end
    if #extras == 0 then return ui.start(book.selected) end
    modal = {extras=extras, dismiss_all=all}
    status = 'Only the listed trusts will be dismissed. Players stay in your party.'
end

local function request_delete(index)
    if summon.running() or modal then return report('Finish the current action first.') end
    if not index or not book.sets[index] then return report('Profile not found. Use //tdk list.') end
    modal = {delete=index}
    status = draft and 'Deleting also discards your draft.' or 'Only this saved profile will be removed.'
    ui.show(true)
end

function ui.delete(name)
    if draft then return report('Finish editing before deleting from chat.') end
    if name == '' then return request_delete(book.selected) end
    request_delete(profiles.index(book,name))
end

local function confirm()
    local extras, index, all = modal.extras, modal.delete, modal.dismiss_all
    modal = nil
    if all then
        summon.dismiss_all(extras, report)
    elseif extras then
        summon.start(selected().ids, extras, report, book.delay)
    else
        local name = book.sets[index].name
        local err = profiles.change(book, index, nil)
        if err then report(err) else home('Deleted '..name..'.') end
    end
end

local function next_name()
    local n = 1
    while profiles.index(book,'Set '..n) do n = n+1 end
    return 'Set '..n
end

function ui.edit(source)
    if summon.running() or draft or modal then return report('Finish the current action first.') end
    local index, name, ids = #book.sets+1, next_name(), {}
    if source == 'party' then
        local captured, err = roster.capture()
        if err then return report(err) end
        ids = captured
    elseif source == 'edit' then
        if not selected() then return report('Choose a profile first.') end
        index, name, ids = book.selected, selected().name, {unpack(selected().ids)}
    end
    draft = {index=index, name=name, ids=ids, search=''}
    page = 1
    status = 'Click the name to rename. Pick trusts on the left in summon order.'
    ui.show(true)
end

function ui.capture(name)
    if not name or name == '' then return ui.edit('party') end
    if draft or modal or summon.running() then return report('Finish the current action first.') end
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

local function field(key, placeholder, x, w)
    local active = focus == key
    local value = draft[key]
    local str = active and (value..'|') or (value == '' and placeholder or value)
    button(str,x,60,w,32,function()
        focus, replace = key, key == 'name'
        status = key == 'name' and 'Type to replace the name. Enter finishes. Esc cancels typing.'
            or 'Type to filter learned trusts. Press Enter or click a result.'
        draft.before = draft[key]
    end,active and 'focus' or 'field','left')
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
    field('search','Search learned trusts',16,174)
    button('X',194,60,32,32,function() draft.search, page = '', 1 end)
    field('name','Profile name',248,185)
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
    if modal or draft or summon.running() then return report('Finish the current action first.') end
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
            #current.ids > 0 and function() review_dismissals(true) end,'danger')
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
    label(profile.name,248,55,210,37,'white',13,true)
    button('Delete',464,59,74,29,not busy and function() request_delete(book.selected) end,'danger')
    for i=1,5 do slot(i,profile.ids[i],false) end
    if not busy then
        button('Edit',248,337,38,37,function() ui.edit('edit') end)
        button('Switch set',290,337,77,37,function() review_dismissals(false) end)
        button('Summon',459,337,79,37,function() ui.start(book.selected) end,'primary')
    end
end

local function confirmation()
    local extras = modal.extras
    local title = modal.dismiss_all and 'Dismiss all trusts?' or extras and 'Dismiss these trusts?'
        or 'Delete '..book.sets[modal.delete].name..'?'
    label(title,30,70,494,44,'white',15,true)
    if extras then
        local detail = modal.dismiss_all and 'Your saved profiles stay unchanged. No trusts will be summoned.'
            or 'Then summon missing trusts from '..selected().name..'.'
        label(detail,30,118,494,30,'muted')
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
    if modal.dismiss_all then
        -- Keep confirmation away from the opening button in case of a double click.
        button('Dismiss all trusts',30,337,284,37,confirm,'danger')
        button('Cancel',324,337,200,37,cancel)
    else
        button('Cancel',30,337,200,37,cancel)
        button(extras and 'Dismiss and summon' or 'Delete profile',240,337,284,37,confirm,'danger')
    end
end

function ui.draw()
    ui.dirty = false
    if not ui.visible then return end
    local preview = modal and modal.preview
    local title = preview and 'Themes' or modal and 'Confirm' or draft and 'Edit profile'
        or (#current.ids..' / '..current.limit..' trusts in party')
    local theme = themes.by_id[preview or book.theme]
    panel.begin(book,title,function() ui.show(false) end,theme)
    if preview then theme_picker()
    elseif modal then confirmation()
    else
        rect(236,60,1,314,'line')
        if draft then editor() else library() end
    end
    local footer = status
    if preview then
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
local keys, held = {[12]='-', [57]=' '}, {}
for start, row in pairs({[2]='1234567890',[16]='qwertyuiop',[30]='asdfghjkl',[44]='zxcvbnm'}) do
    for i=1,#row do keys[start+i-1] = row:sub(i,i) end
end
local shifts = {}
function ui.keyboard(key, down, flags, blocked)
    if key == 42 or key == 54 then shifts[key] = down; return end
    if not down then
        if held[key] then held[key] = nil; return true end
        return
    end
    if blocked or not focus or not ui.visible then return end
    if windower.ffxi.get_info().chat_open then ui.blur(); ui.draw(); return end
    if key == 1 then
        draft[focus] = draft.before
        ui.blur()
    elseif key == 28 or key == 156 or key == 15 then
        ui.blur()
    elseif key == 14 then
        draft[focus] = draft[focus]:sub(1,-2)
    elseif keys[key] then
        local char = keys[key]
        if shifts[42] or shifts[54] then char = char=='-' and '_' or char:upper() end
        if replace then draft[focus] = '' end
        if #draft[focus]<18 then draft[focus] = draft[focus]..char end
    else return end
    if not focus then status = 'Choose trusts on the left, then click Save profile.' end
    if focus == 'search' then page = 1 end
    replace, held[key] = false, true
    ui.draw()
    return true
end

return ui
