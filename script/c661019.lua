-- Reina de Ajedrez Negro
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661009}
function s.initial_effect(c)
	if not c:IsStatus(STATUS_COPYING_EFFECT) then
		c:EnableReviveLimit()
		-- El Peón debe estar realmente entre los cuatro monstruos negros.
		Fusion.AddProcMixN(c,false,true,661009,1,function(tc) return A.color(tc)==2 end,3)
	end
	A.reina(c,id,2)
end
