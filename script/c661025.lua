-- Jugada Maestra de Ajedrez - Gambito Morra
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
function s.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetCategory(CATEGORY_DISABLE)
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_CHAINING)
	e:SetProperty(EFFECT_FLAG_DAMAGE_STEP|EFFECT_FLAG_DAMAGE_CAL)
	e:SetCondition(function(e,tp,eg,ep,ev,re,r,rp)
		return rp==1-tp and Duel.IsChainDisablable(ev)
	end)
	e:SetCost(s.coste)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return true end
		-- Se comprueba la carta del rival, nunca el monstruo Sacrificado.
		e:SetLabel(A.esAjedrez(re:GetHandler()) and 1 or 0)
		Duel.SetOperationInfo(0,CATEGORY_DISABLE,eg,1,0,0)
	end)
	e:SetOperation(s.negar)
	c:RegisterEffect(e)
end
-- El Campo vacío no cumple. Las Magias y Trampas no cuentan como monstruos.
local function real(tc)
	return tc:IsFaceup() and tc:IsCode(661018,661019,661020,661021)
end
local function soloReyesOReinas(tp)
	local g=Duel.GetFieldGroup(tp,LOCATION_MZONE,0)
	return #g>0 and g:FilterCount(real,nil)==#g
end
local function propio(tc,tp)
	return tc:IsControler(tp) and tc:IsLocation(LOCATION_MZONE) and A.monstruo(tc)
end
function s.coste(e,tp,eg,ep,ev,re,r,rp,chk)
	if soloReyesOReinas(tp) then return true end
	if chk==0 then return Duel.CheckReleaseGroupCost(tp,propio,1,1,false,nil,nil,tp) end
	local g=Duel.SelectReleaseGroupCost(tp,propio,1,1,false,nil,nil,tp)
	Duel.Release(g,REASON_COST)
end
function s.negar(e,tp,eg,ep,ev)
	if not Duel.NegateEffect(ev) or e:GetLabel()~=1 then return end
	local bloqueo=Effect.CreateEffect(e:GetHandler())
	bloqueo:SetType(EFFECT_TYPE_FIELD)
	bloqueo:SetCode(EFFECT_CANNOT_ACTIVATE)
	bloqueo:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	bloqueo:SetTargetRange(0,1)
	bloqueo:SetValue(function(_,re) return A.esAjedrez(re:GetHandler()) end)
	bloqueo:SetReset(RESET_PHASE|PHASE_END)
	Duel.RegisterEffect(bloqueo,tp)
end
