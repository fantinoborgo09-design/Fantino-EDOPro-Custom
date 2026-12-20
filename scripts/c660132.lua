--Adaptrain Tiamaglev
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
-- Los demás scripts consultan esta misma tabla, sin importar el orden de carga.
if not A.registerTrainMonster then
	local monsters={
		[660100]=true,[660101]=true,[660102]=true,[660103]=true,[660104]=true,[660105]=true,
		[660130]=true,[660131]=true,[660132]=true,[660133]=true,[660135]=true,[660136]=true
	}
	local previous=A.istrain
	function A.istrain(c)
		if not c then return false end
		local n=c:GetOriginalCode()
		if monsters[n] then return (c:GetOriginalType()&TYPE_MONSTER)~=0 end
		if n>=660106 and n<=660118 then return false end
		return previous(c)
	end
	function A.registerTrainMonster(c,code)
		if not monsters[code] or c:GetOriginalCode()~=code or (c:GetOriginalType()&TYPE_MONSTER)==0 then return end
		local setcode=0x660
		if c.IsOriginalSetCard and c:IsOriginalSetCard(setcode) then return end
		if c.IsSetCard and c:IsSetCard(setcode) then return end
		if c.AddSetcodesRule then
			c:AddSetcodesRule(code,false,setcode)
			return
		end
		local rule=Effect.CreateEffect(c)
		rule:SetType(EFFECT_TYPE_SINGLE)
		rule:SetCode(EFFECT_ADD_SETCODE)
		rule:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
		rule:SetValue(setcode)
		c:RegisterEffect(rule)
	end
end
local SET_ADAPTRAIN=0x660
local SET_ADAPTAGON=0x661
local ATTRIBUTES={ATTRIBUTE_EARTH,ATTRIBUTE_WATER,ATTRIBUTE_FIRE,ATTRIBUTE_WIND,
	ATTRIBUTE_LIGHT,ATTRIBUTE_DARK,ATTRIBUTE_DIVINE}

function s.initial_effect(c)
	A.registerTrainMonster(c,id)
	c:EnableReviveLimit()
	--3 Adaptrain monsters with different Attributes
	Fusion.AddProcMix(c,false,true,s.matfilter,s.matfilter,s.matfilter)
	--Its Special Summon cannot be negated.
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	A.register(c,e0)
	--Record the Attributes of the materials before the Fusion Summon.
	local eattr=Effect.CreateEffect(c)
	eattr:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_CONTINUOUS)
	eattr:SetCode(EVENT_SPSUMMON_SUCCESS)
	eattr:SetCondition(s.attrcon)
	eattr:SetOperation(s.attrop)
	A.register(c,eattr)
	local em=Effect.CreateEffect(c)
	em:SetType(EFFECT_TYPE_SINGLE)
	em:SetCode(EFFECT_MATERIAL_CHECK)
	em:SetLabelObject(eattr)
	em:SetValue(s.matcheck)
	A.register(c,em)
	--When Summoned, optionally equip 2 Adaptagons from Deck/GY.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_EQUIP)
	e1:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_O)
	e1:SetProperty(EFFECT_FLAG_DELAY)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetTarget(s.eqtg)
	e1:SetOperation(s.eqop)
	A.register(c,e1)
	--Cards equipped to this monster are unaffected by opponent's effects.
	--Both native Equip Cards and virtual Adaptagon equipment qualify.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_IMMUNE_EFFECT)
	e2:SetRange(LOCATION_MZONE)
	e2:SetTargetRange(LOCATION_SZONE|LOCATION_MZONE,LOCATION_SZONE|LOCATION_MZONE)
	e2:SetTarget(s.immtg)
	e2:SetValue(s.immval)
	A.register(c,e2)
	--Quick Effect: shuffle Adaptagon equipment into the Deck, then
	--target/destroy an equal number of opponent's cards.
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(aux.Stringid(id,1))
	e3:SetCategory(CATEGORY_DESTROY|CATEGORY_DAMAGE)
	e3:SetType(EFFECT_TYPE_QUICK_O)
	e3:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e3:SetCode(EVENT_FREE_CHAIN)
	e3:SetRange(LOCATION_MZONE)
	e3:SetHintTiming(0,TIMINGS_CHECK_MONSTER_E)
	e3:SetCountLimit(1)
	e3:SetCost(s.descost)
	e3:SetTarget(s.destg)
	e3:SetOperation(s.desop)
	A.register(c,e3)
	--If it leaves the field: target all eligible Adaptrains, summon 3 at random.
	local e4=Effect.CreateEffect(c)
	e4:SetDescription(aux.Stringid(id,2))
	e4:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e4:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_F)
	e4:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_CARD_TARGET|EFFECT_FLAG_DAMAGE_STEP)
	e4:SetCode(EVENT_LEAVE_FIELD)
	e4:SetTarget(s.sptg)
	e4:SetOperation(s.spop)
	A.register(c,e4)
	A.bindProcedures(c)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
s.material_setcode=SET_ADAPTRAIN
s.listed_names={id}

function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.linktarget(c)
	local V=aux.AdaptagonVirtual
	return V and V.linktarget and V.linktarget(c)
end
function s.eqgroup(c)
	local V=aux.AdaptagonVirtual
	if V and V.group then return V.group(c) end
	return c:GetEquipGroup()
end
--Find a one-to-one assignment of different Attributes to the materials.
--A material with multiple Attributes may fill only ONE of the three slots.
function s.attrmatch(t,i,used)
	if i>#t then return true end
	for _,a in ipairs(ATTRIBUTES) do
		if (t[i]&a)~=0 and (used&a)==0 and s.attrmatch(t,i+1,used|a) then
			return true
		end
	end
	return false
end
--The EDOPro Mix procedure passes the partial material group as argument 7.
--Do not change the shared Fusion.CheckAdditional callback.
--Union de Vias grants this exception only during its own Fusion effect.
function s.viaeq(c)
	local ctx=aux.AdaptrainUnionContext
	if not ctx or not c:IsControler(ctx.player) then return false end
	if c:IsLocation(LOCATION_MZONE) then
		return ctx.source==660134 and ctx.moved and ctx.moved(c,ctx.player) or false
	end
	return c:IsLocation(LOCATION_SZONE) and c:IsFaceup()
		and s.isdragon(c) and (c:GetOriginalType()&TYPE_MONSTER)~=0
end
function s.viamaterial(c)
	return s.viaeq(c) or (c:IsMonster() and s.istrain(c) and not s.linktarget(c))
end
function s.viaattr(c)
	if s.viaeq(c) then return c:GetOriginalAttribute() end
	return c:GetAttribute()
end
function s.matfilter(c,fc,sumtype,tp,sub,mg,sg)
	if not s.viamaterial(c) then return false end
	local t={s.viaattr(c)}
	if sg then
		for tc in aux.Next(sg) do
			if tc~=c then
				if not s.viamaterial(tc) then return false end
				t[#t+1]=s.viaattr(tc)
			end
		end
	end
	return #t<=3 and s.attrmatch(t,1,0)
end
function s.matcheck(e,c)
	local mask=0
	for tc in aux.Next(c:GetMaterial()) do
		mask=mask|s.viaattr(tc)
	end
	e:GetLabelObject():SetLabel(mask)
end
function s.attrcon(e)
	return e:GetHandler():IsSummonType(SUMMON_TYPE_FUSION)
end
function s.attrop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local mask=e:GetLabel()
	e:SetLabel(0)
	if mask==0 then return end
	local ea=Effect.CreateEffect(c)
	ea:SetType(EFFECT_TYPE_SINGLE)
	ea:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	ea:SetRange(LOCATION_MZONE)
	ea:SetCode(EFFECT_CHANGE_ATTRIBUTE)
	ea:SetValue(mask)
	ea:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(c,ea)
end
function s.eqfilter(c,tp)
	return c:IsMonster() and s.isdragon(c) and not c:IsForbidden()
		and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.eqtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_SZONE)>=2
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.eqfilter),tp,
			LOCATION_DECK|LOCATION_GRAVE,0,2,nil,tp) end
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,2,tp,LOCATION_DECK|LOCATION_GRAVE)
end
function s.markunion(ec)
	local eu=Effect.CreateEffect(ec)
	eu:SetType(EFFECT_TYPE_SINGLE)
	eu:SetCode(EFFECT_UNION_STATUS)
	eu:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	eu:SetValue(1)
	eu:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,eu)
end
function s.eqop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or not c:IsFaceup() or not c:IsLocation(LOCATION_MZONE)
		or Duel.GetLocationCount(tp,LOCATION_SZONE)<2 then return end
	local pool=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.eqfilter),tp,
		LOCATION_DECK|LOCATION_GRAVE,0,nil,tp)
	if #pool<2 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local g=pool:Select(tp,2,2,nil)
	local n=0
	for ec in aux.Next(g) do
		if Duel.GetLocationCount(tp,LOCATION_SZONE)>0 and c:IsFaceup()
			and c:IsLocation(LOCATION_MZONE) and s.eqfilter(ec,tp)
			and Duel.Equip(tp,ec,c,true,true) then
			s.markunion(ec)
			n=n+1
		end
	end
	if n>0 then Duel.EquipComplete() end
end
function s.immtg(e,ec)
	local c=e:GetHandler()
	if ec==c then return false end
	if ec:IsLocation(LOCATION_SZONE) then return ec:GetEquipTarget()==c end
	if ec:IsLocation(LOCATION_MZONE) then return s.linktarget(ec)==c end
	return false
end
function s.immval(e,re)
	return re:GetOwnerPlayer()~=e:GetHandlerPlayer()
end
function s.costfilter(ec)
	return s.isdragon(ec) and (ec:GetOriginalType()&TYPE_MONSTER)~=0
		and ec:IsAbleToDeckAsCost()
end
function s.desfilter(c,e)
	return c:IsCanBeEffectTarget(e)
end
function s.descost(e,tp,eg,ep,ev,re,r,rp,chk)
	local g=s.eqgroup(e:GetHandler()):Filter(s.costfilter,nil)
	local ct=Duel.GetMatchingGroupCount(s.desfilter,tp,0,LOCATION_ONFIELD,nil,e)
	local max=math.min(#g,ct)
	if chk==0 then return max>0 end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
	local sg=g:Select(tp,1,max,nil)
	local n=Duel.SendtoDeck(sg,nil,SEQ_DECKSHUFFLE,REASON_COST)
	e:SetLabel(n)
end
function s.destg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsControler(1-tp) and chkc:IsOnField() and s.desfilter(chkc,e) end
	if chk==0 then return true end
	local n=e:GetLabel()
	if n<=0 or Duel.GetMatchingGroupCount(s.desfilter,tp,0,LOCATION_ONFIELD,nil,e)<n then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DESTROY)
	local g=Duel.SelectTarget(tp,s.desfilter,tp,0,LOCATION_ONFIELD,n,n,nil,e)
	Duel.SetOperationInfo(0,CATEGORY_DESTROY,g,n,0,0)
	if Duel.SetPossibleOperationInfo then
		Duel.SetPossibleOperationInfo(0,CATEGORY_DAMAGE,nil,0,1-tp,1000)
	end
end
function s.desop(e,tp,eg,ep,ev,re,r,rp)
	local tg=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	if not tg or #tg==0 then return end
	local g=tg:Filter(Card.IsRelateToEffect,nil,e)
	local n=0
	if #g>0 then n=Duel.Destroy(g,REASON_EFFECT) end
	if n<#tg then
		if n>0 then Duel.BreakEffect() end
		Duel.Damage(1-tp,1000,REASON_EFFECT)
	end
end
function s.spfilter(c,e,tp)
	return c:IsMonster() and s.istrain(c) and not c:IsCode(id)
		and (not c:IsLocation(LOCATION_REMOVED) or c:IsFaceup())
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function s.sptfilter(c,e,tp)
	return s.spfilter(c,e,tp) and c:IsCanBeEffectTarget(e)
end
function s.spzone(tp)
	return Duel.GetLocationCount(tp,LOCATION_MZONE)>=3
		and not Duel.IsPlayerAffectedByEffect(tp,CARD_BLUEEYES_SPIRIT or 59822133)
end
function s.sptg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsControler(tp) and chkc:IsLocation(LOCATION_GRAVE|LOCATION_REMOVED)
		and s.sptfilter(chkc,e,tp) end
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.sptfilter),tp,
		LOCATION_GRAVE|LOCATION_REMOVED,0,nil,e,tp)
	if chk==0 then return #g>=3 and s.spzone(tp) end
	Duel.SetTargetCard(g)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,g,3,tp,LOCATION_GRAVE|LOCATION_REMOVED)
end
function s.spop(e,tp,eg,ep,ev,re,r,rp)
	if not s.spzone(tp) then return end
	local tg=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	if not tg then return end
	local g=tg:Filter(Card.IsRelateToEffect,nil,e):Filter(aux.NecroValleyFilter(s.spfilter),nil,e,tp)
	if #g<3 then return end
	local sg=g:RandomSelect(tp,3)
	Duel.SpecialSummon(sg,0,tp,tp,false,false,POS_FACEUP)
end
