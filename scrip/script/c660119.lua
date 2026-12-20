--Riel de Salvacion Adaptrain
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
function s.initial_effect(c)
	--Equip 1 or 2 Adaptagon monsters from your GY to an Adaptrain; then draw if an attribute matches.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_EQUIP|CATEGORY_DRAW)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCondition(s.actcon)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	A.register(c,e1)
	--While in your GY, prevent the activation of another copy.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_CANNOT_ACTIVATE)
	e2:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetTargetRange(1,0)
	e2:SetValue(s.actlimit)
	A.register(c,e2)
	--Continuously return both players' banished cards to their GYs
	--and destroy cards you control other than Adaptrain or Adaptagon cards.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e3:SetCode(EVENT_ADJUST)
	e3:SetRange(LOCATION_GRAVE)
	e3:SetOperation(s.adjustop)
	A.register(c,e3)
	--Retry any previously unsuccessful operation after a chain has finished.
	local e4=e3:Clone()
	e4:SetCode(EVENT_CHAIN_END)
	e4:SetOperation(s.chainend)
	A.register(c,e4)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
s.listed_names={id}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.eqfilter(c,tp)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden()
		and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.trainfilter(c)
	return c:IsFaceup() and c:IsMonster() and s.istrain(c)
end
function s.actcon(e,tp,eg,ep,ev,re,r,rp)
	return not Duel.IsExistingMatchingCard(Card.IsCode,tp,LOCATION_GRAVE,0,1,nil,id)
end
function s.actlimit(e,re,tp)
	return re:IsHasType(EFFECT_TYPE_ACTIVATE) and re:GetHandler():IsCode(id)
end
function s.chainlimit(e,rp,tp)
	return rp==tp
end
function s.freezones(e,tp)
	local ct=Duel.GetLocationCount(tp,LOCATION_SZONE)
	--Reserve the zone that the activated Spell needs when checking it from the hand.
	if e:GetHandler():IsLocation(LOCATION_HAND) then ct=ct-1 end
	return math.min(2,ct)
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	--The two kinds of targets are selected separately.
	if chkc then return false end
	local ct=s.freezones(e,tp)
	local f=aux.NecroValleyFilter(s.eqfilter)
	if chk==0 then
		return ct>0 and Duel.IsExistingTarget(f,tp,LOCATION_GRAVE,0,1,nil,tp)
			and Duel.IsExistingTarget(s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local g=Duel.SelectTarget(tp,f,tp,LOCATION_GRAVE,0,1,ct,nil,tp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
	local tc=Duel.SelectTarget(tp,s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil):GetFirst()
	e:SetLabelObject(tc)
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,g,#g,tp,LOCATION_GRAVE)
	Duel.SetPossibleOperationInfo(0,CATEGORY_DRAW,nil,0,tp,1)
	--The opponent cannot chain to this activation.
	Duel.SetChainLimit(s.chainlimit)
end
function s.validtarget(c,e,tp)
	return c:IsRelateToEffect(e) and c:IsLocation(LOCATION_GRAVE)
		and c:IsControler(tp) and aux.NecroValleyFilter(s.eqfilter)(c,tp)
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if not tc or not tc:IsRelateToEffect(e) or not tc:IsLocation(LOCATION_MZONE)
		or not s.trainfilter(tc) then return end
	local g=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	if not g then return end
	g=g:Filter(s.validtarget,nil,e,tp)
	local ft=Duel.GetLocationCount(tp,LOCATION_SZONE)
	if ft<=0 or #g==0 then return end
	if #g>ft then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		g=g:Select(tp,ft,ft,nil)
	end
	local matched=false
	local equipped=0
	for ec in aux.Next(g) do
		--Read the monster's current Attribute in the GY, before it becomes an Equip Spell.
		--Armor of Seals is not DARK due to its own Attribute-removal effect.
		local attr=ec:GetAttribute()
		if Duel.Equip(tp,ec,tc,true,true) then
			s.markunion(ec)
			equipped=equipped+1
			if attr~=0 and tc:IsAttribute(attr) then matched=true end
			--Ensure the Union remains equipped only to the selected Adaptrain.
			local el=Effect.CreateEffect(ec)
			el:SetType(EFFECT_TYPE_SINGLE)
			el:SetCode(EFFECT_EQUIP_LIMIT)
			el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
			el:SetLabelObject(tc)
			el:SetValue(s.eqlimit)
			el:SetReset(RESET_EVENT|RESETS_STANDARD)
			A.register(ec,el)
		else
			s.equipdebug("Duel.Equip returned false")
		end
	end
	if equipped==0 then return end
	Duel.EquipComplete()
	if matched then
		Duel.BreakEffect()
		Duel.Draw(tp,1,REASON_EFFECT)
	end
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
--A failed return or destruction must not cause an endless EVENT_ADJUST loop.
--Retry after a chain, on a new turn, or whenever the card moves to a new location.
s.failed=setmetatable({},{__mode="k"})
s.busy=setmetatable({},{__mode="k"})
function s.attemptstate(c)
	local st=s.failed[c]
	local turn=Duel.GetTurnCount()
	if not st or st.turn~=turn or st.field~=c:GetFieldID() then
		st={turn=turn,field=c:GetFieldID(),returned={},destroyed={}}
		s.failed[c]=st
	end
	return st
end
function s.canreturn(c,e,st)
	return c:IsAbleToGrave() and not c:IsImmuneToEffect(e)
		and st.returned[c]~=c:GetFieldID()
end
function s.candestroy(c,e,st)
	return not s.istrain(c) and not s.isdragon(c)
		and c:IsDestructable() and not c:IsImmuneToEffect(e)
		and st.destroyed[c]~=c:GetFieldID()
end
function s.adjustop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsLocation(LOCATION_GRAVE) or s.busy[c] then return end
	s.busy[c]=true
	local st=s.attemptstate(c)
	--Both players, including face-down banished cards, with no targeting or chain.
	local rg=Duel.GetMatchingGroup(s.canreturn,tp,LOCATION_REMOVED,LOCATION_REMOVED,nil,e,st)
	if #rg>0 then
		for rc in aux.Next(rg) do st.returned[rc]=rc:GetFieldID() end
		Duel.SendtoGrave(rg,REASON_EFFECT|REASON_RETURN)
		for rc in aux.Next(rg) do
			if not rc:IsLocation(LOCATION_REMOVED) then st.returned[rc]=nil end
		end
	end
	--The ongoing restriction stops immediately when this Spell leaves the GY.
	if c:IsLocation(LOCATION_GRAVE) then
		local dg=Duel.GetMatchingGroup(s.candestroy,tp,LOCATION_ONFIELD,0,nil,e,st)
		if #dg>0 then
			for dc in aux.Next(dg) do st.destroyed[dc]=dc:GetFieldID() end
			Duel.Destroy(dg,REASON_EFFECT)
			for dc in aux.Next(dg) do
				if not dc:IsLocation(LOCATION_ONFIELD) then st.destroyed[dc]=nil end
			end
		end
	end
	s.busy[c]=nil
end
function s.chainend(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	s.failed[c]=nil
	s.adjustop(e,tp,eg,ep,ev,re,r,rp)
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
