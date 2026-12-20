--Time Priest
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
	--Add 2 cards that mention "Timelord" when this card leaves the field
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_TOHAND+CATEGORY_SEARCH)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_F)
	e1:SetProperty(EFFECT_FLAG_DAMAGE_STEP+EFFECT_FLAG_DELAY)
	e1:SetCode(EVENT_LEAVE_FIELD)
	e1:SetCondition(s.leavecon)
	e1:SetTarget(s.thtg)
	e1:SetOperation(s.thop)
	c:RegisterEffect(e1)
	--Special Summon itself from the hand or GY
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_SPSUMMON_PROC)
	e2:SetProperty(EFFECT_FLAG_UNCOPYABLE)
	e2:SetRange(LOCATION_HAND)
	e2:SetCountLimit(1,id)
	e2:SetCondition(s.spcon)
	e2:SetOperation(s.spop)
	c:RegisterEffect(e2)
	local e3=e2:Clone()
	e3:SetRange(LOCATION_GRAVE)
	c:RegisterEffect(e3)
	--Search a Timelord monster, then optionally Normal Summon it without Tributing
	local e4=Effect.CreateEffect(c)
	e4:SetDescription(aux.Stringid(id,1))
	e4:SetCategory(CATEGORY_TOHAND+CATEGORY_SEARCH+CATEGORY_SUMMON)
	e4:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_O)
	e4:SetProperty(EFFECT_FLAG_DAMAGE_STEP)
	e4:SetCode(EVENT_SUMMON_SUCCESS)
	e4:SetTarget(s.nstg)
	e4:SetOperation(s.nsop)
	c:RegisterEffect(e4)
	local e5=e4:Clone()
	e5:SetCode(EVENT_SPSUMMON_SUCCESS)
	c:RegisterEffect(e5)
	local e6=e4:Clone()
	e6:SetCode(EVENT_FLIP_SUMMON_SUCCESS)
	c:RegisterEffect(e6)
	--Other Level 10 Synchro Materials can be treated as Level 9
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_SINGLE)
	e7:SetCode(EFFECT_SYNCHRO_MATERIAL_CUSTOM)
	e7:SetOperation(s.synop)
	c:RegisterEffect(e7)
end
s.listed_series={SET_TIMELORD}
function s.leavecon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return c:IsPreviousLocation(LOCATION_MZONE) and (c:IsReason(REASON_BATTLE)
		or (c:IsReason(REASON_EFFECT) and c:GetReasonPlayer()==1-c:GetPreviousControler()))
end
function s.thfilter(c)
	return s.mentions_timelord(c) and c:IsAbleToHand()
end
function s.thtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,2,tp,LOCATION_DECK+LOCATION_GRAVE)
end
function s.thop(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.thfilter),tp,LOCATION_DECK+LOCATION_GRAVE,0,nil)
	if #g<2 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local sg=g:Select(tp,2,2,nil)
	if Duel.SendtoHand(sg,nil,REASON_EFFECT)>0 then
		Duel.ConfirmCards(1-tp,sg:Filter(Card.IsLocation,nil,LOCATION_HAND))
	end
end
function s.nonzerofilter(c)
	return c:IsFacedown() or not c:IsAttack(0)
end
function s.spcon(e,c)
	if c==nil then return true end
	local tp=c:GetControler()
	if Duel.HasFlagEffect(tp,id) then return false end
	if c:IsLocation(LOCATION_GRAVE) then
		for _,te in ipairs({c:GetCardEffect(EFFECT_NECRO_VALLEY)}) do
			local op=te:GetOperation()
			if not op or op(e,c) then return false end
		end
	end
	return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and not Duel.IsExistingMatchingCard(s.nonzerofilter,tp,LOCATION_MZONE,0,1,nil)
end

function s.spop(e,tp,eg,ep,ev,re,r,rp,c)
	--Shared by all copies, regardless of the location of the summon procedure.
	Duel.RegisterFlagEffect(tp,id,RESET_PHASE|PHASE_END,0,1)
end
function s.nsfilter(c)
	return s.is_timelord(c) and c:IsAbleToHand()
end
function s.nstg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(s.nsfilter,tp,LOCATION_DECK,0,1,nil) end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
	Duel.SetPossibleOperationInfo(0,CATEGORY_SUMMON,nil,1,tp,LOCATION_HAND)
end
function s.nsop(e,tp,eg,ep,ev,re,r,rp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local tc=Duel.SelectMatchingCard(tp,s.nsfilter,tp,LOCATION_DECK,0,1,1,nil):GetFirst()
	if not tc or Duel.SendtoHand(tc,nil,REASON_EFFECT)==0 or not tc:IsLocation(LOCATION_HAND) then return end
	Duel.ConfirmCards(1-tp,tc)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)>0 and s.canntsummon(tc,e)
		and Duel.SelectYesNo(tp,aux.Stringid(id,2)) then
		Duel.BreakEffect()
		s.ntsummon(e,tp,tc)
	end
end
--Like Flower Cardian Willow with Calligrapher: test both legal totals.
--Only other materials with Level 10 become Level 9 for this calculation.
function s.synop(e,tg,ntg,sg,lv,sc,tp)
	local c=e:GetHandler()
	local res=sg:CheckWithSumEqual(Card.GetSynchroLevel,lv,#sg,#sg,sc)
		or sg:CheckWithSumEqual(function(tc)
			if tc~=c and tc:IsLevel(10) then return 9 end
			return tc:GetSynchroLevel(sc)
		end,lv,#sg,#sg)
	return res,true
end
--Temporary procedure for a Normal Summon without Tributing.
function s.notributeproc(e,tc)
	local pe=Effect.CreateEffect(e:GetHandler())
	pe:SetDescription(aux.Stringid(id,1))
	pe:SetType(EFFECT_TYPE_SINGLE)
	pe:SetCode(EFFECT_SUMMON_PROC)
	pe:SetCondition(s.notributecon)
	pe:SetReset(RESET_EVENT|RESETS_STANDARD)
	tc:RegisterEffect(pe)
	return pe
end
function s.notributecon(e,c,minc)
	return c==nil or (minc==0 and Duel.GetLocationCount(c:GetControler(),LOCATION_MZONE)>0)
end
function s.canntsummon(tc,e)
	if not tc:IsLocation(LOCATION_HAND) or not tc:IsSummonableCard() then return false end
	local pe=s.notributeproc(e,tc)
	local ok=tc:IsSummonable(true,pe)
	pe:Reset()
	return ok
end
function s.ntsummon(e,tp,tc)
	local pe=s.notributeproc(e,tc)
	if tc:IsSummonable(true,pe) then Duel.Summon(tp,tc,true,pe) end
	if tc:IsLocation(LOCATION_HAND) then pe:Reset() end
end
