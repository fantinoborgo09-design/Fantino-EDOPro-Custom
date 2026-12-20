--Vias de los Adaptrain a lo Inimaginable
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
function s.initial_effect(c)
	--On activation, add an Adaptrain card and an Adaptagon card from the Deck to the hand.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_TOHAND|CATEGORY_SEARCH)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(UNNEGATABLE)
	e1:SetTarget(s.acttg)
	e1:SetOperation(s.actop)
	A.register(c,e1)
	--Once per turn, except the turn this Field Spell was activated, search either series.
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetCategory(CATEGORY_TOHAND|CATEGORY_SEARCH)
	e2:SetType(EFFECT_TYPE_IGNITION)
	e2:SetRange(LOCATION_FZONE)
	e2:SetProperty(UNNEGATABLE)
	e2:SetCountLimit(1)
	e2:SetCondition(s.thcon)
	e2:SetTarget(s.thtg)
	e2:SetOperation(s.thop)
	A.register(c,e2)
	--This Field Spell is unaffected by other cards' effects.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_IMMUNE_EFFECT)
	e3:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE)
	e3:SetRange(LOCATION_FZONE)
	e3:SetValue(s.selfimmune)
	A.register(c,e3)
	-- Both players' Equip Cards are unaffected by other cards' effects.
	-- Use native field immunity, not EFFECT_TYPE_GRANT: granting a new single
	-- immunity while a monster is being converted into an equip may conflict
	-- with the core's adjustment of the Equip Card's type and status.
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_FIELD)
	e4:SetCode(EFFECT_IMMUNE_EFFECT)
	e4:SetRange(LOCATION_FZONE)
	e4:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e4:SetTargetRange(LOCATION_SZONE,LOCATION_SZONE)
	e4:SetTarget(s.equiptg)
	e4:SetValue(s.equipimmune)
	A.register(c,e4)
	--Adaptrain Spell/Trap Cards that would be banished are sent to the GY instead.
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_FIELD)
	e6:SetCode(EFFECT_REMOVE_REDIRECT)
	e6:SetRange(LOCATION_FZONE)
	e6:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_SET_AVAILABLE)
	local loc=LOCATION_HAND|LOCATION_DECK|LOCATION_ONFIELD|LOCATION_EXTRA
	e6:SetTargetRange(loc,loc)
	e6:SetTarget(s.redirecttg)
	e6:SetValue(LOCATION_GRAVE)
	A.register(c,e6)
	--A card already in the GY stays there; a banish cost cannot move it back to the same place.
	local e7=Effect.CreateEffect(c)
	e7:SetType(EFFECT_TYPE_FIELD)
	e7:SetCode(EFFECT_CANNOT_REMOVE)
	e7:SetProperty(EFFECT_FLAG_PLAYER_TARGET|EFFECT_FLAG_CANNOT_DISABLE)
	e7:SetRange(LOCATION_FZONE)
	e7:SetTargetRange(1,1)
	e7:SetTarget(s.gravelimit)
	A.register(c,e7)
	--Once per turn, during either player's turn: pay 1000 LP and send an Adaptrain S/T
	--from the hand or Deck to the GY; copy its card-activation effect.
	local e8=Effect.CreateEffect(c)
	e8:SetDescription(aux.Stringid(id,2))
	e8:SetCategory(CATEGORY_TOGRAVE)
	e8:SetType(EFFECT_TYPE_QUICK_O)
	e8:SetCode(EVENT_FREE_CHAIN)
	e8:SetRange(LOCATION_FZONE)
	e8:SetProperty(UNNEGATABLE)
	e8:SetCountLimit(1)
	e8:SetCost(s.copycost)
	e8:SetTarget(s.copytg)
	e8:SetOperation(s.copyop)
	A.register(c,e8)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.adtrain(c)
	return s.istrain(c) and c:IsAbleToHand()
end
function s.addragon(c)
	return s.isdragon(c) and c:IsAbleToHand()
end
function s.pairfilter(c,tp)
	return s.adtrain(c) and Duel.IsExistingMatchingCard(s.addragon,tp,LOCATION_DECK,0,1,c)
end
function s.acttg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(s.pairfilter,tp,LOCATION_DECK,0,1,nil,tp) end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,2,tp,LOCATION_DECK)
end
function s.actop(e,tp,eg,ep,ev,re,r,rp,copied)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) then return end
	if not copied then c:RegisterFlagEffect(id,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1) end
	if not Duel.IsExistingMatchingCard(s.pairfilter,tp,LOCATION_DECK,0,1,nil,tp) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g1=Duel.SelectMatchingCard(tp,s.pairfilter,tp,LOCATION_DECK,0,1,1,nil,tp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g2=Duel.SelectMatchingCard(tp,s.addragon,tp,LOCATION_DECK,0,1,1,g1:GetFirst())
	g1:Merge(g2)
	if #g1==2 and Duel.SendtoHand(g1,nil,REASON_EFFECT)>0 then
		Duel.ConfirmCards(1-tp,g1:Filter(Card.IsLocation,nil,LOCATION_HAND))
	end
end
function s.thcon(e,tp,eg,ep,ev,re,r,rp)
	return e:GetHandler():GetFlagEffect(id)==0
end
function s.thfilter(c)
	return (s.istrain(c) or s.isdragon(c)) and c:IsAbleToHand()
end
function s.thtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.thfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil) end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
end
function s.thop(e,tp,eg,ep,ev,re,r,rp)
	if not e:GetHandler():IsRelateToEffect(e) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.thfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil)
	if #g>0 and Duel.SendtoHand(g,nil,REASON_EFFECT)>0 then
		Duel.ConfirmCards(1-tp,g:Filter(Card.IsLocation,nil,LOCATION_HAND))
	end
end
function s.selfimmune(e,re)
	return re~=nil and re:GetHandler()~=e:GetHandler() and not A.sameEffect(re,e:GetHandlerPlayer())
end
function s.equiptg(e,c)
	if not c or not c:IsFaceup() or not c:IsLocation(LOCATION_SZONE) then return false end
	-- Printed Equip Spells are protected normally. For monster cards and
	-- other converted cards, wait for an actual equip relationship.
	-- Checking original type avoids a recursive current-type/immune check.
	return c:GetEquipTarget()~=nil or (c:GetOriginalType()&TYPE_EQUIP)~=0
end
function s.equipimmune(e,re,c)
	-- The engine passes the protected card as the third argument.
	-- It must remain affected by its OWN effects (including its Union effects).
	if not re or not c or re:GetHandler()==c or A.sameEffect(re,e:GetHandlerPlayer()) then return false end
	-- Union de Vias may use our Adaptagon Equip Cards as Fusion Materials.
	-- This is scoped to the exact resolving Fusion effect, including a copy
	-- made by this Field Spell. Outside that scope immunity is unchanged.
	local ctx=aux.AdaptrainUnionContext
	if ctx and ctx.effect==re and c:IsControler(ctx.player)
		and c:IsLocation(LOCATION_SZONE) and (c:GetOriginalType()&TYPE_MONSTER)~=0
		and s.isdragon(c) then return false end
	return true
end
function s.redirecttg(e,c)
	return A.st(c) and not (e and c:IsControler(e:GetHandlerPlayer()) and A.ownAction(e:GetHandlerPlayer()))
end
function s.gravelimit(e,c)
	return c~=nil and c:IsLocation(LOCATION_GRAVE) and s.redirecttg(e,c)
end
--The chosen card is not itself activated. Do not invoke its activation cost,
--activation condition, activation count limit or create a second Chain Link.
--Store the copy separately because copied target callbacks may use e's labels.
s.copydata=setmetatable({},{__mode="k"})
function s.copytrain(c)
	return c:IsFaceup() and c:IsMonster() and c:IsLocation(LOCATION_MZONE) and s.istrain(c)
end
function s.copydragon(c,tp)
	return s.isdragon(c) and c:IsMonster() and not c:IsForbidden()
		and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.copyrescuefilter(c,e,tp)
	if not c:IsPreviousLocation(LOCATION_MZONE) or not c:IsMonster() or not s.istrain(c) then return false end
	if c:IsLocation(LOCATION_REMOVED) then
		if not c:IsFaceup() then return false end
	elseif not c:IsLocation(LOCATION_GRAVE) then
		if not c:IsLocation(LOCATION_HAND|LOCATION_DECK|LOCATION_EXTRA) or not c:IsControler(tp) then return false end
	end
	if c:IsLocation(LOCATION_EXTRA) then
		if Duel.GetLocationCountFromEx(tp,tp,nil,c)<=0 then return false end
	elseif Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return false end
	return c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.copyrescuegroup(e,tp)
	return Duel.GetMatchingGroup(aux.NecroValleyFilter(s.copyrescuefilter),tp,
		LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE|LOCATION_REMOVED|LOCATION_EXTRA,
		LOCATION_GRAVE|LOCATION_REMOVED,nil,e,tp)
end
function s.copychain(e,tp)
	local n=Duel.GetCurrentChain()
	if n<=0 then return 0 end
	local te,p=Duel.GetChainInfo(n,CHAININFO_TRIGGERING_EFFECT,CHAININFO_TRIGGERING_PLAYER)
	if te==e then
		n=n-1
		if n<=0 then return 0 end
		te,p=Duel.GetChainInfo(n,CHAININFO_TRIGGERING_EFFECT,CHAININFO_TRIGGERING_PLAYER)
	end
	if te and p==1-tp and Duel.IsChainNegatable(n) then return n end
	return 0
end
function s.copyfilter(c,e,tp,eg,ep,ev,re,r,rp)
	if not s.redirecttg(nil,c) or not c:IsAbleToGraveAsCost() then return false end
	local te=c:GetActivateEffect()
	if not te or not te:GetOperation() then return false end
	if c:IsCode(660122) then
		--Ignore the immediate leave-field timing, not the requirement to revive
		--an actual Adaptrain that left a Monster Zone.
		return #s.copyrescuegroup(e,tp)>0
	elseif c:IsCode(660126) then
		--Preparation can still equip even without an opponent's chain to negate.
		return Duel.GetLocationCount(tp,LOCATION_SZONE)>0
			and Duel.IsExistingMatchingCard(s.copytrain,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
			and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.copydragon),
				tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,tp)
	end
	local tg=te:GetTarget()
	--Ignore the copied card's activation condition. Its actual targets and
	--other requirements must remain legal, using the Field Spell as handler.
	return not tg or tg(e,tp,eg,ep,ev,re,r,rp,0)
end
function s.copycost(e,tp,eg,ep,ev,re,r,rp,chk)
	local loc=LOCATION_HAND|LOCATION_DECK
	if chk==0 then
		return Duel.CheckLPCost(tp,1000)
			and Duel.IsExistingMatchingCard(s.copyfilter,tp,loc,0,1,nil,e,tp,eg,ep,ev,re,r,rp)
	end
	s.copydata[e]=nil
	e:SetProperty(UNNEGATABLE)
	e:SetCategory(CATEGORY_TOGRAVE)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local tc=Duel.SelectMatchingCard(tp,s.copyfilter,tp,loc,0,1,1,nil,e,tp,eg,ep,ev,re,r,rp):GetFirst()
	if not tc then return end
	local te=tc:GetActivateEffect()
	if not te then return end
	local code=tc:GetCode()
	local d={card=tc,code=code,target=te:GetTarget(),operation=te:GetOperation(),chain=s.copychain(e,tp)}
	Duel.PayLPCost(tp,1000)
	if Duel.SendtoGrave(tc,REASON_COST)==0 or not tc:IsLocation(LOCATION_GRAVE) then return end
	s.copydata[e]=d
	--Preserve the copied effect's targeting semantics without changing its
	--speed, count limit, or the Field Spell's own unnegatable property.
	e:SetProperty(UNNEGATABLE|(te:GetProperty()&EFFECT_FLAG_CARD_TARGET))
	e:SetCategory(te:GetCategory())
end
function s.copychainlimit(e,rp,tp)
	return rp==tp
end
function s.copytg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	local d=s.copydata[e]
	if chkc then
		if not d then return false end
		if d.code==660125 then return s.copytrain(chkc) end
		return d.target and d.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc) or false
	end
	--Before cost selection, copycost checks for at least one eligible card.
	if chk==0 then return true end
	if not d then return end
	if d.code==660122 then
		local g=s.copyrescuegroup(e,tp)
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,g,1,tp,0)
		Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,nil,1,0,LOCATION_GRAVE)
	elseif d.code==660126 then
		Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
		if d.chain>0 then Duel.SetOperationInfo(0,CATEGORY_NEGATE,nil,0,0,0) end
		Duel.SetChainLimit(s.copychainlimit)
	elseif d.code==660125 then
		--Copy Enemy Lines' actual targeting, without consuming the original
		--Trap's separate four-turn activation limit.
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
		Duel.SelectTarget(tp,s.copytrain,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
		Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,1,tp,LOCATION_DECK)
		Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
	elseif d.target and d.target(e,tp,eg,ep,ev,re,r,rp,0) then
		d.target(e,tp,eg,ep,ev,re,r,rp,1)
	elseif d.target then
		--A requirement disappeared when the cost was paid. Resolve without effect.
		d.failed=true
	end
end
function s.copyop(e,tp,eg,ep,ev,re,r,rp)
	local d=s.copydata[e]
	if d and not d.failed and e:GetHandler():IsRelateToEffect(e) then
		if d.code==660122 then
			s.copyrescueop(e,tp,d.card)
		elseif d.code==660126 then
			s.copyprepop(e,tp,d.chain)
		elseif d.code==id then
			--Copying another copy of this Field Spell searches the pair, but
			--doesn't mark the already-active Field Spell as newly activated.
			s.actop(e,tp,eg,ep,ev,re,r,rp,true)
		else
			d.operation(e,tp,eg,ep,ev,re,r,rp)
		end
	end
	s.copydata[e]=nil
	e:SetProperty(UNNEGATABLE)
	e:SetCategory(CATEGORY_TOGRAVE)
end

--Preparation: equip first. Only negate a real opponent activation that
--this Quick Effect responded to (never negate a fabricated chain index).
function s.copyeqlimit(e,c)
	return A.faceuptrain(c)
end
function s.copyprepop(e,tp,chain)
	if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
	local tg=Duel.GetMatchingGroup(s.copytrain,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
	local dg=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.copydragon),tp,LOCATION_DECK|LOCATION_GRAVE,0,nil,tp)
	if #tg==0 or #dg==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local tc=tg:Select(tp,1,1,nil):GetFirst()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local ec=dg:Select(tp,1,1,nil):GetFirst()
	if not tc or not ec or not Duel.Equip(tp,ec,tc,true) then return end
	local el=Effect.CreateEffect(ec)
	el:SetType(EFFECT_TYPE_SINGLE)
	el:SetCode(EFFECT_EQUIP_LIMIT)
	el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	el:SetLabelObject(tc)
	el:SetValue(s.copyeqlimit)
	el:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,el)
	local eu=Effect.CreateEffect(ec)
	eu:SetType(EFFECT_TYPE_SINGLE)
	eu:SetCode(EFFECT_UNION_STATUS)
	eu:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	eu:SetValue(1)
	eu:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,eu)
	if chain>0 and Duel.IsChainNegatable(chain) then Duel.NegateActivation(chain) end
end

--High Risk Rescue: the sent Trap itself, not this Field Spell, can become
--the Level 12 monster after rescuing a Synchro.
function s.copyreturnfilter(c,turn)
	return s.isdragon(c) and c:IsMonster() and c:GetTurnID()==turn
		and not c:IsReason(REASON_RETURN) and c:IsAbleToHand()
end
-- EDOPro takes mandatory materials, allowed materials, minimum, maximum.
-- Use the same two cards in both groups for the specific Zeromega play.
local function rescuePair(xc,mg)
	return mg and #mg==2 and xc:IsCode(660136) and xc:IsXyzSummonable(mg,mg,2,2)
end
function s.copyxyzfilter(c,mg)
	return c:IsType(TYPE_XYZ) and (rescuePair(c,mg) or c:IsXyzSummonable())
end
function s.copyendturn()
	local p=Duel.GetTurnPlayer()
	if Duel.GetCurrentPhase()==PHASE_END then return end
	local reset=RESET_PHASE|PHASE_END
	Duel.SkipPhase(p,PHASE_DRAW,reset,1)
	Duel.SkipPhase(p,PHASE_STANDBY,reset,1)
	Duel.SkipPhase(p,PHASE_MAIN1,reset,1)
	Duel.SkipPhase(p,PHASE_BATTLE,reset,1,1)
	Duel.SkipPhase(p,PHASE_MAIN2,reset,1)
end
function s.copyrescueop(e,tp,source)
	local c=e:GetHandler()
	local g=s.copyrescuegroup(e,tp)
	if #g==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local tc=g:Select(tp,1,1,nil):GetFirst()
	if not tc then return end
	local synchro=tc:IsType(TYPE_SYNCHRO)
	if Duel.SpecialSummon(tc,0,tp,tp,false,false,POS_FACEUP)==0 then return end
	local ep=Effect.CreateEffect(c)
	ep:SetType(EFFECT_TYPE_SINGLE)
	ep:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	ep:SetValue(1)
	ep:SetReset(RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END)
	A.register(tc,ep)
	local ep2=ep:Clone()
	ep2:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
	A.register(tc,ep2)
	local rg=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.copyreturnfilter),tp,
		LOCATION_GRAVE,LOCATION_GRAVE,nil,Duel.GetTurnCount())
	if #rg>0 then
		Duel.BreakEffect()
		Duel.SendtoHand(rg,nil,REASON_EFFECT)
	end
	if not synchro or not source:IsLocation(LOCATION_GRAVE) or not source:IsControler(tp)
		or Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	local f=aux.NecroValleyFilter(function(x) return x==source end)
	if not f(source) then return end
	if not Duel.IsPlayerCanSpecialSummonMonster(tp,660122,SET_ADAPTRAIN,
		TYPE_MONSTER|TYPE_NORMAL,0,0,12,RACE_MACHINE,ATTRIBUTE_DARK) then return end
	Duel.BreakEffect()
	source:AddMonsterAttribute(TYPE_NORMAL,ATTRIBUTE_DARK,RACE_MACHINE,12,0,0)
	if not Duel.SpecialSummonStep(source,0,tp,tp,true,false,POS_FACEUP) then return end
	if source.AddMonsterAttributeComplete then source:AddMonsterAttributeComplete() end
	Duel.SpecialSummonComplete()
	-- Refresh the transformed Trap before asking the native Xyz procedure.
	if Duel.AdjustInstantly then Duel.AdjustInstantly(source) end
	local mg=Group.CreateGroup()
	if tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup() and tc:IsControler(tp)
		and source:IsLocation(LOCATION_MZONE) and source:IsFaceup() and source:IsControler(tp) then
		mg:AddCard(tc)
		mg:AddCard(source)
	end
	-- Keep the original option to perform any other legal Xyz Summon.
	local xg=Duel.GetMatchingGroup(s.copyxyzfilter,tp,LOCATION_EXTRA,0,nil,mg)
	if #xg==0 or not Duel.SelectYesNo(tp,aux.Stringid(660122,1)) then return end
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
	if xc:IsLocation(LOCATION_MZONE) and xc:IsControler(tp) and xc:IsSummonType(SUMMON_TYPE_XYZ) then
		s.copyendturn()
	end
end
