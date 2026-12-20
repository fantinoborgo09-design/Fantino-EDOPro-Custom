--Cambio de Vias Adaptrain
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
local EXTRA_TYPES=TYPE_FUSION|TYPE_SYNCHRO|TYPE_XYZ|TYPE_LINK
function s.initial_effect(c)
	--Return an Adaptrain and its equipped cards, then Summon a different-Attribute Adaptrain.
	--Afterwards, optionally equip any number of Adaptagon monsters from your hand or GY.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_TOHAND|CATEGORY_SPECIAL_SUMMON|CATEGORY_EQUIP)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	A.register(c,e1)
	--While this card is in the GY, neither player can return a card from the GY to the Main Deck.
	--This does not prevent Extra Deck monsters from returning to the Extra Deck.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_CANNOT_TO_DECK)
	e2:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetTargetRange(1,1)
	e2:SetTarget(s.decklimit)
	A.register(c,e2)
	--Negate the effects of cards you control, except Adaptrain and Adaptagon cards.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_DISABLE)
	e3:SetRange(LOCATION_GRAVE)
	e3:SetTargetRange(LOCATION_ONFIELD,0)
	e3:SetTarget(s.distg)
	A.register(c,e3)
	local e4=e3:Clone()
	e4:SetCode(EFFECT_DISABLE_EFFECT)
	A.register(c,e4)
	local e5=e3:Clone()
	e5:SetCode(EFFECT_DISABLE_TRAPMONSTER)
	e5:SetTarget(s.trapdistg)
	A.register(c,e5)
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
function s.spfilter(c,e,tp,attr)
	return s.istrain(c) and c:IsMonster() and (attr==0 or not c:IsAttribute(attr))
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.badequips(c,e)
	return not c:IsAbleToHand() or not c:IsCanBeEffectTarget(e)
end
function s.thfilter(c,e,tp)
	if not s.trainfilter(c) or not c:IsAbleToHand() then return false end
	local eqg=V.group(c)
	if eqg:IsExists(s.badequips,1,nil,e) then return false end
	--The monster being returned can free a zone for the new Summon.
	if Duel.GetMZoneCount(tp,c)<=0 then return false end
	return Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp,c:GetAttribute())
end
function s.chainlimit(e,rp,tp)
	return rp==tp
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return false end
	if chk==0 then return Duel.IsExistingTarget(s.thfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil,e,tp) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RTOHAND)
	local g=Duel.SelectTarget(tp,s.thfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil,e,tp)
	local tc=g:GetFirst()
	local eqg=V.group(tc)
	--All current Equip Cards are targets as well; no Equip is required on the monster.
	if #eqg>0 then Duel.SetTargetCard(eqg) end
	e:SetLabelObject(tc)
	e:SetLabel(1+#eqg)
	g:Merge(eqg)
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,g,#g,0,0)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
	Duel.SetPossibleOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_HAND|LOCATION_GRAVE)
	Duel.SetChainLimit(s.chainlimit)
end
function s.related(c,e)
	return c:IsRelateToEffect(e) and c:IsLocation(LOCATION_ONFIELD)
end
function s.backtohand(c)
	--Cards that legally return to the Extra Deck instead of the hand count as returned.
	return c:IsLocation(LOCATION_HAND)
		or (c:IsLocation(LOCATION_EXTRA) and (c:GetOriginalType()&EXTRA_TYPES)~=0)
end
function s.eqfilter(c,tp)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden()
		and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if not tc or not tc:IsRelateToEffect(e) or not s.trainfilter(tc) then return end
	local attr=tc:GetAttribute()
	local targets=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	if not targets then return end
	local rg=targets:Filter(s.related,nil,e)
	if #rg==0 then return end
	--Return all surviving targets simultaneously, so the Equip Cards do not fall to the GY.
	local count=Duel.SendtoHand(rg,nil,REASON_EFFECT)
	if #rg~=e:GetLabel() or count~=e:GetLabel()
		or rg:IsExists(function(c) return not s.backtohand(c) end,1,nil) then return end
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	local sf=aux.NecroValleyFilter(s.spfilter)
	if not Duel.IsExistingMatchingCard(sf,tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp,attr) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local mc=Duel.SelectMatchingCard(tp,sf,tp,LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil,e,tp,attr):GetFirst()
	if not mc or Duel.SpecialSummon(mc,0,tp,tp,false,false,POS_FACEUP)==0 then return end
	--The optional equip operation follows the successful Summon.
	local ft=Duel.GetLocationCount(tp,LOCATION_SZONE)
	local ef=aux.NecroValleyFilter(s.eqfilter)
	if ft<=0 or not s.trainfilter(mc)
		or not Duel.IsExistingMatchingCard(ef,tp,LOCATION_HAND|LOCATION_GRAVE,0,1,nil,tp)
		or not Duel.SelectYesNo(tp,aux.Stringid(id,1)) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local g=Duel.SelectMatchingCard(tp,ef,tp,LOCATION_HAND|LOCATION_GRAVE,0,1,ft,nil,tp)
	local count=0
	for ec in aux.Next(g) do
		if Duel.Equip(tp,ec,mc,true,true) then
			s.markunion(ec)
			count=count+1
			local el=Effect.CreateEffect(ec)
			el:SetType(EFFECT_TYPE_SINGLE)
			el:SetCode(EFFECT_EQUIP_LIMIT)
			el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
			el:SetLabelObject(mc)
			el:SetValue(s.eqlimit)
			el:SetReset(RESET_EVENT|RESETS_STANDARD)
			A.register(ec,el)
		else
			s.equipdebug("Duel.Equip returned false")
		end
	end
	if count>0 then Duel.EquipComplete() end
end
function s.decklimit(e,c)
	return c~=nil and c:IsLocation(LOCATION_GRAVE)
		and (c:GetOriginalType()&EXTRA_TYPES)==0
		and not (c:IsControler(e:GetHandlerPlayer()) and A.arc(c))
end
function s.distg(e,c)
	return not s.istrain(c) and not s.isdragon(c)
end
function s.trapdistg(e,c)
	return c:IsType(TYPE_TRAPMONSTER) and s.distg(e,c)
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
