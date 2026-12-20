--Divine Temple
local s,id=GetID()
-- Timelord compatibility: official setcode and the current custom CDB IDs.
-- Original IDs are used so temporary name changes do not break custom recognition.
local CUSTOM_TIMELORDS={[660007]=true,[660008]=true,[660009]=true,[660010]=true,[660011]=true,[660021]=true}
function s.is_custom_timelord(c)
	if not c or not c:IsMonster() then return false end
	local code1,code2=c:GetOriginalCodeRule()
	return CUSTOM_TIMELORDS[code1] or CUSTOM_TIMELORDS[code2] or false
end
function s.is_timelord(c)
	return c~=nil and c:IsMonster() and (c:IsSetCard(SET_TIMELORD) or s.is_custom_timelord(c))
end
function s.is_timelord_card(c)
	return c~=nil and (c:IsSetCard(SET_TIMELORD) or s.is_custom_timelord(c))
end
function s.mentions_timelord(c)
	return c~=nil and (c:ListsArchetype(SET_TIMELORD) or s.is_custom_timelord(c))
end
local EMPTY_MACHINE=9409625
local INFINITE_MACHINE=36894320
local INFINITE_LIGHT=72883039
function s.initial_effect(c)
	--Activate: place Empty Machine face-up in the Spell & Trap Zone
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	c:RegisterEffect(e1)
	--Cards on the field or in either GY cannot be banished by effects
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_CANNOT_REMOVE)
	e2:SetRange(LOCATION_FZONE)
	e2:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e2:SetTargetRange(1,1)
	e2:SetTarget(s.rmlimit)
	c:RegisterEffect(e2)
	--Continuous Traps cannot be destroyed by effects
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
	e3:SetRange(LOCATION_FZONE)
	e3:SetTargetRange(LOCATION_ONFIELD,LOCATION_ONFIELD)
	e3:SetProperty(EFFECT_FLAG_SET_AVAILABLE)
	e3:SetTarget(s.indtg)
	e3:SetValue(1)
	c:RegisterEffect(e3)
	--Unaffected by card effects while you control a Timelord monster
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_SINGLE)
	e4:SetCode(EFFECT_IMMUNE_EFFECT)
	e4:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e4:SetRange(LOCATION_FZONE)
	e4:SetCondition(s.immcon)
	e4:SetValue(1)
	c:RegisterEffect(e4)
	--Empty Machine: your cards' effects cannot be disabled
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD)
	e5:SetCode(EFFECT_CANNOT_DISABLE)
	e5:SetRange(LOCATION_FZONE)
	e5:SetTargetRange(LOCATION_ONFIELD,0)
	e5:SetCondition(s.emptycon)
	c:RegisterEffect(e5)
	--Empty Machine: your activated effects cannot be negated
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_FIELD)
	e6:SetCode(EFFECT_CANNOT_DISEFFECT)
	e6:SetRange(LOCATION_FZONE)
	e6:SetCondition(s.emptycon)
	e6:SetValue(s.disval)
	c:RegisterEffect(e6)
	--Infinite Machine: your cards cannot be sent to the GY by opponent's effects
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_FIELD)
	e7:SetCode(EFFECT_CANNOT_TO_GRAVE)
	e7:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e7:SetRange(LOCATION_FZONE)
	e7:SetTargetRange(0,1)
	e7:SetCondition(s.machinecon)
	e7:SetTarget(s.gylimit)
	c:RegisterEffect(e7)
	--Infinite Light: opponent cannot Tribute your Timelord monsters
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetCode(EFFECT_CANNOT_RELEASE)
	e8:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e8:SetRange(LOCATION_FZONE)
	e8:SetTargetRange(0,1)
	e8:SetCondition(s.lightcon)
	e8:SetTarget(s.reltg)
	c:RegisterEffect(e8)
	--Infinite Light: opponent cannot use your Timelords as Summon material
	local e9=Effect.CreateEffect(c)
	e9:SetType(EFFECT_TYPE_FIELD)
	e9:SetCode(EFFECT_CANNOT_BE_MATERIAL)
	e9:SetRange(LOCATION_FZONE)
	e9:SetTargetRange(LOCATION_MZONE,0)
	e9:SetCondition(s.lightcon)
	e9:SetTarget(s.mattg)
	e9:SetValue(s.matval)
	c:RegisterEffect(e9)
	--Activate this Field Spell from the GY
	local e10=Effect.CreateEffect(c)
	e10:SetDescription(aux.Stringid(id,1))
	e10:SetType(EFFECT_TYPE_IGNITION)
	e10:SetRange(LOCATION_GRAVE)
	e10:SetCost(s.actcost)
	e10:SetTarget(s.acttg)
	e10:SetOperation(s.actop)
	c:RegisterEffect(e10)
end
s.listed_names={EMPTY_MACHINE,INFINITE_MACHINE,INFINITE_LIGHT}
s.listed_series={SET_TIMELORD}
function s.placefilter(c)
	return c:IsCode(EMPTY_MACHINE) and not c:IsForbidden()
end
function s.canplace(tp)
	return Duel.GetLocationCount(tp,LOCATION_SZONE)>0
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.placefilter),tp,LOCATION_HAND+LOCATION_GRAVE+LOCATION_DECK,0,1,nil)
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return s.canplace(tp) end
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	if not e:GetHandler():IsRelateToEffect(e) or Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOFIELD)
	local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.placefilter),tp,LOCATION_HAND+LOCATION_GRAVE+LOCATION_DECK,0,1,1,nil)
	local tc=g:GetFirst()
	if tc then Duel.MoveToField(tc,tp,tp,LOCATION_SZONE,POS_FACEUP,true) end
end
function s.rmlimit(e,c,rp,r,re)
	return c:IsLocation(LOCATION_ONFIELD+LOCATION_GRAVE) and r&REASON_EFFECT~=0
end
function s.indtg(e,c)
	return c:IsType(TYPE_TRAP) and c:IsType(TYPE_CONTINUOUS)
end
function s.tfilter(c)
	return c:IsFaceup() and s.is_timelord(c)
end
function s.immcon(e)
	return Duel.IsExistingMatchingCard(s.tfilter,e:GetHandlerPlayer(),LOCATION_MZONE,0,1,nil)
end
function s.machinefilter(c,code)
	return c:IsCode(code) and (c:IsLocation(LOCATION_GRAVE) or c:IsFaceup())
end
function s.hasmachine(e,code)
	local tp=e:GetHandlerPlayer()
	return Duel.IsExistingMatchingCard(s.machinefilter,tp,LOCATION_ONFIELD+LOCATION_GRAVE,LOCATION_ONFIELD+LOCATION_GRAVE,1,nil,code)
end
function s.emptycon(e)
	return s.hasmachine(e,EMPTY_MACHINE)
end
function s.machinecon(e)
	return s.hasmachine(e,INFINITE_MACHINE)
end
function s.lightcon(e)
	return s.hasmachine(e,INFINITE_LIGHT)
end
function s.disval(e,ct)
	return Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_PLAYER)==e:GetHandlerPlayer()
end
--Player-target restriction: e, card, sending player, reason, reason effect
function s.gylimit(e,c,rp,r,re)
	return c:IsControler(e:GetHandlerPlayer()) and rp==1-e:GetHandlerPlayer()
		and (r&REASON_EFFECT)~=0 and (r&(REASON_COST|REASON_RULE|REASON_BATTLE))==0
end
function s.reltg(e,c)
	return c:IsControler(e:GetHandlerPlayer()) and c:IsLocation(LOCATION_MZONE) and s.tfilter(c)
end
function s.mattg(e,c)
	return s.tfilter(c)
end
function s.matval(e,c,sumtype,tp)
	return tp==1-e:GetHandlerPlayer()
end
function s.costfilter(c)
	return s.mentions_timelord(c) and c:IsAbleToDeckOrExtraAsCost()
end
function s.actcost(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return Duel.IsExistingMatchingCard(s.costfilter,tp,LOCATION_GRAVE,0,1,c) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
	local g=Duel.SelectMatchingCard(tp,s.costfilter,tp,LOCATION_GRAVE,0,1,1,c)
	Duel.SendtoDeck(g,nil,SEQ_DECKSHUFFLE,REASON_COST)
end
function s.acttg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return not e:GetHandler():IsForbidden() and s.canplace(tp) end
end
function s.actop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsRelateToEffect(e) and s.canplace(tp) then
		Duel.ActivateFieldSpell(c,e,tp,eg,ep,ev,re,r,rp,tp)
	end
end
