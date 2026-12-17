local bit = require('bit')
local game = {}
local mm = AshitaCore:GetMemoryManager()
local party, entity = mm:GetParty(), mm:GetEntity()
local keyboard = AshitaCore:GetInputManager():GetKeyboard()
local owns_block = false
local function yes(v) return v == true or (type(v)=='number' and v~=0) end

function game.log(message)
    AshitaCore:GetChatManager():AddChatMessage(207,false,'[TrustDeck] '..message)
end
function game.input(command)
    AshitaCore:GetChatManager():QueueCommand(1,command)
end
function game.chat_open()
    return yes(AshitaCore:GetChatManager():IsInputOpen())
end
function game.block(enable)
    if enable and not owns_block and not yes(keyboard:GetBlockInput()) then
        keyboard:SetBlockInput(true)
        owns_block=true
    elseif not enable and owns_block then
        keyboard:SetBlockInput(false)
        owns_block=false
    end
end
game.dir = AshitaCore:GetInstallPath()..'/addons/trustdeck/data/'
function game.get_player()
    local index,id,name = party:GetMemberTargetIndex(0),party:GetMemberServerId(0),party:GetMemberName(0)
    if not index or index<=0 or index>=2304 or not id or id==0 or not name
        or not name:match('^%a+$') or entity:GetServerId(index)~=id then return end
    return {id=id,name=name,status=entity:GetStatus(index),vitals={hp=party:GetMemberHP(0)}}
end
function game.get_info()
    return {logged_in=game.get_player()~=nil,zone=party:GetMemberZone(0)}
end
function game.get_party()
    local result={party1_count=party:GetAlliancePartyMemberCount1(),
        party1_leader=party:GetAlliancePartyLeaderServerId1(),party2_count=0,party3_count=0}
    for i=1,17 do
        if yes(party:GetMemberIsActive(i)) then
            if i>=6 then result.party2_count=1; break end
            local index,id=party:GetMemberTargetIndex(i),party:GetMemberServerId(i)
            local member={name=party:GetMemberName(i),zone=party:GetMemberZone(i),id=id,index=index}
            result['p'..i]=member
            if index and index>0 and index<2304 and id and id~=0 and entity:GetServerId(index)==id then
                local flags=entity:GetSpawnFlags(index)
                local owner=entity:GetTrustOwnerTargetIndex(index)
                local npc=bit.band(flags,3)==2 and (owner>0 or bit.band(flags,0x1000)~=0 or bit.band(flags,15)==14)
                local mob={name=entity:GetName(index),is_npc=npc,spawn_type=npc and 14 or 1}
                if npc then
                    mob.models={[1]=bit.band(entity:GetLookHair(index),0xFFF),
                                [0]=bit.band(entity:GetLookHead(index),0xFFF)}
                end
                member.mob=mob
            end
        end
    end
    return result
end
function game.get_key_items()
    local items={}
    for _,id in ipairs({2884,2886}) do
        if yes(mm:GetPlayer():HasKeyItem(id)) then items[#items+1]=id end
    end
    return items
end
local ids={}
function game.spells(models)
    local spells={}
    for offset,model in ipairs(models) do
        if model then
            local id=895+offset
            local spell=AshitaCore:GetResourceManager():GetSpellById(id)
            local name=spell and spell.Name[1]
            if name and name~='' and name~='.' then
                spells[id]={en=name,model=model,type='Trust'}
                ids[#ids+1]=id
            end
        end
    end
    return spells
end
function game.get_spells()
    local known,player={},mm:GetPlayer()
    for _,id in ipairs(ids) do known[id]=yes(player:HasSpell(id)) end
    return known
end
function game.get_spell_recasts()
    local timers,recast={},mm:GetRecast()
    for _,id in ipairs(ids) do timers[id]=recast:GetSpellTimer(id) end
    return timers
end
return game
