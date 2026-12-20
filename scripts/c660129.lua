--Adaptrain comienzo (VRAINS Skill)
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
	--An event-driven Skill, not a Spell/Trap and not a Chain Link.
	--The VRAINS procedure moves it to the Skill area at startup and supports EVENT_CHAINING.
	aux.AddVrainsSkillProcedure(c,A.wrap(s.skillcon),A.wrap(s.skillop),EVENT_CHAINING)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.archetype(c)
	return s.istrain(c) or s.isdragon(c)
end
function s.costfilter(c)
	return s.isdragon(c) and c:IsMonster() and c:IsAbleToGraveAsCost()
end
function s.spfilter(c,e,tp)
	return s.istrain(c) and c:IsMonster()
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.skillcon(e,tp,eg,ep,ev,re,r,rp)
	--The opponent must have just activated a card or effect.
	--Check all cards you control, including face-down cards and Spell/Trap Zones.
	--Exclude this Skill itself (it may be represented on the field by the engine).
	return Duel.GetFlagEffect(tp,id)==0 and ep==1-tp and re~=nil
		and not Duel.IsExistingMatchingCard(s.archetype,tp,LOCATION_ONFIELD,0,1,e:GetHandler())
		and Duel.IsExistingMatchingCard(s.costfilter,tp,LOCATION_DECK,0,3,nil)
		and Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),
			tp,LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp)
end
function s.trainfilter(c)
	return c:IsFaceup() and c:IsMonster() and c:IsLocation(LOCATION_MZONE) and s.istrain(c)
end
function s.eqfilter(c,tp)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden()
		and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.equip(tp,ec,tc)
	--Register the Equip Limit directly so the custom Union monster can stay equipped.
	if not ec or not tc or not s.trainfilter(tc)
		or not ec:IsLocation(LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE)
		or Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return false end
	if not Duel.Equip(tp,ec,tc,true,true) then
		s.equipdebug("Duel.Equip returned false")
		return false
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
	return true
end
function s.equipgroup(tp,tc,g)
	local ct=0
	for ec in aux.Next(g) do
		if s.equip(tp,ec,tc) then ct=ct+1 end
	end
	if ct>0 then Duel.EquipComplete() end
	return ct
end
function s.handst(c)
	return A.st(c) and c:IsAbleToGrave()
end
function s.skillop(e,tp,eg,ep,ev,re,r,rp)
	--Offer the Skill only on a legal activation window; do nothing if declined.
	--Once per Duel, shared by all copies of this Skill for the player.
	if not s.skillcon(e,tp,eg,ep,ev,re,r,rp)
		or not Duel.SelectYesNo(tp,aux.Stringid(id,0)) then return end
	--Send exactly 3 Adaptagon monsters of your choice as the activation cost.
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local cg=Duel.SelectMatchingCard(tp,s.costfilter,tp,LOCATION_DECK,0,3,3,nil)
	if #cg~=3 then return end
	--No reset: this activation is spent for the rest of the Duel, even if negated.
	Duel.RegisterFlagEffect(tp,id,0,0,0)
	Duel.SendtoGrave(cg,REASON_COST)
	if cg:FilterCount(Card.IsLocation,nil,LOCATION_GRAVE)~=3 then return end
	Duel.Hint(HINT_SKILL_FLIP,tp,id|(1<<32))
	Duel.Hint(HINT_CARD,tp,id)
	--Support the engine's native Anti-Skill rules; this Skill has no immunity clause.
	if aux.CheckSkillNegation and aux.CheckSkillNegation(e,tp) then return end
	--Special Summon exactly one Adaptrain, without ignoring its Summoning conditions.
	local sf=aux.NecroValleyFilter(s.spfilter)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0
		or not Duel.IsExistingMatchingCard(sf,tp,LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE,
			0,1,nil,e,tp) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local tc=Duel.SelectMatchingCard(tp,sf,tp,LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE,
		0,1,1,nil,e,tp):GetFirst()
	if not tc or Duel.SpecialSummon(tc,0,tp,tp,false,false,POS_FACEUP)==0 then return end
	--First optional Equip: exactly two Adaptagons, from hand/Deck/GY in any combination.
	local ef=aux.NecroValleyFilter(s.eqfilter)
	local eloc=LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE
	if s.trainfilter(tc) and Duel.GetLocationCount(tp,LOCATION_SZONE)>=2
		and Duel.IsExistingMatchingCard(ef,tp,eloc,0,2,nil,tp)
		and Duel.SelectYesNo(tp,aux.Stringid(id,1)) then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		local eqg=Duel.SelectMatchingCard(tp,ef,tp,eloc,0,2,2,nil,tp)
		if #eqg==2 then s.equipgroup(tp,tc,eqg) end
	end
	--Second optional Equip: send an Adaptrain Spell/Trap from hand to the GY,
	--then equip one Adaptagon from the Deck/GY to any face-up Adaptrain on the field.
	--This extra step is offered after a successful Summon even if the previous optional
	--two-card Equip was declined.
	local eloc2=LOCATION_DECK|LOCATION_GRAVE
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0
		or not Duel.IsExistingMatchingCard(s.handst,tp,LOCATION_HAND,0,1,nil)
		or not Duel.IsExistingMatchingCard(s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
		or not Duel.IsExistingMatchingCard(ef,tp,eloc2,0,1,nil,tp)
		or not Duel.SelectYesNo(tp,aux.Stringid(id,2)) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local hc=Duel.SelectMatchingCard(tp,s.handst,tp,LOCATION_HAND,0,1,1,nil):GetFirst()
	if not hc or Duel.SendtoGrave(hc,REASON_EFFECT)==0 or not hc:IsLocation(LOCATION_GRAVE) then return end
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0
		or not Duel.IsExistingMatchingCard(s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
		or not Duel.IsExistingMatchingCard(ef,tp,eloc2,0,1,nil,tp) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local mc=Duel.SelectMatchingCard(tp,s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil):GetFirst()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local ec=Duel.SelectMatchingCard(tp,ef,tp,eloc2,0,1,1,nil,tp):GetFirst()
	if s.equip(tp,ec,mc) then Duel.EquipComplete() end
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
