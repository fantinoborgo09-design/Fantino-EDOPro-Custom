-- Mundo de Ajedrez • 661017
-- Biblioteca común de las cartas 661009 a 661027.
local A,id=GetID()

-- Configuración para cartas futuras. No cambiar los códigos de las ocho piezas.
A.MAESTRO_BLANCO=0  -- Reemplazar el 0 por su código cuando exista en la base.
A.SERIE=0xe91       -- Setcode de la base opcional. Se puede adaptar al de otra base.
A.BLANCAS={661013,661014,661015,661016,661020,661021}
A.NEGRAS={661009,661010,661011,661012,661018,661019}
A.OTRAS={661022,661023,661024,661025,661026,661027}
local BLANCO,NEGRO=1,2
local function enLista(c,t)
	for _,v in ipairs(t) do
		if c:IsCode(v) then return true end
	end
	return false
end
function A.esMaestro(c)
	return A.MAESTRO_BLANCO>0 and c:IsCode(A.MAESTRO_BLANCO)
end
function A.color(c)
	if not c:IsMonster() then return 0 end
	if enLista(c,A.BLANCAS) or A.esMaestro(c) then return BLANCO end
	if enLista(c,A.NEGRAS) then return NEGRO end
	if A.SERIE>0 and c:IsSetCard(A.SERIE) then
		if c:IsOriginalAttribute(ATTRIBUTE_LIGHT) then return BLANCO end
		if c:IsOriginalAttribute(ATTRIBUTE_DARK) then return NEGRO end
	end
	return 0
end
function A.esAjedrez(c)
	return c:IsCode(id) or enLista(c,A.OTRAS) or A.color(c)~=0
		or (A.SERIE>0 and c:IsSetCard(A.SERIE))
end
function A.monstruo(c)
	return c:IsMonster() and A.esAjedrez(c)
end
function A.visible(c,col)
	return c:IsFaceup() and (col and A.color(c)==col or not col and A.monstruo(c))
end
local function controla(tp,col)
	return Duel.IsExistingMatchingCard(A.visible,tp,LOCATION_MZONE,0,1,nil,col)
end

-- Buscar el Campo desde la mano. Se comprueba todo el Campo propio al activar.
local function buscar(c)
	return c:IsCode(id) and c:IsAbleToHand()
end
local function agregarBusqueda(c,codigo)
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(codigo,0))
	e:SetType(EFFECT_TYPE_IGNITION)
	e:SetCategory(CATEGORY_SEARCH|CATEGORY_TOHAND)
	e:SetRange(LOCATION_HAND)
	e:SetCountLimit(1)
	e:SetCondition(function(e,tp)
		return Duel.GetFieldGroupCount(tp,LOCATION_ONFIELD,0)==0
	end)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return Duel.IsExistingMatchingCard(buscar,tp,LOCATION_DECK,0,1,nil) end
		Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
	end)
	e:SetOperation(function(e,tp)
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
		local g=Duel.SelectMatchingCard(tp,buscar,tp,LOCATION_DECK,0,1,1,nil)
		if #g>0 and Duel.SendtoHand(g,tp,REASON_EFFECT)>0 then
			local tc=g:GetFirst()
			if tc:IsLocation(LOCATION_HAND) then Duel.ConfirmCards(1-tp,tc) end
		end
	end)
	c:RegisterEffect(e)
end

-- Las dos Invocaciones propias parten de la mano y terminan del lado rival.
local function entregar(c,codigo)
	-- Un único procedimiento evita duplicar el botón de Invocación Especial.
	local condicion=aux.LavaCondition(1,Card.IsMonster)
	local elegir=aux.LavaTarget(1,Card.IsMonster)
	local sacrificar=aux.LavaOperation(1,Card.IsMonster)
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(codigo,1))
	e:SetType(EFFECT_TYPE_FIELD)
	e:SetCode(EFFECT_SPSUMMON_PROC)
	e:SetProperty(EFFECT_FLAG_UNCOPYABLE|EFFECT_FLAG_SPSUM_PARAM)
	e:SetRange(LOCATION_HAND)
	e:SetTargetRange(POS_FACEUP,1)
	e:SetCondition(function(e,sc)
		if not sc then return true end
		local tp=sc:GetControler()
		if Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)==0 then
			return Duel.GetMZoneCount(1-tp,nil,tp)>0
		end
		return condicion(e,sc)
	end)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk,sc)
		local vacio=Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)==0
		e:SetLabel(vacio and 0 or 1)
		return vacio or elegir(e,tp,eg,ep,ev,re,r,rp,chk,sc)
	end)
	e:SetOperation(function(e,tp,eg,ep,ev,re,r,rp,sc)
		if e:GetLabel()==1 then sacrificar(e,tp,eg,ep,ev,re,r,rp,sc) end
	end)
	c:RegisterEffect(e)
end

-- Decide quien hizo la Invocación, incluso si la pieza quedó en el Campo rival.
-- La segunda pieza siempre va al lado opuesto de la primera.
local function opuesta(tc,e,tp,col,destino)
	return A.color(tc)==col and tc:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP,destino)
end
-- Esta opción solo pertenece a la Invocación de otra pieza por efecto.
-- Tanto la elección de la pieza como el Sacrificio los decide quien Invocó.
local function sacrificable(tc,e,tp,destino)
	return tc:IsMonster() and not A.esAjedrez(tc)
		and tc:IsReleasableByEffect(e,tp) and not tc:IsImmuneToEffect(e)
		and Duel.GetMZoneCount(destino,tc,tp)>0
end
local function hacerLugar(e,tp,destino)
	local libre=Duel.GetMZoneCount(destino,nil,tp)>0
	local g=Duel.GetMatchingGroup(sacrificable,destino,LOCATION_MZONE,0,nil,e,tp,destino)
	if #g==0 then return libre end
	-- Textos del cliente. No hace falta importar cadenas nuevas en la base.
	if libre then
		-- Invocación Especial / elegir un monstruo para Sacrificar.
		if Duel.SelectOption(tp,1152,HINTMSG_RELEASE)==0 then return true end
	else
		-- No forzar el Sacrificio si el Campo se llenó durante la cadena.
		if Duel.SelectOption(tp,HINTMSG_RELEASE,1212)==1 then return false end
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RELEASE)
	local tributo=g:Select(tp,1,1,nil)
	if #tributo~=1 or Duel.Release(tributo,REASON_EFFECT,tp)==0 then return false end
	Duel.BreakEffect()
	return Duel.GetMZoneCount(destino,nil,tp)>0
end
local function pareja(c,codigo,col)
	local sitios=LOCATION_HAND|LOCATION_DECK
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(codigo,3))
	e:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_O)
	e:SetProperty(EFFECT_FLAG_EVENT_PLAYER|EFFECT_FLAG_DELAY)
	e:SetCategory(CATEGORY_SPECIAL_SUMMON|CATEGORY_RELEASE)
	e:SetCode(EVENT_SUMMON_SUCCESS)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		local destino=1-e:GetHandlerPlayer()
		if chk==0 then
			return (Duel.GetMZoneCount(destino,nil,tp)>0
				or Duel.IsExistingMatchingCard(sacrificable,destino,LOCATION_MZONE,0,1,nil,e,tp,destino))
				and Duel.IsExistingMatchingCard(opuesta,tp,sitios,LOCATION_DECK,1,nil,e,tp,3-col,destino)
		end
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,PLAYER_ALL,sitios)
		Duel.SetPossibleOperationInfo(0,CATEGORY_RELEASE,nil,1,destino,LOCATION_MZONE)
	end)
	e:SetOperation(function(e,tp)
		local destino=1-Duel.GetChainInfo(0,CHAININFO_TRIGGERING_CONTROLER)
		-- No Sacrificar si ya no hay ninguna pieza válida al resolver.
		if not Duel.IsExistingMatchingCard(opuesta,tp,sitios,LOCATION_DECK,1,nil,e,tp,3-col,destino)
			or not hacerLugar(e,tp,destino) then return end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local tc=Duel.SelectMatchingCard(tp,opuesta,tp,sitios,LOCATION_DECK,1,1,nil,e,tp,3-col,destino):GetFirst()
		if tc then Duel.SpecialSummon(tc,0,tp,destino,false,false,POS_FACEUP) end
	end)
	c:RegisterEffect(e)
	for _,evento in ipairs({EVENT_SPSUMMON_SUCCESS,EVENT_FLIP_SUMMON_SUCCESS}) do
		local ex=e:Clone()
		ex:SetCode(evento)
		c:RegisterEffect(ex)
	end
end

-- Una Invocación por jugador, turno y código de pieza. El motor lleva la cuenta
-- de quien Invoca, incluso cuando la pieza termina en el Campo del adversario.
-- ACTIVITY_SUMMON cuenta la Invocación Normal sin contar una Colocación.
local registradas={}
local function registrarPieza(codigo)
	if registradas[codigo] then return end
	registradas[codigo]=true
	local function otraPieza(tc) return not tc:IsOriginalCode(codigo) end
	Duel.AddCustomActivityCounter(codigo,ACTIVITY_SUMMON,otraPieza)
	Duel.AddCustomActivityCounter(codigo,ACTIVITY_SPSUMMON,otraPieza)
	Duel.AddCustomActivityCounter(codigo,ACTIVITY_FLIPSUMMON,otraPieza)
end
local function yaInvocada(e,tc,jugador)
	if not tc then return false end
	local codigo=tc:GetOriginalCode()
	return registradas[codigo] and (
		Duel.GetCustomActivityCount(codigo,jugador,ACTIVITY_SUMMON)>0
		or Duel.GetCustomActivityCount(codigo,jugador,ACTIVITY_SPSUMMON)>0
		or Duel.GetCustomActivityCount(codigo,jugador,ACTIVITY_FLIPSUMMON)>0)
end
local function reglasDelDuelo()
	-- El límite se conserva si la pieza sale del Campo o se niegan sus efectos.
	for _,code in ipairs({EFFECT_CANNOT_SUMMON,EFFECT_CANNOT_SPECIAL_SUMMON,EFFECT_CANNOT_FLIP_SUMMON}) do
		local e=Effect.GlobalEffect()
		e:SetType(EFFECT_TYPE_FIELD)
		e:SetCode(code)
		e:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		e:SetTargetRange(1,1)
		e:SetTarget(yaInvocada)
		Duel.RegisterEffect(e,0)
	end
	Duel.AddCustomActivityCounter(id,ACTIVITY_ATTACK,function(tc) return not A.monstruo(tc) end)
end
local function limitar(c,col)
	local function prohibir(e,tc)
		return not tc or A.color(tc)~=col
	end
	for _,code in ipairs({EFFECT_CANNOT_SUMMON,EFFECT_CANNOT_MSET,EFFECT_CANNOT_FLIP_SUMMON,EFFECT_CANNOT_SPECIAL_SUMMON}) do
		local e=Effect.CreateEffect(c)
		e:SetType(EFFECT_TYPE_FIELD)
		e:SetCode(code)
		e:SetRange(LOCATION_MZONE)
		e:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		e:SetTargetRange(1,0)
		if code==EFFECT_CANNOT_SPECIAL_SUMMON then
			e:SetTarget(function(e,tc,sp,st,pos,dest)
				-- No bloquear la pieza que debe recibir el otro jugador.
				if dest==1-sp and tc and A.color(tc)==3-col then return false end
				return prohibir(e,tc)
			end)
		else
			e:SetTarget(prohibir)
		end
		c:RegisterEffect(e)
	end
	local directo=Effect.CreateEffect(c)
	directo:SetType(EFFECT_TYPE_SINGLE)
	directo:SetCode(EFFECT_CANNOT_DIRECT_ATTACK)
	c:RegisterEffect(directo)

	-- El contador recuerda al primer atacante incluso si ya dejó el Campo.
	local ataque=Effect.CreateEffect(c)
	ataque:SetType(EFFECT_TYPE_FIELD)
	ataque:SetCode(EFFECT_CANNOT_ATTACK_ANNOUNCE)
	ataque:SetRange(LOCATION_MZONE)
	ataque:SetTargetRange(LOCATION_MZONE,0)
	ataque:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	ataque:SetTarget(function(e,tc)
		return A.monstruo(tc) and tc:GetAttackAnnouncedCount()==0
			and Duel.GetCustomActivityCount(id,e:GetHandlerPlayer(),ACTIVITY_ATTACK)>0
	end)
	c:RegisterEffect(ataque)
end
local function registrar(codigo)
	registrarPieza(codigo)
	aux.GlobalCheck(A,reglasDelDuelo)
end
-- Al copiar varios materiales, registrar una sola vez la parte que comparten.
local heredando
function A.pieza(c,codigo,col)
	if heredando and heredando.carta==c then
		if heredando.comun then return end
		heredando.comun=true
	end
	registrar(codigo)
	agregarBusqueda(c,codigo)
	entregar(c,codigo)
	pareja(c,codigo,col)
	limitar(c,col)
end

-- Efectos compartidos de los Peones. El aumento no tiene duración impresa.
function A.aumento(c,codigo)
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(codigo,4))
	e:SetType(EFFECT_TYPE_IGNITION)
	e:SetCategory(CATEGORY_ATKCHANGE)
	e:SetRange(LOCATION_MZONE)
	e:SetCountLimit(1)
	e:SetOperation(function(e,tp)
		for tc in Duel.GetMatchingGroup(A.visible,tp,LOCATION_MZONE,0,nil):Iter() do
			local ef=Effect.CreateEffect(e:GetHandler())
			ef:SetType(EFFECT_TYPE_SINGLE)
			ef:SetCode(EFFECT_UPDATE_ATTACK)
			ef:SetValue(1000)
			ef:SetReset(RESET_EVENT|RESETS_STANDARD)
			tc:RegisterEffect(ef)
		end
	end)
	c:RegisterEffect(e)
end

-- Mundo de Ajedrez. Activar otra copia en la Zona del Campo rival.
local function copia(tc)
	return tc:IsCode(id) and tc:IsType(TYPE_FIELD) and not tc:IsForbidden()
end
local function abrir(e,tp,eg,ep,ev,re,r,rp)
	local fc=Duel.GetFieldCard(1-tp,LOCATION_FZONE,0)
	if fc and fc:IsFaceup() and fc:IsCode(id) then return end
	if Duel.IsDuelType(DUEL_1_FIELD) then return end
	local zonas=LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(copia),tp,zonas,0,nil)
	if #g==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOFIELD)
	local tc=g:Select(tp,1,1,nil):GetFirst()
	if tc then Duel.ActivateFieldSpell(tc,e,tp,eg,ep,ev,re,r,rp,1-tp) end
end
local function restringir(c)
	local function cond(e) return controla(e:GetHandlerPlayer()) end
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_FIELD)
	e:SetRange(LOCATION_FZONE)
	e:SetCode(EFFECT_CANNOT_ACTIVATE)
	e:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e:SetTargetRange(1,0)
	e:SetCondition(cond)
	e:SetValue(function(e,re,tp)
		local tc=re:GetHandler()
		return tc and tc:IsLocation(LOCATION_HAND|LOCATION_ONFIELD) and not A.esAjedrez(tc)
	end)
	c:RegisterEffect(e)
	for _,code in ipairs({EFFECT_CANNOT_MSET,EFFECT_CANNOT_SSET}) do
		local ex=Effect.CreateEffect(c)
		ex:SetType(EFFECT_TYPE_FIELD)
		ex:SetRange(LOCATION_FZONE)
		ex:SetCode(code)
		ex:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		ex:SetTargetRange(1,0)
		ex:SetCondition(cond)
		ex:SetTarget(function(e,tc) return tc and not A.esAjedrez(tc) end)
		c:RegisterEffect(ex)
	end
end
local function desdeDeck(tc,e,tp,col)
	return A.color(tc)==col and tc:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP_ATTACK,tp)
end
local function colocar(tc,tp)
	return tc:IsSpellTrap() and A.esAjedrez(tc) and tc:IsSSetable(false,tp)
end
local function azar(c,col)
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(id,col-1))
	e:SetType(EFFECT_TYPE_IGNITION)
	e:SetRange(LOCATION_FZONE)
	e:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e:SetCondition(function(e,tp) return controla(tp,col) end)
	e:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then
			return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
				and Duel.IsExistingMatchingCard(desdeDeck,tp,LOCATION_DECK,LOCATION_DECK,1,nil,e,tp,col)
		end
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,PLAYER_ALL,LOCATION_DECK)
	end)
	e:SetOperation(function(e,tp)
		if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
		local g=Duel.GetMatchingGroup(desdeDeck,tp,LOCATION_DECK,LOCATION_DECK,nil,e,tp,col)
		if #g==0 or Duel.SpecialSummon(g:RandomSelect(tp,1),0,tp,tp,false,false,POS_FACEUP_ATTACK)==0 then return end
		local st=Duel.GetMatchingGroup(colocar,tp,LOCATION_DECK,LOCATION_DECK,nil,tp)
		if #st>0 then
			Duel.BreakEffect()
			Duel.SSet(tp,st:RandomSelect(tp,1))
		end
	end)
	c:RegisterEffect(e)
end
function A.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_FREE_CHAIN)
	e:SetOperation(abrir)
	c:RegisterEffect(e)
	restringir(c)
	azar(c,BLANCO)
	azar(c,NEGRO)
end

-- Reyes y Reinas. Se cuenta la Invocación de cada código, también desde el Extra.
local function proteccionReal(c,codigo)
	if not c:IsStatus(STATUS_COPYING_EFFECT) then registrar(codigo) end
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_SINGLE)
	e:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e:SetRange(LOCATION_MZONE)
	e:SetCode(EFFECT_CANNOT_BE_EFFECT_TARGET)
	e:SetValue(aux.tgoval)
	c:RegisterEffect(e)
end

-- Código de victoria personalizado. El perdedor es el controlador al perder al Rey.
A.VICTORIA=0xe9
function A.rey(c,codigo)
	proteccionReal(c,codigo)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_SINGLE)
	e:SetCode(EFFECT_IMMUNE_EFFECT)
	e:SetRange(LOCATION_MZONE)
	e:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e:SetValue(function(e,re)
		local tc=re:GetHandler()
		return not tc or not A.esAjedrez(tc)
	end)
	c:RegisterEffect(e)
	local fin=Effect.CreateEffect(c)
	fin:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_CONTINUOUS)
	fin:SetCode(EVENT_BATTLE_DESTROYED)
	fin:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	fin:SetOperation(function(e)
		local jugador=e:GetHandler():GetPreviousControler()
		if jugador==0 or jugador==1 then Duel.Win(1-jugador,A.VICTORIA) end
	end)
	c:RegisterEffect(fin)
	-- EVENT_TO_DECK incluye el regreso al Extra cuando Jerarquía intenta
	-- devolver un Rey a la mano. Se conserva el controlador anterior.
	local regreso=fin:Clone()
	regreso:SetCode(EVENT_TO_DECK)
	regreso:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	regreso:SetCondition(function(e)
		local tc=e:GetHandler()
		return tc:IsLocation(LOCATION_EXTRA) and tc:IsReason(REASON_EFFECT)
	end)
	c:RegisterEffect(regreso)
end

function A.reina(c,codigo,col)
	proteccionReal(c,codigo)
	for _,code in ipairs({EFFECT_INDESTRUCTABLE_BATTLE,EFFECT_INDESTRUCTABLE_EFFECT}) do
		local e=Effect.CreateEffect(c)
		e:SetType(EFFECT_TYPE_SINGLE)
		e:SetCode(code)
		e:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
		e:SetRange(LOCATION_MZONE)
		e:SetValue(1)
		c:RegisterEffect(e)
	end
	if c:IsStatus(STATUS_COPYING_EFFECT) then return end
	-- Instalar los efectos antes de la Invocación para incluir los de disparo.
	local heredar=Effect.CreateEffect(c)
	heredar:SetType(EFFECT_TYPE_SINGLE)
	heredar:SetCode(EFFECT_MATERIAL_CHECK)
	heredar:SetProperty(EFFECT_FLAG_UNCOPYABLE|EFFECT_FLAG_CANNOT_DISABLE)
	heredar:SetValue(function(e,rc)
		if not rc:IsLocation(LOCATION_EXTRA) then return end
		local vistos={[codigo]=true}
		heredando={carta=rc}
		for mc in rc:GetMaterial():Iter() do
			local cod=mc:GetOriginalCode()
			if not vistos[cod] and A.color(mc)==col and mc:IsType(TYPE_EFFECT) then
				vistos[cod]=true
				rc:CopyEffect(cod,RESET_EVENT|(RESETS_STANDARD&~RESET_TOFIELD)|RESET_OVERLAY|RESET_MSCHANGE,1)
			end
		end
		heredando=nil
	end)
	c:RegisterEffect(heredar)
end
