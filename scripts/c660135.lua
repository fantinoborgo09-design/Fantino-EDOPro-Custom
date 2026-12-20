--Adaptrain Prime Trascendmotor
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
local VIRTUAL_EQUIP=EVENT_CUSTOM+id
-- Only the first successful Equip from this roll generates a draw.
-- Identify the actual cards so delayed or split equip events count the same way.
local diceExtras=setmetatable({},{__mode="k"})
local LOC=LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
s.summonturn=setmetatable({},{__mode="k"})
s.declarations=setmetatable({},{__mode="k"})

function s.initial_effect(c)
	A.registerTrainMonster(c,id)
	c:EnableReviveLimit()
	--1 Fusion Adaptrain Tuner + exactly 1 non-Tuner Adaptrain.
	local syn=Synchro.AddProcedure(c,s.tuner,1,1,Synchro.NonTuner(s.nontuner),1,1)
	-- Some procedure-library versions return the Effect, others only register it.
	local function beforeSummon(pe)
		if not pe then return false end
		local native=pe:GetOperation()
		if type(native)~="function" then return false end
		pe:SetOperation(function(e,tp,...)
			Duel.Hint(HINT_CARD,0,id)
			s.bounce(tp)
			return native(e,tp,...)
		end)
		return true
	end
	if not beforeSummon(syn) and c.GetOwnEffects then
		for _,pe in ipairs({c:GetOwnEffects()}) do
			if pe:GetCode()==EFFECT_SPSUMMON_PROC and beforeSummon(pe) then break end
		end
	end
	--Its Special Summon cannot be negated.
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	A.register(c,e0)
	--Protect the effects during the turn it is Summoned.
	local ep=Effect.CreateEffect(c)
	ep:SetType(EFFECT_TYPE_SINGLE)
	ep:SetCode(EFFECT_CANNOT_DISABLE)
	ep:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE)
	ep:SetRange(LOCATION_MZONE)
	ep:SetCondition(s.turnprotected)
	A.register(c,ep)
	local es=Effect.CreateEffect(c)
	es:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_CONTINUOUS)
	es:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	es:SetCode(EVENT_SPSUMMON_SUCCESS)
	es:SetOperation(s.turnguard)
	A.register(c,es)
	--When Special Summoned: roll one die and equip Adaptagons.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_F)
	e1:SetProperty(EFFECT_FLAG_DELAY)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetCategory(CATEGORY_EQUIP|CATEGORY_DICE|CATEGORY_TOHAND)
	e1:SetOperation(s.summonop)
	A.register(c,e1)
	--Draw once for this Summon roll. Other equips keep their normal draw count.
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_F)
	e2:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP|EFFECT_FLAG_PLAYER_TARGET)
	e2:SetCode(EVENT_EQUIP)
	e2:SetCategory(CATEGORY_DRAW)
	e2:SetCondition(s.drawcon)
	e2:SetTarget(s.drawtg)
	e2:SetOperation(s.drawop)
	A.register(c,e2)
	--Clonvoy may transfer virtual equipment without the native EVENT_EQUIP.
	local e3=e2:Clone()
	e3:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_F)
	e3:SetCode(VIRTUAL_EQUIP)
	e3:SetRange(LOCATION_MZONE)
	A.register(c,e3)
	--Once per turn declare/change Attribute until the end of the next turn.
	local e4=Effect.CreateEffect(c)
	e4:SetDescription(aux.Stringid(id,2))
	e4:SetType(EFFECT_TYPE_IGNITION)
	e4:SetCode(EVENT_FREE_CHAIN)
	e4:SetRange(LOCATION_MZONE)
	e4:SetCountLimit(1)
	e4:SetOperation(s.attrop)
	A.register(c,e4)
	--When leaving the field, optionally activate an Adaptrain Trap.
	local e5=Effect.CreateEffect(c)
	e5:SetDescription(aux.Stringid(id,3))
	e5:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_O)
	e5:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP)
	e5:SetCode(EVENT_LEAVE_FIELD)
	e5:SetTarget(s.traptg)
	e5:SetOperation(s.trapop)
	A.register(c,e5)
	A.bindProcedures(c)
end

function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.virtualtarget(c)
	local v=aux.AdaptagonVirtual
	return v and v.linktarget and v.linktarget(c)
end
function s.tuner(c)
	return s.istrain(c) and c:IsType(TYPE_FUSION) and not s.virtualtarget(c)
end
function s.nontuner(c)
	return s.istrain(c) and not s.virtualtarget(c)
end

function s.bouncefilter(c)
	return c:IsType(TYPE_SPELL|TYPE_TRAP) and c:IsAbleToHand()
end
function s.bounce(tp)
	local g=Duel.GetMatchingGroup(s.bouncefilter,tp,0,LOCATION_ONFIELD,nil)
	if #g>0 then Duel.SendtoHand(g,nil,REASON_EFFECT) end
end
function s.presynop(e,tp,eg,ep,ev,re,r,rp,c,...)
	--Same approach as Progenitor Adamah: before Synchro.Operation,
	--not a trigger effect after the Summon.
	Duel.Hint(HINT_CARD,0,id)
	s.bounce(tp)
	Synchro.Operation(e,tp,eg,ep,ev,re,r,rp,c,...)
end
function s.turnprotected(e)
	local c=e:GetHandler()
	return s.summonturn[c]==Duel.GetTurnCount() or c:GetTurnID()==Duel.GetTurnCount()
end
function s.guardchain(e,ct)
	local re=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_EFFECT)
	return re and re:IsMonsterEffect() and re:GetHandler()==e:GetLabelObject()
end
function s.turnguard(e,tp)
	local c=e:GetHandler()
	local turn=Duel.GetTurnCount()
	if s.summonturn[c]==turn then return end
	s.summonturn[c]=turn
	--Duel-level protection survives this monster leaving the field this turn.
	local en=Effect.CreateEffect(c)
	en:SetType(EFFECT_TYPE_FIELD)
	en:SetCode(EFFECT_CANNOT_DISEFFECT)
	en:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	en:SetLabelObject(c)
	en:SetValue(s.guardchain)
	en:SetReset(RESET_PHASE|PHASE_END)
	A.regduel(en,tp)
	local ea=en:Clone()
	ea:SetCode(EFFECT_CANNOT_INACTIVATE)
	A.regduel(ea,tp)
end
function s.eqfilter(c,e,side)
	return s.isdragon(c) and (c:GetOriginalType()&TYPE_MONSTER)~=0
		and not c:IsForbidden() and not c:IsImmuneToEffect(e)
		and c:CheckUniqueOnField(side,LOCATION_SZONE)
end
-- The Field Zone shares the S/T area, but is not one of the five Equip slots.
local function fieldopen(side)
	return not Duel.GetFieldCard(side,LOCATION_FZONE,0)
		and Duel.CheckLocation(side,LOCATION_FZONE,0)
end
local function fieldspace(e,side,last)
	if not fieldopen(side) then return nil end
	-- Prefer an Equip just placed by this roll.
	if last and last:IsControler(side) and last:IsLocation(LOCATION_SZONE)
		and last:GetSequence()<5 and last:GetEquipTarget()==e:GetHandler()
		and not last:IsImmuneToEffect(e) then return last end
	-- If all five slots were already occupied, one movable card can
	-- exchange slots with the incoming Equip. Never disturb a Pendulum
	-- Zone or use a free slot hidden by a restriction on S/T capacity.
	local spare
	for i=0,4 do
		local tc=Duel.GetFieldCard(side,LOCATION_SZONE,i)
		if not tc then return nil end
		if not tc:IsLocation(LOCATION_PZONE) and not tc:IsImmuneToEffect(e)
			and (not spare or tc:IsFacedown()) then spare=tc end
	end
	return spare
end
function s.pool(e,tp,side,last)
	if Duel.GetLocationCount(side,LOCATION_SZONE)<=0 and not fieldspace(e,side,last) then
		return Group.CreateGroup()
	end
	return Duel.GetMatchingGroup(aux.NecroValleyFilter(s.eqfilter),tp,LOC,0,nil,e,side)
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.markequip(ec,c)
	local el=Effect.CreateEffect(ec)
	el:SetType(EFFECT_TYPE_SINGLE)
	el:SetCode(EFFECT_EQUIP_LIMIT)
	el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	el:SetLabelObject(c)
	el:SetValue(s.eqlimit)
	el:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,el)
	local eu=Effect.CreateEffect(ec)
	eu:SetType(EFFECT_TYPE_SINGLE)
	eu:SetCode(EFFECT_UNION_STATUS)
	eu:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	eu:SetValue(1)
	eu:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,eu)
end
-- Equip natively so the Equip target, Union status and EVENT_EQUIP stay intact.
-- MoveSequence takes index 0 within LOCATION_FZONE, not index 5 in LOCATION_SZONE.
local function placegear(e,tp,side,ec,c,last)
	local previous,seq
	local usefield=false
	if Duel.GetLocationCount(side,LOCATION_SZONE)>0 then
		-- Built-in localized options: Spell & Trap Zone / Field Zone.
		usefield=fieldopen(side) and Duel.SelectOption(tp,1003,1008)==1
	else
		-- Free one ordinary slot, then restore that exact card to its
		-- original column without changing its controller or position.
		previous=fieldspace(e,side,last)
		if not previous then return false end
		seq=previous:GetSequence()
		Duel.MoveSequence(previous,0,LOCATION_FZONE)
		if Duel.GetFieldCard(side,LOCATION_FZONE,0)~=previous then return false end
	end
	if Duel.GetLocationCount(side,LOCATION_SZONE)<=0
		or (previous and not Duel.CheckLocation(side,LOCATION_SZONE,seq))
		or not Duel.Equip(side,ec,c,true,true) then
		if previous and Duel.GetFieldCard(side,LOCATION_FZONE,0)==previous
			and Duel.CheckLocation(side,LOCATION_SZONE,seq) then
			Duel.MoveSequence(previous,seq,LOCATION_SZONE)
		end
		return false
	end
	s.markequip(ec,c)
	if previous and Duel.GetFieldCard(side,LOCATION_FZONE,0)==previous
		and ec:IsLocation(LOCATION_SZONE) and ec:IsControler(side) then
		Duel.SwapSequence(previous,ec)
	elseif usefield and fieldopen(side) then
		Duel.MoveSequence(ec,0,LOCATION_FZONE)
	end
	return true
end
function s.equipdice(e,tp,c,n)
	local equipped=0
	local last={}
	--Choose exactly the die result when possible; otherwise use as many as possible.
	for i=1,n do
		if not c:IsFaceup() or not c:IsLocation(LOCATION_MZONE) then break end
		local g1,g2=s.pool(e,tp,tp,last[tp]),s.pool(e,tp,1-tp,last[1-tp])
		local all=g1+g2
		if #all==0 then break end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		local ec=all:Select(tp,1,1,nil):GetFirst()
		if not ec then break end
		local side=tp
		if g1:IsContains(ec) and g2:IsContains(ec) then
			if Duel.SelectOption(tp,aux.Stringid(id,4),aux.Stringid(id,5))==1 then side=1-tp end
		elseif g2:IsContains(ec) then
			side=1-tp
		end
		if placegear(e,tp,side,ec,c,last[side]) then
			last[side]=ec
			if equipped==0 then
				diceExtras[ec]=nil
			else
				diceExtras[ec]={effect=e,field=ec:GetFieldID(),recipient=c:GetFieldID()}
			end
			equipped=equipped+1
		else
			--Avoid an endless selection loop if an Equip is prevented.
			break
		end
	end
	if equipped>0 then Duel.EquipComplete() end
end
function s.noncontinuoustrap(e,c)
	return c:IsType(TYPE_TRAP) and not c:IsType(TYPE_CONTINUOUS)
end
function s.summonop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	--For a revival or other non-Synchro Special Summon, no procedure ran.
	--The normal Synchro Summon already returned the opponent's S/T cards.
	if not c:IsSummonType(SUMMON_TYPE_SYNCHRO) then s.bounce(tp) end
	local n=Duel.TossDice(tp,1)
	if c:IsFaceup() and c:IsLocation(LOCATION_MZONE) and c:IsRelateToEffect(e) then
		s.equipdice(e,tp,c,n)
	end
	--The opponent (not the summoning player) may activate non-Continuous Traps
	--from their hand for the rest of this turn.
	local et=Effect.CreateEffect(c)
	et:SetType(EFFECT_TYPE_FIELD)
	et:SetCode(EFFECT_TRAP_ACT_IN_HAND)
	et:SetTargetRange(0,LOCATION_HAND)
	et:SetTarget(s.noncontinuoustrap)
	et:SetReset(RESET_PHASE|PHASE_END)
	A.regduel(et,tp)
end

function s.nativegear(c,tc,re)
	if not s.isdragon(c) or (c:GetOriginalType()&TYPE_MONSTER)==0 then return false end
	local extra=diceExtras[c]
	-- A later equip by another effect or a new stay on the field counts normally.
	return not (extra and (not re or re==extra.effect)
		and extra.field==c:GetFieldID() and extra.recipient==tc:GetFieldID())
end
function s.virtualgear(c,tc)
	return s.isdragon(c) and s.virtualtarget(c)==tc
end
function s.drawcount(e,eg,re)
	local c=e:GetHandler()
	if e:GetCode()==VIRTUAL_EQUIP then return eg:FilterCount(s.virtualgear,nil,c) end
	return eg:FilterCount(s.nativegear,nil,c,re)
end
function s.drawcon(e,tp,eg,ep,ev,re)
	return s.drawcount(e,eg,re)>0
end
function s.drawtg(e,tp,eg,ep,ev,re,r,rp,chk)
	local n=s.drawcount(e,eg,re)
	if chk==0 then return n>0 end
	Duel.SetTargetPlayer(tp)
	Duel.SetTargetParam(n)
	Duel.SetOperationInfo(0,CATEGORY_DRAW,nil,0,tp,n)
end
function s.drawop(e,tp,eg,ep,ev,re,r,rp)
	local p,n=Duel.GetChainInfo(0,CHAININFO_TARGET_PLAYER,CHAININFO_TARGET_PARAM)
	if n and n>0 then Duel.Draw(p,n,REASON_EFFECT) end
end
function s.attrop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsFaceup() or not c:IsRelateToEffect(e) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATTRIBUTE)
	local att=Duel.AnnounceAttribute(tp,1,ATTRIBUTE_ALL)
	--Only this card's own previous declaration is overwritten.
	local old=s.declarations[c]
	if old then old:Reset() end
	local ea=Effect.CreateEffect(c)
	ea:SetType(EFFECT_TYPE_SINGLE)
	ea:SetCode(EFFECT_CHANGE_ATTRIBUTE)
	ea:SetValue(att)
	ea:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,2)
	A.register(c,ea)
	s.declarations[c]=ea
end

-- Native activation of actual Trap Cards, in a new Chain.
-- Rescue additionally gets a temporary, event-specific authorization because
-- the exact Prime that left the field meets Rescue's original requirement.
local RESCUE=660122
function s.trapfilter(c,tp,source,field)
	if not c:IsType(TYPE_TRAP) or not s.istrain(c) or c:IsForbidden() then return false end
	if c:GetOriginalCode()==RESCUE then
		local R=A.PrimeRescue
		return R~=nil and R.can(c,tp,source,field)
	end
	-- Other event-specific Traps retain their original restriction.
	local te=c:GetActivateEffect()
	return te and te:GetCode()==EVENT_FREE_CHAIN and te:IsActivatable(tp,true,false)
end
function s.traptg(e,tp,eg,ep,ev,re,r,rp,chk)
	local source=e:GetHandler()
	local field=source:GetFieldID()
	if chk==0 then
		return Duel.GetLocationCount(tp,LOCATION_SZONE)>0
			and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.trapfilter),
				tp,LOCATION_HAND|LOCATION_GRAVE,0,1,nil,tp,source,field)
	end
	-- Preserve the original leave-field instance, not a later movement of Prime.
	e:SetLabel(field)
end
function s.trapop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local ge=Effect.CreateEffect(c)
	ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	ge:SetCode(EVENT_CHAIN_END)
	ge:SetLabelObject(c)
	ge:SetLabel(e:GetLabel())
	ge:SetOperation(s.afterchain)
	ge:SetReset(RESET_PHASE|PHASE_END)
	A.regduel(ge,tp)
end
function s.afterchain(e,tp,eg,ep,ev,re,r,rp)
	local source=e:GetLabelObject()
	local field=e:GetLabel()
	e:Reset()
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.trapfilter),
		tp,LOCATION_HAND|LOCATION_GRAVE,0,nil,tp,source,field)
	if #g==0 then return end
	if not Duel.SelectYesNo(tp,aux.Stringid(id,6)) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_OPERATECARD)
	local tc=g:Select(tp,1,1,nil):GetFirst()
	if not tc then return end
	local rescue=tc:GetOriginalCode()==RESCUE
	local R=A.PrimeRescue
	local fromgrave=tc:IsLocation(LOCATION_GRAVE)
	if fromgrave then
		-- Native activation from the GY needs a legal Spell/Trap Zone.
		if not Duel.MoveToField(tc,tp,tp,LOCATION_SZONE,POS_FACEDOWN,true) then return end
	end
	local perm=Effect.CreateEffect(source)
	perm:SetType(EFFECT_TYPE_SINGLE)
	perm:SetCode(fromgrave and EFFECT_TRAP_ACT_IN_SET_TURN or EFFECT_TRAP_ACT_IN_HAND)
	perm:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	perm:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END)
	A.register(tc,perm)
	local te
	if rescue then
		-- The bridge is valid for this exact Prime and this one opportunity.
		te=R and R.arm(tc,tp,source,field)
	else
		te=tc:GetActivateEffect()
	end
	if te and te:IsActivatable(tp,false,false) then
		Duel.Activate(te)
		if rescue then R.cleanup(tc,tp) end
		-- Keep the temporary permission through the actual activation. It
		-- self-resets on movement/phase end; remove it at the next chain end.
		local ce=Effect.CreateEffect(source)
		ce:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		ce:SetCode(EVENT_CHAIN_END)
		ce:SetReset(RESET_PHASE|PHASE_END)
		ce:SetOperation(function(ef)
			pcall(function() perm:Reset() end)
			ef:Reset()
		end)
		A.regduel(ce,tp)
	else
		if rescue and R then R.cancel(tc) end
		perm:Reset()
		if fromgrave and tc:IsLocation(LOCATION_SZONE) then
			-- No freely Set Trap if immediate activation became illegal.
			Duel.SendtoGrave(tc,REASON_RULE)
		end
	end
end
