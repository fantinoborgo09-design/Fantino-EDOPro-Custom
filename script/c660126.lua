--Preparacion Adaptrain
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
			if code==EFFECT_CANNOT_BE_MATERIAL then e:SetValue(function() return true end)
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

local SET_ADAPTRAIN=0x660
local SET_ADAPTAGON=0x661
local LEAVE_EVENT=EVENT_CUSTOM+id
s.pending=setmetatable({},{__mode="k"})
function s.initial_effect(c)
	--When the opponent activates a card/effect, equip an Adaptagon and negate that activation.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_EQUIP|CATEGORY_NEGATE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_CHAINING)
	e1:SetProperty(EFFECT_FLAG_DAMAGE_STEP|EFFECT_FLAG_DAMAGE_CAL)
	e1:SetCondition(s.negcon)
	e1:SetTarget(s.negtg)
	e1:SetOperation(s.negop)
	A.register(c,e1)
	--When your equipped Adaptrain leaves the field, banish this Trap from the GY.
	--Special Summon an Adaptrain, then optionally equip up to 2 different-named Union monsters.
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetCategory(CATEGORY_SPECIAL_SUMMON|CATEGORY_EQUIP)
	e2:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_O)
	e2:SetCode(LEAVE_EVENT)
	e2:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetCondition(s.spcon)
	e2:SetCost(aux.bfgcost)
	e2:SetTarget(s.sptg)
	e2:SetOperation(s.spop)
	A.register(c,e2)
	--During your turn, you can activate this Trap from the hand if you control an Adaptrain.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_TRAP_ACT_IN_HAND)
	e3:SetCondition(s.handcon)
	A.register(c,e3)
	--Record the Union equipment BEFORE a monster leaves its Monster Zone.
	--The post-leave event no longer exposes the monster's original Equip Group.
	aux.GlobalCheck(s,function()
		local ge=Effect.CreateEffect(c)
		ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		ge:SetCode(EVENT_LEAVE_FIELD_P)
		ge:SetOperation(s.markleave)
		A.regduel(ge,0)
		local ge2=ge:Clone()
		ge2:SetCode(EVENT_LEAVE_FIELD)
		ge2:SetOperation(s.raiseleave)
		A.regduel(ge2,0)
	end)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.trainfilter(c)
	return c:IsFaceup() and c:IsMonster() and c:IsLocation(LOCATION_MZONE) and s.istrain(c)
end
function s.faceuptrain(c)
	return c:IsFaceup() and s.istrain(c)
end
function s.handcon(e)
	local tp=e:GetHandlerPlayer()
	return Duel.GetTurnPlayer()==tp
		and Duel.IsExistingMatchingCard(s.faceuptrain,tp,LOCATION_ONFIELD,0,1,nil)
end
function s.chainlimit(e,rp,tp)
	return rp==tp
end
function s.dragonfilter(c,tp)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden()
		and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.negcon(e,tp,eg,ep,ev,re,r,rp)
	return ep==1-tp and Duel.IsChainNegatable(ev)
end
function s.freezones(e,tp)
	local ft=Duel.GetLocationCount(tp,LOCATION_SZONE)
	--If this Counter Trap is activated from the hand, reserve its own S/T Zone.
	if e:GetHandler():IsLocation(LOCATION_HAND) then ft=ft-1 end
	return ft
end
function s.negtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		return s.freezones(e,tp)>0
			and Duel.IsExistingMatchingCard(s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
			and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.dragonfilter),
				tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,tp)
	end
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
	Duel.SetOperationInfo(0,CATEGORY_NEGATE,eg,1,0,0)
	Duel.SetChainLimit(s.chainlimit)
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.setdragonlimit(ec,tc)
	local el=Effect.CreateEffect(ec)
	el:SetType(EFFECT_TYPE_SINGLE)
	el:SetCode(EFFECT_EQUIP_LIMIT)
	el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	el:SetLabelObject(tc)
	el:SetValue(s.eqlimit)
	el:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,el)
end
function s.negop(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
	local tg=Duel.GetMatchingGroup(s.trainfilter,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
	local dg=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.dragonfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,nil,tp)
	if #tg==0 or #dg==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local tc=tg:Select(tp,1,1,nil):GetFirst()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local ec=dg:Select(tp,1,1,nil):GetFirst()
	if ec and tc and Duel.Equip(tp,ec,tc,true) then
		s.setdragonlimit(ec,tc)
		s.markunion(ec)
		--The activation is negated only after a successful Equip.
		Duel.NegateActivation(ev)
	end
end
function s.isunionequip(c)
	--A Union monster currently equipped is treated as a Spell, so use original type.
	return c:IsFaceup() and V.target(c)~=nil
		and (s.isdragon(c) or (c:GetOriginalType()&TYPE_UNION)~=0)
end
function s.markleave(e,tp,eg,ep,ev,re,r,rp)
	for tc in aux.Next(eg) do
		s.pending[tc]=nil
		if s.trainfilter(tc) and V.group(tc):IsExists(s.isunionequip,1,nil) then
			s.pending[tc]=tc:GetControler()
		end
	end
end
function s.marked(c,p)
	return s.pending[c]==p
end
function s.raiseleave(e,tp,eg,ep,ev,re,r,rp)
	--Raise only the events that really occurred; the event player is the former controller.
	local g0=eg:Filter(s.marked,nil,0)
	local g1=eg:Filter(s.marked,nil,1)
	for tc in aux.Next(eg) do s.pending[tc]=nil end
	if #g0>0 then Duel.RaiseEvent(g0,LEAVE_EVENT,re,r,rp,0,0) end
	if #g1>0 then Duel.RaiseEvent(g1,LEAVE_EVENT,re,r,rp,1,0) end
end
function s.spcon(e,tp,eg,ep,ev,re,r,rp)
	return ep==tp
end
function s.spfilter(c,e,tp)
	return s.istrain(c) and c:IsMonster()
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.sptg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),
			tp,LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE)
	Duel.SetPossibleOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_GRAVE)
	Duel.SetChainLimit(s.chainlimit)
end
function s.unionfilter(c,tp,tc,firstcode)
	if not c:IsMonster() or (not s.isdragon(c) and not c:IsType(TYPE_UNION))
		or c:IsForbidden() or not c:CheckUniqueOnField(tp,LOCATION_SZONE)
		or (firstcode~=nil and c:IsCode(firstcode)) then return false end
	--Custom Adaptagon scripts use their own Equip Limit rather than the official Union procedure.
	if s.isdragon(c) then return true end
	if not c:CheckUnionTarget(tc) then return false end
	local check=aux.CheckUnionEquip or (Union and Union.CheckUnionEquip)
	return not check or check(c,tc)
end
function s.equipunion(tp,ec,tc)
	if not Duel.Equip(tp,ec,tc,true,true) then
		s.equipdebug("Duel.Equip returned false")
		return false
	end
	if s.isdragon(ec) then
		s.setdragonlimit(ec,tc)
		s.markunion(ec)
	elseif aux.SetUnionState then
		aux.SetUnionState(ec)
	elseif Union and Union.SetUnionState then
		Union.SetUnionState(ec)
	end
	return true
end
function s.spop(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.spfilter),
		tp,LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil,e,tp)
	local tc=g:GetFirst()
	if not tc or Duel.SpecialSummon(tc,0,tp,tp,false,false,POS_FACEUP)==0 then return end
	local ft=Duel.GetLocationCount(tp,LOCATION_SZONE)
	local f=aux.NecroValleyFilter(s.unionfilter)
	if ft<=0 or not s.trainfilter(tc)
		or not Duel.IsExistingMatchingCard(f,tp,LOCATION_GRAVE,0,1,nil,tp,tc,nil)
		or not Duel.SelectYesNo(tp,aux.Stringid(id,2)) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local ec=Duel.SelectMatchingCard(tp,f,tp,LOCATION_GRAVE,0,1,1,nil,tp,tc,nil):GetFirst()
	if not ec then return end
	local code=ec:GetCode()
	if not s.equipunion(tp,ec,tc) then return end
	--A second Equip has to be a different name.
	if Duel.GetLocationCount(tp,LOCATION_SZONE)>0
		and Duel.IsExistingMatchingCard(f,tp,LOCATION_GRAVE,0,1,nil,tp,tc,code)
		and Duel.SelectYesNo(tp,aux.Stringid(id,3)) then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		local ec2=Duel.SelectMatchingCard(tp,f,tp,LOCATION_GRAVE,0,1,1,nil,tp,tc,code):GetFirst()
		if ec2 then s.equipunion(tp,ec2,tc) end
	end
	Duel.EquipComplete()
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
