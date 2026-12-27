-- Ajedrez Jaque Mate
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661018,661020}
function s.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_ATTACK_ANNOUNCE)
	e:SetCondition(function()
		local a=Duel.GetAttacker()
		return a and a:IsFaceup() and a:IsCode(661018,661020)
	end)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return true end
		local a=Duel.GetAttacker()
		a:CreateEffectRelation(e)
		e:SetLabelObject(a)
		Duel.SetChainLimit(function(_,jugador,encadena) return jugador==encadena end)
	end)
	e:SetOperation(s.resolver)
	c:RegisterEffect(e)
end
function s.resolver(e,tp)
	local c=e:GetHandler()
	local a=e:GetLabelObject()
	if a and a:IsRelateToEffect(e) and a:IsFaceup() and a:IsLocation(LOCATION_MZONE) then
		local escudo=Effect.CreateEffect(c)
		escudo:SetType(EFFECT_TYPE_SINGLE)
		escudo:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
		escudo:SetValue(1)
		escudo:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END)
		a:RegisterEffect(escudo)
	end
	local bloqueo=Effect.CreateEffect(c)
	bloqueo:SetType(EFFECT_TYPE_FIELD)
	bloqueo:SetCode(EFFECT_CANNOT_ACTIVATE)
	bloqueo:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	bloqueo:SetTargetRange(0,1)
	bloqueo:SetValue(aux.TRUE)
	bloqueo:SetReset(RESET_PHASE|PHASE_BATTLE)
	Duel.RegisterEffect(bloqueo,tp)
	-- Cuenta también la Main Phase 2 si se activó en la Battle Phase rival.
	for _,fase in ipairs({PHASE_MAIN1,PHASE_MAIN2}) do
		local fin=Effect.CreateEffect(c)
		fin:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		fin:SetCode(EVENT_PHASE_START|fase)
		fin:SetCondition(function() return Duel.GetTurnPlayer()==1-tp end)
		fin:SetOperation(function() Duel.Win(1-tp,A.VICTORIA) end)
		Duel.RegisterEffect(fin,tp)
	end
end
