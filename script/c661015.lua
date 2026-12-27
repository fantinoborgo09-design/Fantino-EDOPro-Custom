-- Ajedrez Alfil Blanco • 661015
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661017}
function s.initial_effect(c)
	A.pieza(c,id,1)
	-- Solo al declarar un ataque con este Alfil, hasta el final de la fase.
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_CONTINUOUS)
	e:SetCode(EVENT_ATTACK_ANNOUNCE)
	e:SetOperation(function(e,tp)
		local lock=Effect.CreateEffect(e:GetHandler())
		lock:SetType(EFFECT_TYPE_FIELD)
		lock:SetCode(EFFECT_CANNOT_ACTIVATE)
		lock:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		lock:SetTargetRange(0,1)
		lock:SetValue(aux.TRUE)
		lock:SetReset(RESET_PHASE|PHASE_BATTLE)
		Duel.RegisterEffect(lock,tp)
	end)
	c:RegisterEffect(e)
end
