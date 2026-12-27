-- Rey de Ajedrez Blanco
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661021}
function s.initial_effect(c)
	if not c:IsStatus(STATUS_COPYING_EFFECT) then
		c:EnableReviveLimit()
		Synchro.AddProcedure(c,function(tc) return A.color(tc)==1 end,1,1,Synchro.NonTunerCode(661021),1,1)
	end
	A.rey(c,id)
end
