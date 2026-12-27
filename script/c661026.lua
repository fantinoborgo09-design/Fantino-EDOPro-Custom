-- Jugada Maestra de Ajedrez - Defensa Siciliana
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
local origen=LOCATION_HAND|LOCATION_DECK
function s.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_ATTACK_ANNOUNCE)
	e:SetCondition(function(e,tp)
		return Duel.IsExistingMatchingCard(A.visible,tp,LOCATION_MZONE,0,1,nil)
	end)
	e:SetTarget(s.objetivo)
	e:SetOperation(s.defensa)
	c:RegisterEffect(e)
end
function s.segundo(tc,e,tp,nivel,atributo)
	return A.monstruo(tc) and tc:IsLevel(nivel) and not tc:IsAttribute(atributo)
		and tc:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP,1-tp)
end
function s.primero(tc,e,tp)
	return A.monstruo(tc) and tc:HasLevel() and tc:IsCanBeSpecialSummoned(e,0,tp,false,false)
		and Duel.IsExistingMatchingCard(s.segundo,tp,origen,0,1,tc,e,tp,tc:GetLevel(),tc:GetAttribute())
end
function s.hayLugar(tp)
	return Duel.GetMZoneCount(tp)>0 and Duel.GetMZoneCount(1-tp,nil,tp)>0
		and Duel.IsPlayerCanSpecialSummonCount(tp,2)
end
function s.objetivo(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		return s.hayLugar(tp) and Duel.IsExistingMatchingCard(s.primero,tp,origen,0,1,nil,e,tp)
	end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,2,tp,origen)
end
function s.defensa(e,tp)
	if not Duel.NegateAttack() or not s.hayLugar(tp) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local a=Duel.SelectMatchingCard(tp,s.primero,tp,origen,0,1,1,nil,e,tp):GetFirst()
	if not a or Duel.SpecialSummon(a,0,tp,tp,false,false,POS_FACEUP)==0 then return end
	local nivel,atributo=a:GetLevel(),a:GetAttribute()
	if Duel.GetMZoneCount(1-tp,nil,tp)<=0 then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local b=Duel.SelectMatchingCard(tp,s.segundo,tp,origen,0,1,1,nil,e,tp,nivel,atributo):GetFirst()
	if b then Duel.SpecialSummon(b,0,tp,1-tp,false,false,POS_FACEUP) end
end
