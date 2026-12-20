--Adaptrain Poralidad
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
	--Send 3 random Adaptagon monsters from your Deck to the GY, then optionally apply effects.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_TOGRAVE|CATEGORY_SPECIAL_SUMMON|CATEGORY_POSITION)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(UNNEGATABLE)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	A.register(c,e1)
	--Once per turn, add this card from your GY to your hand.
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,7))
	e2:SetCategory(CATEGORY_TOHAND)
	e2:SetType(EFFECT_TYPE_IGNITION)
	e2:SetRange(LOCATION_GRAVE)
	e2:SetProperty(UNNEGATABLE)
	e2:SetCountLimit(1,id)
	e2:SetTarget(s.thtg)
	e2:SetOperation(s.thop)
	A.register(c,e2)
end
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.tgfilter(c)
	return s.isdragon(c) and c:IsMonster() and c:IsAbleToGrave()
end
function s.trainfilter(c)
	return c:IsFaceup() and c:IsMonster() and s.istrain(c)
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(s.tgfilter,tp,LOCATION_DECK,0,3,nil) end
	Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,nil,3,tp,LOCATION_DECK)
	Duel.SetPossibleOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,
		LOCATION_SZONE|LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE)
	Duel.SetPossibleOperationInfo(0,CATEGORY_POSITION,nil,1,PLAYER_ALL,LOCATION_MZONE)
end
function s.szonefilter(c,e,tp)
	--A monster currently in the Spell & Trap Zone is often treated as a Spell Card.
	--Check its original monster type instead of Card.IsMonster.
	return c:IsFaceup() and c:IsOriginalType(TYPE_MONSTER) and s.istrain(c)
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.spfilter(c,e,tp)
	return c:IsMonster() and s.istrain(c)
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.hasoverlay(c)
	return c:GetOverlayCount()>0
end
function s.getmaterials(tp)
	local g=Group.CreateGroup()
	local og=Duel.GetMatchingGroup(s.hasoverlay,tp,0,LOCATION_ONFIELD,nil)
	for tc in aux.Next(og) do
		g:Merge(tc:GetOverlayGroup())
	end
	return g
end
function s.facedown(c)
	return c:IsPosition(POS_FACEDOWN_DEFENSE)
end
function s.optionavailable(i,e,tp)
	if i==1 then
		return #s.getmaterials(tp)>0
	elseif i==2 then
		return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
			and Duel.IsExistingMatchingCard(s.szonefilter,tp,LOCATION_SZONE,0,1,nil,e,tp)
	elseif i==3 then
		return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
			and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),tp,
				LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp)
	elseif i==4 then
		return Duel.IsExistingMatchingCard(s.facedown,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
	end
	return false
end
function s.applicable(e,tp,used)
	local ids,descs={},{}
	for i=1,4 do
		if not used[i] and s.optionavailable(i,e,tp) then
			ids[#ids+1]=i
			descs[#descs+1]=aux.Stringid(id,i)
		end
	end
	return ids,descs
end
function s.apply(i,e,tp)
	if i==1 then
		--Detach every material from every opposing card that has materials.
		local g=s.getmaterials(tp)
		if #g>0 then Duel.SendtoGrave(g,REASON_EFFECT) end
	elseif i==2 or i==3 then
		if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
		local loc=i==2 and LOCATION_SZONE or (LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE)
		local f=i==2 and s.szonefilter or aux.NecroValleyFilter(s.spfilter)
		if not Duel.IsExistingMatchingCard(f,tp,loc,0,1,nil,e,tp) then return end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local sc=Duel.SelectMatchingCard(tp,f,tp,loc,0,1,1,nil,e,tp):GetFirst()
		if sc then Duel.SpecialSummon(sc,0,tp,tp,false,false,POS_FACEUP) end
	elseif i==4 then
		--Change all face-down Defense Position monsters on either side to face-up Attack Position.
		local g=Duel.GetMatchingGroup(s.facedown,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
		if #g>0 then Duel.ChangePosition(g,POS_FACEUP_ATTACK) end
	end
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(s.tgfilter,tp,LOCATION_DECK,0,nil)
	if #g<3 then return end
	local rg=g:RandomSelect(tp,3)
	Duel.SendtoGrave(rg,REASON_EFFECT)
	--All three randomly chosen monsters must actually reach the GY for the optional follow-up.
	if rg:FilterCount(Card.IsLocation,nil,LOCATION_GRAVE)~=3 then return end
	if not Duel.IsExistingMatchingCard(s.trainfilter,tp,LOCATION_MZONE,0,1,nil) then return end
	--Compare the number of cards controlled at resolution, after the initial send.
	--Once eligible, the second option stays available even if the first Summons a monster.
	local max=1
	if Duel.GetFieldGroupCount(tp,0,LOCATION_ONFIELD)>Duel.GetFieldGroupCount(tp,LOCATION_ONFIELD,0) then
		max=2
	end
	local used={}
	for n=1,max do
		local ids,descs=s.applicable(e,tp,used)
		if #ids==0 then break end
		if not Duel.SelectYesNo(tp,aux.Stringid(id,n==1 and 5 or 6)) then break end
		local i=ids[Duel.SelectOption(tp,table.unpack(descs))+1]
		if not i then break end
		used[i]=true
		Duel.BreakEffect()
		s.apply(i,e,tp)
	end
end
function s.thtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return e:GetHandler():IsAbleToHand() end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,e:GetHandler(),1,tp,LOCATION_GRAVE)
end
function s.thop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsRelateToEffect(e) and c:IsLocation(LOCATION_GRAVE) then
		Duel.SendtoHand(c,nil,REASON_EFFECT)
	end
end
