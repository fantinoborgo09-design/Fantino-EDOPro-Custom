--Adaptrain Incertidumbre Calida (custom EDOPro)
--ID: 660137 | Setcode: 0x660 | Normal Spell
--Requires a new duel after installation. No changes to official scripts.
local s,id=GetID()
local FLAG=id
local ARC_TRAIN,ARC_DRAGON=0x660,0x661
local ACTION=EFFECT_TYPE_ACTIVATE|EFFECT_TYPE_IGNITION|EFFECT_TYPE_TRIGGER_O
    |EFFECT_TYPE_TRIGGER_F|EFFECT_TYPE_QUICK_O|EFFECT_TYPE_QUICK_F
local FLAGS=EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_CANNOT_NEGATE
    |EFFECT_FLAG_CANNOT_INACTIVATE
local patched=setmetatable({},{__mode="k"})
local bound=setmetatable({},{__mode="k"})
local context=nil
local movement={}
-- Only restriction codes, not ordinary negation, immunity, damage or destruction.
-- Optional constants are resolved by name for compatibility with older cores.
for _,name in ipairs({
    "EFFECT_CANNOT_DRAW","EFFECT_CANNOT_TO_HAND","EFFECT_CANNOT_TO_DECK",
    "EFFECT_CANNOT_TO_GRAVE","EFFECT_CANNOT_TO_GRAVE_AS_COST",
    "EFFECT_CANNOT_REMOVE","EFFECT_CANNOT_DISCARD_HAND",
    "EFFECT_CANNOT_DISCARD_DECK","EFFECT_CANNOT_USE_AS_COST",
    "EFFECT_CANNOT_SPECIAL_SUMMON","EFFECT_CANNOT_SUMMON",
    "EFFECT_CANNOT_FLIP_SUMMON","EFFECT_CANNOT_MSET","EFFECT_CANNOT_SSET",
    "EFFECT_CANNOT_RELEASE","EFFECT_CANNOT_RELEASE_SUM","EFFECT_CANNOT_RELEASE_NONSUM",
    "EFFECT_CANNOT_CHANGE_POSITION","EFFECT_CANNOT_CHANGE_POS_E",
    "EFFECT_CANNOT_CHANGE_CONTROL","EFFECT_CANNOT_TURN_SET",
    "EFFECT_CANNOT_PLACE_COUNTER","EFFECT_CANNOT_BE_MATERIAL",
    "EFFECT_CANNOT_BE_FUSION_MATERIAL","EFFECT_CANNOT_BE_SYNCHRO_MATERIAL",
    "EFFECT_CANNOT_BE_XYZ_MATERIAL","EFFECT_CANNOT_BE_LINK_MATERIAL",
    "EFFECT_CANNOT_BE_RITUAL_MATERIAL","EFFECT_CANNOT_EQUIP",
    "EFFECT_CANNOT_USE_AS_EQUIP","EFFECT_NECRO_VALLEY"
}) do
    local code=_G[name]
    if type(code)=="number" then movement[code]=true end
end

function s.arc(c)
    if not c then return false end
    local n=c:GetOriginalCode()
    if n>=660100 and n<=660137 then return true end
    if c.IsOriginalSetCard then
        return c:IsOriginalSetCard(ARC_TRAIN) or c:IsOriginalSetCard(ARC_DRAGON)
    end
    return c:IsSetCard(ARC_TRAIN) or c:IsSetCard(ARC_DRAGON)
end
function s.active(tp)
    return (tp==0 or tp==1) and Duel.GetFlagEffect(tp,FLAG)>0
end
function s.foe(e,tp)
    return e and (tp==0 or tp==1) and e:GetOwnerPlayer()==1-tp
end
function s.eligible(c,tp)
    -- The spell itself has anti-lock protection even before resolving.
    return c and (c:GetOriginalCode()==id or (s.active(tp) and s.arc(c)))
end
function s.effecteligible(re,tp)
    return re and s.eligible(re:GetHandler(),tp)
end
function s.isaction(e)
    local t=e:GetType()
    return (t&ACTION)~=0 or ((t&EFFECT_TYPE_CONTINUOUS)~=0 and e:GetCode()>=1000)
end
function s.inarchetypeaction(lock)
    local A=aux.AdaptrainCompat
    local x=context or (A and A.context)
    return x and x.effect and s.active(x.player) and s.foe(lock,x.player)
        and s.arc(x.effect:GetHandler()) and s.isaction(x.effect)
end

-- Also works with archetype effects that were registered without the shared
-- compatibility wrapper. Preserve callback arguments, returns and errors.
function s.bind(e)
    if bound[e] or not s.isaction(e) then return end
    bound[e]=true
    for _,k in ipairs({"Condition","Cost","Target","Operation"}) do
        local get,set=e["Get"..k],e["Set"..k]
        if get and set then
            local f=get(e)
            local A=aux.AdaptrainCompat
            if type(f)=="function" and not (A and A.wrapped and A.wrapped[f]) then
                set(e,function(re,tp,...)
                    local previous=context
                    local player=tp
                    if player~=0 and player~=1 then player=re:GetHandlerPlayer() end
                    context={effect=re,player=player}
                    local result=table.pack(pcall(f,re,tp,...))
                    context=previous
                    if not result[1] then error(result[2],0) end
                    return table.unpack(result,2,result.n)
                end)
            end
        end
    end
end

-- Change only the restriction's applicability, never reset/destroy its source.
-- A player-side prohibition with a value callback (e.g. Anti-Spell Fragrance,
-- Inspector Boarder) can exempt the precise effect attempting activation.
function s.patch(e)
    if not e or patched[e] then return end
    local code=e:GetCode()
    if code==EFFECT_CANNOT_ACTIVATE then
        patched[e]=true
        local old=e:GetValue()
        e:SetValue(function(lock,re,tp,...)
            if tp~=0 and tp~=1 then tp=re and re:GetHandlerPlayer() end
            if s.foe(lock,tp) and s.effecteligible(re,tp) then return false end
            if type(old)=="function" then return old(lock,re,tp,...) end
            return old~=nil and old~=false and old~=0
        end)
    elseif code==EFFECT_CANNOT_TRIGGER or code==EFFECT_FORBIDDEN then
        patched[e]=true
        local t=e:GetType()
        local prop=e:GetProperty()
        if (t&EFFECT_TYPE_FIELD)~=0 and (prop&EFFECT_FLAG_PLAYER_TARGET)==0 then
            local old=e:GetTarget()
            e:SetTarget(function(lock,tc,...)
                local tp=tc:GetControler()
                if s.foe(lock,tp) and s.eligible(tc,tp) then return false end
                return not old or old(lock,tc,...)
            end)
        elseif (t&EFFECT_TYPE_SINGLE)~=0 then
            local old=e:GetCondition()
            e:SetCondition(function(lock,...)
                local tc=lock:GetHandler()
                if tc and s.foe(lock,tc:GetControler()) and s.eligible(tc,tc:GetControler()) then
                    return false
                end
                return not old or old(lock,...)
            end)
        end
    elseif movement[code] and (s.active(0) or s.active(1)) then
        patched[e]=true
        local old=e:GetCondition()
        -- Droll and comparable lingering restrictions remain active outside
        -- protected callbacks, even if they apply to both players.
        e:SetCondition(function(lock,...)
            if s.inarchetypeaction(lock) then return false end
            return not old or old(lock,...)
        end)
    end
end

-- Necrovalley-like effects may additionally use an EVENT_CHAIN_SOLVING
-- callback for their negation. Recognize that family by effect code rather
-- than by card ID; do not suppress generic negation from unrelated cards.
function s.patchnecro(e)
    if (not s.active(0) and not s.active(1)) or patched[e] or e:GetCode()~=EVENT_CHAIN_SOLVING
        or (e:GetType()&EFFECT_TYPE_CONTINUOUS)==0 then return end
    local old=e:GetOperation()
    if not old then return end
    patched[e]=true
    e:SetOperation(function(lock,tp,eg,ep,ev,re,r,rp,...)
        if s.active(rp) and s.foe(lock,rp) and s.effecteligible(re,rp) then return end
        return old(lock,tp,eg,ep,ev,re,r,rp,...)
    end)
end

function s.scan()
    -- Registered player effects include restrictions left by cards that
    -- have already resolved and are no longer on the field.
    for p=0,1 do
        for _,e in ipairs({Duel.GetPlayerEffect(p)}) do s.patch(e) end
    end
    -- Field effects, effects in the GY, and single-card restrictions.
    local loc=LOCATION_ONFIELD|LOCATION_GRAVE|LOCATION_REMOVED|LOCATION_HAND
        |LOCATION_DECK|LOCATION_EXTRA
    local g=Duel.GetFieldGroup(0,loc,loc)
    for tc in aux.Next(g) do
        local effects={tc:GetOwnEffects()}
        local necro=false
        for _,e in ipairs(effects) do
            if e:GetCode()==EFFECT_NECRO_VALLEY then necro=true end
        end
        for _,e in ipairs(effects) do
            s.patch(e)
            if necro then s.patchnecro(e) end
            -- The compatibility pack already binds most of these; binding
            -- here also covers custom effects not using that registry.
            if (s.active(0) or s.active(1)) and s.arc(tc) and tc:GetOriginalCode()~=id then s.bind(e) end
        end
    end
end

function s.initial_effect(c)
    local e1=Effect.CreateEffect(c)
    e1:SetType(EFFECT_TYPE_ACTIVATE)
    e1:SetCode(EVENT_FREE_CHAIN)
    e1:SetProperty(FLAGS)
    e1:SetOperation(s.activate)
    c:RegisterEffect(e1)
    -- Also protect the activation effect against continuous card negation
    -- while the Normal Spell is face-up. Not blanket immunity to removal.
    local e2=Effect.CreateEffect(c)
    e2:SetType(EFFECT_TYPE_SINGLE)
    e2:SetCode(EFFECT_CANNOT_DISABLE)
    e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_SINGLE_RANGE)
    e2:SetRange(LOCATION_HAND|LOCATION_SZONE)
    c:RegisterEffect(e2)
    -- Watch from the start, so this card can bypass activation prohibitions
    -- before its permanent effect has been established.
    if not s.global_check then
        s.global_check=true
        for _,event in ipairs({EVENT_ADJUST,EVENT_CHAIN_SOLVED}) do
            local ge=Effect.GlobalEffect()
            ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
            ge:SetCode(event)
            ge:SetOperation(s.scan)
            Duel.RegisterEffect(ge,0)
        end
    end
end

function s.activate(e,tp,eg,ep,ev,re,r,rp)
    if s.active(tp) then return end
    Duel.RegisterFlagEffect(tp,FLAG,0,0,1)
    local e1=Effect.CreateEffect(e:GetHandler())
    e1:SetType(EFFECT_TYPE_FIELD)
    e1:SetCode(EFFECT_CANNOT_ACTIVATE)
    e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET|EFFECT_FLAG_CANNOT_DISABLE)
    e1:SetTargetRange(1,0)
    e1:SetValue(s.aclimit)
    Duel.RegisterEffect(e1,tp)
    -- Deliberately no SetReset: both the protection and restriction last
    -- until the duel ends and do not depend on the spell's location.
    s.scan()
end
function s.aclimit(e,re,tp)
    return not s.arc(re:GetHandler())
end
