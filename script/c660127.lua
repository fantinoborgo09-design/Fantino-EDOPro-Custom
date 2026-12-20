--Adaptrain adaptado al extremo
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
local UNNEGATABLE=EFFECT_FLAG_CANNOT_NEGATE|EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_CANNOT_INACTIVATE
local BATTLE_FLAGS=UNNEGATABLE|EFFECT_FLAG_DAMAGE_STEP|EFFECT_FLAG_DAMAGE_CAL
s.active=setmetatable({},{__mode="k"})
function s.initial_effect(c)
	--Quick-Play Spell: activate while your Adaptrain battles an opponent's monster.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(BATTLE_FLAGS)
	e1:SetCondition(s.battlecon)
	e1:SetTarget(s.battletg)
	e1:SetOperation(s.battleop)
	A.register(c,e1)
	--The same battle effect can be activated in the GY during the opponent's turn.
	--GY activations are Quick Effects; the Spell stays in the GY, with no banish cost.
	local e2=e1:Clone()
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetType(EFFECT_TYPE_QUICK_O)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetCondition(s.gycon)
	--Avoid adding unlimited identical activations from the same GY card to a single Chain.
	e2:SetCountLimit(1,id,EFFECT_COUNT_CODE_CHAIN)
	A.register(c,e2)
	--This particular Quick-Play Spell may be activated from the hand on the opponent's turn.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_QP_ACT_IN_NTPHAND)
	A.register(c,e3)
	--Protect the original names of both archetypes while this Spell is in the GY.
	--Only name-changing effects are stopped; all other effects continue to apply normally.
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_FIELD)
	e4:SetCode(EFFECT_IMMUNE_EFFECT)
	e4:SetProperty(EFFECT_FLAG_SET_AVAILABLE|EFFECT_FLAG_CANNOT_DISABLE)
	e4:SetRange(LOCATION_GRAVE)
	local loc=LOCATION_ONFIELD|LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE|LOCATION_EXTRA|LOCATION_REMOVED
	e4:SetTargetRange(loc,loc)
	e4:SetTarget(s.nametg)
	e4:SetValue(s.nameimmune)
	A.register(c,e4)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.nametg(e,c)
	return A.arc(c)
end
function s.nameimmune(e,re)
	local code=re:GetCode()
	return code==EFFECT_CHANGE_CODE or code==EFFECT_ADD_CODE or code==EFFECT_REMOVE_CODE
end
function s.battlepair(tp)
	local ph=Duel.GetCurrentPhase()
	if ph~=PHASE_BATTLE_STEP and ph~=PHASE_DAMAGE and ph~=PHASE_DAMAGE_CAL then return nil end
	if Duel.IsDamageCalculated and Duel.IsDamageCalculated() then return nil end
	local a,d=Duel.GetAttacker(),Duel.GetAttackTarget()
	if not a or not d or not a:IsFaceup() or not d:IsFaceup()
		or not a:IsLocation(LOCATION_MZONE) or not d:IsLocation(LOCATION_MZONE) then return nil end
	if a:IsControler(tp) and d:IsControler(1-tp) and s.istrain(a) then return a,d,a end
	if d:IsControler(tp) and a:IsControler(1-tp) and s.istrain(d) then return d,a,a end
	return nil
end
function s.sameattack(st,tc,oc,a)
	return st and not st.finished and st.turn==Duel.GetTurnCount()
		and tc:GetFieldID()==st.tfid and oc:GetFieldID()==st.ofid
		and a==st.attacker and a:GetFieldID()==st.afid
		and a:GetAttackAnnouncedCount()==st.attacknum
end
function s.available(e,tp)
	local tc,oc,a=s.battlepair(tp)
	--No duplicate adaptation of a monster to the same attack.
	--A different battle may be adapted again in the same turn.
	return tc and not s.sameattack(s.active[tc],tc,oc,a)
end
function s.battlecon(e,tp,eg,ep,ev,re,r,rp)
	return s.available(e,tp)
end
function s.gycon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnPlayer()~=tp and s.available(e,tp)
end
function s.battletg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return s.available(e,tp) end
end
function s.onthefield(c,fid)
	return c:IsLocation(LOCATION_MZONE) and c:GetFieldID()==fid
end
function s.live(st)
	if st.finished or not s.onthefield(st.tc,st.tfid) or not s.onthefield(st.oc,st.ofid)
		or not st.oc:IsFaceup() or st.turn~=Duel.GetTurnCount() then return false end
	local a,d=Duel.GetAttacker(),Duel.GetAttackTarget()
	return a==st.attacker and a and a:GetFieldID()==st.afid
		and a:GetAttackAnnouncedCount()==st.attacknum
		and (a==st.tc and d==st.oc or a==st.oc and d==st.tc)
end
function s.readatk(st)
	--Prevent recursion if the opposing monster also has an effect dependent on this one's ATK.
	if st.reading or not s.live(st) then return st.last end
	st.reading=true
	local v=math.max(0,st.oc:GetAttack())
	st.reading=false
	return v
end
function s.sample(st)
	if not s.live(st) then st.finished=true return end
	local v=s.readatk(st)
	--Each modification adds its absolute amount, even if the other monster loses ATK.
	if v~=st.last then
		st.total=st.total+math.abs(v-st.last)
		st.last=v
	end
end
function s.battleop(e,tp,eg,ep,ev,re,r,rp)
	local tc,oc,a=s.battlepair(tp)
	if not tc or s.sameattack(s.active[tc],tc,oc,a)
		or tc:IsImmuneToEffect(e) then return end
	local atk=math.max(0,oc:GetAttack())
	local st={tc=tc,oc=oc,attacker=a,tfid=tc:GetFieldID(),ofid=oc:GetFieldID(),
		afid=a:GetFieldID(),attacknum=a:GetAttackAnnouncedCount(),
		turn=Duel.GetTurnCount(),last=atk,total=atk,finished=false,reading=false}
	s.active[tc]=st
	local c=e:GetHandler()
	--Set the actual ATK equal to the opposing monster's current ATK,
	--then include every subsequent change during this specific battle.
	local ea=Effect.CreateEffect(c)
	ea:SetType(EFFECT_TYPE_SINGLE)
	ea:SetCode(EFFECT_SET_ATTACK_FINAL)
	ea:SetValue(function() return st.total+math.abs(s.readatk(st)-st.last) end)
	ea:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_BATTLE|PHASE_END)
	A.register(tc,ea)
	--Snapshot each actual ATK modification; the value callback also sees changes immediately.
	local em=Effect.CreateEffect(c)
	em:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	em:SetCode(EVENT_ADJUST)
	em:SetProperty(UNNEGATABLE)
	em:SetOperation(function(me)
		if not s.live(st) then st.finished=true me:Reset() return end
		s.sample(st)
	end)
	em:SetReset(RESET_PHASE|PHASE_BATTLE|PHASE_END)
	A.regduel(em,tp)
	--Freeze the total once that battle ends; the boost lasts to the end of the Battle Phase.
	local es=em:Clone()
	es:SetCode(EVENT_DAMAGE_STEP_END)
	es:SetOperation(function(me)
		if not st.finished then
			s.sample(st)
			st.finished=true
			em:Reset()
		end
		me:Reset()
	end)
	A.regduel(es,tp)
	--At the end of the Battle Phase, return the monster or pay half your LP to keep it.
	local er=Effect.CreateEffect(c)
	er:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	er:SetCode(EVENT_PHASE|PHASE_BATTLE)
	er:SetProperty(UNNEGATABLE)
	er:SetCountLimit(1)
	er:SetOperation(function(re,p)
		if s.active[tc]==st then s.active[tc]=nil end
		if not s.onthefield(tc,st.tfid) then re:Reset() return end
		local cost=Duel.GetLP(p)//2
		if Duel.CheckLPCost(p,cost) and Duel.SelectYesNo(p,aux.Stringid(id,2)) then
			Duel.PayLPCost(p,cost)
		else
			Duel.SendtoDeck(tc,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)
		end
		re:Reset()
	end)
	er:SetReset(RESET_PHASE|PHASE_BATTLE|PHASE_END)
	A.regduel(er,tp)
end
