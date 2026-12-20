--Magician's Adage (custom)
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
	--Damage after an opponent's card has left the field by a Timelord monster effect this turn
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_DAMAGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCondition(s.damcon)
	e1:SetTarget(s.damtg)
	e1:SetOperation(s.damop)
	c:RegisterEffect(e1)
	--Activate from hand during your turn
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_TRAP_ACT_IN_HAND)
	e2:SetCondition(s.handcon)
	c:RegisterEffect(e2)
	--Banish from GY to immediately Synchro Summon
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(aux.Stringid(id,1))
	e3:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e3:SetType(EFFECT_TYPE_QUICK_O)
	e3:SetCode(EVENT_FREE_CHAIN)
	e3:SetRange(LOCATION_GRAVE)
	e3:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_CANNOT_NEGATE|EFFECT_FLAG_CANNOT_INACTIVATE)
	e3:SetCost(Cost.SelfBanish)
	e3:SetTarget(s.syntg)
	e3:SetOperation(s.synop)
	c:RegisterEffect(e3)
	--Track all cards that leave either player's field this turn
	aux.GlobalCheck(s,function()
		local ge=Effect.GlobalEffect()
		ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		ge:SetCode(EVENT_LEAVE_FIELD)
		ge:SetOperation(s.countop)
		Duel.RegisterEffect(ge,0)
	end)
end
s.listed_series={SET_TIMELORD}
--Custom Timelords (old and updated IDs); require a monster, not a Spell/Trap.
function s.istimelord(c)
	return s.is_timelord(c)
end
function s.handcon(e)
	return Duel.IsTurnPlayer(e:GetHandlerPlayer())
end
function s.timelordreason(re)
	if not re or not s.istimelord(re:GetHandler()) then return false end
	--Synchro procedures and pre-Summon costs are not activated monster effects.
	--Accept them explicitly, including while their handler is in the Extra Deck.
	local code=re:GetCode()
	return re:IsMonsterEffect() or code==EFFECT_SPSUMMON_PROC or code==EFFECT_SPSUMMON_COST
end
function s.leavefilter(c,re)
	return c:IsReason(REASON_EFFECT) and s.timelordreason(c:GetReasonEffect() or re)
end
function s.countop(e,tp,eg,ep,ev,re,r,rp)
	for tc in aux.Next(eg) do
		if tc:IsPreviousLocation(LOCATION_ONFIELD) then
			local p=tc:GetPreviousControler()
			if p==0 or p==1 then
				--Keep the original total of ALL cards that left this player's field.
				Duel.RegisterFlagEffect(p,id,RESET_PHASE|PHASE_END,0,1)
				--Remember that a qualifying Timelord effect removed at least one.
				if s.leavefilter(tc,re) and Duel.GetFlagEffect(p,id+100000000)==0 then
					Duel.RegisterFlagEffect(p,id+100000000,RESET_PHASE|PHASE_END,0,1)
				end
			end
		end
	end
end
function s.damcon(e,tp,eg,ep,ev,re,r,rp)
	--Do not require a response to EVENT_LEAVE_FIELD itself; a summon procedure
	--may still be running at that point. Activate in the next legal window,
	--or later in the same turn.
	return Duel.GetFlagEffect(1-tp,id+100000000)>0
		and Duel.GetFlagEffect(1-tp,id)>0
end
function s.damtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetOperationInfo(0,CATEGORY_DAMAGE,nil,0,1-tp,Duel.GetFlagEffect(1-tp,id)*300)
end
function s.damop(e,tp,eg,ep,ev,re,r,rp)
	local ct=Duel.GetFlagEffect(1-tp,id)
	if ct>0 then Duel.Damage(1-tp,ct*300,REASON_EFFECT) end
end
function s.synfilter(c,mg)
	return c:IsType(TYPE_SYNCHRO) and c:IsAttack(0) and c:IsSynchroSummonable(nil,mg)
end
function s.syntg(e,tp,eg,ep,ev,re,r,rp,chk)
	local mg=Duel.GetMatchingGroup(Card.IsFaceup,tp,LOCATION_MZONE,0,nil)
	if chk==0 then return Duel.IsExistingMatchingCard(s.synfilter,tp,LOCATION_EXTRA,0,1,nil,mg) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_EXTRA)
end
function s.synop(e,tp,eg,ep,ev,re,r,rp)
	local mg=Duel.GetMatchingGroup(Card.IsFaceup,tp,LOCATION_MZONE,0,nil)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,s.synfilter,tp,LOCATION_EXTRA,0,1,1,nil,mg)
	if #g>0 then Duel.SynchroSummon(tp,g:GetFirst(),nil,mg) end
end
