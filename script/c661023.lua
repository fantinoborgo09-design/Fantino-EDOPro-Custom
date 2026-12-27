-- Ajedrez Jerarquía
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
s.listed_names={661018,661019,661020,661021}
function s.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_FREE_CHAIN)
	c:RegisterEffect(e)
	local inv=Effect.CreateEffect(c)
	inv:SetDescription(aux.Stringid(id,0))
	inv:SetCategory(CATEGORY_SPECIAL_SUMMON|CATEGORY_REMOVE)
	inv:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_O)
	inv:SetRange(LOCATION_SZONE)
	inv:SetCode(EVENT_SPSUMMON_SUCCESS)
	inv:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP)
	inv:SetCondition(function(e,tp,eg) return eg:IsExists(s.origen,1,nil,tp) end)
	inv:SetTarget(s.objetivo)
	inv:SetOperation(s.invocar)
	c:RegisterEffect(inv)
	-- Sustitución obligatoria antes de que se destruya la pieza, incluidos los Reyes.
	local salvar=Effect.CreateEffect(c)
	salvar:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	salvar:SetCode(EFFECT_DESTROY_REPLACE)
	salvar:SetRange(LOCATION_SZONE)
	salvar:SetTarget(s.reemplazar)
	salvar:SetValue(function(e,tc) return e:GetLabelObject():IsContains(tc) end)
	salvar:SetOperation(s.recoger)
	c:RegisterEffect(salvar)
end
function s.origen(tc,tp)
	return tc:IsSummonPlayer(tp) and tc:IsControler(tp) and tc:IsFaceup()
		and ((tc:IsCode(661020,661021) and tc:IsSummonType(SUMMON_TYPE_SYNCHRO))
		or (tc:IsCode(661018,661019) and tc:IsSummonType(SUMMON_TYPE_FUSION)))
end
local function destino(tc)
	return tc:IsCode(661020,661021) and TYPE_FUSION or TYPE_SYNCHRO
end
-- Solo se usan la mano y el Cementerio propios y el Campo de monstruos rival.
-- Los materiales del Cementerio deben poder desterrarse boca arriba.
local function material(mc,e,tp,fc)
	if not mc:IsMonster() or mc:IsImmuneToEffect(e) then return false end
	if mc:IsLocation(LOCATION_MZONE) then
		if not mc:IsControler(1-tp) or not mc:IsFaceup() then return false end
	elseif not mc:IsControler(tp) or not mc:IsLocation(LOCATION_HAND|LOCATION_GRAVE) then
		return false
	end
	if mc:IsLocation(LOCATION_GRAVE) then
		local motivo=fc:IsType(TYPE_FUSION) and REASON_FUSION or REASON_SYNCHRO
		if not mc:IsAbleToRemove(tp,POS_FACEUP,REASON_EFFECT|REASON_MATERIAL|motivo,e) then return false end
	end
	if fc:IsType(TYPE_FUSION) then
		return mc:IsCanBeFusionMaterial(fc,SUMMON_TYPE_FUSION|MATERIAL_FUSION,tp)
	end
	if A.color(mc)~=1
		or mc:GetSynchroLevel(fc)<1 then return false end
	-- Habilitar el material rival solo durante la comprobación de esta Invocación.
	local permiso
	if mc:IsControler(1-tp) then
		permiso=Effect.CreateEffect(e:GetHandler())
		permiso:SetType(EFFECT_TYPE_SINGLE)
		permiso:SetCode(EFFECT_SYNCHRO_MATERIAL)
		mc:RegisterEffect(permiso,true)
	end
	local valido=mc:IsCanBeSynchroMaterial(fc,nil,tp)
	if permiso then permiso:Reset() end
	return valido
end
local function grupoSincro(g,e,tp,sc,elegir)
	-- Aplicar los requisitos de los dos Sincros de esta expansión. La zona libre
	-- que interesa es la del adversario, incluso si la libera un material suyo.
	if not sc:IsCode(661020,661021) then return false end
	local rey=sc:IsCode(661020)
	local st=SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO
	local function cantante(mc) return mc:IsType(TYPE_TUNER,sc,st,tp) end
	local function otro(mc)
		return mc:IsNotTuner(sc,tp) and (not rey or mc:IsSummonCode(sc,st,tp,661021))
	end
	g=g:Filter(function(mc) return cantante(mc) or otro(mc) end,nil)
	if not g:IsExists(cantante,1,nil) or not g:IsExists(otro,1,nil) then return false end
	local oblig=aux.GetMustBeMaterialGroup(tp,g,tp,sc,g,REASON_SYNCHRO)
	local nivel=sc:GetLevel()
	local maximo=rey and 2 or math.min(#g,nivel)
	local function combinado(sg)
		local minimo,ncant=0,0
		for mc in sg:Iter() do
			local lv=mc:GetSynchroLevel(sc)
			local bajo,alto=lv&0xffff,lv>>16
			minimo=minimo+(alto==0 and bajo or math.min(bajo,alto))
			if cantante(mc) and not otro(mc) then ncant=ncant+1 end
		end
		if minimo>nivel or ncant>1 then return false,true end
		if #sg<2 or not sg:Includes(oblig) or Duel.GetLocationCountFromEx(1-tp,tp,sg,sc)<=0
			or not sg:CheckWithSumEqual(Card.GetSynchroLevel,nivel,#sg,#sg,sc) then return false end
		for mc in sg:Iter() do
			if cantante(mc) and sg:FilterCount(otro,mc)==#sg-1 then return true end
		end
		return false
	end
	return aux.SelectUnselectGroup(g,e,tp,2,maximo,combinado,elegir and 1 or 0,tp,HINTMSG_SMATERIAL,combinado,combinado)
end
function s.conMaterial(tc,e,tp,elegir)
	local fusion=tc:IsType(TYPE_FUSION)
	local st=fusion and SUMMON_TYPE_FUSION or SUMMON_TYPE_SYNCHRO
	if not tc:IsCanBeSpecialSummoned(e,st,tp,false,false,POS_FACEUP,1-tp) then return false end
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(material),tp,LOCATION_HAND|LOCATION_GRAVE,LOCATION_MZONE,nil,e,tp,tc)
	if #g<2 then return false end
	if not fusion then return grupoSincro(g,e,tp,tc,elegir) end
	if not tc:CheckFusionMaterial(g,nil,1-tp) then return false end
	if elegir then return Duel.SelectFusionMaterial(tp,tc,g,nil,1-tp) end
	return true
end
local function disponible(tc,e,tp,tipo,nivel)
	return tc:IsFacedown() and tc:IsType(tipo) and tc:IsLevel(nivel) and A.monstruo(tc)
		and s.conMaterial(tc,e,tp,false)
end
local function conPareja(tc,e,tp)
	return s.origen(tc,tp) and Duel.IsExistingMatchingCard(disponible,tp,LOCATION_EXTRA,0,1,nil,e,tp,destino(tc),tc:GetLevel())
end
function s.objetivo(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return eg:IsExists(conPareja,1,nil,e,tp) end
	local g=eg:Filter(conPareja,nil,e,tp)
	if #g>1 then
		Duel.Hint(HINT_SELECTMSG,tp,aux.Stringid(id,3))
		g=g:Select(tp,1,1,nil)
	end
	local tc=g:GetFirst()
	e:SetLabel(destino(tc),tc:GetLevel())
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_EXTRA)
	Duel.SetPossibleOperationInfo(0,CATEGORY_REMOVE,nil,1,tp,LOCATION_GRAVE)
end
function s.invocar(e,tp)
	local tipo,nivel=e:GetLabel()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local tc=Duel.SelectMatchingCard(tp,disponible,tp,LOCATION_EXTRA,0,1,1,nil,e,tp,tipo,nivel):GetFirst()
	if not tc then return end
	local g=s.conMaterial(tc,e,tp,true)
	if not g or #g<2 then return end
	local fusion=tipo==TYPE_FUSION
	local st=fusion and SUMMON_TYPE_FUSION or SUMMON_TYPE_SYNCHRO
	local razon=fusion and REASON_FUSION or REASON_SYNCHRO
	local motivo=REASON_EFFECT|REASON_MATERIAL|razon
	local cementerio,resto=g:Split(Card.IsLocation,nil,LOCATION_GRAVE)
	tc:SetMaterial(g)
	if #cementerio>0 and Duel.Remove(cementerio,POS_FACEUP,motivo)~=#cementerio then return end
	if #resto>0 and Duel.SendtoGrave(resto,motivo)~=#resto then return end
	Duel.BreakEffect()
	if Duel.GetLocationCountFromEx(1-tp,tp,nil,tc)>0
		and Duel.SpecialSummon(tc,st,tp,1-tp,false,false,POS_FACEUP)>0 then
		tc:CompleteProcedure()
	end
end
local function enBatalla(tc,e)
	return tc:IsLocation(LOCATION_MZONE) and tc:IsReason(REASON_BATTLE)
		and not tc:IsReason(REASON_REPLACE) and A.monstruo(tc)
		and tc:IsAbleToHand() and not tc:IsImmuneToEffect(e)
end
function s.reemplazar(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return eg:IsExists(enBatalla,1,nil,e) end
	local g=eg:Filter(enBatalla,nil,e)
	if #g==0 then return false end
	g:KeepAlive()
	e:SetLabelObject(g)
	return true
end
function s.recoger(e,tp)
	local g=e:GetLabelObject()
	local cartas=g:Filter(Card.IsLocation,nil,LOCATION_MZONE)
	if #cartas>0 then Duel.SendtoHand(cartas,tp,REASON_EFFECT|REASON_REPLACE) end
	g:DeleteGroup()
end
