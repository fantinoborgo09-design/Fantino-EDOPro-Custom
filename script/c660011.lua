--Timelord Eternity Seraphiel
--Special Summon from the Extra Deck (not a Synchro Summon):
--3 Tuners, with any number of other monsters; all 0 ATK, total Level 13.
local s,id=GetID()
local CUSTOM_TIMELORDS={[660007]=true,[660008]=true,[660009]=true,[660010]=true,[660011]=true,[660021]=true}
--Only cards created by this card's own copy effect are permitted through its
--Special Summon condition. The inherent Extra Deck procedure is separate.
s.copy_permit=setmetatable({}, {__mode="k"})
--Remember the specific Synchro Summoned cards, not other monsters on the field.
s.sync_cards=setmetatable({}, {__mode="k"})
function s.initial_effect(c)
	c:EnableReviveLimit()
	--Keep the printed Level 0 on supported versions of EDOPro.
	if EFFECT_ALLOW_NEGATIVE then
		local ez=Effect.CreateEffect(c)
		ez:SetType(EFFECT_TYPE_SINGLE)
		ez:SetCode(EFFECT_ALLOW_NEGATIVE)
		ez:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
		c:RegisterEffect(ez)
	end
	--Inherent Special Summon, deliberately not a Synchro Summon.
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetValue(0)
	e1:SetCondition(s.spcon)
	e1:SetTarget(s.sptg)
	e1:SetOperation(s.spop)
	c:RegisterEffect(e1)
	--No other Special Summon method except the copies created by this effect.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	e2:SetCode(EFFECT_SPSUMMON_CONDITION)
	e2:SetValue(s.splimit)
	c:RegisterEffect(e2)
	--Its inherent Special Summon cannot be negated.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	e3:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	c:RegisterEffect(e3)
	--Cannot be destroyed by battle.
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_SINGLE)
	e4:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e4:SetRange(LOCATION_MZONE)
	e4:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	e4:SetValue(1)
	c:RegisterEffect(e4)
	--Unaffected by your opponent's card effects.
	local e5=e4:Clone()
	e5:SetCode(EFFECT_IMMUNE_EFFECT)
	e5:SetValue(s.immval)
	c:RegisterEffect(e5)
	--The opponent cannot Tribute this card for a Summon or other purposes.
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_FIELD)
	e6:SetCode(EFFECT_CANNOT_RELEASE)
	e6:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e6:SetRange(LOCATION_MZONE)
	e6:SetTargetRange(0,1)
	e6:SetTarget(s.reltg)
	c:RegisterEffect(e6)
	--Also prevent the opponent's effects from Tributing it.
	local e6b=e4:Clone()
	e6b:SetCode(EFFECT_UNRELEASABLE_EFFECT)
	e6b:SetValue(s.relval)
	c:RegisterEffect(e6b)
	--Cannot be used as material for the opponent's Summon; its controller may use it.
	local e7=e4:Clone()
	e7:SetCode(EFFECT_CANNOT_BE_MATERIAL)
	e7:SetValue(s.matval)
	c:RegisterEffect(e7)
	--While face-up on the field, its controller receives no battle or effect damage.
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e8:SetCode(EFFECT_CHANGE_DAMAGE)
	e8:SetRange(LOCATION_MZONE)
	e8:SetTargetRange(1,0)
	e8:SetValue(0)
	c:RegisterEffect(e8)
	local e9=e8:Clone()
	e9:SetCode(EFFECT_NO_EFFECT_DAMAGE)
	e9:SetValue(1)
	c:RegisterEffect(e9)
	--Mandatory trigger immediately after you Synchro Summon a Timelord.
	--Special Summon copies, then set the newly Summoned monster(s) to Level 8.
	local e10=Effect.CreateEffect(c)
	e10:SetDescription(aux.Stringid(id,0))
	e10:SetCategory(CATEGORY_SPECIAL_SUMMON|CATEGORY_LVCHANGE)
	e10:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_F)
	e10:SetProperty(EFFECT_FLAG_DELAY)
	e10:SetCode(EVENT_SPSUMMON_SUCCESS)
	e10:SetRange(LOCATION_MZONE)
	e10:SetCondition(s.copycon)
	e10:SetTarget(s.copytg)
	e10:SetOperation(s.copyop)
	c:RegisterEffect(e10)
end
s.listed_series={SET_TIMELORD}
function s.spfilter(c)
	return c:IsFaceup() and c:IsMonster() and c:IsAttack(0)
		and c:HasLevel() and c:IsAbleToGraveAsCost()
end
function s.rescon(sg,e,tp,mg)
	return #sg>=3 and sg:FilterCount(Card.IsType,nil,TYPE_TUNER)==3
		and sg:GetSum(Card.GetLevel)==13
		and Duel.GetLocationCountFromEx(tp,tp,sg,e:GetHandler())>0
end
function s.spcon(e,c)
	if c==nil then return true end
	local tp=c:GetControler()
	local g=Duel.GetMatchingGroup(s.spfilter,tp,LOCATION_MZONE,0,nil)
	return #g>=3 and aux.SelectUnselectGroup(g,e,tp,3,#g,s.rescon,0)
end
function s.sptg(e,tp,eg,ep,ev,re,r,rp,c)
	local g=Duel.GetMatchingGroup(s.spfilter,tp,LOCATION_MZONE,0,nil)
	if #g<3 then return false end
	local sg=aux.SelectUnselectGroup(g,e,tp,3,#g,s.rescon,1,tp,HINTMSG_TOGRAVE,nil,nil,true)
	if not sg or not s.rescon(sg,e,tp,g) then return false end
	sg:KeepAlive()
	e:SetLabelObject(sg)
	return true
end
function s.spop(e,tp,eg,ep,ev,re,r,rp,c)
	local sg=e:GetLabelObject()
	if not sg then return end
	Duel.SendtoGrave(sg,REASON_COST)
	sg:DeleteGroup()
	e:SetLabelObject(nil)
end
function s.splimit(e,re,tp,sumtype)
	return re~=nil and s.copy_permit[e:GetHandler()]==re
end
function s.immval(e,re)
	return re:GetOwnerPlayer()~=e:GetHandlerPlayer()
end
function s.reltg(e,c)
	return c==e:GetHandler()
end
function s.relval(e,re,rp)
	return rp~=nil and rp~=e:GetHandlerPlayer()
end
function s.matval(e,sumtype,tp,legacy_tp)
	--Support both the documented (effect, summon type, player) callback and
	--cores passing the Summon monster as an additional first parameter.
	if legacy_tp~=nil then tp=legacy_tp end
	return tp~=e:GetHandlerPlayer()
end
function s.timelordfilter(c,tp)
	if not c:IsSummonType(SUMMON_TYPE_SYNCHRO) or not c:IsSummonPlayer(tp) then return false end
	local code1,code2=c:GetOriginalCodeRule()
	return c:IsSetCard(SET_TIMELORD) or CUSTOM_TIMELORDS[code1] or CUSTOM_TIMELORDS[code2] or false
end
function s.copycon(e,tp,eg,ep,ev,re,r,rp)
	return e:GetHandler():IsFaceup() and eg:IsExists(s.timelordfilter,1,nil,tp)
end
function s.copytg(e,tp,eg,ep,ev,re,r,rp,chk)
	--The Level change is mandatory even if all Monster Zones are occupied.
	if chk==0 then return true end
	local cards={}
	for tc in aux.Next(eg) do
		if s.timelordfilter(tc,tp) then
			cards[#cards+1]={card=tc,fieldid=tc:GetFieldID()}
		end
	end
	s.sync_cards[e]=cards
	Duel.SetPossibleOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,0,tp,0)
end
function s.makecopies(e,tp,c)
	if not c:IsRelateToEffect(e) or not c:IsFaceup() or not c:IsLocation(LOCATION_MZONE) then return 0 end
	local ft=Duel.GetLocationCount(tp,LOCATION_MZONE)
	if ft<=0 or not Duel.IsPlayerCanSpecialSummon(tp) then return 0 end
	--Blue-Eyes Spirit Dragon restricts simultaneous Summons.
	if CARD_BLUEEYES_SPIRIT and Duel.IsPlayerAffectedByEffect(tp,CARD_BLUEEYES_SPIRIT) then ft=1 end
	local ct=1
	if ft>1 then
		local nums={}
		for i=1,ft do nums[i]=i end
		ct=Duel.AnnounceNumber(tp,table.unpack(nums))
	end
	--Create copies of the actual card by ID (not regular Tokens).
	local g=Group.CreateGroup()
	local pos=c:GetPosition()
	for i=1,ct do
		local tc=Duel.CreateToken(tp,id)
		s.copy_permit[tc]=e
		if tc:IsCanBeSpecialSummoned(e,0,tp,true,true,pos,tp) then
			g:AddCard(tc)
		else
			s.copy_permit[tc]=nil
		end
	end
	if #g==0 then return 0 end
	--Only the newly created copies are allowed to ignore this card's inherent
	--Summoning condition and the revive limit. Normal copies in other locations
	--remain subject to the original Special Summon condition.
	local count=Duel.SpecialSummon(g,0,tp,tp,true,true,pos)
	for tc in aux.Next(g) do s.copy_permit[tc]=nil end
	return count
end
function s.copyop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local cards=s.sync_cards[e] or {}
	s.sync_cards[e]=nil
	local count=s.makecopies(e,tp,c)
	--"Any number": if no copies can be made, still apply the Level change.
	if count>0 then Duel.BreakEffect() end
	for _,info in ipairs(cards) do
		local tc=info.card
		--Only the actual monster that was Synchro Summoned by this event.
		if tc:IsFaceup() and tc:IsLocation(LOCATION_MZONE)
			and tc:GetFieldID()==info.fieldid and tc:HasLevel() and not tc:IsImmuneToEffect(e) then
			local e1=Effect.CreateEffect(c)
			e1:SetType(EFFECT_TYPE_SINGLE)
			e1:SetCode(EFFECT_CHANGE_LEVEL_FINAL)
			e1:SetValue(8)
			e1:SetReset(RESET_EVENT|RESETS_STANDARD)
			tc:RegisterEffect(e1)
		end
	end
end
