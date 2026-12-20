--Adaptagon Capa de Vacio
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
local CHAIN_LOCK=66011701
function s.initial_effect(c)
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
	--The equipped monster gains 600 ATK
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(600)
	V.register(c,e4)
	--The equipped monster cannot be Tributed, whether for a Summon,
	--a Special Summon procedure (Kaiju/Lava Golem), a cost or a card effect.
	--These are card-level restrictions; EFFECT_CANNOT_RELEASE is player-level.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_EQUIP)
	e5:SetCode(EFFECT_UNRELEASABLE_SUM)
	e5:SetCondition(function(e) return A.protect(e,V) end)
	e5:SetValue(1)
	V.register(c,e5)
	local e5b=e5:Clone()
	e5b:SetCode(EFFECT_UNRELEASABLE_NONSUM)
	V.register(c,e5b)
	local e5c=e5:Clone()
	e5c:SetCode(EFFECT_UNRELEASABLE_EFFECT)
	V.register(c,e5c)
	--The two players cannot Tribute this specific equipped monster.
	local e5d=Effect.CreateEffect(c)
	e5d:SetType(EFFECT_TYPE_FIELD)
	e5d:SetCode(EFFECT_CANNOT_RELEASE)
	e5d:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e5d:SetRange(LOCATION_SZONE)
	e5d:SetTargetRange(1,1)
	e5d:SetTarget(s.releaselimit)
	V.register(c,e5d)
	--The opponent cannot use the equipped monster as material for a Summon.
	--The protection is independent of the equipped monster's attribute.
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_EQUIP)
	e6:SetCode(EFFECT_CANNOT_BE_MATERIAL)
	e6:SetValue(s.matlimit)
	V.register(c,e6)
	--An equipped DARK monster gains an additional 1000 ATK.
	local e7=e4:Clone()
	e7:SetCondition(s.darkcon)
	e7:SetValue(1000)
	V.register(c,e7)
	--Protect the original resolution of the controller's activated card effects.
	--This does not protect them against ordinary negation or target changes.
	local e8=Effect.CreateEffect(c)
	e8:SetType(EFFECT_TYPE_FIELD)
	e8:SetCode(CHAIN_LOCK)
	e8:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e8:SetRange(LOCATION_SZONE)
	e8:SetTargetRange(1,0)
	e8:SetCondition(s.darkcon)
	e8:SetValue(1)
	V.register(c,e8)
	--Install the card-specific global protection and inherited-effect handlers.
	aux.GlobalCheck(s,function()
		s.installchainlock()
		s.installreleaseguard()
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
function s.thtg(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToDeck() and Duel.IsExistingMatchingCard(s.thfilter,tp,LOCATION_DECK,0,1,nil,tp) end
	Duel.SetOperationInfo(0,CATEGORY_TODECK,c,1,tp,0)
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
	Duel.SetChainLimit(s.chainlimit)
end
function s.thop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)==0
		or not c:IsLocation(LOCATION_DECK) then return end
	--Recheck the shared allowance at resolution, not merely at activation.
	if not Duel.IsExistingMatchingCard(s.thfilter,tp,LOCATION_DECK,0,1,nil,tp) then return end
	Duel.BreakEffect()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,s.thfilter,tp,LOCATION_DECK,0,1,1,nil,tp)
	if #g>0 and Duel.SendtoHand(g,nil,REASON_EFFECT)>0 then
		local hg=g:Filter(Card.IsLocation,nil,LOCATION_HAND)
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
	V.move(e,tp)
end
function s.darkcon(e)
	local tc=V.target(e:GetHandler())
	return tc and tc:IsFaceup() and tc:IsAttribute(ATTRIBUTE_DARK)
end
--EFFECT_CANNOT_BE_MATERIAL receives (effect, summon_type, summoning_player).
--Do not interpret the integer summon type as a Card userdata.
--Accept older/custom signatures that also supply the monster being Summoned.
function s.matlimit(e,sumtype,tp,legacytp)
	if legacytp==0 or legacytp==1 then tp=legacytp end
	if tp==0 or tp==1 then
		return tp~=e:GetHandlerPlayer()
	end
	if (type(sumtype)=="userdata" or type(sumtype)=="table") and sumtype.GetControler then
		return sumtype:GetControler()~=e:GetHandlerPlayer()
	end
	return false
end
function s.releaselimit(e,c,tp)
	return not A.ownAction(c) and c~=nil and c:IsLocation(LOCATION_MZONE)
		and c==V.target(e:GetHandler())
end
function s.activecloak(c,tc)
	return c:IsCode(id) and c:IsLocation(LOCATION_SZONE|LOCATION_MZONE) and c:IsFaceup()
		and not c:IsDisabled() and V.target(c)==tc
end
function s.releaselocked(c)
	return not A.ownAction(c) and c and c:IsLocation(LOCATION_MZONE) and c:IsFaceup()
		and V.group(c):IsExists(s.activecloak,1,nil,c)
end
--Supplement native checks for custom scripts that call Duel.Release directly.
--Do not partly pay an invalid group cost; for an effect, other cards still resolve.
function s.installreleaseguard()
	local release=Duel.Release
	if type(release)~="function" then return end
	Duel.Release=function(cards,reason,...)
		if cards and cards.GetFirst then
			if cards:IsExists(s.releaselocked,1,nil) then
				if (reason&REASON_COST)~=0 then
					return release(Group.CreateGroup(),reason,...)
				end
				cards=cards:Filter(function(c) return not s.releaselocked(c) end,nil)
			end
		elseif s.releaselocked(cards) then
			cards=Group.CreateGroup()
		end
		return release(cards,reason,...)
	end
end
--No native effect code forbids replacement of a chain link's operation.
--Wrap the standard operation-changing API, leaving all other chains unchanged.
function s.installchainlock()
	local change=Duel.ChangeChainOperation
	if type(change)~="function" then return end
	Duel.ChangeChainOperation=function(ct,op,...)
		local p=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_PLAYER)
		if (p==0 or p==1) and Duel.IsPlayerAffectedByEffect(p,CHAIN_LOCK) then
			return false
		end
		return change(ct,op,...)
	end
end
