-- Spell IDs persist across languages. Party display names alone are ambiguous.
local spells = require('resources').spells
local ffxi = windower.ffxi
local roster = {list = {}, by_id = {}}
local by_model, names = {}, {}

local function key(name)
    return name:lower():gsub('[^a-z0-9]', '')
end

-- Compatibility with spell resource files lacking model or party_name.
-- Base model IDs from Windower/Resources spells.lua, indexed from spell 896.
local models = {
    3000,3001,3002,3003,3004,3005,3006,3007,3008,3009,
    3010,3011,3012,3013,3014,3015,3016,3017,3018,3019,
    3020,3021,3022,3023,3024,3025,3026,3027,3028,3029,
    3030,3031,3032,3033,3034,3035,3036,3037,3038,3039,
    3040,3041,3042,3043,3044,3045,3046,3047,3048,3049,
    3050,3051,3053,3054,3055,3056,3057,3058,3060,3061,
    3062,3059,3067,3068,3069,3070,3071,3072,3073,3074,
    3075,3076,3077,3078,3079,3080,3087,3088,3089,3090,
    3091,3092,3093,3094,3095,3096,3098,3099,3100,3101,
    3103,3105,3106,3107,3108,3109,3113,3114,3115,3116,
    3117,3111,3118,3120,false,false,3119,3121,3052,3063,
    3064,3065,3066,3081,3086,3082,3083,3084,3097,3104,
    3102,3085,3112,3110,
}
local aliases = {[954]='InvincibleShld',[956]='JakohWahcondalo',[989]='KingOfHearts',[1008]='NajaSalaheem'}
local function party_name(id, spell)
    return spell.party_name or aliases[id] or
        (spell.en:gsub(' %(UC%)$',''):gsub(' II$',''):gsub(' %[S%]$',''):gsub('^AA','Ark'):gsub(' ',''))
end

for id, spell in pairs(spells) do
    local fallback = type(id)=='number' and models[id-895]
    if (spell.type == 'Trust' or fallback) and spell.en then
        local entry = {id=id, name=spell.en, party=party_name(id,spell),
                       recast=spell.recast_id or id, command=spell.name or spell.en}
        entry.family = key(entry.party)
        entry.search = key(entry.name)
        roster.by_id[id] = entry
        table.insert(roster.list, entry)
        local base = tonumber(spell.model) or fallback
        if base then by_model[base] = entry end
        if entry.search ~= entry.family then names[entry.search] = {entry} end
        local family = names[entry.family] or {}
        names[entry.family] = family
        table.insert(family, entry)
    end
end
table.sort(roster.list, function(a, b) return a.name:lower() < b.name:lower() end)

function roster.search(known, query)
    local matches, needle = {}, key(query)
    for _, entry in ipairs(roster.list) do
        if known[entry.id] and (entry.search:find(needle,1,true) or entry.family:find(needle,1,true)) then
            table.insert(matches,entry)
        end
    end
    return matches
end

function roster.validate(ids)
    if #ids < 1 or #ids > 5 then return 'Choose 1 to 5 trusts.' end
    local seen = {}
    for _, id in ipairs(ids) do
        local entry = roster.by_id[id]
        if not entry then return 'Unknown trust ID '..id..'. Check Windower resources.' end
        if seen[entry.family] then return 'Choose just one version of '..entry.party..'.' end
        seen[entry.family] = true
    end
end

local function capacity()
    local limit = 3
    for _, item in pairs(ffxi.get_key_items() or {}) do
        if item == 2887 then return 5 end -- Rhapsody in Crimson
        if item == 2884 then limit = 4 end -- Rhapsody in White
    end
    return limit
end

-- Some party entries only contain the status bars. Windower can still have
-- the entity for that slot in its target or mob table.
local function model(mob)
    local models = mob.models
    if type(models)=='table' then
        local base = tonumber(models[1])
        if by_model[base] then return base end
        if by_model[tonumber(models[0])] then return tonumber(models[0]) end
        return tonumber(mob.model) or base
    end
    return tonumber(mob.model)
end

local function details(member, slot, trace)
    local mob = member.mob or {}
    local name = member.name or mob.name
    local id, index = member.id or mob.id, member.index or mob.index
    local source = member.source or (member.mob and 'party' or 'no mob')
    local function lookup(fn, arg, where)
        if not fn or not arg or arg == 0 then return end
        local found = fn(arg)
        if not found or found.in_party == false then return end
        -- Never borrow data from the previous occupant of a changing slot.
        if id and id ~= 0 and found.id and id ~= found.id then return end
        if name and found.name and key(name) ~= key(found.name) then return end
        mob = setmetatable({name=found.name, models=found.models, model=found.model,
            spawn_type=found.spawn_type, is_npc=found.is_npc}, {__index=mob})
        source = where
    end
    local function incomplete()
        return not by_model[model(mob)] and tonumber(mob.spawn_type) ~= 1
    end
    if incomplete() then lookup(ffxi.get_mob_by_target, slot, 'target') end
    if incomplete() then lookup(ffxi.get_mob_by_id, id, 'id') end
    if incomplete() then lookup(ffxi.get_mob_by_index, index, 'index') end
    if trace then
        trace.info = ('%s spawn=%s npc=%s model=%s'):format(source,tostring(mob.spawn_type),
            tostring(mob.is_npc),tostring(model(mob)))
    end
    return mob
end

local function identify(member, slot, zone, trace)
    if member.zone and member.zone ~= 0 and zone and member.zone ~= zone then
        return nil, 'other zone'
    end
    local mob = details(member, slot, trace)
    local spawn = tonumber(mob.spawn_type)
    local entry = by_model[model(mob)]
    local family, alternate = names[key(member.name or '')], names[key(mob.name or '')]
    if not family or (#family > 1 and alternate and #alternate == 1
        and alternate[1].family == family[1].family) then family = alternate end
    -- A real player can share a trust's name. Never rely on a name to
    -- override an explicit player flag or authorize a dismissal.
    if spawn ~= 14 and (spawn == 1 or mob.is_npc == false or mob.is_npc == 0) then
        if entry and family and entry.family == family[1].family then
            return entry, 'conflicting flags'
        end
        return nil, 'player'
    end
    if entry then return entry, 'model' end
    local verified = spawn == 14 or mob.is_npc == true or mob.is_npc == 1
    if family and #family == 1 then
        return family[1], verified and 'NPC name' or 'name only'
    end
    if family then
        return nil, 'ambiguous', 'Cannot tell which '..family[1].party..' is active. Try //tdk debug.'
    end
    if verified then return nil, 'unrecognized NPC', 'Unrecognized party NPC. Try //tdk debug.' end
    -- A named player beyond entity range has no mob. Only wait when the
    -- slot has no name either, since it could still turn out to be a trust.
    if not member.mob and member.zone == zone and not mob.name and (member.name or '') == '' then
        return nil, 'loading', 'Party data is loading. Try again shortly.'
    end
    return nil, 'no match'
end

function roster.snapshot(debug_lines)
    local party = ffxi.get_party() or {}
    local current = {party=party, ids={}, active={}, unverified={}, known=ffxi.get_spells() or {},
                     recasts=ffxi.get_spell_recasts() or {}, limit=capacity()}
    local count, zone = 1, ffxi.get_info().zone
    for i=1,5 do
        local slot = 'p'..i
        local member = party[slot]
        if not member and ffxi.get_mob_by_target then
            local target = ffxi.get_mob_by_target(slot)
            if target and target.in_party and target.name then
                member = {mob=target, name=target.name, source='target'}
            end
        end
        if member then
            count = count + 1
            local trace = debug_lines and {}
            local entry, reason, err = identify(member,slot,zone,trace)
            if trace then
                table.insert(debug_lines, ('%s %s -> %s (%s)'):format(slot,trace.info or '',
                    entry and entry.name or '-', reason))
            end
            if entry then
                table.insert(current.ids, entry.id)
                current.active[entry.id] = true
                if reason == 'name only' or reason == 'conflicting flags' then
                    current.unverified[entry.id] = true
                end
            elseif err then
                current.error = current.error or err
            end
        end
    end
    if party.party1_count and party.party1_count > count then
        current.error = 'Waiting for the full party list.'
    end
    current.count = math.max(count, party.party1_count or 0)
    return current
end

function roster.diagnose()
    local lines = {}
    local current = roster.snapshot(lines)
    local function log(str) windower.add_to_chat(207, '[TrustDeck] '..str) end
    log(('v%s | %d trust spells | %d party members | %d trusts detected'):format(
        _addon.version,#roster.list,current.count,#current.ids))
    for _,line in ipairs(lines) do log(line) end
    if current.error then log(current.error) end
end

function roster.capture()
    local current = roster.snapshot()
    if current.error then return nil, current.error end
    if #current.ids == 0 then return nil, 'No summoned trusts found in your party.' end
    return current.ids, roster.validate(current.ids)
end

function roster.cooldown(current, id)
    return math.ceil((current.recasts[roster.by_id[id].recast] or 0) / 60)
end

function roster.extras(current, ids)
    local wanted, extras = {}, {}
    for _, id in ipairs(ids) do wanted[id] = true end
    for _, id in ipairs(current.ids) do
        if not wanted[id] then table.insert(extras, id) end
    end
    return extras
end

return roster
