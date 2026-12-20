--Foolish Decision (custom)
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
function s.initial_effect(c)
	--Prevent damage for the remainder of the turn (battle damage window)
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_PRE_DAMAGE_CALCULATE)
	e1:SetProperty(EFFECT_FLAG_DAMAGE_STEP|EFFECT_FLAG_DAMAGE_CAL|EFFECT_FLAG_CANNOT_INACTIVATE)
	e1:SetCondition(s.batcon)
	e1:SetOperation(s.nodamop)
	c:RegisterEffect(e1)
	--Prevent damage for the remainder of the turn (effect damage chain)
	local e2=e1:Clone()
	e2:SetCode(EVENT_CHAINING)
	e2:SetCondition(s.effcon)
	c:RegisterEffect(e2)
	--Activate from hand during your turn
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_TRAP_ACT_IN_HAND)
	e3:SetCondition(function(e) return Duel.IsTurnPlayer(e:GetHandlerPlayer()) end)
	c:RegisterEffect(e3)
	--Set this card from the GY by sending a Timelord from your Deck
	local e4=Effect.CreateEffect(c)
	e4:SetDescription(aux.Stringid(id,1))
	e4:SetCategory(CATEGORY_SET)
	e4:SetType(EFFECT_TYPE_IGNITION)
	e4:SetRange(LOCATION_GRAVE)
	e4:SetCountLimit(1,id)
	e4:SetCost(s.setcost)
	e4:SetTarget(s.settg)
	e4:SetOperation(s.setop)
	c:RegisterEffect(e4)
	--When you pay LP due to a card effect, banish this card to recover and make the opponent pay
	local e5=Effect.CreateEffect(c)
	e5:SetDescription(aux.Stringid(id,2))
	e5:SetCategory(CATEGORY_RECOVER)
	e5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_O)
	e5:SetCode(EVENT_PAY_LPCOST)
	e5:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP|EFFECT_FLAG_DAMAGE_CAL)
	e5:SetRange(LOCATION_GRAVE)
	e5:SetCondition(s.paycon)
	e5:SetCost(Cost.SelfBanish)
	e5:SetTarget(s.paytg)
	e5:SetOperation(s.payop)
	c:RegisterEffect(e5)
end
s.listed_series={SET_TIMELORD}
function s.batcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetBattleDamage(tp)>0
end
function s.effcon(e,tp,eg,ep,ev,re,r,rp)
	local ex,g,ct,p,val=Duel.GetOperationInfo(ev,CATEGORY_DAMAGE)
	return ex and (p==tp or p==PLAYER_ALL) and val>0
end
function s.nodamop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetCode(EFFECT_CHANGE_DAMAGE)
	e1:SetTargetRange(1,0)
	e1:SetValue(0)
	e1:SetReset(RESET_PHASE|PHASE_END)
	Duel.RegisterEffect(e1,tp)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_NO_EFFECT_DAMAGE)
	Duel.RegisterEffect(e2,tp)
	local e3=e1:Clone()
	e3:SetCode(EFFECT_AVOID_BATTLE_DAMAGE)
	e3:SetValue(1)
	Duel.RegisterEffect(e3,tp)
	if Duel.GetCurrentPhase()==PHASE_DAMAGE_CAL then Duel.ChangeBattleDamage(tp,0) end
end
function s.setfilter(c)
	return s.is_timelord(c) and c:IsAbleToGraveAsCost()
end
function s.setcost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(s.setfilter,tp,LOCATION_DECK,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local g=Duel.SelectMatchingCard(tp,s.setfilter,tp,LOCATION_DECK,0,1,1,nil)
	Duel.SendtoGrave(g,REASON_COST)
end
function s.settg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_SZONE)>0 and e:GetHandler():IsSSetable() end
end
function s.setop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsRelateToEffect(e) and Duel.GetLocationCount(tp,LOCATION_SZONE)>0 and c:IsSSetable() then
		Duel.SSet(tp,c)
	end
end
function s.paycon(e,tp,eg,ep,ev,re,r,rp)
	return ep==tp and ev>0 and re~=nil
end
function s.paytg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetTargetPlayer(tp)
	Duel.SetTargetParam(ev*2)
	Duel.SetOperationInfo(0,CATEGORY_RECOVER,nil,0,tp,ev*2)
end
function s.payop(e,tp,eg,ep,ev,re,r,rp)
	local p,val=Duel.GetChainInfo(0,CHAININFO_TARGET_PLAYER,CHAININFO_TARGET_PARAM)
	if Duel.Recover(p,val,REASON_EFFECT)>0 then
		--Opponent pays the same amount as the doubled recovery, capped at remaining LP.
		local ct=math.min(val,Duel.GetLP(1-p))
		if ct>0 then Duel.PayLPCost(1-p,ct) end
	end
end
