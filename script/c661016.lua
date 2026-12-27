-- Ajedrez Caballo Blanco • 661016
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661017}
function s.initial_effect(c)
	A.pieza(c,id,1)
	-- Daño de penetración y daño doble solo para tus monstruos Ajedrez.
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_FIELD)
	e:SetCode(EFFECT_PIERCE)
	e:SetRange(LOCATION_MZONE)
	e:SetTargetRange(LOCATION_MZONE,0)
	e:SetTarget(function(e,tc) return A.monstruo(tc) end)
	c:RegisterEffect(e)
	local doble=e:Clone()
	doble:SetCode(EFFECT_CHANGE_BATTLE_DAMAGE)
	doble:SetValue(aux.ChangeBattleDamage(1,DOUBLE_DAMAGE))
	c:RegisterEffect(doble)
end
