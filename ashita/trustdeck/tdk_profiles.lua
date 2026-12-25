-- A character file contains only data. Never execute saved settings as Lua.
local roster = require('tdk_roster')
local themes = require('tdk_themes')
local profiles = {default_delay=7, min_delay=6, max_delay=30, min_scale=70, max_scale=200}

function profiles.valid_scale(value)
    return type(value)=='number' and value >= profiles.min_scale and value <= profiles.max_scale
        and value == math.floor(value)
end

function profiles.valid_delay(value)
    return type(value)=='number' and value >= profiles.min_delay and value <= profiles.max_delay
        and value == math.floor(value)
end

function profiles.valid_name(name)
    return #name > 0 and #name <= 18 and name:match('^[%w _%-]+$')
        and not name:match('^ ') and not name:match(' $')
end

function profiles.index(book, name)
    for i, profile in ipairs(book.sets) do
        if profile.name:lower() == name:lower() then return i end
    end
end

local function encode(book)
    local header = ('TrustDeck1|%d|%d|%d'):format(book.x, book.y, book.selected)
    if book.scale ~= 100 then
        header = ('TrustDeck3|%d|%d|%d|%d|%d'):format(book.x, book.y, book.selected, book.delay, book.scale)
    elseif book.delay ~= profiles.default_delay then
        header = ('TrustDeck2|%d|%d|%d|%d'):format(book.x, book.y, book.selected, book.delay)
    end
    local lines = {header}
    for _, profile in ipairs(book.sets) do
        table.insert(lines, profile.name..'|'..table.concat(profile.ids, ','))
    end
    return table.concat(lines, '\n')..'\n'
end

local function decode(data, book)
    local header, body = data:match('^([^\n]+)\n(.*)$')
    if not header then return false end
    local x, y, selected = header:match('^TrustDeck1|(%d+)|(%d+)|(%d+)$')
    if not selected then
        local delay
        x, y, selected, delay = header:match('^TrustDeck2|(%d+)|(%d+)|(%d+)|(%d+)$')
        if not selected then
            local scale
            x, y, selected, delay, scale = header:match('^TrustDeck3|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$')
            if not profiles.valid_scale(tonumber(scale)) then return false end
            book.scale = tonumber(scale)
        end
        if not profiles.valid_delay(tonumber(delay)) then return false end
        book.delay = tonumber(delay)
    end
    book.x, book.y, book.selected = tonumber(x), tonumber(y), tonumber(selected)
    for row in body:gmatch('[^\n]+') do
        local name, list = row:match('^([^|]+)|([%d,]+)$')
        if not name or not profiles.valid_name(name) or profiles.index(book, name) then return false end
        local ids = {}
        for id in list:gmatch('%d+') do table.insert(ids, tonumber(id)) end
        if #ids < 1 or #ids > 5 or table.concat(ids, ',') ~= list then return false end
        table.insert(book.sets, {name=name, ids=ids})
    end
    return book.selected >= 1 and book.selected <= math.max(1, #book.sets)
end

local function read(path)
    local file = io.open(path, 'r')
    if not file then return nil end
    local data = file:read('*a')
    file:close()
    return data and data:gsub('\r\n', '\n')
end

local function write(path, data)
    local file = io.open(path, 'w')
    if not file then return false end
    local ok = file:write(data)
    local closed = file:close()
    return ok and closed and read(path) == data
end

function profiles.load(player)
    local dir = require('tdk_game').dir
    if not ashita.fs.exists(dir) then ashita.fs.create_directory(dir) end
    local base = dir..player.name..'_'..tostring(player.id)
    local path = base..'.txt'
    local book = {path=path, sets={}, x=48, y=80, selected=1, delay=profiles.default_delay, scale=100,
                  theme_path=base..'.theme', theme=themes.default}
    local saved = read(book.theme_path)
    local id = saved and saved:match('^([a-z0-9]+)%s*$')
    if themes.by_id[id] then book.theme = id end
    if ashita.fs.exists(path) then
        book.original = read(path)
        if not book.original or not decode(book.original, book) then
            book.readonly = true
            book.sets, book.selected = {}, 1
            book.x, book.y = 48, 80
            return book, 'Cannot read profiles. Check data/ and the .bak file.'
        end
    end
    return book
end

-- Keep appearance separate so previews never rewrite a character's sets or backup.
function profiles.set_theme(book, id)
    if not themes.by_id[id] then return 'Unknown theme. Use /tdk theme list.' end
    if id == book.theme then return end
    if not write(book.theme_path, id..'\n') then
        return 'Theme save failed. Check data/ permissions.'
    end
    book.theme = id
end

function profiles.save(book)
    if book.readonly then return 'Read-only. Check the profile file and reload.' end
    local data = encode(book)
    if data == book.original then return end
    -- Selecting a profile or moving the panel only changes the header. Keep
    -- the backup from the last lineup change, so a deletion stays recoverable.
    local function sets(str) return str:match('\n(.*)$') end
    local backup = book.path..'.bak'
    if book.original and (sets(data) ~= sets(book.original) or not read(backup))
        and not write(backup, book.original) then
        return 'Backup failed. Check data/ permissions.'
    end
    if not write(book.path, data) then
        if book.original then write(book.path, book.original) end
        return 'Save failed. Check data/ permissions.'
    end
    book.original = data
end

function profiles.change(book, index, profile)
    if profile then
        if not profiles.valid_name(profile.name) then return 'Use 1-18 letters, digits, spaces, - or _.' end
        local other = profiles.index(book, profile.name)
        if other and other ~= index then return 'That name is taken. Choose another name.' end
        local err = roster.validate(profile.ids)
        if err then return err end
    end
    local old, selected = book.sets[index], book.selected
    if profile then
        book.sets[index], book.selected = profile, index
    else
        table.remove(book.sets, index)
        -- A deletion by name can target a profile other than the selected one.
        book.selected = math.max(1, math.min(selected - (index < selected and 1 or 0), #book.sets))
    end
    local err = profiles.save(book)
    if err then
        if profile then book.sets[index] = old else table.insert(book.sets, index, old) end
        book.selected = selected
        return err
    end
end

return profiles
