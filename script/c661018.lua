-- Rey de Ajedrez Negro
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661009,661021}
function s.initial_effect(c)
	if not c:IsStatus(STATUS_COPYING_EFFECT) then
		c:EnableReviveLimit()
		-- La Reina del material impreso es la BLANCA.
		Fusion.AddProcMix(c,true,true,661009,661021)
	end
	A.rey(c,id)
end
