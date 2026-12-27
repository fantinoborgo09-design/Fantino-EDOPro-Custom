-- Ajedrez Torre Blanco • 661014
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661017}
function s.initial_effect(c)
	A.pieza(c,id,1)
	-- Si hay dos Torres boca arriba, cualquiera de las dos es un blanco válido.
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_FIELD)
	e:SetCode(EFFECT_MUST_ATTACK_MONSTER)
	e:SetRange(LOCATION_MZONE)
	e:SetTargetRange(0,LOCATION_MZONE)
	e:SetValue(function(e,tc) return tc==e:GetHandler() end)
	c:RegisterEffect(e)
end
