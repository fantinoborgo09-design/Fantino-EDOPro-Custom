--Timelord Progenitor Yetzirah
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
	c:EnableReviveLimit()
	--2 Tuners + 1 non-Tuner "Timelord" monster
	local syn=Synchro.AddProcedure(c,nil,2,2,Synchro.NonTuner(s.is_timelord),1,1)
	syn:SetOperation(s.synop)
	--Multiple Tuners
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_MULTIPLE_TUNERS)
	c:RegisterEffect(e0)
	--Cannot be destroyed by battle
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	e1:SetValue(1)
	c:RegisterEffect(e1)
	--Cannot be destroyed by opponent's effects
	local e2=e1:Clone()
	e2:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
	e2:SetValue(aux.indoval)
	c:RegisterEffect(e2)
	--Cannot leave the field by opponent's effects (send replacement)
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e3:SetRange(LOCATION_MZONE)
	e3:SetCode(EFFECT_SEND_REPLACE)
	e3:SetTarget(s.reptg)
	e3:SetOperation(function() end)
	c:RegisterEffect(e3)
	--Cannot be Tributed by opponent's effects
	local e4=e1:Clone()
	e4:SetCode(EFFECT_UNRELEASABLE_EFFECT)
	e4:SetValue(s.relval)
	c:RegisterEffect(e4)
	--Take no damage while face-up on the field
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD)
	e5:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_CANNOT_DISABLE)
	e5:SetRange(LOCATION_MZONE)
	e5:SetCode(EFFECT_CHANGE_DAMAGE)
	e5:SetTargetRange(1,0)
	e5:SetValue(0)
	c:RegisterEffect(e5)
	--After this card attacks: inflict damage, then shuffle monsters
	local e6=Effect.CreateEffect(c)
	e6:SetCategory(CATEGORY_DAMAGE+CATEGORY_TODECK)
	e6:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_F)
	e6:SetProperty(EFFECT_FLAG_DAMAGE_STEP)
	e6:SetCode(EVENT_DAMAGE_STEP_END)
	e6:SetCondition(s.damcon)
	e6:SetTarget(s.damtg)
	e6:SetOperation(s.damop)
	c:RegisterEffect(e6)
	--End Phase: return to Extra Deck, search, then optionally Special Summon
	local e7=Effect.CreateEffect(c)
	e7:SetCategory(CATEGORY_TODECK+CATEGORY_TOHAND+CATEGORY_SEARCH+CATEGORY_SPECIAL_SUMMON)
	e7:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_F)
	e7:SetCode(EVENT_PHASE+PHASE_END)
	e7:SetRange(LOCATION_MZONE)
	e7:SetCountLimit(1)
	e7:SetTarget(s.eptg)
	e7:SetOperation(s.epop)
	c:RegisterEffect(e7)
end
s.listed_series={SET_TIMELORD}
s.synchro_nt_required=1
function s.reptg(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return eg:IsContains(c) and c:IsFaceup() and c:IsLocation(LOCATION_MZONE)
		and c:IsReason(REASON_EFFECT) and not c:IsReason(REASON_COST|REASON_BATTLE|REASON_RULE)
		and c:GetReasonPlayer()==1-c:GetControler() end
	return true
end
function s.relval(e,re,rp,c)
	return rp==1-e:GetHandlerPlayer()
end
--Use the native Synchro operation, then apply the pre-Summon effect.
--This happens before the Summon is completed and only for this procedure.
function s.synop(e,tp,eg,ep,ev,re,r,rp,c,...)
	Synchro.Operation(e,tp,eg,ep,ev,re,r,rp,c,...)
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(Card.IsAbleToDeck),tp,0,LOCATION_GRAVE,nil)
	if #g>0 then
		Duel.Hint(HINT_CARD,0,id)
		Duel.SendtoDeck(g,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)
	end
end
--The single DAMAGE_STEP_END event uses ev=0 for the attacker.
function s.damcon(e,tp,eg,ep,ev,re,r,rp)
	return ev==0
end
function s.damtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetOperationInfo(0,CATEGORY_DAMAGE,nil,0,1-tp,math.floor(Duel.GetLP(1-tp)/2))
	Duel.SetPossibleOperationInfo(0,CATEGORY_TODECK,nil,0,1-tp,LOCATION_MZONE|LOCATION_HAND)
end
function s.tdfilter(c,dam)
	return c:IsMonster() and (c:IsLocation(LOCATION_HAND) or c:IsFaceup())
		and c:GetAttack()>=dam and c:IsAbleToDeck()
end
function s.damop(e,tp,eg,ep,ev,re,r,rp)
	local dam=math.floor(Duel.GetLP(1-tp)/2)
	if dam<=0 then return end
	local dealt=Duel.Damage(1-tp,dam,REASON_EFFECT)
	if dealt<=0 then return end
	local g=Duel.GetMatchingGroup(s.tdfilter,tp,0,LOCATION_MZONE|LOCATION_HAND,nil,dealt)
	if #g>0 then
		Duel.BreakEffect()
		Duel.SendtoDeck(g,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)
	end
end
function s.thfilter(c)
	return s.is_timelord_card(c) and c:IsAbleToHand()
end
function s.spfilter(c,e,tp)
	return c:IsMonster() and c:IsLevel(10) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function s.eptg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetOperationInfo(0,CATEGORY_TODECK,e:GetHandler(),1,0,0)
	Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,nil,2,tp,LOCATION_DECK)
	Duel.SetPossibleOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_HAND|LOCATION_GRAVE)
end
function s.epop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or c:IsFacedown() then return end
	if Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)==0 or not c:IsLocation(LOCATION_EXTRA) then return end
	if not Duel.IsExistingMatchingCard(s.thfilter,tp,LOCATION_DECK,0,2,nil) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,s.thfilter,tp,LOCATION_DECK,0,2,2,nil)
	if #g~=2 or Duel.SendtoHand(g,nil,REASON_EFFECT)<2 then return end
	local hg=g:Filter(Card.IsLocation,nil,LOCATION_HAND)
	if #hg>0 then Duel.ConfirmCards(1-tp,hg) end
	if #hg~=2 or Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	if not Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),tp,LOCATION_HAND|LOCATION_GRAVE,0,1,nil,e,tp) then return end
	if not Duel.SelectYesNo(tp,aux.Stringid(id,3)) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local sg=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.spfilter),tp,LOCATION_HAND|LOCATION_GRAVE,0,1,1,nil,e,tp)
	if #sg>0 then Duel.SpecialSummon(sg,0,tp,tp,false,false,POS_FACEUP) end
end
