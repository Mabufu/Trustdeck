-- One action at a time. Only the live party list can confirm an action.
local roster = require('roster')
local profiles = require('profiles')
local ffxi = windower.ffxi
local summon = {}
local queue
-- Keep recovery time across Stop and a new Summon click in the same zone.
local last_cast, last_join

local function guard(current)
    local info, player = ffxi.get_info(), ffxi.get_player()
    if not info.logged_in or not player then return 'Log in first.' end
    if info.mog_house then return 'Leave the Mog House to manage trusts.' end
    if player.status ~= 0 or player.in_combat or (player.vitals and player.vitals.hp == 0) then
        return 'Stand idle and out of combat to manage trusts.'
    end
    local party = current.party
    if (party.party2_count or 0) + (party.party3_count or 0) > 0 then
        return 'Cannot manage trusts in an alliance.'
    end
    if current.count > 1 and party.party1_leader ~= player.id then
        return 'Only the party leader can manage trusts.'
    end
    return current.error
end

-- Preflight the whole set before dismissing anyone, then recheck on each step.
local function plan(current, ids, dismiss)
    local err = guard(current) or roster.validate(ids)
    if err then return nil, err end
    local extras = roster.extras(current, ids)
    local missing, release = {}, {}
    for _, id in ipairs(ids) do
        if not current.active[id] then
            local entry = roster.by_id[id]
            if not current.known[id] then return nil, entry.name..' is not learned or available.' end
            local seconds = roster.cooldown(current, id)
            if seconds > 0 then return nil, entry.name..' is on cooldown for '..seconds..'s.' end
            table.insert(missing, id)
        end
    end
    for _, extra in ipairs(extras) do
        if dismiss[extra] then
            if current.unverified[extra] then
                return nil, 'Cannot verify '..roster.by_id[extra].name..' as an NPC. Switch canceled.'
            end
            table.insert(release, extra)
        else
            for _, id in ipairs(missing) do
                if roster.by_id[id].family == roster.by_id[extra].family then
                    return nil, 'Another version is active. Choose Switch set.'
                end
            end
        end
    end
    if #current.ids + #missing - #release > current.limit then
        return nil, 'Trust limit is '..current.limit..'. Reduce the set or dismiss extra trusts.'
    end
    if current.count + #missing - #release > 6 then return nil, 'Not enough free party slots.' end
    if release[1] then return {id=release[1], release=true} end
    if missing[1] then return {id=missing[1], release=false} end
    return nil
end

function summon.running() return queue ~= nil end
function summon.dismissing_all() return queue and queue.release_all ~= nil end
function summon.stop() queue = nil end
function summon.reset()
    queue, last_cast, last_join = nil, nil, nil
end

function summon.start(ids, confirmed, report, delay)
    if queue then return report('Already summoning. Stop the current set first.') end
    local dismiss = {}
    for _, id in ipairs(confirmed or {}) do dismiss[id] = true end
    local current = roster.snapshot()
    if confirmed and table.concat(roster.extras(current, ids), ',') ~= table.concat(confirmed, ',') then
        return report('Party changed. Review the switch again.')
    end
    local action, err = plan(current, ids, dismiss)
    if err then return report(err) end
    if not action then return report('All selected trusts are already present.') end
    queue = {ids=ids, dismiss=dismiss, next_at=0, report=report, zone=ffxi.get_info().zone,
             delay=delay or profiles.default_delay}
    summon.tick(os.clock())
end

-- A dismissal has no target profile. Keep only the reviewed party order and
-- never turn an empty or invalid profile into permission to dismiss trusts.
function summon.dismiss_all(confirmed, report)
    if queue then return report('Finish the current action first.') end
    local err = roster.validate(confirmed)
    if err then return report(err) end
    queue = {release_all={unpack(confirmed)}, next_at=0, report=report, zone=ffxi.get_info().zone}
    summon.tick(os.clock())
end

local function next_dismissal(current, remaining)
    if table.concat(current.ids, ',') ~= table.concat(remaining, ',') then
        return nil, 'Party changed. Review Dismiss all again.'
    end
    for _,id in ipairs(remaining) do
        if current.unverified[id] then
            return nil, 'Cannot verify '..roster.by_id[id].name..' as an NPC. Dismissal stopped.'
        end
    end
    if not remaining[1] then return nil, 'All trusts dismissed.' end
    return {id=remaining[1], release=true}
end

local function finish(message)
    local report = queue.report
    queue = nil
    report(message)
end

function summon.tick(now)
    local q = queue
    if not q then return end
    if ffxi.get_info().zone ~= q.zone then return finish('Zone changed. Queue stopped.') end
    local current = roster.snapshot()
    -- Allow a newly joined party member's model to load during confirmation.
    if q.pending and current.error and now < q.deadline then return end
    local err = guard(current)
    if err then return finish(err) end
    if q.pending then
        local action = q.pending
        if (current.active[action.id] == true) == action.release then
            if now >= q.deadline then
                return finish('No party update for '..roster.by_id[action.id].name..'. Check the game log.')
            end
            return
        end
        if q.release_all then
            table.remove(q.release_all, 1)
        else
            q.dismiss[action.id] = nil
        end
        q.pending = nil
        if action.release then
            q.next_at = math.max(q.next_at, now + 0.9)
        else
            last_join = now
        end
    end
    if now < q.next_at and not q.release_all then return end
    local action, reason
    if q.release_all then
        action, reason = next_dismissal(current, q.release_all)
        if action and now < q.next_at then return end
    else
        action, reason = plan(current, q.ids, q.dismiss)
    end
    if not action then return finish(reason or 'Set ready. All selected trusts are present.') end
    local entry = roster.by_id[action.id]
    if not action.release and last_cast then
        -- A late party update must not consume the entire recovery window.
        local ready = math.max(last_cast + q.delay, last_join and last_join + 3 or 0)
        local seconds = math.ceil(ready - now)
        if seconds > 0 then
            if q.remaining ~= seconds then
                q.remaining = seconds
                q.report('Summoning '..entry.name..' in '..seconds..'s.', true)
            end
            return
        end
    end
    q.remaining = nil
    q.pending, q.deadline = action, now + 12
    if action.release then
        q.next_at = now + 1.5
        q.report('Dismissing '..entry.name..' ...', true)
        windower.chat.input('/retr '..entry.party)
    else
        last_cast, last_join = now, nil
        q.report('Summoning '..entry.name..' ...', true)
        windower.chat.input('/ma "'..windower.to_shift_jis(entry.command)..'" <me>')
    end
end

return summon
