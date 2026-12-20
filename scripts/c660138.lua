--Intercambio Caritativo Adaptrain
local s,id=GetID()
-- Adaptrain/Adaptagon compatibility registry (identical in every script).
if not aux.AdaptrainCompat then
	local A={wrapped=setmetatable({},{__mode="k"}),inherited=setmetatable({},{__mode="k"})}
	aux.AdaptrainCompat=A
	function A.istrain(c)
		if not c then return false end
		local n=c:GetOriginalCode()
		if (n>=660100 and n<=660105) or (n>=660119 and n<=660138) then return true end
		if n>=660106 and n<=660118 then return false end
		if c.IsOriginalSetCard then return c:IsOriginalSetCard(0x660) end
		return c:IsSetCard(0x660)
	end
	function A.isdragon(c)
		if not c then return false end
		local n=c:GetOriginalCode()
		if n>=660106 and n<=660118 then return true end
		if n>=660100 and n<=660138 then return false end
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
local SET_ADAPTRAIN,SET_ADAPTAGON=0x660,0x661
local UNNEGATABLE=EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_CANNOT_NEGATE|EFFECT_FLAG_CANNOT_INACTIVATE
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
-- The GY effect is one optional opportunity per player's actual normal draw,
-- shared across every copy of this card.
s.predraw_turn={}

function s.istrain(c)
    return c:GetOriginalCode()==id or A.istrain(c)
end
function s.isdragon(c) return A.isdragon(c) end
function s.arc(c) return s.istrain(c) or s.isdragon(c) end
function s.train_grave(c)
    return s.istrain(c) and not s.isdragon(c) and c:IsAbleToGrave()
end
function s.dragon_grave(c)
    return s.isdragon(c) and not s.istrain(c) and c:IsAbleToGrave()
end
function s.search(c) return s.arc(c) and c:IsAbleToHand() end
function s.dragon_search(c) return s.isdragon(c) and c:IsAbleToHand() end
function s.returnable(c) return c:IsAbleToDeck() end
function s.arc_return(c) return s.arc(c) and c:IsAbleToDeck() end

function s.initial_effect(c)
    local e1=Effect.CreateEffect(c)
    e1:SetDescription(aux.Stringid(id,0))
    e1:SetCategory(CATEGORY_TOGRAVE|CATEGORY_TODECK|CATEGORY_TOHAND|CATEGORY_SEARCH)
    e1:SetType(EFFECT_TYPE_ACTIVATE)
    e1:SetCode(EVENT_FREE_CHAIN)
    e1:SetProperty(UNNEGATABLE)
    e1:SetTarget(s.target)
    e1:SetOperation(s.activate)
    A.register(c,e1)
    -- Predraw is used rather than EVENT_DRAW; the normal draw is untouched.
    -- The continuous event offers an optional yes/no prompt before the draw.
    local e2=Effect.CreateEffect(c)
    e2:SetDescription(aux.Stringid(id,2))
    e2:SetCategory(CATEGORY_TOHAND|CATEGORY_SEARCH|CATEGORY_TOGRAVE)
    e2:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
    e2:SetCode(EVENT_PREDRAW)
    e2:SetRange(LOCATION_GRAVE)
    e2:SetProperty(UNNEGATABLE)
    e2:SetCondition(s.gycon)
    e2:SetOperation(s.gyop)
    A.register(c,e2)
end

-- The mandatory first search must still be possible after choosing the two
-- cards to send. If no search target remains in the Deck, at least one
-- returnable archetype card in hand can supply the target.
function s.dragonpick(c,tp,train,handarc)
    if not s.dragon_grave(c) or c==train then return false end
    if handarc then return true end
    local excluded=Group.CreateGroup()
    excluded:AddCard(train)
    excluded:AddCard(c)
    return Duel.IsExistingMatchingCard(s.search,tp,LOCATION_DECK,0,1,excluded)
end
function s.trainpick(c,tp,handarc)
    return s.train_grave(c)
        and Duel.IsExistingMatchingCard(s.dragonpick,tp,LOCATION_DECK,0,1,c,tp,c,handarc)
end
function s.canreturnarc(e,tp)
    return Duel.IsExistingMatchingCard(s.arc_return,tp,LOCATION_HAND,0,1,e:GetHandler())
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk)
    if chk==0 then
        -- "Any number" is treated as one or more because returning cards is
        -- a mandatory part of this effect, not an optional operation.
        return Duel.IsExistingMatchingCard(s.returnable,tp,LOCATION_HAND,0,1,e:GetHandler())
            and Duel.IsExistingMatchingCard(s.search,tp,LOCATION_DECK,0,1,nil)
            and Duel.IsExistingMatchingCard(s.trainpick,tp,LOCATION_DECK,0,1,nil,tp,s.canreturnarc(e,tp))
    end
    Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,nil,2,tp,LOCATION_DECK)
    Duel.SetOperationInfo(0,CATEGORY_TODECK,nil,1,tp,LOCATION_HAND)
    Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
    Duel.SetPossibleOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
end
function s.selectreturn(e,tp)
    local hand=Duel.GetMatchingGroup(s.returnable,tp,LOCATION_HAND,0,e:GetHandler())
    if #hand==0 then return nil end
    Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
    if Duel.IsExistingMatchingCard(s.search,tp,LOCATION_DECK,0,1,nil) then
        return hand:Select(tp,1,#hand,nil)
    end
    -- If the Deck has no other search target, a returned archetype card
    -- is necessary. Let the player choose one, then any other hand cards.
    local arc=hand:Filter(s.arc_return,nil)
    if #arc==0 then return nil end
    local g=arc:Select(tp,1,1,nil)
    hand:Sub(g)
    if #hand>0 then
        Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
        g:Merge(hand:Select(tp,0,#hand,nil))
    end
    return g
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
    if not Duel.IsExistingMatchingCard(s.returnable,tp,LOCATION_HAND,0,1,e:GetHandler()) then return end
    local handarc=s.canreturnarc(e,tp)
    if not Duel.IsExistingMatchingCard(s.trainpick,tp,LOCATION_DECK,0,1,nil,tp,handarc) then return end
    -- Send the two chosen cards at the same time, as an effect, not a cost.
    Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
    local g1=Duel.SelectMatchingCard(tp,s.trainpick,tp,LOCATION_DECK,0,1,1,nil,tp,handarc)
    local train=g1:GetFirst()
    if not train then return end
    Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
    local g2=Duel.SelectMatchingCard(tp,s.dragonpick,tp,LOCATION_DECK,0,1,1,train,tp,train,handarc)
    local dragon=g2:GetFirst()
    if not dragon then return end
    g1:Merge(g2)
    if Duel.SendtoGrave(g1,REASON_EFFECT)~=2
        or not train:IsLocation(LOCATION_GRAVE) or not dragon:IsLocation(LOCATION_GRAVE) then return end
    Duel.BreakEffect()
    local hg=s.selectreturn(e,tp)
    if not hg or #hg==0 then return end
    -- Count cards actually returned to the Main Deck, not the initial selection.
    if Duel.SendtoDeck(hg,tp,SEQ_DECKSHUFFLE,REASON_EFFECT)<=0 then return end
    local n=hg:FilterCount(Card.IsLocation,nil,LOCATION_DECK)
    if n<=0 then return end
    Duel.BreakEffect()
    if not Duel.IsExistingMatchingCard(s.search,tp,LOCATION_DECK,0,1,nil) then return end
    Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
    local first=Duel.SelectMatchingCard(tp,s.search,tp,LOCATION_DECK,0,1,1,nil)
    if #first~=1 or Duel.SendtoHand(first,nil,REASON_EFFECT)~=1 then return end
    if not first:GetFirst():IsLocation(LOCATION_HAND) then return end
    Duel.ConfirmCards(1-tp,first)
    -- Optional exact-N recovery, mixed freely between both archetypes and
    -- both locations. The first added card is already in the hand.
    local f=aux.NecroValleyFilter(s.search)
    if not Duel.IsExistingMatchingCard(f,tp,LOCATION_DECK|LOCATION_GRAVE,0,n,nil) then return end
    if not Duel.SelectYesNo(tp,aux.Stringid(id,1)) then return end
    Duel.BreakEffect()
    Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
    local extra=Duel.SelectMatchingCard(tp,f,tp,LOCATION_DECK|LOCATION_GRAVE,0,n,n,nil)
    if #extra==n and Duel.SendtoHand(extra,nil,REASON_EFFECT)>0 then
        local added=extra:Filter(Card.IsLocation,nil,LOCATION_HAND)
        if #added>0 then Duel.ConfirmCards(1-tp,added) end
    end
end

function s.gyoptions(tp)
    return Duel.IsExistingMatchingCard(s.dragon_search,tp,LOCATION_DECK,0,1,nil),
        Duel.IsExistingMatchingCard(s.train_grave,tp,LOCATION_DECK,0,1,nil)
end
function s.gycon(e,tp,eg,ep,ev,re,r,rp)
    local turn=Duel.GetTurnCount()
    if Duel.GetTurnPlayer()~=tp or Duel.GetCurrentPhase()~=PHASE_DRAW
        or turn==1 or Duel.GetDrawCount(tp)<=0 or s.predraw_turn[tp]==turn then return false end
    local a,b=s.gyoptions(tp)
    return a or b
end
function s.gyop(e,tp,eg,ep,ev,re,r,rp)
    local c=e:GetHandler()
    if not c:IsLocation(LOCATION_GRAVE) or not s.gycon(e,tp,eg,ep,ev,re,r,rp) then return end
    local a,b=s.gyoptions(tp)
    if not (a or b) then return end
    -- Only one prompt per normal-draw window, even with several copies.
    s.predraw_turn[tp]=Duel.GetTurnCount()
    if not Duel.SelectYesNo(tp,aux.Stringid(id,2)) then return end
    Duel.Hint(HINT_CARD,0,id)
    local add=a
    if a and b then
        add=Duel.SelectOption(tp,aux.Stringid(id,3),aux.Stringid(id,4))==0
    end
    if add then
        Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
        local g=Duel.SelectMatchingCard(tp,s.dragon_search,tp,LOCATION_DECK,0,1,1,nil)
        if #g>0 and Duel.SendtoHand(g,nil,REASON_EFFECT)>0 then
            Duel.ConfirmCards(1-tp,g)
        end
    else
        Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
        local g=Duel.SelectMatchingCard(tp,s.train_grave,tp,LOCATION_DECK,0,1,1,nil)
        if #g>0 then Duel.SendtoGrave(g,REASON_EFFECT) end
    end
    -- Deliberately do not call Duel.Draw or change the number of normal draws.
end
