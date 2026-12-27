-- Reina de Ajedrez Blanco
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
local function blanco(tc) return A.color(tc)==1 end
function s.initial_effect(c)
	if not c:IsStatus(STATUS_COPYING_EFFECT) then
		c:EnableReviveLimit()
		Synchro.AddProcedure(c,blanco,1,1,Synchro.NonTuner(blanco),1,99)
	end
	A.reina(c,id,1)
end
