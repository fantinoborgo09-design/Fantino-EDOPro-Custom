-- Ajedrez Peón Negro • 661009
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661017}
function s.initial_effect(c)
	A.pieza(c,id,2)
	A.aumento(c,id)
	-- Tras destruir en batalla, Invocar por Fusión usando mano y Campo propios.
	local e=Fusion.CreateSummonEff{
		handler=c,desc=aux.Stringid(id,5),
		fusfilter=function(tc) return tc:IsType(TYPE_FUSION) and A.monstruo(tc) end,
		matfilter=function(tc) return tc:IsLocation(LOCATION_HAND|LOCATION_MZONE) end
	}
	e:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_O)
	e:SetRange(LOCATION_MZONE)
	e:SetCode(EVENT_BATTLE_DESTROYING)
	e:SetCondition(aux.bdocon)
	c:RegisterEffect(e)
end
