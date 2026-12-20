--Union de Vias para Adaptrain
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
local EXTRA_TYPES=TYPE_FUSION|TYPE_SYNCHRO|TYPE_XYZ|TYPE_LINK
local UNNEGATABLE=EFFECT_FLAG_CANNOT_NEGATE|EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_CANNOT_INACTIVATE
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}

-- Scope the exception to this Fusion procedure, including a genuine copy
-- of its activation effect. Restore the previous state even on a Lua error.
local function withUnion(f,e,tp,...)
	local previous=aux.AdaptrainUnionContext
	aux.AdaptrainUnionContext={source=id,effect=e,player=tp,moved=s.moved}
	local result=table.pack(pcall(f,e,tp,...))
	aux.AdaptrainUnionContext=previous
	if not result[1] then error(result[2],0) end
	return table.unpack(result,2,result.n)
end

function s.initial_effect(c)
	--Fusion Summon with Adaptrains and/or Adaptagon equipment in either zone.
	local e1=Fusion.CreateSummonEff(c,nil,s.matfilter,s.extrafil,nil,nil,s.stage2)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetProperty(e1:GetProperty()|UNNEGATABLE)
	e1:SetCountLimit(1,id,EFFECT_COUNT_CODE_OATH)
	local tg=e1:GetTarget()
	local op=e1:GetOperation()
	e1:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
		local result=withUnion(tg,e,tp,eg,ep,ev,re,r,rp,chk)
		if chk~=0 then Duel.SetChainLimit(s.chainlimit) end
		return result
	end)
	e1:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
		withUnion(op,e,tp,eg,ep,ev,re,r,rp)
	end)
	A.register(c,e1)
	--While in the GY, protect the effects of your Adaptrain Extra Deck monsters.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_CANNOT_DISABLE)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetTargetRange(LOCATION_MZONE,0)
	e2:SetTarget(s.gyprotect)
	A.register(c,e2)
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_CANNOT_DISEFFECT)
	e3:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e3:SetRange(LOCATION_GRAVE)
	e3:SetValue(s.gychain)
	A.register(c,e3)
	local e4=e3:Clone()
	e4:SetCode(EFFECT_CANNOT_INACTIVATE)
	A.register(c,e4)
	--Once per turn, provided no Special Summon was made this turn,
	--allow Adaptagon monster cards in the S/T Zone as Link Materials.
	local e5=Effect.CreateEffect(c)
	e5:SetDescription(aux.Stringid(id,1))
	e5:SetType(EFFECT_TYPE_FIELD)
	e5:SetCode(EFFECT_EXTRA_MATERIAL)
	e5:SetProperty(EFFECT_FLAG_PLAYER_TARGET|EFFECT_FLAG_CANNOT_DISABLE)
	e5:SetRange(LOCATION_GRAVE)
	e5:SetTargetRange(1,0)
	e5:SetCountLimit(1,{id,1})
	e5:SetValue(s.linkextra)
	A.register(c,e5)
end

function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.virtual(c)
	local v=aux.AdaptagonVirtual
	return v and v.linktarget and v.linktarget(c)
end
function s.eqfilter(c)
	return c:IsFaceup() and c:IsLocation(LOCATION_SZONE)
		and s.isdragon(c) and (c:GetOriginalType()&TYPE_MONSTER)~=0
end
-- The three-card threshold is tested only by the move effect.
-- Recheck control, card identity and the live equipment link at resolution.
function s.moved(c,tp)
	return c:IsControler(tp) and c:IsLocation(LOCATION_MZONE) and c:IsFaceup()
		and s.isdragon(c) and (c:GetOriginalType()&TYPE_MONSTER)~=0
		and c:IsMonster() and not not s.virtual(c)
end
function s.allowed(c,tp)
	if not c:IsControler(tp) then return false end
	if s.eqfilter(c) or s.moved(c,tp) then return true end
	return c:IsLocation(LOCATION_HAND|LOCATION_MZONE) and c:IsMonster()
		and s.istrain(c) and not s.virtual(c)
end
function s.matfilter(c,e,tp)
	return s.allowed(c,tp)
end
--Temporarily expose printed monster properties during material selection.
--The cards are NOT permanently converted to monsters in the S/T Zone.
function s.assumeOriginal(c)
	if not c.AssumeProperty then return end
	if ASSUME_TYPE then c:AssumeProperty(ASSUME_TYPE,c:GetOriginalType()) end
	if ASSUME_ATTRIBUTE then c:AssumeProperty(ASSUME_ATTRIBUTE,c:GetOriginalAttribute()) end
	if ASSUME_RACE then c:AssumeProperty(ASSUME_RACE,c:GetOriginalRace()) end
	if ASSUME_LEVEL then c:AssumeProperty(ASSUME_LEVEL,c:GetOriginalLevel()) end
	if ASSUME_ATTACK then c:AssumeProperty(ASSUME_ATTACK,c:GetTextAttack()) end
	if ASSUME_DEFENSE then c:AssumeProperty(ASSUME_DEFENSE,c:GetTextDefense()) end
end
function s.extrafil(e,tp,mg)
	local g=Duel.GetMatchingGroup(s.eqfilter,tp,LOCATION_SZONE,0,nil)
	for tc in aux.Next(g) do s.assumeOriginal(tc) end
	-- A moved Adaptagon may already be in the default material group.
	-- Only the S/T cards require temporary monster properties.
	local moved=Duel.GetMatchingGroup(s.moved,tp,LOCATION_MZONE,0,nil,tp)
	if mg then moved:Sub(mg) end
	g:Merge(moved)
	return g,s.additional
end
function s.additional(tp,sg,fc)
	return sg:FilterCount(s.allowed,nil,tp)==#sg
end
function s.chainlimit(e,rp,tp)
	return rp==tp
end

function s.selfchain(e,ct)
	local re=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_EFFECT)
	return re and re:IsMonsterEffect() and re:GetHandler()==e:GetHandler()
end
function s.stage2(e,tc,tp,mat,stage)
	if stage~=0 or not tc then return end
	--This particular Fusion Monster cannot have its effects negated
	--while it remains on the field.
	local ep=Effect.CreateEffect(tc)
	ep:SetType(EFFECT_TYPE_SINGLE)
	ep:SetCode(EFFECT_CANNOT_DISABLE)
	ep:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE)
	ep:SetRange(LOCATION_MZONE)
	ep:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(tc,ep)
	local en=Effect.CreateEffect(tc)
	en:SetType(EFFECT_TYPE_FIELD)
	en:SetCode(EFFECT_CANNOT_DISEFFECT)
	en:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	en:SetRange(LOCATION_MZONE)
	en:SetValue(s.selfchain)
	en:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(tc,en)
	local ea=en:Clone()
	ea:SetCode(EFFECT_CANNOT_INACTIVATE)
	A.register(tc,ea)
end
function s.extraTrain(c)
	return s.istrain(c) and (c:GetOriginalType()&EXTRA_TYPES)~=0
end
function s.gyprotect(e,c)
	return c:IsFaceup() and c:IsMonster() and s.extraTrain(c)
end
function s.gychain(e,ct)
	local re,p=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_EFFECT,CHAININFO_TRIGGERING_PLAYER)
	return re and p==e:GetHandlerPlayer() and re:IsMonsterEffect()
		and s.extraTrain(re:GetHandler())
end
function s.linkextra(mode,sumtype,e,tp,sc)
	if mode~=0 then return end
	if not sumtype or (sumtype&SUMMON_TYPE_LINK)~=SUMMON_TYPE_LINK
		or Duel.GetActivityCount(tp,ACTIVITY_SPSUMMON)~=0 then return Group.CreateGroup() end
	local g=Duel.GetMatchingGroup(s.eqfilter,tp,LOCATION_SZONE,0,nil)
	for tc in aux.Next(g) do s.assumeOriginal(tc) end
	return g
end
