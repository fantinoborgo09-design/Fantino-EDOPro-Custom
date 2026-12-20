--Espantado por los Timelords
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
	--Negate the opponent's effect and effects of cards with that original name for the rest of the Duel
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_DISABLE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_CHAINING)
	e1:SetCondition(s.negcon)
	e1:SetTarget(s.negtg)
	e1:SetOperation(s.negop)
	c:RegisterEffect(e1)
	--Can be activated the turn it is Set while you control a "Timelord" monster
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(EFFECT_FLAG_SET_AVAILABLE)
	e2:SetCode(EFFECT_QP_ACT_IN_SET_TURN)
	e2:SetCondition(s.qpcon)
	c:RegisterEffect(e2)
	--Set this card from the GY when a "Timelord" monster returns to the Deck or Extra Deck
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(aux.Stringid(id,0))
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e3:SetCode(EVENT_TO_DECK)
	e3:SetRange(LOCATION_GRAVE)
	e3:SetCondition(s.setcon)
	e3:SetTarget(s.settg)
	e3:SetOperation(s.setop)
	c:RegisterEffect(e3)
end
s.listed_series={SET_TIMELORD}
function s.negcon(e,tp,eg,ep,ev,re,r,rp)
	return rp==1-tp and Duel.IsChainDisablable(ev)
end
function s.negtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetOperationInfo(0,CATEGORY_DISABLE,eg,1,0,0)
end
function s.negop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local rc=re:GetHandler()
	local code=rc:GetOriginalCodeRule()
	if not Duel.NegateEffect(ev) then return end
	--Continuous effects of all copies on either field are negated
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetTargetRange(LOCATION_ONFIELD,LOCATION_ONFIELD)
	e1:SetLabel(code)
	e1:SetTarget(s.distg)
	Duel.RegisterEffect(e1,tp)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_DISABLE_TRAPMONSTER)
	e2:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	Duel.RegisterEffect(e2,tp)
	--Negate activated effects of those cards, regardless of activation location
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e3:SetCode(EVENT_CHAIN_SOLVING)
	e3:SetLabel(code)
	e3:SetCondition(s.discon)
	e3:SetOperation(s.disop)
	Duel.RegisterEffect(e3,tp)
	--If you control only face-up monsters with 0 ATK, lock opposing Spell/Trap activations
	if Duel.GetFieldGroupCount(tp,LOCATION_MZONE,0)>0
		and not Duel.IsExistingMatchingCard(s.nonzero,tp,LOCATION_MZONE,0,1,nil) then
		local ph=Duel.GetCurrentPhase()
		if ph==PHASE_BATTLE_START or ph==PHASE_BATTLE_STEP or ph==PHASE_DAMAGE or ph==PHASE_DAMAGE_CAL then
			ph=PHASE_BATTLE
		end
		local e4=Effect.CreateEffect(c)
		e4:SetType(EFFECT_TYPE_FIELD)
		e4:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		e4:SetCode(EFFECT_CANNOT_ACTIVATE)
		e4:SetTargetRange(0,1)
		e4:SetValue(s.aclimit)
		e4:SetReset(RESET_PHASE|ph)
		Duel.RegisterEffect(e4,tp)
	end
end
function s.distg(e,c)
	return c:IsOriginalCodeRule(e:GetLabel())
end
function s.discon(e,tp,eg,ep,ev,re,r,rp)
	return re:GetHandler():IsOriginalCodeRule(e:GetLabel())
end
function s.disop(e,tp,eg,ep,ev,re,r,rp)
	Duel.NegateEffect(ev)
end
function s.nonzero(c)
	return c:IsFacedown() or c:GetAttack()~=0
end
function s.aclimit(e,re,tp)
	return re:IsActiveType(TYPE_SPELL|TYPE_TRAP)
end
function s.qpcon(e)
	return Duel.IsExistingMatchingCard(aux.FaceupFilter(s.is_timelord),e:GetHandlerPlayer(),LOCATION_MZONE,0,1,nil)
end
function s.setfilter(c)
	return s.is_timelord(c) and c:IsLocation(LOCATION_DECK|LOCATION_EXTRA)
		and not c:IsPreviousLocation(LOCATION_DECK|LOCATION_EXTRA)
end
function s.setcon(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsExists(s.setfilter,1,nil)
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
