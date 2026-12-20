--Adaptrain en Lineas Enemigas
local s,id=GetID()
-- Adaptrain/Adaptagon compatibility registry (identical in every script).
if not aux.AdaptrainCompat then
	local A={wrapped=setmetatable({},{__mode="k"}),inherited=setmetatable({},{__mode="k"})}
	aux.AdaptrainCompat=A
	function A.istrain(c)
		if not c then return false end
		local n=c:GetOriginalCode()
		if (n>=660100 and n<=660105) or (n>=660119 and n<=660136) then return true end
		if n>=660106 and n<=660118 then return false end
		if c.IsOriginalSetCard then return c:IsOriginalSetCard(0x660) end
		return c:IsSetCard(0x660)
	end
	function A.isdragon(c)
		if not c then return false end
		local n=c:GetOriginalCode()
		if n>=660106 and n<=660118 then return true end
		if n>=660100 and n<=660136 then return false end
		if c.IsOriginalSetCard then return c:IsOriginalSetCard(0x661) end
		return c:IsSetCard(0x661)
	end
	function A.arc(c) return A.istrain(c) or A.isdragon(c) end
	function A.st(c) return A.istrain(c) and (c:GetOriginalType()&(TYPE_SPELL|TYPE_TRAP))~=0 end
	function A.faceuptrain(c)
		return c and c:IsLocation(LOCATION_MZONE) and c:IsFaceup() and c:IsMonster() and A.istrain(c)
	end
	function A.sameEffect(e,tp)
		return e~=nil and (tp==0 or tp==1) and e:GetHandlerPlayer()==tp and A.arc(e:GetHandler())
	end
	-- Track only archetype action callbacks, not continuous protection checks.
	function A.wrap(f)
		if type(f)~="function" or A.wrapped[f] then return f end
		local function w(e,tp,...)
			local previous=A.context
			local player=tp
			if player~=0 and player~=1 then player=e:GetHandlerPlayer() end
			A.context={effect=e,player=player}
			local result=table.pack(pcall(f,e,tp,...))
			A.context=previous
			if not result[1] then error(result[2],0) end
			return table.unpack(result,2,result.n)
		end
		A.wrapped[w]=true
		return w
	end
	function A.bind(e,procedure)
		local t=e:GetType()
		local action=EFFECT_TYPE_ACTIVATE|EFFECT_TYPE_IGNITION|EFFECT_TYPE_TRIGGER_O|EFFECT_TYPE_TRIGGER_F|EFFECT_TYPE_QUICK_O|EFFECT_TYPE_QUICK_F
		if not procedure and (t&action)==0
			and ((t&EFFECT_TYPE_CONTINUOUS)==0 or e:GetCode()<1000) then return end
		for _,k in ipairs({"Condition","Cost","Target","Operation"}) do
			local get,set=e["Get"..k],e["Set"..k]
			if get and set then
				local f=get(e)
				if type(f)=="function" then set(e,A.wrap(f)) end
			end
		end
	end
	function A.register(c,e,...) A.bind(e); return c:RegisterEffect(e,...) end
	function A.regduel(e,tp,...) A.bind(e); return Duel.RegisterEffect(e,tp,...) end
	function A.bindProcedures(c)
		if not c.GetOwnEffects then return end
		for _,e in ipairs({c:GetOwnEffects()}) do
			if e:GetCode()==EFFECT_SPSUMMON_PROC or e:GetCode()==946 then A.bind(e,true) end
		end
	end
	function A.ownAction(c)
		if not c or not A.context then return false end
		local tp=type(c)=="number" and c or c:GetControler()
		return A.context.player==tp and A.sameEffect(A.context.effect,tp)
	end
	function A.friendlyReason(c)
		if not c then return false end
		if A.ownAction(c) then return true end
		local re=c:GetReasonEffect()
		return c:GetReasonPlayer()==c:GetControler() and A.sameEffect(re,c:GetControler())
	end
	function A.protect(e,V) return not A.ownAction(V.target(e:GetHandler())) end
	function A.extraCode(n) return n>=660130 and n<=660136 and n~=660134 end
	-- Only original, copyable abilities; never transplant Extra Deck summon procedures.
	function A.copyExtra(source,recipient)
		local list={}
		if not source or source:GetOriginalCode()==recipient:GetOriginalCode() or not source.GetOwnEffects then return list end
		for _,e in ipairs({source:GetOwnEffects()}) do
			local code=e:GetCode()
			local prop=e:GetProperty()
			if e:GetOwner()==source and not A.inherited[e] and (prop&EFFECT_FLAG_UNCOPYABLE)==0
				and (not EFFECT_FLAG_INITIAL or (prop&EFFECT_FLAG_INITIAL)~=0)
				and code~=EFFECT_SPSUMMON_PROC and code~=EFFECT_SPSUMMON_PROC_G
				and code~=EFFECT_SPSUMMON_CONDITION and code~=EFFECT_FUSION_MATERIAL
				and code~=EFFECT_MATERIAL_CHECK and code~=EFFECT_SYNCHRO_MATERIAL
				and code~=EFFECT_XYZ_MATERIAL and code~=946 then
				local ce=e:Clone()
				ce:SetReset(RESET_EVENT|RESETS_STANDARD)
				A.inherited[ce]=true
				A.register(recipient,ce)
				list[#list+1]=ce
			end
		end
		return list
	end
end
local A=aux.AdaptrainCompat
local SET_ADAPTRAIN=0x660
local SET_ADAPTAGON=0x661
local COOLDOWN=id
function s.initial_effect(c)
	--Equip a random Adaptagon from your Deck in the opponent's Spell & Trap Zone.
	--If the Attributes match, add a random Adaptrain Spell/Trap from your Deck or GY.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_EQUIP|CATEGORY_TOHAND|CATEGORY_SEARCH)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCondition(s.actcon)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	A.register(c,e1)
	--While in the GY, replace the destruction of an Adaptrain Field Spell
	--by returning two Adaptrain/Adaptagon cards from your S/T Zone and/or GY to the Deck.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e2:SetCode(EFFECT_DESTROY_REPLACE)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetTarget(s.desreptg)
	e2:SetValue(s.repval)
	A.register(c,e2)
	--Also replace other card-effect removals (return to hand/Deck, banishment, sending to the GY).
	local e3=e2:Clone()
	e3:SetCode(EFFECT_SEND_REPLACE)
	e3:SetTarget(s.sendreptg)
	A.register(c,e3)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.actcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetFlagEffect(tp,COOLDOWN)==0
end
function s.trainfilter(c)
	return c:IsFaceup() and c:IsMonster() and c:IsLocation(LOCATION_MZONE) and s.istrain(c)
end
function s.eqfilter(c,p)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden()
		and c:CheckUniqueOnField(p,LOCATION_SZONE)
end
function s.thfilter(c)
	return A.st(c) and c:IsAbleToHand()
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return s.trainfilter(chkc) end
	if chk==0 then
		return Duel.GetLocationCount(1-tp,LOCATION_SZONE)>0
			and Duel.IsExistingTarget(s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
			and Duel.IsExistingMatchingCard(s.eqfilter,tp,LOCATION_DECK,0,1,nil,1-tp)
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
	Duel.SelectTarget(tp,s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_DECK)
	Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
	--Count four turn endings, including this turn's End Phase, for both players' turns.
	Duel.RegisterFlagEffect(tp,COOLDOWN,RESET_PHASE|PHASE_END,0,4)
	--A negated card activation is not a successful activation; remove its cooldown.
	local ge=Effect.CreateEffect(e:GetHandler())
	ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	ge:SetCode(EVENT_CHAIN_NEGATED)
	ge:SetLabelObject(e)
	ge:SetOperation(s.negop)
	ge:SetReset(RESET_CHAIN)
	A.regduel(ge,tp)
end
function s.negop(e,tp,eg,ep,ev,re,r,rp)
	local te=Duel.GetChainInfo(ev,CHAININFO_TRIGGERING_EFFECT)
	if te==e:GetLabelObject() or re==e:GetLabelObject() then
		Duel.ResetFlagEffect(tp,COOLDOWN)
	end
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if not tc or not tc:IsRelateToEffect(e) or not s.trainfilter(tc)
		or Duel.GetLocationCount(1-tp,LOCATION_SZONE)<=0 then return end
	local g=Duel.GetMatchingGroup(s.eqfilter,tp,LOCATION_DECK,0,nil,1-tp)
	if #g==0 then return end
	--Use the duel engine's random selection, not a player choice.
	local ec=g:RandomSelect(tp,1):GetFirst()
	if not ec then return end
	local attr=ec:GetAttribute()
	if not Duel.Equip(1-tp,ec,tc,true) then
		s.equipdebug("Duel.Equip returned false")
		return
	end
	local el=Effect.CreateEffect(ec)
	el:SetType(EFFECT_TYPE_SINGLE)
	el:SetCode(EFFECT_EQUIP_LIMIT)
	el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	el:SetLabelObject(tc)
	el:SetValue(s.eqlimit)
	el:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,el)
	s.markunion(ec)
	if attr==0 or not tc:IsAttribute(attr) then return end
	local sg=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.thfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,nil)
	if #sg==0 then return end
	Duel.BreakEffect()
	local rg=sg:RandomSelect(tp,1)
	if Duel.SendtoHand(rg,nil,REASON_EFFECT)>0 then Duel.ConfirmCards(1-tp,rg) end
end
function s.fieldfilter(c)
	return c:IsFaceup() and c:IsLocation(LOCATION_FZONE)
		and c:IsType(TYPE_FIELD) and s.istrain(c)
		and not c:IsReason(REASON_REPLACE|REASON_RULE|REASON_COST)
end
function s.desfilter(c)
	return s.fieldfilter(c) and c:IsReason(REASON_EFFECT|REASON_BATTLE)
end
function s.sendfilter(c)
	return s.fieldfilter(c) and c:IsReason(REASON_EFFECT)
		and not c:IsReason(REASON_DESTROY)
end
function s.recyclefilter(c,e,eg)
	return (s.istrain(c) or s.isdragon(c)) and not c:IsLocation(LOCATION_FZONE)
		and not eg:IsContains(c) and c:IsAbleToDeck()
		and not c:IsImmuneToEffect(e)
end
function s.replacement(e,tp,eg,chk,filter)
	local fg=eg:Filter(filter,nil)
	if #fg==0 then return false end
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.recyclefilter),
		tp,LOCATION_SZONE|LOCATION_GRAVE,0,nil,e,eg)
	if #g<2 then return false end
	if chk==0 then return true end
	--The text is mandatory: if two legal cards exist, choose them and protect one Field Spell.
	local fc=fg:GetFirst()
	if #fg>1 then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_OPERATECARD)
		fc=fg:Select(tp,1,1,nil):GetFirst()
	end
	if not fc then return false end
	Duel.Hint(HINT_CARD,0,id)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
	local rg=g:Select(tp,2,2,nil)
	if #rg~=2 then return false end
	--Pay the replacement by actually returning the two chosen cards.
	--In particular, a GY-to-Main-Deck restriction still applies.
	if Duel.SendtoDeck(rg,nil,SEQ_DECKSHUFFLE,REASON_EFFECT|REASON_REPLACE)~=2 then return false end
	e:SetLabelObject(fc)
	return true
end
function s.desreptg(e,tp,eg,ep,ev,re,r,rp,chk)
	return s.replacement(e,tp,eg,chk,s.desfilter)
end
function s.sendreptg(e,tp,eg,ep,ev,re,r,rp,chk)
	return s.replacement(e,tp,eg,chk,s.sendfilter)
end
function s.repval(e,c)
	return c==e:GetLabelObject()
end

-- Register the native Union status without adding the ordinary Union procedure.
-- The archetype intentionally allows multiple Adaptagons on the same monster.
function s.markunion(ec)
	local eu=Effect.CreateEffect(ec)
	eu:SetType(EFFECT_TYPE_SINGLE)
	eu:SetCode(EFFECT_UNION_STATUS)
	eu:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	eu:SetValue(1)
	eu:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,eu)
end
function s.equipdebug(msg)
	if Debug and Debug.Message then Debug.Message("Adaptagon "..id..": "..msg) end
end
