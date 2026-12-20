--Adaptagon Armadura de Sellos (rebuilt, native inherited effects)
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
-- An older Adaptrain script can create the shared registry first.
-- Install this rule once, before any of the 13 Adaptagons registers its effects.
if not V.unionFusionInstalled then
	-- Clonvoy still requires its own active Link permission.
	function V.linkmaterialallowed(c,tp)
		if (tp~=0 and tp~=1) or not c:IsControler(tp) then return false end
		for _,ef in ipairs({Duel.GetPlayerEffect(tp,EFFECT_EXTRA_MATERIAL)}) do
			if ef:GetLabel()==660131 then return true end
		end
		return false
	end
	function V.materiallimit(e,sc,sumtype,tp)
		-- Some cores omit the card to be Summoned and pass (e,sumtype,tp).
		if type(sc)=="number" then sumtype,tp=sc,sumtype end
		if type(sumtype)~="number" then return true end
		local c=e:GetHandler()
		if (sumtype&SUMMON_TYPE_LINK)==SUMMON_TYPE_LINK then
			return not V.linkmaterialallowed(c,tp)
		end
		if (sumtype&SUMMON_TYPE_FUSION)~=SUMMON_TYPE_FUSION
			and not (MATERIAL_FUSION and sumtype==MATERIAL_FUSION) then return true end
		local ctx=aux.AdaptrainUnionContext
		if not ctx or ctx.source~=660134 or not ctx.effect or not ctx.moved then return true end
		-- The generic pre-check may have no summoning player yet.
		if tp~=nil and tp~=PLAYER_NONE and tp~=ctx.player then return true end
		return not ctx.moved(c,ctx.player)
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
	V.unionFusionInstalled=true
end

local SET_ADAPTRAIN=0x660
local SET_ADAPTAGON=0x661
--Shared player flags for the Adaptagon Spell/Trap search restriction.
local SEARCH_USED=66019901
local FORCED_ATTACK_USED=66011801
--The card inherits unique effects from the two requested archetypes.
--Set either option to false if the card text is intended to include only one.
local INHERIT_ADAPTRAIN=true
local INHERIT_ADAPTAGON=true
local ST_LOCK=66010901
local CHAIN_LOCK=66011701
local virtual={}
function s.initial_effect(c)
	--Ritual monster; the explicit self-Summon effect below can ignore revive-limit status.
	c:EnableReviveLimit()
	--This card is not treated as DARK in any ordinary card location.
	local ea=Effect.CreateEffect(c)
	ea:SetType(EFFECT_TYPE_SINGLE)
	ea:SetCode(EFFECT_REMOVE_ATTRIBUTE)
	ea:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE|EFFECT_FLAG_SET_AVAILABLE)
	ea:SetRange(LOCATION_HAND|LOCATION_DECK|LOCATION_MZONE|LOCATION_GRAVE|LOCATION_REMOVED|LOCATION_EXTRA|LOCATION_SZONE)
	ea:SetValue(ATTRIBUTE_DARK)
	A.register(c,ea)
	--Can only be equipped to an Adaptrain monster
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetCode(EFFECT_EQUIP_LIMIT)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e0:SetValue(s.eqlimit)
	A.register(c,e0)
	-- The engine must also recognize the card's legal Union targets.
	local eu=e0:Clone()
	eu:SetCode(EFFECT_UNION_LIMIT)
	eu:SetValue(s.unionlimit)
	A.register(c,eu)
	--Return itself to the Deck and search an Adaptrain
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_TODECK|CATEGORY_TOHAND|CATEGORY_SEARCH)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetRange(LOCATION_HAND|LOCATION_MZONE)
	e1:SetCondition(s.thcon)
	e1:SetTarget(s.thtg)
	e1:SetOperation(s.thop)
	A.register(c,e1)
	--Equip itself from the hand or field
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetCategory(CATEGORY_EQUIP)
	e2:SetType(EFFECT_TYPE_IGNITION)
	e2:SetRange(LOCATION_HAND)
	e2:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e2:SetTarget(s.eqtg)
	e2:SetOperation(s.eqop)
	A.register(c,e2)
	local e2b=e2:Clone()
	e2b:SetRange(LOCATION_MZONE)
	A.register(c,e2b)
	--Move itself to a Monster Zone while maintaining its equipment link
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(aux.Stringid(id,2))
	e3:SetType(EFFECT_TYPE_IGNITION)
	e3:SetRange(LOCATION_SZONE)
	e3:SetCondition(s.spcon)
	e3:SetTarget(s.sptg)
	e3:SetOperation(s.spop)
	A.register(c,e3)
	V.restrictions(c)
	V.install(c)
	--The equipped monster gains 1000 ATK.
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(1000)
	V.register(c,e4)
	--Perform damage calculation with the equipped monster instead of declaring an attack.
	local e5=Effect.CreateEffect(c)
	e5:SetDescription(aux.Stringid(id,3))
	e5:SetType(EFFECT_TYPE_IGNITION)
	e5:SetRange(LOCATION_SZONE)
	e5:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e5:SetCountLimit(1)
	e5:SetCondition(s.atkcon)
	e5:SetTarget(s.atktg)
	e5:SetOperation(s.atkop)
	V.register(c,e5)
	--Send one Adaptrain and/or one Adaptagon from Deck to GY, then search an Adaptrain S/T.
	local e6=Effect.CreateEffect(c)
	e6:SetDescription(aux.Stringid(id,4))
	e6:SetCategory(CATEGORY_TOGRAVE|CATEGORY_TOHAND|CATEGORY_SEARCH)
	e6:SetType(EFFECT_TYPE_IGNITION)
	e6:SetRange(LOCATION_SZONE)
	e6:SetCountLimit(1)
	e6:SetCondition(s.dumpcon)
	e6:SetTarget(s.dumptg)
	e6:SetOperation(s.dumpop)
	V.register(c,e6)
	--Install the card-specific global protection and inherited-effect handlers.
	s.armors=s.armors or {}
	s.armors[c]={train={},dragon={}}
	aux.GlobalCheck(s,function()
		--Refresh inherited effects when cards enter/leave the GY or an equip is lost.
		s.install_virtual_guards()
		local ge5=Effect.CreateEffect(c)
		ge5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		ge5:SetCode(EVENT_ADJUST)
		ge5:SetOperation(s.copyadjust)
		A.regduel(ge5,0)
	end)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
--Recognize the custom cards even if their CDB setcodes are missing.
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
--Adaptagon effects must not disable or block another Adaptagon, even when
--it is treated as a Spell/Trap in the opponent's Spell & Trap Zone.
function s.protecteddragon(c)
	if not c then return false end
	local code=c:GetOriginalCode()
	return s.isdragon(c) or c:IsOriginalSetCard(SET_ADAPTAGON)
		or (code>=660106 and code<=660118)
end
function s.eqlimit(e,c)
	return c~=nil and c:IsFaceup() and c:IsLocation(LOCATION_MZONE) and s.istrain(c) and c:IsMonster()
end
function s.unionlimit(e,c)
	-- Compatible with engines that pass the effect and target, or the target alone.
	return s.eqlimit(nil,c or e)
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

function s.chainlimit(e,rp,tp)
	return rp==tp
end
function s.trainmon(c)
	return s.istrain(c) and c:IsMonster()
end
function s.thcon(e,tp,eg,ep,ev,re,r,rp)
	--Only the hand is checked: an Adaptrain on the field does not prevent this search.
	return not V.linktarget(e:GetHandler()) and not Duel.IsExistingMatchingCard(s.trainmon,tp,LOCATION_HAND,0,1,nil)
end
function s.originalst(c)
	return (c:GetOriginalType()&(TYPE_SPELL|TYPE_TRAP))~=0
end
function s.searchused(tp)
	return Duel.GetFlagEffect(tp,SEARCH_USED)>0
end
function s.thfilter(c,tp)
	if not s.istrain(c) or not c:IsAbleToHand() then return false end
	if c:IsMonster() then return true end
	--All Adaptagons share the same player flag, resetting at the end of each turn.
	return s.originalst(c) and not s.searchused(tp)
end
function s.recordsearch(tp,hg)
	--Consume the shared allowance only when an Adaptrain Spell/Trap actually reaches the hand.
	if hg:IsExists(s.originalst,1,nil) and not s.searchused(tp) then
		Duel.RegisterFlagEffect(tp,SEARCH_USED,RESET_PHASE|PHASE_END,0,1)
	end
end
function s.thcheck(g,e,tp)
	--Armadura de Sellos retains its two-card search but can add at most one Spell/Trap.
	return g:FilterCount(s.originalst,nil)<=(s.searchused(tp) and 0 or 1)
end
function s.thtg(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	local g=Duel.GetMatchingGroup(s.thfilter,tp,LOCATION_DECK,0,nil,tp)
	if chk==0 then return c:IsAbleToDeck() and aux.SelectUnselectGroup(g,e,tp,2,2,s.thcheck,0) end
	Duel.SetOperationInfo(0,CATEGORY_TODECK,c,1,tp,0)
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,2,tp,LOCATION_DECK)
	Duel.SetChainLimit(s.chainlimit)
end
function s.thop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)==0
		or not c:IsLocation(LOCATION_DECK) then return end
	local g=Duel.GetMatchingGroup(s.thfilter,tp,LOCATION_DECK,0,nil,tp)
	if not aux.SelectUnselectGroup(g,e,tp,2,2,s.thcheck,0) then return end
	Duel.BreakEffect()
	local sg=aux.SelectUnselectGroup(g,e,tp,2,2,s.thcheck,1,tp,HINTMSG_ATOHAND)
	if #sg==2 and Duel.SendtoHand(sg,nil,REASON_EFFECT)>0 then
		local hg=sg:Filter(Card.IsLocation,nil,LOCATION_HAND)
		if #hg>0 then
			s.recordsearch(tp,hg)
			Duel.ConfirmCards(1-tp,hg)
		end
	end
end
function s.eqfilter(c)
	return c:IsFaceup() and s.trainmon(c)
end
function s.eqtg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	local c=e:GetHandler()
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and s.eqfilter(chkc) and chkc~=c end
	if chk==0 then return not V.linktarget(c) and not c:IsForbidden() and c:CheckUniqueOnField(tp,LOCATION_SZONE)
		and Duel.GetLocationCount(tp,LOCATION_SZONE)>0
		and Duel.IsExistingTarget(s.eqfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,c) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	Duel.SelectTarget(tp,s.eqfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,c)
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,c,1,tp,0)
	Duel.SetChainLimit(s.chainlimit)
end
function s.eqop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local tc=Duel.GetFirstTarget()
	if V.linktarget(c) or not c:IsRelateToEffect(e) or not c:IsLocation(LOCATION_HAND|LOCATION_MZONE) then
		s.equipdebug("source moved before resolution")
		return
	end
	if c:IsLocation(LOCATION_MZONE) and c:IsFacedown() then
		s.equipdebug("source is face-down")
		return
	end
	if not tc or not tc:IsRelateToEffect(e) or not s.eqfilter(tc)
		or not tc:IsLocation(LOCATION_MZONE) then
		s.equipdebug("target left the field or is no longer legal")
		return
	end
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then
		s.equipdebug("no free Spell/Trap Zone")
		return
	end
	-- A single equip must use the normal, non-deferred operation.
	-- The permanent EQUIP_LIMIT is already registered on this card.
	if Duel.Equip(tp,c,tc,true) then
		s.markunion(c)
		s.refresh()
	else
		s.equipdebug("Duel.Equip returned false")
	end
end
function s.adaptagonfilter(c)
	return c:IsFaceup() and s.isdragon(c)
end
function s.spcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return c:IsFaceup() and c:IsLocation(LOCATION_SZONE) and V.target(c)~=nil
		and Duel.IsExistingMatchingCard(s.adaptagonfilter,tp,LOCATION_SZONE,0,3,nil)
end
function s.sptg(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return not c:IsForbidden() and Duel.GetLocationCount(tp,LOCATION_MZONE)>0 end
end
function s.spop(e,tp,eg,ep,ev,re,r,rp)
	if V.move(e,tp) then
		s.refresh()
	end
end
--Track native inherited effects by original card code. Each group is registered
--on the correct recipient (the Adaptrain for monster effects, this Armor
--for Equip effects) and removed individually when its source disappears.
function s.resetlist(list)
	for _,ef in ipairs(list) do ef:Reset() end
end
function s.clearstate(data)
	for _,list in pairs(data.train) do s.resetlist(list) end
	for _,list in pairs(data.dragon) do s.resetlist(list) end
	data.train={}
	data.dragon={}
	data.target=nil
	data.fieldid=nil
	data.player=nil
end
function s.active(armor)
	if not armor:IsLocation(LOCATION_SZONE|LOCATION_MZONE) or not armor:IsFaceup() or armor:IsDisabled() then return nil end
	local tc=V.target(armor)
	if not tc or not tc:IsLocation(LOCATION_MZONE) or not s.eqfilter(tc) then return nil end
	return tc
end
function s.gravecode(c,code)
	return c:IsMonster() and c:GetOriginalCode()==code
end
function s.hasgrave(armor,code)
	return Duel.IsExistingMatchingCard(s.gravecode,armor:GetControler(),LOCATION_GRAVE,0,1,nil,code)
end
function s.makeeffects(code,recipient)
	local list={}
	local function reg(ef)
		if code>=660106 and code<=660117 then
			V.register(recipient,ef,list)
		else
			A.register(recipient,ef)
			list[#list+1]=ef
		end
	end
	virtual[code].register(recipient,reg)
	return list
end
function s.syncgroup(data,want,recipient)
	for code,list in pairs(data) do
		if not want[code] then
			s.resetlist(list)
			data[code]=nil
		end
	end
	for code,_ in pairs(want) do
		if not data[code] then
			if A.extraCode(code) then data[code]=A.copyExtra(want[code],recipient)
			else data[code]=s.makeeffects(code,recipient) end
		end
	end
end
function s.refresh()
	if s.adjusting or not s.armors then return end
	s.adjusting=true
	for armor,data in pairs(s.armors) do
		local tc=s.active(armor)
		if tc~=data.target or (tc and (tc:GetFieldID()~=data.fieldid or armor:GetControler()~=data.player)) then
			s.clearstate(data)
			data.target=tc
			if tc then data.fieldid=tc:GetFieldID();data.player=armor:GetControler() end
		end
		if tc then
			local wanttrain,wantdragon={},{}
			local gy=Duel.GetMatchingGroup(Card.IsMonster,armor:GetControler(),LOCATION_GRAVE,0,nil)
			for gc in aux.Next(gy) do
				local code=gc:GetOriginalCode()
				if INHERIT_ADAPTRAIN and code>=660100 and code<=660105 and code~=tc:GetOriginalCode() then
					wanttrain[code]=true
				elseif INHERIT_ADAPTRAIN and A.extraCode(code) and code~=tc:GetOriginalCode() then
					wanttrain[code]=gc
				elseif INHERIT_ADAPTAGON and code>=660106 and code<=660117 then
					wantdragon[code]=true
				end
			end
			--All six Adaptrain already have the shared ignition and Summon effects.
			--Only their distinct abilities need to be inherited; don't duplicate
			--the monster's own identical common effects or its own name's ability.
			s.syncgroup(data.train,wanttrain,tc)
			s.syncgroup(data.dragon,wantdragon,armor)
		end
	end
	s.adjusting=false
end
function s.copyadjust(e,tp,eg,ep,ev,re,r,rp)
	s.refresh()
end
--For mechanics not covered entirely by a native restriction, the virtual
--Adaptagon protections must recognize the actual Armor rather than its code.
function s.virtual_has(tc,code)
	if not tc or not tc:IsLocation(LOCATION_MZONE) or not tc:IsFaceup() then return false end
	for armor,data in pairs(s.armors or {}) do
		if s.active(armor)==tc and data.dragon[code] and s.hasgrave(armor,code) then return true end
	end
	return false
end
function s.virtual_pos(c)
	return not A.ownAction(c) and s.virtual_has(c,660108) and c:IsAttribute(ATTRIBUTE_FIRE)
end
function s.virtual_st(c)
	return not A.ownAction(c) and s.virtual_has(c,660109)
end
function s.virtual_release(c)
	return not A.ownAction(c) and s.virtual_has(c,660117)
end
function s.filter_protected(cards,blocked)
	if not cards then return cards end
	if cards.GetFirst then
		if cards:IsExists(blocked,1,nil) then
			return cards:Filter(function(c) return not blocked(c) end,nil)
		end
	elseif blocked(cards) then return Group.CreateGroup() end
	return cards
end
function s.install_virtual_guards()
	if not INHERIT_ADAPTAGON then return end
	local change=Duel.ChangePosition
	if type(change)=="function" then
		Duel.ChangePosition=function(cards,...)
			return change(s.filter_protected(cards,s.virtual_pos),...)
		end
	end
	local move=Duel.MoveToField
	if type(move)=="function" then
		Duel.MoveToField=function(c,mp,tp,loc,...)
			if (loc&(LOCATION_SZONE|LOCATION_PZONE))~=0 and s.virtual_st(c) then return false end
			return move(c,mp,tp,loc,...)
		end
	end
	local equip=Duel.Equip
	if type(equip)=="function" then
		Duel.Equip=function(tp,c,tc,...)
			if s.virtual_st(c) then return false end
			return equip(tp,c,tc,...)
		end
	end
	local set=Duel.SSet
	if type(set)=="function" then
		Duel.SSet=function(tp,cards,...)
			return set(tp,s.filter_protected(cards,s.virtual_st),...)
		end
	end
	local function protectoverlay(old)
		return function(xyz,cards,...)
			if cards and cards.GetFirst then
				cards=s.filter_protected(cards,s.virtual_st)
				if #cards==0 then return end
			elseif s.virtual_st(cards) then return end
			return old(xyz,cards,...)
		end
	end
	if type(Duel.Overlay)=="function" then Duel.Overlay=protectoverlay(Duel.Overlay) end
	if type(Card.Overlay)=="function" then Card.Overlay=protectoverlay(Card.Overlay) end
	local release=Duel.Release
	if type(release)=="function" then
		Duel.Release=function(cards,reason,...)
			if cards and cards.GetFirst and (reason&REASON_COST)~=0
				and cards:IsExists(s.virtual_release,1,nil) then
				return release(Group.CreateGroup(),reason,...)
			end
			return release(s.filter_protected(cards,s.virtual_release),reason,...)
		end
	end
	local chain=Duel.ChangeChainOperation
	if type(chain)=="function" then
		Duel.ChangeChainOperation=function(ct,op,...)
			local p=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_PLAYER)
			if (p==0 or p==1) and Duel.IsPlayerAffectedByEffect(p,CHAIN_LOCK) then return false end
			return chain(ct,op,...)
		end
	end
end

--Check whether the equipped monster can attack, as for effects that perform
--damage calculation directly. This does not itself declare a normal attack.
function s.canforcebattle(a,tp)
	if not a or not a:IsLocation(LOCATION_MZONE) or not a:IsFaceup()
		or not a:IsAttackPos() or not a:IsControler(tp)
		or a:GetAttackAnnouncedCount()~=0 or a:GetFlagEffect(FORCED_ATTACK_USED)~=0 then return false end
	if type(a.CanAttack)=="function" then return a:CanAttack() end
	--Compatibility with clients exposing the older API name.
	return a:IsAttackable()
end
function s.atkcon(e,tp,eg,ep,ev,re,r,rp)
	return s.canforcebattle(V.target(e:GetHandler()),tp)
end
function s.atktg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(1-tp) end
	if chk==0 then return s.atkcon(e,tp,eg,ep,ev,re,r,rp)
		and Duel.IsExistingTarget(Card.IsMonster,tp,0,LOCATION_MZONE,1,nil) end
	e:SetLabelObject(V.target(e:GetHandler()))
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
	Duel.SelectTarget(tp,Card.IsMonster,tp,0,LOCATION_MZONE,1,1,nil)
end
function s.atkop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local a=e:GetLabelObject()
	local tc=Duel.GetFirstTarget()
	if not c:IsRelateToEffect(e) or not a or V.target(c)~=a
		or not s.atkcon(e,tp,eg,ep,ev,re,r,rp)
		or not tc or not tc:IsRelateToEffect(e) or not tc:IsLocation(LOCATION_MZONE)
		or not tc:IsControler(1-tp)
		or a:IsImmuneToEffect(e) or tc:IsImmuneToEffect(e) then return end
	a:RegisterFlagEffect(FORCED_ATTACK_USED,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1)
	Duel.CalculateDamage(a,tc)
	--The special calculation replaces this monster's normal attacks for the turn.
	if a:IsLocation(LOCATION_MZONE) then
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_CANNOT_ATTACK)
		e1:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END)
		A.register(a,e1)
	end
end
function s.dragonmon(c)
	return s.isdragon(c) and c:IsMonster()
end
function s.dumpfilter(c)
	return (s.trainmon(c) or s.dragonmon(c)) and c:IsAbleToGrave()
end
function s.dumpother(c,first)
	return c~=first and c:IsAbleToGrave()
		and ((s.trainmon(first) and s.dragonmon(c)) or (s.dragonmon(first) and s.trainmon(c)))
end
function s.stfilter(c,tp)
	return s.istrain(c) and s.originalst(c) and c:IsAbleToHand()
		and not s.searchused(tp)
end
function s.dumpcon(e,tp,eg,ep,ev,re,r,rp)
	return V.target(e:GetHandler())~=nil
end
function s.dumptg(e,tp,eg,ep,ev,re,r,rp,chk)
	--The mandatory part is sending at least one eligible monster.
	--The subsequent S/T search is optional, and never gates this activation.
	if chk==0 then return Duel.IsExistingMatchingCard(s.dumpfilter,tp,LOCATION_DECK,0,1,nil) end
	Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,nil,1,tp,LOCATION_DECK)
	if Duel.IsExistingMatchingCard(s.stfilter,tp,LOCATION_DECK,0,1,nil,tp) then
		if Duel.SetPossibleOperationInfo then
			Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
		else
			Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
		end
	end
end
function s.dumpop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or not V.target(c) then return end
	if not Duel.IsExistingMatchingCard(s.dumpfilter,tp,LOCATION_DECK,0,1,nil) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local sg=Duel.SelectMatchingCard(tp,s.dumpfilter,tp,LOCATION_DECK,0,1,1,nil)
	local first=sg:GetFirst()
	if not first then return end
	--Choose a second monster only if it belongs to the other archetype.
	if Duel.IsExistingMatchingCard(s.dumpother,tp,LOCATION_DECK,0,1,first,first) then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
		local g2=Duel.SelectMatchingCard(tp,s.dumpother,tp,LOCATION_DECK,0,0,1,first,first)
		if g2 then sg:Merge(g2) end
	end
	if Duel.SendtoGrave(sg,REASON_EFFECT)==0
		or not sg:IsExists(Card.IsLocation,1,nil,LOCATION_GRAVE) then return end
	s.refresh()
	Duel.BreakEffect()
	--The extra Spell/Trap search uses the same shared player allowance as all other Adaptagons.
	if not Duel.IsExistingMatchingCard(s.stfilter,tp,LOCATION_DECK,0,1,nil,tp) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local tg=Duel.SelectMatchingCard(tp,s.stfilter,tp,LOCATION_DECK,0,0,1,nil,tp)
	if tg and #tg>0 and Duel.SendtoHand(tg,nil,REASON_EFFECT)>0 then
		local hg=tg:Filter(Card.IsLocation,nil,LOCATION_HAND)
		if #hg==0 then return end
		s.recordsearch(tp,hg)
		Duel.ConfirmCards(1-tp,hg)
	end
end


--Inherited ability of original card 660100.
local v660100={}
virtual[660100]=v660100
function v660100.register(c,reg)
	local e12=Effect.CreateEffect(c)
	e12:SetType(EFFECT_TYPE_SINGLE)
	e12:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCode(EFFECT_DIRECT_ATTACK)
	e12:SetValue(1)
	e12:SetCondition(v660100.dircon)
	reg(e12)
end
function v660100.dircon(e)
	return V.group(e:GetHandler()):IsExists(v660100.windfilter,1,nil)
end
function v660100.windfilter(c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_WIND)~=0
end


--Inherited ability of original card 660101.
local v660101={}
virtual[660101]=v660101
function v660101.register(c,reg)
	local e12=Effect.CreateEffect(c)
	e12:SetDescription(aux.Stringid(660101,2))
	e12:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCode(EVENT_ATTACK_ANNOUNCE)
	e12:SetCountLimit(1)
	e12:SetCondition(v660101.atkcon)
	e12:SetOperation(v660101.atkop)
	reg(e12)
end
function v660101.atkcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return (Duel.GetAttacker()==c or Duel.GetAttackTarget()==c)
		and V.group(c):IsExists(v660101.waterfilter,1,nil)
end
function v660101.atkop(e,tp,eg,ep,ev,re,r,rp)
	Duel.NegateAttack()
end
function v660101.waterfilter(c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_WATER)~=0
end


--Inherited ability of original card 660102.
local v660102={}
virtual[660102]=v660102
function v660102.register(c,reg)
	local e12=Effect.CreateEffect(c)
	e12:SetType(EFFECT_TYPE_FIELD)
	e12:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCode(EFFECT_NO_EFFECT_DAMAGE)
	e12:SetTargetRange(1,0)
	e12:SetValue(1)
	e12:SetCondition(v660102.damcon)
	reg(e12)
end
function v660102.damcon(e)
	return V.group(e:GetHandler()):IsExists(v660102.firefilter,1,nil)
end
function v660102.firefilter(c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_FIRE)~=0
end


--Inherited ability of original card 660103.
local v660103={}
virtual[660103]=v660103
function v660103.register(c,reg)
	local e12=Effect.CreateEffect(c)
	e12:SetType(EFFECT_TYPE_FIELD)
	e12:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCode(EFFECT_CHANGE_DAMAGE)
	e12:SetTargetRange(1,0)
	e12:SetValue(v660103.damval)
	e12:SetCondition(v660103.damcon)
	reg(e12)
end
function v660103.damcon(e)
	return V.group(e:GetHandler()):IsExists(v660103.earthfilter,1,nil)
end
function v660103.damval(e,re,dam,r,rp,rc)
	if (r&(REASON_BATTLE|REASON_EFFECT))~=0 then return dam/2 end
	return dam
end
function v660103.earthfilter(c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_EARTH)~=0
end


--Inherited ability of original card 660104.
local v660104={}
virtual[660104]=v660104
function v660104.register(c,reg)
	local e12=Effect.CreateEffect(c)
	e12:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e12:SetCode(EVENT_FLIP)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCondition(v660104.negcon)
	e12:SetOperation(v660104.flipop)
	reg(e12)
	--Negate the effects of those monsters while this protection is active
	local e13=Effect.CreateEffect(c)
	e13:SetType(EFFECT_TYPE_FIELD)
	e13:SetCode(EFFECT_DISABLE)
	e13:SetRange(LOCATION_MZONE)
	e13:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	e13:SetCondition(v660104.negcon)
	e13:SetTarget(v660104.negtg)
	reg(e13)
	local e14=e13:Clone()
	e14:SetCode(EFFECT_DISABLE_EFFECT)
	reg(e14)
end
function v660104.flipop(e,tp,eg,ep,ev,re,r,rp)
	for tc in aux.Next(eg) do
		if tc:IsMonster() and tc:IsFaceup() and tc:IsLocation(LOCATION_MZONE) then
			tc:RegisterFlagEffect(660104+0x10000000,RESET_EVENT|RESETS_STANDARD,0,1)
		end
	end
end
function v660104.lightfilter(c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_LIGHT)~=0
end
function v660104.negcon(e)
	return V.group(e:GetHandler()):IsExists(v660104.lightfilter,1,nil)
end
function v660104.negtg(e,c)
	return c:IsFaceup() and c:GetFlagEffect(660104+0x10000000)>0
end


--Inherited ability of original card 660105.
local v660105={}
virtual[660105]=v660105
function v660105.register(c,reg)
	local e12=Effect.CreateEffect(c)
	e12:SetType(EFFECT_TYPE_SINGLE)
	e12:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e12:SetRange(LOCATION_MZONE)
	e12:SetCode(EFFECT_UPDATE_ATTACK)
	e12:SetCondition(v660105.atkcon)
	e12:SetValue(v660105.atkval)
	reg(e12)
end
function v660105.atkcon(e)
	local c=e:GetHandler()
	local phase=Duel.GetCurrentPhase()
	local tc=Duel.GetAttackTarget()
	return (phase==PHASE_DAMAGE or phase==PHASE_DAMAGE_CAL) and Duel.GetAttacker()==c
		and tc~=nil and tc:IsFaceup() and V.group(c):IsExists(v660105.darkfilter,1,nil)
end
function v660105.atkval(e,c)
	local tc=Duel.GetAttackTarget()
	if not tc or not tc:IsFaceup() then return 0 end
	return math.floor(math.max(0,tc:GetAttack(),tc:GetDefense())/2)
end
function v660105.darkfilter(c)
	return not c:IsCode(660118) and (c:GetOriginalType()&TYPE_MONSTER)~=0 and (c:GetOriginalAttribute()&ATTRIBUTE_DARK)~=0
end


--Inherited ability of original card 660106.
local v660106={}
virtual[660106]=v660106
function v660106.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--It cannot be returned to the hand or Deck
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_CANNOT_TO_HAND)
	e5:SetCondition(function(e) return A.protect(e,V) end)
	e5:SetValue(1)
	reg(e5)
	local e6=e5:Clone()
	e6:SetCode(EFFECT_CANNOT_TO_DECK)
	reg(e6)
	--Prevent the actual return operation, including cards that do not check IsAbleToHand/Deck.
	local e10=Effect.CreateEffect(c)
	e10:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e10:SetRange(LOCATION_SZONE)
	e10:SetCode(EFFECT_SEND_REPLACE)
	e10:SetTarget(v660106.ret_reptg)
	e10:SetValue(v660106.ret_repval)
	reg(e10)
	local e11=e10:Clone()
	e11:SetCode(EFFECT_DESTROY_REPLACE)
	reg(e11)
	--An equipped WIND monster gains an additional 1000 ATK
	local e7=e4:Clone()
	e7:SetCondition(v660106.windcon)
	e7:SetValue(1000)
	reg(e7)
	--The equipped WIND monster cannot be targeted by opponent's effects
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_EQUIP)
	e8:SetCode(EFFECT_CANNOT_BE_EFFECT_TARGET)
	e8:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	e8:SetCondition(v660106.windcon)
	e8:SetValue(aux.tgoval)
	reg(e8)
	--Protect monsters treated as Spell/Trap cards in your S/T Zone
	local e9=Effect.CreateEffect(c)
	e9:SetType(EFFECT_TYPE_FIELD)
	e9:SetCode(EFFECT_CANNOT_BE_EFFECT_TARGET)
	e9:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE|EFFECT_FLAG_SET_AVAILABLE)
	e9:SetRange(LOCATION_SZONE)
	e9:SetTargetRange(LOCATION_SZONE,0)
	e9:SetCondition(v660106.windcon)
	e9:SetTarget(v660106.stmonfilter)
	e9:SetValue(aux.tgoval)
	reg(e9)
end
function v660106.ret_reptg(e,tp,eg,ep,ev,re,r,rp,chk)
	local ok=eg:IsExists(function(c) return v660106.ret_repval(e,c) end,1,nil)
	if chk==0 then return ok end
	if ok then Duel.Hint(HINT_CARD,0,660106) end
	return ok
end
function v660106.ret_repval(e,c)
	if A.friendlyReason(c) then return false end
	if c~=V.target(e:GetHandler()) or not c:IsLocation(LOCATION_MZONE)
		or not c:IsReason(REASON_EFFECT) or c:IsReason(REASON_COST|REASON_RULE) then return false end
	local dest=c:GetDestination()
	local redirect=c:GetLeaveFieldDest()
	if redirect~=0 then dest=redirect&0xff end
	return dest==LOCATION_HAND or dest==LOCATION_DECK or dest==LOCATION_EXTRA
end
function v660106.stmonfilter(e,c)
	return (c:GetOriginalType()&TYPE_MONSTER)~=0
end
function v660106.windcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_WIND)
end


--Inherited ability of original card 660107.
local v660107={}
virtual[660107]=v660107
function v660107.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--Negate the effects of the monster attacked by the equipped monster.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e5:SetCode(EVENT_ATTACK_ANNOUNCE)
	e5:SetRange(LOCATION_SZONE)
	e5:SetCondition(v660107.negcon)
	e5:SetOperation(v660107.negop)
	reg(e5)
	--An equipped WIND monster gains an additional 1000 ATK.
	local e7=e4:Clone()
	e7:SetCondition(v660107.windcon)
	e7:SetValue(1000)
	reg(e7)
	--If the equipped WIND monster declares an attack, the opponent
	--cannot activate cards or effects during that attack declaration window.
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetCode(EFFECT_CANNOT_ACTIVATE)
	e8:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e8:SetRange(LOCATION_SZONE)
	e8:SetTargetRange(0,1)
	e8:SetCondition(v660107.actcon)
	e8:SetValue(v660107.actlimit)
	reg(e8)
end
function v660107.actlimit(e,re)
	return re~=nil and not s.protecteddragon(re:GetHandler())
end
function v660107.actcon(e)
	local tc=V.target(e:GetHandler())
	return v660107.windcon(e) and Duel.GetAttacker()==tc
		and Duel.GetCurrentPhase()==PHASE_BATTLE_STEP
end
function v660107.negcon(e,tp,eg,ep,ev,re,r,rp)
	local tc=V.target(e:GetHandler())
	local bc=Duel.GetAttackTarget()
	return tc and Duel.GetAttacker()==tc and bc~=nil and not s.protecteddragon(bc)
end
function v660107.negop(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetAttackTarget()
	if not tc or s.protecteddragon(tc) or not v660107.negcon(e,tp,eg,ep,ev,re,r,rp) then return end
	Duel.Hint(HINT_CARD,0,660107)
	Duel.NegateRelatedChain(tc,RESET_TURN_SET)
	--No end-of-turn duration was specified; standard card resets apply.
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetProperty(EFFECT_FLAG_SET_AVAILABLE)
	e1:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(tc,e1)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_DISABLE_EFFECT)
	A.register(tc,e2)
end
function v660107.windcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_WIND)
end


--Inherited ability of original card 660108.
local v660108={}
virtual[660108]=v660108
function v660108.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--The equipped monster can make a second attack each Battle Phase.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_EXTRA_ATTACK)
	e5:SetValue(1)
	reg(e5)
	--An equipped FIRE monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660108.firecon)
	e6:SetValue(1000)
	reg(e6)
	--An equipped FIRE monster cannot have its battle position changed by effects.
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_EQUIP)
	e7:SetCode(EFFECT_CANNOT_CHANGE_POS_E)
	e7:SetCondition(function(e) return v660108.firecon(e) and A.protect(e,V) end)
	e7:SetValue(1)
	reg(e7)
	--Explicitly prohibit effects such as Book of Moon that flip it face-down.
	local e9=e7:Clone()
	e9:SetCode(EFFECT_CANNOT_TURN_SET)
	reg(e9)
	--Immunity to effects whose sole operation category is changing battle position.
	--Mixed-category effects are handled by the position-operation safeguard below.
	local e10=e7:Clone()
	e10:SetCode(EFFECT_IMMUNE_EFFECT)
	e10:SetValue(v660108.positionimmune)
	reg(e10)
end
function v660108.firecon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_FIRE)
end
function v660108.positionimmune(e,re)
	local tc=V.target(e:GetHandler())
	return re~=nil and tc~=nil and not A.sameEffect(re,tc:GetControler()) and re:GetCategory()==CATEGORY_POSITION
end


--Inherited ability of original card 660109.
local v660109={}
virtual[660109]=v660109
function v660109.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--The equipped monster cannot be used as Xyz Material.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_CANNOT_BE_XYZ_MATERIAL)
	e5:SetCondition(function(e) return A.protect(e,V) end)
	e5:SetValue(1)
	reg(e5)
	--The equipped monster cannot be moved from its Monster Zone to an S/T Zone.
	--A private equip marker is used instead of making it immune to unrelated effects.
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_EQUIP)
	e6:SetCode(ST_LOCK)
	e6:SetValue(1)
	reg(e6)
	--An equipped FIRE monster gains an additional 1000 ATK.
	local e7=e4:Clone()
	e7:SetCondition(v660109.firecon)
	e7:SetValue(1000)
	reg(e7)
	--Double all battle/effect damage received by this card's controller's opponent
	--during either player's Battle Phase while equipped to a FIRE monster.
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetCode(EFFECT_CHANGE_DAMAGE)
	e8:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e8:SetRange(LOCATION_SZONE)
	e8:SetTargetRange(0,1)
	e8:SetCondition(v660109.damagecon)
	e8:SetValue(v660109.damageval)
	reg(e8)
end
function v660109.damagecon(e)
	local phase=Duel.GetCurrentPhase()
	return v660109.firecon(e) and (phase&(PHASE_BATTLE_START|PHASE_BATTLE_STEP|PHASE_DAMAGE|PHASE_DAMAGE_CAL|PHASE_BATTLE))~=0
end
function v660109.damageval(e,re,val,r,rp,rc)
	if (r&(REASON_BATTLE|REASON_EFFECT))~=0 then return val*2 end
	return val
end
function v660109.firecon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_FIRE)
end


--Inherited ability of original card 660110.
local v660110={}
virtual[660110]=v660110
function v660110.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--Prevent the equipped monster from being sent to the GY by card effects.
	--The replacement checks the destination and reason, not battle or costs.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e5:SetRange(LOCATION_SZONE)
	e5:SetCode(EFFECT_SEND_REPLACE)
	e5:SetTarget(v660110.grreptg)
	e5:SetValue(v660110.grrepval)
	reg(e5)
	--If an effect would destroy that monster and send it to the GY,
	--replace the destruction itself rather than leaving a destroyed card behind.
	local e5b=e5:Clone()
	e5b:SetCode(EFFECT_DESTROY_REPLACE)
	reg(e5b)
	--An equipped WATER monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660110.watercon)
	e6:SetValue(1000)
	reg(e6)
	--When the equipped WATER monster declares an attack, discard up to 2 random cards.
	local e7=Effect.CreateEffect(c)
	e7:SetDescription(aux.Stringid(660110,3))
	e7:SetCategory(CATEGORY_HANDES)
	e7:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_TRIGGER_F)
	e7:SetCode(EVENT_ATTACK_ANNOUNCE)
	e7:SetRange(LOCATION_SZONE)
	e7:SetCondition(v660110.discon)
	e7:SetTarget(v660110.distg)
	e7:SetOperation(v660110.disop)
	reg(e7)
end
function v660110.discon(e,tp,eg,ep,ev,re,r,rp)
	return v660110.watercon(e) and Duel.GetAttacker()==V.target(e:GetHandler())
		and Duel.IsExistingMatchingCard(Card.IsDiscardable,tp,0,LOCATION_HAND,1,nil,REASON_EFFECT)
end
function v660110.disop(e,tp,eg,ep,ev,re,r,rp)
	if not e:GetHandler():IsRelateToEffect(e) then return end
	local g=Duel.GetMatchingGroup(Card.IsDiscardable,tp,0,LOCATION_HAND,nil,REASON_EFFECT)
	local max=math.min(#g,2)
	if max==0 then return end
	local n=max==2 and Duel.AnnounceNumber(tp,1,2) or 1
	local dg=g:RandomSelect(tp,n)
	Duel.SendtoGrave(dg,REASON_EFFECT|REASON_DISCARD)
end
function v660110.distg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsDiscardable,tp,0,LOCATION_HAND,1,nil,REASON_EFFECT) end
	Duel.SetOperationInfo(0,CATEGORY_HANDES,nil,1,1-tp,0)
end
function v660110.grreptg(e,tp,eg,ep,ev,re,r,rp,chk)
	local ok=eg:IsExists(function(c) return v660110.grrepval(e,c) end,1,nil)
	if chk==0 then return ok end
	if ok then Duel.Hint(HINT_CARD,0,660110) end
	return ok
end
function v660110.grrepval(e,c)
	if A.friendlyReason(c) then return false end
	--Check the actual equipped card, the movement's reason and its destination.
	--Battle, costs and rule actions are deliberately left untouched.
	if c~=V.target(e:GetHandler()) or not c:IsLocation(LOCATION_MZONE)
		or not c:IsReason(REASON_EFFECT) or c:IsReason(REASON_COST|REASON_BATTLE|REASON_RULE) then return false end
	local dest=c:GetDestination()
	local redirect=c:GetLeaveFieldDest()
	if redirect~=0 then dest=redirect&0xff end
	return dest==LOCATION_GRAVE
end
function v660110.watercon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_WATER)
end


--Inherited ability of original card 660111.
local v660111={}
virtual[660111]=v660111
function v660111.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--Take control of the equipped Adaptrain while this card remains equipped.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_SET_CONTROL)
	e5:SetValue(v660111.controlval)
	reg(e5)
	--Lock control after this card has established control, without blocking its own takeover.
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_EQUIP)
	e6:SetCode(EFFECT_CANNOT_CHANGE_CONTROL)
	e6:SetCondition(v660111.lockcon)
	e6:SetValue(1)
	reg(e6)
	--An equipped WATER monster gains an additional 1000 ATK.
	local e7=e4:Clone()
	e7:SetCondition(v660111.watercon)
	e7:SetValue(1000)
	reg(e7)
	--Once per Battle Phase, optionally reduce one instance of your battle damage to zero.
	local e8=Effect.CreateEffect(c)
	e8:SetDescription(aux.Stringid(660111,3))
	e8:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e8:SetCode(EVENT_PRE_BATTLE_DAMAGE)
	e8:SetRange(LOCATION_SZONE)
	e8:SetCondition(v660111.damcon)
	e8:SetOperation(v660111.damop)
	reg(e8)
end
function v660111.controlval(e)
	return e:GetHandlerPlayer()
end
function v660111.damcon(e,tp,eg,ep,ev,re,r,rp)
	return v660111.watercon(e) and ep==tp and ev>0 and Duel.GetBattleDamage(tp)>0
		and e:GetHandler():GetFlagEffect(660111)==0
end
function v660111.damop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not v660111.damcon(e,tp,eg,ep,ev,re,r,rp) then return end
	if not Duel.SelectEffectYesNo(tp,c,aux.Stringid(660111,3)) then return end
	Duel.Hint(HINT_CARD,0,660111)
	c:RegisterFlagEffect(660111,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_BATTLE,0,1)
	Duel.ChangeBattleDamage(tp,0)
end
function v660111.lockcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup() and tc:IsControler(e:GetHandlerPlayer())
end
function v660111.watercon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_WATER)
end


--Inherited ability of original card 660112.
local v660112={}
virtual[660112]=v660112
function v660112.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--The equipped monster inflicts piercing battle damage.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_PIERCE)
	e5:SetValue(1)
	reg(e5)
	--An equipped EARTH monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660112.earthcon)
	e6:SetValue(1000)
	reg(e6)
	--An equipped EARTH monster cannot be destroyed by battle.
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_EQUIP)
	e7:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	e7:SetCondition(v660112.earthcon)
	e7:SetValue(1)
	reg(e7)
end
function v660112.earthcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_EARTH)
end


--Inherited ability of original card 660113.
local v660113={}
virtual[660113]=v660113
function v660113.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--The equipped monster cannot be destroyed by card effects.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
	e5:SetValue(1)
	reg(e5)
	--An equipped EARTH monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660113.earthcon)
	e6:SetValue(1000)
	reg(e6)
	--The opponent can only declare attacks targeting the equipped EARTH monster.
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_FIELD)
	e7:SetCode(EFFECT_CANNOT_SELECT_BATTLE_TARGET)
	e7:SetRange(LOCATION_SZONE)
	e7:SetTargetRange(0,LOCATION_MZONE)
	e7:SetCondition(v660113.earthcon)
	e7:SetValue(v660113.battarget)
	reg(e7)
	--Also forbid direct attacks; they do not target a monster.
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetCode(EFFECT_CANNOT_DIRECT_ATTACK)
	e8:SetRange(LOCATION_SZONE)
	e8:SetTargetRange(0,LOCATION_MZONE)
	e8:SetCondition(v660113.earthcon)
	e8:SetValue(1)
	reg(e8)
end
function v660113.battarget(e,c)
	return c~=V.target(e:GetHandler())
end
function v660113.earthcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_EARTH)
end


--Inherited ability of original card 660114.
local v660114={}
virtual[660114]=v660114
function v660114.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--When the equipped monster declares an attack, negate opponent Spell effects
	--until the end of the Battle Phase, even if this Equip Card later leaves the field.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e5:SetCode(EVENT_ATTACK_ANNOUNCE)
	e5:SetRange(LOCATION_SZONE)
	e5:SetCondition(v660114.spellcon)
	e5:SetOperation(v660114.spellop)
	reg(e5)
	--An equipped LIGHT monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660114.lightcon)
	e6:SetValue(1000)
	reg(e6)
	--When the equipped LIGHT monster battles an opposing monster, it loses 1600 ATK/DEF.
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e7:SetCode(EVENT_ATTACK_ANNOUNCE)
	e7:SetRange(LOCATION_SZONE)
	e7:SetCondition(v660114.weakcon)
	e7:SetOperation(v660114.weakop)
	reg(e7)
end
function v660114.battleopponent(e,tp)
	local tc=V.target(e:GetHandler())
	if not tc then return nil end
	local a,d=Duel.GetAttacker(),Duel.GetAttackTarget()
	local bc=nil
	if a==tc then bc=d elseif d==tc then bc=a end
	if bc and bc:IsControler(1-tp) then return bc end
	return nil
end
function v660114.lightcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_LIGHT)
end
function v660114.negcon(e,tp,eg,ep,ev,re,r,rp)
	return re and rp==e:GetLabel() and re:IsActiveType(TYPE_SPELL)
		and not s.protecteddragon(re:GetHandler()) and Duel.IsChainDisablable(ev)
end
function v660114.negop(e,tp,eg,ep,ev,re,r,rp)
	if v660114.negcon(e,tp,eg,ep,ev,re,r,rp) then Duel.NegateEffect(ev) end
end
function v660114.spellcon(e,tp,eg,ep,ev,re,r,rp)
	local tc=V.target(e:GetHandler())
	return tc and Duel.GetAttacker()==tc and Duel.GetFlagEffect(tp,660114)==0
end
function v660114.spellfilter(e,c)
	return c:IsFaceup() and c:IsType(TYPE_SPELL) and not s.protecteddragon(c)
end
function v660114.spellop(e,tp,eg,ep,ev,re,r,rp)
	if not v660114.spellcon(e,tp,eg,ep,ev,re,r,rp) then return end
	local c=e:GetHandler()
	Duel.Hint(HINT_CARD,0,660114)
	Duel.RegisterFlagEffect(tp,660114,RESET_PHASE|PHASE_BATTLE,0,1)
	--Negate continuous Spell effects on the opponent's field.
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetTargetRange(0,LOCATION_ONFIELD)
	e1:SetTarget(v660114.spellfilter)
	e1:SetReset(RESET_PHASE|PHASE_BATTLE)
	A.regduel(e1,tp)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_DISABLE_EFFECT)
	A.regduel(e2,tp)
	--Negate activated Spell effects, including those activated away from the field.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e3:SetCode(EVENT_CHAIN_SOLVING)
	e3:SetLabel(1-tp)
	e3:SetCondition(v660114.negcon)
	e3:SetOperation(v660114.negop)
	e3:SetReset(RESET_PHASE|PHASE_BATTLE)
	A.regduel(e3,tp)
end
function v660114.weakcon(e,tp,eg,ep,ev,re,r,rp)
	return v660114.lightcon(e) and v660114.battleopponent(e,tp)~=nil
end
function v660114.weakop(e,tp,eg,ep,ev,re,r,rp)
	if not v660114.lightcon(e) then return end
	local tc=v660114.battleopponent(e,tp)
	if not tc then return end
	Duel.Hint(HINT_CARD,0,660114)
	--The text gives no end-of-turn duration: use standard card resets.
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UPDATE_ATTACK)
	e1:SetValue(-1600)
	e1:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(tc,e1)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_UPDATE_DEFENSE)
	A.register(tc,e2)
end


--Inherited ability of original card 660115.
local v660115={}
virtual[660115]=v660115
function v660115.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--When the equipped monster declares an attack, negate opponent Trap effects
	--until the end of the Battle Phase, even if this Equip Card later leaves the field.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e5:SetCode(EVENT_ATTACK_ANNOUNCE)
	e5:SetRange(LOCATION_SZONE)
	e5:SetCondition(v660115.trapcon)
	e5:SetOperation(v660115.trapop)
	reg(e5)
	--An equipped LIGHT monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660115.lightcon)
	e6:SetValue(1000)
	reg(e6)
	--While equipped to a LIGHT monster, the opponent's monsters must attack if able.
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_FIELD)
	e7:SetCode(EFFECT_MUST_ATTACK)
	e7:SetRange(LOCATION_SZONE)
	e7:SetTargetRange(0,LOCATION_MZONE)
	e7:SetCondition(v660115.lightcon)
	e7:SetValue(1)
	reg(e7)
end
function v660115.lightcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_LIGHT)
end
function v660115.negcon(e,tp,eg,ep,ev,re,r,rp)
	return re and rp==e:GetLabel() and re:IsActiveType(TYPE_TRAP)
		and not s.protecteddragon(re:GetHandler()) and Duel.IsChainDisablable(ev)
end
function v660115.negop(e,tp,eg,ep,ev,re,r,rp)
	if v660115.negcon(e,tp,eg,ep,ev,re,r,rp) then Duel.NegateEffect(ev) end
end
function v660115.trapcon(e,tp,eg,ep,ev,re,r,rp)
	local tc=V.target(e:GetHandler())
	return tc and Duel.GetAttacker()==tc and Duel.GetFlagEffect(tp,660115)==0
end
function v660115.trapfilter(e,c)
	return c:IsFaceup() and c:IsType(TYPE_TRAP) and not s.protecteddragon(c)
end
function v660115.trapop(e,tp,eg,ep,ev,re,r,rp)
	if not v660115.trapcon(e,tp,eg,ep,ev,re,r,rp) then return end
	local c=e:GetHandler()
	Duel.Hint(HINT_CARD,0,660115)
	Duel.RegisterFlagEffect(tp,660115,RESET_PHASE|PHASE_BATTLE,0,1)
	--Negate continuous Trap effects on the opponent's field.
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetTargetRange(0,LOCATION_ONFIELD)
	e1:SetTarget(v660115.trapfilter)
	e1:SetReset(RESET_PHASE|PHASE_BATTLE)
	A.regduel(e1,tp)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_DISABLE_EFFECT)
	A.regduel(e2,tp)
	--Negate activated Trap effects, including those activated away from the field.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e3:SetCode(EVENT_CHAIN_SOLVING)
	e3:SetLabel(1-tp)
	e3:SetCondition(v660115.negcon)
	e3:SetOperation(v660115.negop)
	e3:SetReset(RESET_PHASE|PHASE_BATTLE)
	A.regduel(e3,tp)
end


--Inherited ability of original card 660116.
local v660116={}
virtual[660116]=v660116
function v660116.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--Prevent the equipped monster from being banished by card effects, not costs.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e5:SetRange(LOCATION_SZONE)
	e5:SetCode(EFFECT_SEND_REPLACE)
	e5:SetTarget(v660116.rmreptg)
	e5:SetValue(v660116.rmrepval)
	reg(e5)
	--Also replace effect destruction when the intended destination is banishment.
	local e5b=e5:Clone()
	e5b:SetCode(EFFECT_DESTROY_REPLACE)
	reg(e5b)
	--An equipped DARK monster gains an additional 1000 ATK.
	local e6=e4:Clone()
	e6:SetCondition(v660116.darkcon)
	e6:SetValue(1000)
	reg(e6)
	--Once per turn, have the opponent pay an eligible LP cost instead.
	local e7=Effect.CreateEffect(c)
	e7:SetDescription(aux.Stringid(660116,3))
	e7:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	e7:SetRange(LOCATION_SZONE)
	e7:SetCode(EFFECT_LPCOST_REPLACE)
	e7:SetCondition(v660116.lpcon)
	e7:SetOperation(v660116.lpop)
	reg(e7)
end
function v660116.darkcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_DARK)
end
function v660116.lpcon(e,tp,eg,ep,ev,re,r,rp)
	return not v660116.transferring and ep==tp and ev>0 and v660116.darkcon(e)
		and e:GetHandler():GetFlagEffect(660116)==0 and Duel.GetLP(1-tp)>=ev
end
function v660116.lpop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	--Mark the use before invoking the opponent's actual LP payment.
	c:RegisterFlagEffect(660116,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1)
	Duel.Hint(HINT_CARD,0,660116)
	--Prevent recursive transfers between two copies of this card.
	v660116.transferring=true
	Duel.PayLPCost(1-tp,ev)
	v660116.transferring=false
end
function v660116.rmreptg(e,tp,eg,ep,ev,re,r,rp,chk)
	local ok=eg:IsExists(function(c) return v660116.rmrepval(e,c) end,1,nil)
	if chk==0 then return ok end
	if ok then Duel.Hint(HINT_CARD,0,660116) end
	return ok
end
function v660116.rmrepval(e,c)
	if A.friendlyReason(c) then return false end
	--Check the actual equipped card, the movement's reason and its destination.
	--Battle, costs and rule actions are deliberately left untouched.
	if c~=V.target(e:GetHandler()) or not c:IsLocation(LOCATION_MZONE)
		or not c:IsReason(REASON_EFFECT) or c:IsReason(REASON_COST|REASON_BATTLE|REASON_RULE) then return false end
	local dest=c:GetDestination()
	local redirect=c:GetLeaveFieldDest()
	if redirect~=0 then dest=redirect&0xff end
	return dest==LOCATION_REMOVED
end


--Inherited ability of original card 660117.
local v660117={}
virtual[660117]=v660117
function v660117.register(c,reg)
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	reg(e4)
	--The equipped monster cannot be Tributed, whether for a Summon,
	--a Special Summon procedure (Kaiju/Lava Golem), a cost or a card effect.
	--These are card-level restrictions; EFFECT_CANNOT_RELEASE is player-level.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_UNRELEASABLE_SUM)
	e5:SetCondition(function(e) return A.protect(e,V) end)
	e5:SetValue(1)
	reg(e5)
	local e5b=e5:Clone()
	e5b:SetCode(EFFECT_UNRELEASABLE_NONSUM)
	reg(e5b)
	local e5c=e5:Clone()
	e5c:SetCode(EFFECT_UNRELEASABLE_EFFECT)
	reg(e5c)
	--The two players cannot Tribute this specific equipped monster.
	local e5d=Effect.CreateEffect(c)
	e5d:SetType(EFFECT_TYPE_FIELD)
	e5d:SetCode(EFFECT_CANNOT_RELEASE)
	e5d:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e5d:SetRange(LOCATION_SZONE)
	e5d:SetTargetRange(1,1)
	e5d:SetTarget(v660117.releaselimit)
	reg(e5d)
	--The opponent cannot use the equipped monster as material for a Summon.
	--The protection is independent of the equipped monster's attribute.
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_EQUIP)
	e6:SetCode(EFFECT_CANNOT_BE_MATERIAL)
	e6:SetValue(v660117.matlimit)
	reg(e6)
	--An equipped DARK monster gains an additional 1000 ATK.
	local e7=e4:Clone()
	e7:SetCondition(v660117.darkcon)
	e7:SetValue(1000)
	reg(e7)
	--Protect the original resolution of the controller's activated card effects.
	--This does not protect them against ordinary negation or target changes.
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetCode(CHAIN_LOCK)
	e8:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e8:SetRange(LOCATION_SZONE)
	e8:SetTargetRange(1,0)
	e8:SetCondition(v660117.darkcon)
	e8:SetValue(1)
	reg(e8)
end
function v660117.darkcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_DARK)
end
function v660117.matlimit(e,sumtype,tp,legacytp)
	if legacytp==0 or legacytp==1 then tp=legacytp end
	if tp==0 or tp==1 then
		return tp~=e:GetHandlerPlayer()
	end
	if (type(sumtype)=="userdata" or type(sumtype)=="table") and sumtype.GetControler then
		return sumtype:GetControler()~=e:GetHandlerPlayer()
	end
	return false
end
function v660117.releaselimit(e,c,tp)
	return not A.ownAction(c) and c~=nil and c:IsLocation(LOCATION_MZONE)
		and c==V.target(e:GetHandler())
end
