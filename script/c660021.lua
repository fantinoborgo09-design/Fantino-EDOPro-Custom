--Timelord Atemporal Composition Zone
--Level 13 Synchro: 5 Tuners + 1 non-Tuner "Timelord" Synchro Monster.
local s,id=GetID()
local TIMELORD_SET=SET_TIMELORD or 0x4a
local CUSTOM_TIMELORDS={[660007]=true,[660008]=true,[660009]=true,[660010]=true,[660011]=true,[id]=true}
local DRAW_GUESS=id*100+1
local BATTLED=id*100+2
function s.initial_effect(c)
	c:EnableReviveLimit()
	--Exactly 5 Tuners and exactly 1 non-Tuner Timelord Synchro Monster.
	Synchro.AddProcedure(c,nil,5,5,Synchro.NonTuner(s.ntfilter),1,1)
	local em=Effect.CreateEffect(c)
	em:SetType(EFFECT_TYPE_SINGLE)
	em:SetCode(EFFECT_MULTIPLE_TUNERS)
	em:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	c:RegisterEffect(em)
	--Inherit only Seraphiel's protections. Do not inherit its Summon procedure,
	--copy creation effect, or Level-changing effect.
	--This protection is already active when the Synchro Summon is attempted.
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	c:RegisterEffect(e0)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	e1:SetValue(1)
	c:RegisterEffect(e1)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_IMMUNE_EFFECT)
	e2:SetValue(s.immval)
	c:RegisterEffect(e2)
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_CANNOT_RELEASE)
	e3:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e3:SetRange(LOCATION_MZONE)
	e3:SetTargetRange(0,1)
	e3:SetTarget(s.reltg)
	c:RegisterEffect(e3)
	local e4=e1:Clone()
	e4:SetCode(EFFECT_UNRELEASABLE_EFFECT)
	e4:SetValue(s.relval)
	c:RegisterEffect(e4)
	local e5=e1:Clone()
	e5:SetCode(EFFECT_CANNOT_BE_MATERIAL)
	e5:SetValue(s.matval)
	c:RegisterEffect(e5)
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_FIELD)
	e6:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e6:SetCode(EFFECT_CHANGE_DAMAGE)
	e6:SetRange(LOCATION_MZONE)
	e6:SetTargetRange(1,0)
	e6:SetValue(0)
	c:RegisterEffect(e6)
	local e7=e6:Clone()
	e7:SetCode(EFFECT_NO_EFFECT_DAMAGE)
	e7:SetValue(1)
	c:RegisterEffect(e7)
	--At the start of the opponent's Draw Phase, before their normal draw,
	--the opponent announces a card name (no optional activation).
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e8:SetCode(EVENT_PREDRAW)
	e8:SetRange(LOCATION_MZONE)
	e8:SetCondition(s.predrawcon)
	e8:SetOperation(s.predrawop)
	c:RegisterEffect(e8)
	--If the announced card is drawn, banish Composition Zone face-down.
	local e9=Effect.CreateEffect(c)
	e9:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e9:SetCode(EVENT_DRAW)
	e9:SetRange(LOCATION_MZONE)
	e9:SetCondition(s.drawcon)
	e9:SetOperation(s.drawop)
	c:RegisterEffect(e9)
	--Record that this monster actually battled (including direct attacks).
	local e10=Effect.CreateEffect(c)
	e10:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e10:SetCode(EVENT_BATTLED)
	e10:SetRange(LOCATION_MZONE)
	e10:SetCondition(s.battledcon)
	e10:SetOperation(s.battledop)
	c:RegisterEffect(e10)
	--At the end of the Battle Phase, take the opponent's cards into OUR Deck.
	local e11=Effect.CreateEffect(c)
	e11:SetDescription(aux.Stringid(id,0))
	e11:SetCategory(CATEGORY_TODECK)
	e11:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_F)
	--This Deck-transfer effect also applies to cards unaffected by other card effects.
	e11:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	e11:SetCode(EVENT_PHASE|PHASE_BATTLE)
	e11:SetRange(LOCATION_MZONE)
	e11:SetCountLimit(1)
	e11:SetCondition(s.collectcon)
	e11:SetTarget(s.collecttg)
	e11:SetOperation(s.collectop)
	c:RegisterEffect(e11)
	--When this monster declares an attack, you may Special Summon a
	--non-Timelord monster from your Deck or Extra Deck, ignoring its Summoning conditions.
	local e12=Effect.CreateEffect(c)
	e12:SetDescription(aux.Stringid(id,1))
	e12:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e12:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_O)
	e12:SetCode(EVENT_ATTACK_ANNOUNCE)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCondition(s.atkcon)
	e12:SetTarget(s.atktg)
	e12:SetOperation(s.atkop)
	c:RegisterEffect(e12)
end
s.listed_series={TIMELORD_SET}
s.synchro_nt_required=1
function s.timelord(c)
	if not c or not c:IsMonster() then return false end
	local code1,code2=c:GetOriginalCodeRule()
	return c:IsSetCard(TIMELORD_SET) or CUSTOM_TIMELORDS[code1] or CUSTOM_TIMELORDS[code2] or false
end
function s.ntfilter(c)
	return c:IsType(TYPE_SYNCHRO) and s.timelord(c)
end
--Seraphiel's inherited protection effects.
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
	if legacy_tp~=nil then tp=legacy_tp end
	return tp~=e:GetHandlerPlayer()
end
--Draw Phase guessing game.
function s.predrawcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnPlayer()==1-tp and Duel.GetDrawCount(1-tp)>0
		and Duel.GetFieldGroupCount(1-tp,LOCATION_DECK,0)>0
end
function s.predrawop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	Duel.Hint(HINT_CARD,0,id)
	local code=Duel.AnnounceCard(1-tp)
	c:ResetFlagEffect(DRAW_GUESS)
	c:RegisterFlagEffect(DRAW_GUESS,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1,code)
end
function s.drawcon(e,tp,eg,ep,ev,re,r,rp)
	--Only the normal draw after the declaration, not draws by other card effects.
	return ep==1-tp and Duel.GetTurnPlayer()==ep and Duel.GetCurrentPhase()==PHASE_DRAW
		and (r&REASON_RULE)~=0 and e:GetHandler():GetFlagEffect(DRAW_GUESS)>0
end
function s.drawop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local code=c:GetFlagEffectLabel(DRAW_GUESS)
	c:ResetFlagEffect(DRAW_GUESS)
	if not code or code==0 then return end
	local g=eg:Filter(Card.IsCode,nil,code)
	if #g>0 then
		--Reveal the matching card to verify the successful guess.
		Duel.ConfirmCards(tp,g)
		Duel.Hint(HINT_CARD,0,id)
		Duel.Remove(c,POS_FACEDOWN,REASON_EFFECT)
	end
end
--Battle Phase collection.
function s.battledcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return Duel.GetAttacker()==c or Duel.GetAttackTarget()==c
end
function s.battledop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:GetFlagEffect(BATTLED)==0 then
		c:RegisterFlagEffect(BATTLED,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1)
	end
end
function s.collectcon(e,tp,eg,ep,ev,re,r,rp)
	return e:GetHandler():GetFlagEffect(BATTLED)>0
end
function s.collecttg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	local g=Duel.GetFieldGroup(tp,0,LOCATION_ONFIELD|LOCATION_GRAVE|LOCATION_REMOVED)
	Duel.SetOperationInfo(0,CATEGORY_TODECK,g,#g,1-tp,0)
	Duel.SetPossibleOperationInfo(0,CATEGORY_TODECK,nil,0,1-tp,LOCATION_DECK)
end
function s.received(c,tp)
	--The core automatically places Fusion/Synchro/Xyz/Link Monsters in the
	--recipient's Extra Deck instead of the Main Deck. Count them if received.
	return c:IsControler(tp) and c:IsLocation(LOCATION_DECK|LOCATION_EXTRA)
end
function s.collectop(e,tp,eg,ep,ev,re,r,rp)
	e:GetHandler():ResetFlagEffect(BATTLED)
	local g=Duel.GetFieldGroup(tp,0,LOCATION_ONFIELD|LOCATION_GRAVE|LOCATION_REMOVED)
	if #g==0 then return end
	--IMPORTANT: explicit player tp, not nil. This sends cards to OUR Deck
	--instead of defaulting to each card's owner's Deck.
	Duel.SendtoDeck(g,tp,SEQ_DECKSHUFFLE,REASON_EFFECT)
	--Only count cards that successfully reached our Deck/Extra Deck.
	local ct=g:FilterCount(s.received,nil,tp)
	if ct==0 then return end
	--Take the same number of cards from the TOP of the opponent's Main Deck.
	--If fewer remain, take all remaining cards.
	local n=math.min(ct,Duel.GetFieldGroupCount(1-tp,LOCATION_DECK,0))
	if n==0 then return end
	local tg=Duel.GetDecktopGroup(1-tp,n)
	Duel.BreakEffect()
	Duel.SendtoDeck(tg,tp,SEQ_DECKSHUFFLE,REASON_EFFECT)
end
--Optional Special Summon on this card's attack declaration.
function s.atkcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetAttacker()==e:GetHandler()
end
function s.atkspfilter(c,e,tp)
	if not c:IsMonster() or s.timelord(c) then return false end
	--Main Deck and Extra Deck monsters have different zone requirements.
	if c:IsLocation(LOCATION_EXTRA) then
		if Duel.GetLocationCountFromEx(tp,tp,nil,c)<=0 then return false end
	elseif c:IsLocation(LOCATION_DECK) then
		if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return false end
	else
		return false
	end
	--nocheck=true, nolimit=true: ignore the monster's Summoning conditions.
	return c:IsCanBeSpecialSummoned(e,0,tp,true,true,POS_FACEUP,tp)
end
function s.atktg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		return Duel.IsExistingMatchingCard(s.atkspfilter,tp,LOCATION_DECK|LOCATION_EXTRA,0,1,nil,e,tp)
	end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK|LOCATION_EXTRA)
end
function s.atkop(e,tp,eg,ep,ev,re,r,rp)
	--Recheck available zones and eligible monsters when this Chain resolves.
	if not Duel.IsExistingMatchingCard(s.atkspfilter,tp,LOCATION_DECK|LOCATION_EXTRA,0,1,nil,e,tp) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,s.atkspfilter,tp,LOCATION_DECK|LOCATION_EXTRA,0,1,1,nil,e,tp)
	local tc=g:GetFirst()
	if tc then
		Duel.SpecialSummon(tc,0,tp,tp,true,true,POS_FACEUP)
	end
end
