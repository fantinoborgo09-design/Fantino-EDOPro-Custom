-- Ajedrez Peón Blanco • 661013
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661017}
function s.initial_effect(c)
	A.pieza(c,id,1)
	A.aumento(c,id)
	-- Sacrificar este Peón para revivir exclusivamente al Maestro.
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(id,5))
	e:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_O)
	e:SetCode(EVENT_BATTLE_DESTROYING)
	e:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e:SetCondition(aux.bdocon)
	e:SetCost(function(e,tp,eg,ep,ev,re,r,rp,chk)
		local peon=e:GetHandler()
		if chk==0 then return peon:IsReleasable() and Duel.GetMZoneCount(tp,peon)>0 end
		Duel.Release(peon,REASON_COST)
	end)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then
			return A.MAESTRO_BLANCO>0 and Duel.IsExistingMatchingCard(s.maestro,tp,LOCATION_GRAVE,0,1,nil,e,tp)
		end
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_GRAVE)
	end)
	e:SetOperation(function(e,tp)
		if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.maestro),tp,LOCATION_GRAVE,0,1,1,nil,e,tp)
		if #g>0 then Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP) end
	end)
	c:RegisterEffect(e)
end
function s.maestro(tc,e,tp)
	return A.esMaestro(tc) and tc:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
