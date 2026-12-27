-- Jugada Maestra de Ajedrez - Gambito de Rey
local s,id=GetID()
local A=Duel.LoadCardScript(661017)
function s.initial_effect(c)
	local e=Effect.CreateEffect(c)
	e:SetDescription(aux.Stringid(id,0))
	e:SetType(EFFECT_TYPE_ACTIVATE)
	e:SetCode(EVENT_FREE_CHAIN)
	e:SetCategory(CATEGORY_TODECK|CATEGORY_DAMAGE)
	e:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e:SetCountLimit(1,{id,0})
	e:SetCondition(function(e,tp)
		return Duel.IsExistingMatchingCard(A.visible,tp,LOCATION_MZONE,0,1,nil)
	end)
	e:SetTarget(s.objetivo)
	e:SetOperation(s.devolver)
	c:RegisterEffect(e)
	local g=Effect.CreateEffect(c)
	g:SetDescription(aux.Stringid(id,1))
	g:SetCategory(CATEGORY_TODECK)
	g:SetType(EFFECT_TYPE_QUICK_O)
	g:SetCode(EVENT_FREE_CHAIN)
	g:SetRange(LOCATION_GRAVE)
	g:SetCountLimit(1,{id,1})
	g:SetCost(s.coste)
	g:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		local tc=e:GetHandler()
		if chk==0 then return tc:IsAbleToDeck() end
		Duel.SetOperationInfo(0,CATEGORY_TODECK,tc,1,tp,LOCATION_GRAVE)
	end)
	g:SetOperation(function(e)
		local tc=e:GetHandler()
		if tc:IsRelateToEffect(e) then Duel.SendtoDeck(tc,nil,SEQ_DECKSHUFFLE,REASON_EFFECT) end
	end)
	c:RegisterEffect(g)
end
local function valor(tc)
	if tc:IsFacedown() then return math.max(0,tc:GetTextAttack(),tc:GetTextDefense()) end
	return math.max(0,tc:GetAttack(),tc:GetDefense())
end
function s.objetivo(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(1-tp) and chkc:IsAbleToDeck() end
	if chk==0 then return Duel.IsExistingTarget(Card.IsAbleToDeck,tp,0,LOCATION_MZONE,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
	local g=Duel.SelectTarget(tp,Card.IsAbleToDeck,tp,0,LOCATION_MZONE,1,1,nil)
	local tc=g:GetFirst()
	Duel.SetOperationInfo(0,CATEGORY_TODECK,g,1,0,0)
	Duel.SetOperationInfo(0,CATEGORY_DAMAGE,nil,0,1-tp,tc:IsFaceup() and valor(tc) or 0)
end
function s.devolver(e,tp)
	local tc=Duel.GetFirstTarget()
	if not tc or not tc:IsRelateToEffect(e) then return end
	local n=valor(tc)
	if Duel.SendtoDeck(tc,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)>0
		and tc:IsLocation(LOCATION_DECK|LOCATION_EXTRA) and n>0 then
		Duel.Damage(1-tp,n,REASON_EFFECT)
	end
end
local function otra(tc)
	return A.esAjedrez(tc) and tc:IsAbleToDeckAsCost()
end
function s.coste(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return Duel.IsExistingMatchingCard(otra,tp,LOCATION_GRAVE,0,1,c) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
	local g=Duel.SelectMatchingCard(tp,otra,tp,LOCATION_GRAVE,0,1,1,c)
	Duel.SendtoDeck(g,nil,SEQ_DECKSHUFFLE,REASON_COST)
end
