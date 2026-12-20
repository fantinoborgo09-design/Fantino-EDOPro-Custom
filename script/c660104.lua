--Adaptrain Fotofero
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
-- Shared virtual-equipment support. Each script carries the same initializer,
-- so no extra script file or engine modification is needed.
if not aux.AdaptagonVirtual then
	local V={links={},FLAG=66019931}
	aux.AdaptagonVirtual=V
	function V.istrain(c)
		return A.faceuptrain(c)
	end
	function V.validsource(c)
		return c and c:IsLocation(LOCATION_MZONE) and c:GetFlagEffect(V.FLAG)>0
	end
	function V.linktarget(c)
		local tc=c and V.links[c]
		if tc and V.validsource(c) and c:IsFaceup() and V.istrain(tc)
			and c:IsHasCardTarget(tc) then return tc end
		return nil
	end
	function V.target(c)
		if not c then return nil end
		if c:IsLocation(LOCATION_SZONE) then return c:GetEquipTarget() end
		return V.linktarget(c)
	end
	function V.group(tc)
		local g=tc:GetEquipGroup()
		for ec,linked in pairs(V.links) do
			if linked==tc and V.linktarget(ec)==tc and not g:IsContains(ec) then g:AddCard(ec) end
		end
		return g
	end
	function V.linked(e)
		return V.linktarget(e:GetHandler())~=nil
	end
	function V.equiprecipient(e,tc)
		return tc~=nil and V.linktarget(e:GetHandler())==tc
	end
	-- Keep the official Equip effect in the S/T Zone. Its field-effect
	-- counterpart applies only to the single linked recipient from a Monster Zone.
	function V.register(c,ef,list)
		local function reg(x)
			A.register(c,x)
			if list then list[#list+1]=x end
		end
		if (ef:GetType()&EFFECT_TYPE_EQUIP)~=0 then
			reg(ef)
			local ve=ef:Clone()
			ve:SetType(EFFECT_TYPE_FIELD)
			ve:SetRange(LOCATION_MZONE)
			ve:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
			ve:SetTarget(V.equiprecipient)
			reg(ve)
		else
			local old=ef:GetCondition()
			ef:SetRange(LOCATION_SZONE|LOCATION_MZONE)
			ef:SetCondition(function(e,...)
				return V.target(e:GetHandler())~=nil and (type(old)~="function" or old(e,...))
			end)
			reg(ef)
		end
	end
	-- Clonvoy's continuous Link permission is the only exception for virtual
	-- equipment. Check the player effect, rather than merely the card name.
	function V.linkmaterialallowed(c,tp)
		if (tp~=0 and tp~=1) or not c:IsControler(tp) then return false end
		for _,ef in ipairs({Duel.GetPlayerEffect(tp,EFFECT_EXTRA_MATERIAL)}) do
			if ef:GetLabel()==660131 then return true end
		end
		return false
	end
	function V.materiallimit(e,sumtype,tp,legacytp)
		-- Accept the standard callback and variants with a summoning-card argument.
		if type(sumtype)~="number" then sumtype,tp=tp,legacytp end
		if type(sumtype)~="number" or (sumtype&SUMMON_TYPE_LINK)~=SUMMON_TYPE_LINK then
			return true
		end
		return not V.linkmaterialallowed(e:GetHandler(),tp)
	end
	function V.restrictions(c)
		local codes={EFFECT_CANNOT_BE_BATTLE_TARGET,EFFECT_CANNOT_ATTACK,
			EFFECT_UNRELEASABLE_SUM,EFFECT_UNRELEASABLE_NONSUM,EFFECT_UNRELEASABLE_EFFECT,
			EFFECT_CANNOT_BE_MATERIAL}
		for _,code in ipairs(codes) do
			local e=Effect.CreateEffect(c)
			e:SetType(EFFECT_TYPE_SINGLE)
			e:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
			e:SetRange(LOCATION_MZONE)
			e:SetCode(code)
			e:SetCondition(V.linked)
			if code==EFFECT_CANNOT_BE_MATERIAL then e:SetValue(V.materiallimit)
			else e:SetValue(1) end
			A.register(c,e)
		end
	end
	function V.cleanup(e,tp,eg,ep,ev,re,r,rp)
		local lost=Group.CreateGroup()
		for ec,tc in pairs(V.links) do
			if not V.validsource(ec) then
				-- The former equipment itself already left the Monster Zone.
				V.links[ec]=nil
			elseif not V.linktarget(ec) then
				-- Unregister BEFORE moving the card. Never loop on EVENT_ADJUST.
				V.links[ec]=nil
				ec:ResetFlagEffect(V.FLAG)
				if ec:IsHasCardTarget(tc) then ec:CancelCardTarget(tc) end
				lost:AddCard(ec)
			end
		end
		if #lost>0 then Duel.SendtoGrave(lost,REASON_RULE) end
	end
	function V.install(c)
		if V.installed then return end
		V.installed=true
		local e=Effect.CreateEffect(c)
		e:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		e:SetCode(EVENT_ADJUST)
		e:SetOperation(V.cleanup)
		A.regduel(e,0)
	end
	-- Place (not Special Summon) an existing Equip monster in a free
	-- Main Monster Zone, then establish a persistent card-target relationship.
	function V.move(e,tp)
		local ec=e:GetHandler()
		local tc=V.target(ec)
		if not ec:IsRelateToEffect(e) or not ec:IsLocation(LOCATION_SZONE)
			or not V.istrain(tc) or Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return false end
		if not Duel.MoveToField(ec,tp,tp,LOCATION_MZONE,POS_FACEUP_DEFENSE,true)
			or not ec:IsLocation(LOCATION_MZONE) then return false end
		-- Native equip conversion normally resets when leaving the S/T Zone.
		-- If needed, explicitly restore the printed monster type in the MZONE.
		if not ec:IsMonster() then
			local et=Effect.CreateEffect(ec)
			et:SetType(EFFECT_TYPE_SINGLE)
			et:SetCode(EFFECT_CHANGE_TYPE)
			et:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE)
			et:SetRange(LOCATION_MZONE)
			et:SetValue(ec:GetOriginalType())
			et:SetReset(RESET_EVENT|RESETS_STANDARD)
			A.register(ec,et)
		end
		if not V.istrain(tc) then
			Duel.SendtoGrave(ec,REASON_RULE)
			return false
		end
		ec:RegisterFlagEffect(V.FLAG,RESET_EVENT|RESETS_STANDARD,0,1)
		ec:SetCardTarget(tc)
		V.links[ec]=tc
		return true
	end
end
local V=aux.AdaptagonVirtual

--Custom archetype setcodes. Use the same values in the CDB.
local SET_ADAPTRAIN=0x660
local SET_ADAPTAGON=0x661
function s.initial_effect(c)
	A.registerTrainMonster(c,id)
	--Its Summon cannot be negated
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_CANNOT_DISABLE_SUMMON)
	A.register(c,e1)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	A.register(c,e2)
	local e3=e1:Clone()
	e3:SetCode(EFFECT_CANNOT_DISABLE_FLIP_SUMMON)
	A.register(c,e3)
	--Register the turn in which this card was Summoned
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e4:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e4:SetCode(EVENT_SUMMON_SUCCESS)
	e4:SetOperation(s.regop)
	A.register(c,e4)
	local e5=e4:Clone()
	e5:SetCode(EVENT_SPSUMMON_SUCCESS)
	A.register(c,e5)
	local e6=e4:Clone()
	e6:SetCode(EVENT_FLIP_SUMMON_SUCCESS)
	A.register(c,e6)
	--Its effects cannot be negated during that turn
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_SINGLE)
	e7:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_CANNOT_DISABLE)
	e7:SetRange(LOCATION_MZONE)
	e7:SetCode(EFFECT_CANNOT_DISABLE)
	e7:SetCondition(s.protcon)
	A.register(c,e7)
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e8:SetRange(LOCATION_MZONE)
	e8:SetCode(EFFECT_CANNOT_DISEFFECT)
	e8:SetCondition(s.protcon)
	e8:SetValue(s.chainfilter)
	A.register(c,e8)
	local e9=e8:Clone()
	e9:SetCode(EFFECT_CANNOT_INACTIVATE)
	A.register(c,e9)
	--Before another activated card/effect resolves, return this card to the hand.
	--Special Summon a replacement immediately after that same chain link resolves.
	local e10=Effect.CreateEffect(c)
	e10:SetDescription(aux.Stringid(id,0))
	e10:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e10:SetCode(EVENT_CHAIN_SOLVING)
	e10:SetRange(LOCATION_MZONE)
	e10:SetCondition(s.spcon)
	e10:SetOperation(s.spop)
	A.register(c,e10)
	--Equip an Adaptagon from the Deck or GY
	local e11=Effect.CreateEffect(c)
	e11:SetDescription(aux.Stringid(id,1))
	e11:SetCategory(CATEGORY_EQUIP)
	e11:SetType(EFFECT_TYPE_IGNITION)
	e11:SetRange(LOCATION_MZONE)
	e11:SetCountLimit(1)
	e11:SetTarget(s.eqtg)
	e11:SetOperation(s.eqop)
	A.register(c,e11)
	--Mark monsters flipped face-up while equipped with a LIGHT monster
	local e12=Effect.CreateEffect(c)
	e12:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e12:SetCode(EVENT_FLIP)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCondition(s.negcon)
	e12:SetOperation(s.flipop)
	A.register(c,e12)
	--Negate the effects of those monsters while this protection is active
	local e13=Effect.CreateEffect(c)
	e13:SetType(EFFECT_TYPE_FIELD)
	e13:SetCode(EFFECT_DISABLE)
	e13:SetRange(LOCATION_MZONE)
	e13:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	e13:SetCondition(s.negcon)
	e13:SetTarget(s.negtg)
	A.register(c,e13)
	local e14=e13:Clone()
	e14:SetCode(EFFECT_DISABLE_EFFECT)
	A.register(c,e14)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
--Recognize the custom cards even if their CDB setcodes are missing.
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.regop(e,tp,eg,ep,ev,re,r,rp)
	e:GetHandler():RegisterFlagEffect(id,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1)
end
function s.protcon(e)
	return e:GetHandler():GetFlagEffect(id)>0
end
function s.chainfilter(e,ct)
	local re=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_EFFECT)
	return re and re:IsMonsterEffect() and re:GetHandler()==e:GetHandler()
end
function s.spcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return re and re:IsActivated() and re:GetHandler()~=c
		and c:IsFaceup() and #V.group(c)==0
		and c:IsAbleToHand() and Duel.GetMZoneCount(tp,c)>0
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp)
end
function s.spfilter(c,e,tp)
	return s.istrain(c) and c:IsMonster() and not c:IsAttribute(ATTRIBUTE_LIGHT)
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function s.spop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	--Recheck because multiple continuous effects may respond to this chain link.
	if not s.spcon(e,tp,eg,ep,ev,re,r,rp) then return end
	if not Duel.SelectEffectYesNo(tp,c,aux.Stringid(id,0)) then return end
	Duel.Hint(HINT_CARD,0,id)
	if Duel.SendtoHand(c,nil,REASON_EFFECT)==0 or not c:IsLocation(LOCATION_HAND) then return end
	--This independent field effect survives the original monster leaving the field.
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_CHAIN_SOLVED)
	e1:SetLabel(ev)
	e1:SetCondition(s.aftercon)
	e1:SetOperation(s.afterop)
	e1:SetReset(RESET_CHAIN)
	A.regduel(e1,tp)
end
function s.aftercon(e,tp,eg,ep,ev,re,r,rp)
	return ev==e:GetLabel()
end
function s.afterop(e,tp,eg,ep,ev,re,r,rp)
	--The triggering chain link has finished; choose the new monster now.
	if Duel.GetLocationCount(tp,LOCATION_MZONE)>0 then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.spfilter),tp,LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil,e,tp)
		if #g>0 then
			Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
		end
	end
	e:Reset()
end
function s.eqfilter(c,tp)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden() and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.eqtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_SZONE)>0
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.eqfilter),tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,tp) end
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
end
function s.eqop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or not c:IsFaceup() or not c:IsLocation(LOCATION_MZONE) then
		s.equipdebug("Adaptrain left the field or is no longer face-up")
		return
	end
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then
		s.equipdebug("no free Spell/Trap Zone")
		return
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local ec=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.eqfilter),tp,LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil,tp):GetFirst()
	if not ec then return end
	-- The Adaptagon provides its own permanent Equip Limit.
	if Duel.Equip(tp,ec,c,true) then
		s.markunion(ec)
	else
		s.equipdebug("Duel.Equip returned false")
	end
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

function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.lightfilter(c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_LIGHT)~=0
end
function s.negcon(e)
	return V.group(e:GetHandler()):IsExists(s.lightfilter,1,nil)
end
function s.flipop(e,tp,eg,ep,ev,re,r,rp)
	for tc in aux.Next(eg) do
		if tc:IsMonster() and tc:IsFaceup() and tc:IsLocation(LOCATION_MZONE) then
			tc:RegisterFlagEffect(id+0x10000000,RESET_EVENT|RESETS_STANDARD,0,1)
		end
	end
end
function s.negtg(e,c)
	return c:IsFaceup() and c:GetFlagEffect(id+0x10000000)>0
end
