-- Ajedrez La Clavada
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
local zonas=LOCATION_DECK|LOCATION_GRAVE
function s.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_FREE_CHAIN)
	c:RegisterEffect(e)
	local buscar=Effect.CreateEffect(c)
	buscar:SetType(EFFECT_TYPE_IGNITION)
	buscar:SetProperty(EFFECT_FLAG_BOTH_SIDE)
	buscar:SetDescription(aux.Stringid(id,0))
	buscar:SetCategory(CATEGORY_SEARCH|CATEGORY_TOHAND)
	buscar:SetRange(LOCATION_SZONE)
	buscar:SetCountLimit(1,id)
	buscar:SetTarget(s.objetivo)
	buscar:SetOperation(s.buscar)
	c:RegisterEffect(buscar)
	-- Se aplica al resolver la negación, incluso si es una Trampa de Contraefecto.
	local defensa=Effect.CreateEffect(c)
	defensa:SetDescription(aux.Stringid(id,1))
	defensa:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	defensa:SetCode(EVENT_CHAIN_SOLVING)
	defensa:SetRange(LOCATION_SZONE)
	defensa:SetCondition(s.negacion)
	defensa:SetOperation(s.proteger)
	c:RegisterEffect(defensa)
	-- Detectar también efectos continuos de negación que no anuncian categoría.
	local vigilar=Effect.CreateEffect(c)
	vigilar:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	vigilar:SetCode(EVENT_ADJUST)
	vigilar:SetRange(LOCATION_SZONE)
	local vistos={}
	vigilar:SetOperation(function(e,tp)
		local activos,nuevo={},false
		local function visible(tc) return tc:IsFaceup() and A.esAjedrez(tc) end
		for tc in Duel.GetMatchingGroup(visible,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,nil):Iter() do
			for _,neg in ipairs({tc:GetCardEffect(EFFECT_DISABLE)}) do
				activos[neg]=true
				if tc:IsDisabled() and not vistos[neg] then nuevo=true end
			end
		end
		vistos=activos
		if nuevo then s.proteger(e,tp) end
	end)
	c:RegisterEffect(vigilar)
end
local function elegible(tc)
	return A.esAjedrez(tc) and tc:IsAbleToHand() and not tc:IsType(TYPE_FUSION|TYPE_SYNCHRO|TYPE_XYZ|TYPE_LINK)
end
function s.objetivo(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(aux.NecroValleyFilter(elegible),tp,zonas,0,1,nil) end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,zonas)
end
function s.buscar(e,tp)
	-- tp es quien usa el efecto y puede ser el adversario del controlador.
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(elegible),tp,zonas,0,1,1,nil)
	if #g>0 and Duel.SendtoHand(g,tp,REASON_EFFECT)>0 then
		local tc=g:GetFirst()
		if tc:IsLocation(LOCATION_HAND) then Duel.ConfirmCards(1-tp,tc) end
	end
end
function s.negacion(e,tp,eg,ep,ev,re)
	if not re or Duel.GetFlagEffect(0,id)>0 or Duel.GetChainInfo(ev,CHAININFO_DISABLE_REASON) then return false end
	if re:GetHandler():IsDisabled() and re:GetHandler():IsRelateToEffect(re) then return false end
	-- Negar la activación de la carta y negar su efecto son acciones diferentes.
	local anunciado,g=Duel.GetOperationInfo(ev,CATEGORY_DISABLE)
	if not anunciado and not re:IsHasCategory(CATEGORY_DISABLE) then return false end
	if re:IsHasProperty(EFFECT_FLAG_CARD_TARGET) and g and #g>0 then
		return g:IsExists(function(tc)
			return tc:IsRelateToEffect(re) and not tc:IsImmuneToEffect(re)
		end,1,nil)
	end
	return true
end
local function descartar(tc)
	return tc:IsDiscardable(REASON_EFFECT) and tc:IsAbleToGrave()
end
function s.proteger(e,tp)
	if Duel.GetFlagEffect(0,id)>0 or not Duel.IsExistingMatchingCard(descartar,tp,LOCATION_HAND,0,1,nil) then return end
	Duel.Hint(HINT_CARD,0,id)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DISCARD)
	if Duel.DiscardHand(tp,descartar,1,1,REASON_EFFECT|REASON_DISCARD)==0
		or not Duel.GetOperatedGroup():IsExists(Card.IsLocation,1,nil,LOCATION_GRAVE) then return end
	local final=RESET_PHASE|(Duel.IsBattlePhase() and PHASE_BATTLE or Duel.GetCurrentPhase())
	Duel.RegisterFlagEffect(0,id,final,0,1)
	local escudo=Effect.CreateEffect(e:GetHandler())
	escudo:SetType(EFFECT_TYPE_FIELD)
	escudo:SetCode(EFFECT_CANNOT_DISABLE)
	escudo:SetProperty(EFFECT_FLAG_SET_AVAILABLE)
	escudo:SetTargetRange(LOCATION_ONFIELD,LOCATION_ONFIELD)
	escudo:SetTarget(function(_,tc) return A.esAjedrez(tc) end)
	escudo:SetReset(final)
	Duel.RegisterEffect(escudo,tp)
	local cadena=Effect.CreateEffect(e:GetHandler())
	cadena:SetType(EFFECT_TYPE_FIELD)
	cadena:SetCode(EFFECT_CANNOT_DISEFFECT)
	cadena:SetValue(function(_,n)
		local te,loc=Duel.GetChainInfo(n,CHAININFO_TRIGGERING_EFFECT,CHAININFO_TRIGGERING_LOCATION)
		return te and (loc&LOCATION_ONFIELD)~=0 and A.esAjedrez(te:GetHandler())
	end)
	cadena:SetReset(final)
	Duel.RegisterEffect(cadena,tp)
end
