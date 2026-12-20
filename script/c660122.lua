--Rescate de Alto Riesgo Adaptrain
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
local PRIME=660135
local ZEROMEGA=660136
s.prime_effects=setmetatable({},{__mode="k"})
s.prime_requests=setmetatable({},{__mode="k"})
function s.initial_effect(c)
	--When an Adaptrain monster leaves the field, bring that monster back.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON|CATEGORY_TOHAND)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_LEAVE_FIELD)
	--Allow the rescue when the monster leaves during a resolving chain or battle.
	e1:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	A.register(c,e1)
	-- A separate native Trap activation is available ONLY when Prime has
	-- authorized this copy after its own leave-field trigger. The regular
	-- EVENT_LEAVE_FIELD activation above remains unchanged.
	local e2=e1:Clone()
	e2:SetCode(EVENT_FREE_CHAIN)
	e2:SetCondition(s.primecon)
	e2:SetTarget(s.primetg)
	e2:SetOperation(s.primeop)
	A.register(c,e2)
	s.prime_effects[c]=e2
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.spfilter(c,e,tp)
	if not c:IsPreviousLocation(LOCATION_MZONE) or not s.istrain(c)
		or not c:IsMonster() then return false end
	--The exact monster that left can be rescued from a legal accessible location.
	--Do not select an unidentified face-down banished card or an opponent's private zone.
	if c:IsLocation(LOCATION_REMOVED) then
		if not c:IsFaceup() then return false end
	elseif not c:IsLocation(LOCATION_GRAVE) then
		if not c:IsLocation(LOCATION_HAND|LOCATION_DECK|LOCATION_EXTRA)
			or not c:IsControler(tp) then return false end
	end
	if c:IsLocation(LOCATION_EXTRA) then
		if Duel.GetLocationCountFromEx(tp,tp,nil,c)<=0 then return false end
	elseif Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return false end
	return c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
-- The Prime/Rescue bridge stores the original, exact monster that left.
-- It does not let this Trap revive an unrelated monster or activate freely.
function s.primesource(source,field,e,tp)
	return source~=nil and source:GetOriginalCode()==PRIME
		and source:GetFieldID()==field
		and source:IsType(TYPE_SYNCHRO)
		and aux.NecroValleyFilter(s.spfilter)(source,e,tp)
end
function s.primelive(e,tp)
	local d=s.prime_requests[e:GetHandler()]
	return d and not d.used and d.player==tp
		and d.turn==Duel.GetTurnCount() and d.phase==Duel.GetCurrentPhase()
		and s.primesource(d.source,d.field,e,tp)
end
function s.primecon(e,tp)
	return not not s.primelive(e,tp)
end
function s.primetg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return not not s.primelive(e,tp) end
	local d=s.prime_requests[e:GetHandler()]
	if not d then return end
	d.used=true
	e:SetLabelObject(d.source)
	e:SetLabel(d.field)
	local g=Group.CreateGroup()
	g:AddCard(d.source)
	s.target(e,tp,g,ep,ev,re,r,rp,1)
end
function s.primeop(e,tp,eg,ep,ev,re,r,rp)
	local source=e:GetLabelObject()
	local field=e:GetLabel()
	s.prime_requests[e:GetHandler()]=nil
	if not s.primesource(source,field,e,tp) then return end
	local g=Group.CreateGroup()
	g:AddCard(source)
	s.activate(e,tp,g,ep,ev,re,r,rp)
end
local R={}
A.PrimeRescue=R
function R.can(tc,tp,source,field)
	local te=s.prime_effects[tc]
	return te~=nil and not tc:IsForbidden()
		and s.primesource(source,field,te,tp)
end
function R.arm(tc,tp,source,field)
	if not R.can(tc,tp,source,field) then return nil end
	s.prime_requests[tc]={player=tp,source=source,field=field,
		turn=Duel.GetTurnCount(),phase=Duel.GetCurrentPhase(),used=false}
	return s.prime_effects[tc]
end
function R.cancel(tc)
	s.prime_requests[tc]=nil
end
function R.cleanup(tc,tp)
	-- Covers a negated Trap or an activation which did not start a chain.
	-- The pending request also becomes invalid when the phase changes.
	local d=s.prime_requests[tc]
	if not d then return end
	local ge=Effect.CreateEffect(tc)
	ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	ge:SetCode(EVENT_CHAIN_END)
	ge:SetReset(RESET_PHASE|PHASE_END)
	ge:SetOperation(function(e)
		if s.prime_requests[tc]==d then R.cancel(tc) end
		e:Reset()
	end)
	A.regduel(ge,tp)
end

function s.returnfilter(c,turn)
	return s.isdragon(c) and c:IsMonster() and c:GetTurnID()==turn
		and not c:IsReason(REASON_RETURN) and c:IsAbleToHand()
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk)
	local f=aux.NecroValleyFilter(s.spfilter)
	if chk==0 then return eg:IsExists(f,1,nil,e,tp) end
	local g=eg:Filter(f,nil,e,tp)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,g,1,tp,0)
	local rg=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.returnfilter),tp,LOCATION_GRAVE,LOCATION_GRAVE,nil,Duel.GetTurnCount())
	if #rg>0 then Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,rg,#rg,0,LOCATION_GRAVE) end
	Duel.SetPossibleOperationInfo(0,CATEGORY_SPECIAL_SUMMON,e:GetHandler(),1,tp,LOCATION_SZONE)
end
function s.protect(c,tc)
	--Indestructible by battle or card effects, until the end of this turn.
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	e1:SetValue(1)
	e1:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END)
	A.register(tc,e1)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
	A.register(tc,e2)
end
-- EDOPro takes mandatory materials, allowed materials, minimum, maximum.
-- Use the same two cards in both groups for the specific Zeromega play.
local function rescuePair(xc,mg)
	return mg and #mg==2 and xc:IsCode(ZEROMEGA) and xc:IsXyzSummonable(mg,mg,2,2)
end
function s.xyzfilter(c,mg)
	return c:IsType(TYPE_XYZ) and (rescuePair(c,mg) or c:IsXyzSummonable())
end
function s.endturn()
	--Advance the current turn to its End Phase, without skipping the End Phase itself.
	local p=Duel.GetTurnPlayer()
	if Duel.GetCurrentPhase()==PHASE_END then return end
	local reset=RESET_PHASE|PHASE_END
	Duel.SkipPhase(p,PHASE_DRAW,reset,1)
	Duel.SkipPhase(p,PHASE_STANDBY,reset,1)
	Duel.SkipPhase(p,PHASE_MAIN1,reset,1)
	Duel.SkipPhase(p,PHASE_BATTLE,reset,1,1)
	Duel.SkipPhase(p,PHASE_MAIN2,reset,1)
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local g=eg:Filter(aux.NecroValleyFilter(s.spfilter),nil,e,tp)
	if #g==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local tc=g:Select(tp,1,1,nil):GetFirst()
	if not tc then return end
	local synchro=tc:IsType(TYPE_SYNCHRO)
	if Duel.SpecialSummon(tc,0,tp,tp,false,false,POS_FACEUP)==0 then return end
	s.protect(c,tc)
	--Recover all Adaptagon monsters actually sent to the GY during this turn.
	local rg=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.returnfilter),
		tp,LOCATION_GRAVE,LOCATION_GRAVE,nil,Duel.GetTurnCount())
	if #rg>0 then
		Duel.BreakEffect()
		Duel.SendtoHand(rg,nil,REASON_EFFECT)
	end
	if not synchro or not c:IsRelateToEffect(e) or not c:IsLocation(LOCATION_SZONE)
		or Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	--If the rescued monster was a Synchro, Special Summon this card as a Normal Monster.
	--It is no longer treated as a Trap while in the Monster Zone.
	if not Duel.IsPlayerCanSpecialSummonMonster(tp,id,SET_ADAPTRAIN,
		TYPE_MONSTER|TYPE_NORMAL,0,0,12,RACE_MACHINE,ATTRIBUTE_DARK) then return end
	Duel.BreakEffect()
	c:AddMonsterAttribute(TYPE_NORMAL,ATTRIBUTE_DARK,RACE_MACHINE,12,0,0)
	if not Duel.SpecialSummonStep(c,0,tp,tp,true,false,POS_FACEUP) then return end
	if c.AddMonsterAttributeComplete then c:AddMonsterAttributeComplete() end
	Duel.SpecialSummonComplete()
	-- Refresh the transformed Trap before asking the native Xyz procedure.
	if Duel.AdjustInstantly then Duel.AdjustInstantly(c) end
	local mg=Group.CreateGroup()
	if tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup() and tc:IsControler(tp)
		and c:IsLocation(LOCATION_MZONE) and c:IsFaceup() and c:IsControler(tp) then
		mg:AddCard(tc)
		mg:AddCard(c)
	end
	-- Keep the original option to perform any other legal Xyz Summon.
	local xg=Duel.GetMatchingGroup(s.xyzfilter,tp,LOCATION_EXTRA,0,nil,mg)
	if #xg==0 or not Duel.SelectYesNo(tp,aux.Stringid(id,1)) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local xc=xg:Select(tp,1,1,nil):GetFirst()
	if not xc then return end
	Duel.BreakEffect()
	if rescuePair(xc,mg) then
		Duel.XyzSummon(tp,xc,mg,mg,2,2)
	elseif xc:IsXyzSummonable() then
		Duel.XyzSummon(tp,xc)
	else
		return
	end
	--Only end the turn after a successful Xyz Summon.
	if xc:IsLocation(LOCATION_MZONE) and xc:IsControler(tp)
		and xc:IsSummonType(SUMMON_TYPE_XYZ) then
		s.endturn()
	end
end
