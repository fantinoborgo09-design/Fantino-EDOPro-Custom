--Adaptrain Holomotora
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
-- Los demás scripts consultan esta misma tabla, sin importar el orden de carga.
if not A.registerTrainMonster then
	local monsters={
		[660100]=true,[660101]=true,[660102]=true,[660103]=true,[660104]=true,[660105]=true,
		[660130]=true,[660131]=true,[660132]=true,[660133]=true,[660135]=true,[660136]=true
	}
	local previous=A.istrain
	function A.istrain(c)
		if not c then return false end
		local n=c:GetOriginalCode()
		if monsters[n] then return (c:GetOriginalType()&TYPE_MONSTER)~=0 end
		if n>=660106 and n<=660118 then return false end
		return previous(c)
	end
	function A.registerTrainMonster(c,code)
		if not monsters[code] or c:GetOriginalCode()~=code or (c:GetOriginalType()&TYPE_MONSTER)==0 then return end
		local setcode=0x660
		if c.IsOriginalSetCard and c:IsOriginalSetCard(setcode) then return end
		if c.IsSetCard and c:IsSetCard(setcode) then return end
		if c.AddSetcodesRule then
			c:AddSetcodesRule(code,false,setcode)
			return
		end
		local rule=Effect.CreateEffect(c)
		rule:SetType(EFFECT_TYPE_SINGLE)
		rule:SetCode(EFFECT_ADD_SETCODE)
		rule:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
		rule:SetValue(setcode)
		c:RegisterEffect(rule)
	end
end
local SET_ADAPTRAIN=0x660
local SET_ADAPTAGON=0x661
local SUMMON_FLAG=66013001
local COPY_FLAG=66013002
local COPY_MODE="accumulate_attributes" --retain effects and add attributes
local COPY_RESET=RESET_EVENT|RESETS_STANDARD
s.copies=setmetatable({},{__mode="k"})

function s.initial_effect(c)
	A.registerTrainMonster(c,id)
	c:EnableReviveLimit()
	Link.AddProcedure(c,s.matfilter,1,1)
	--Its Special Summon cannot be negated.
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	A.register(c,e0)
	--Record the turn of a successful Summon, for copied Adaptrain protections.
	local es=Effect.CreateEffect(c)
	es:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_CONTINUOUS)
	es:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	es:SetCode(EVENT_SPSUMMON_SUCCESS)
	es:SetOperation(s.summonmark)
	A.register(c,es)
	--Send an Adaptrain monster from the hand or Deck; gain its effects and attribute.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_TOGRAVE)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCountLimit(1)
	e1:SetCost(s.copycost)
	e1:SetOperation(s.copyop)
	A.register(c,e1)
	--Send an equipped Adaptagon to the GY; Special Summon an Adaptrain.
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e2:SetType(EFFECT_TYPE_IGNITION)
	e2:SetRange(LOCATION_MZONE)
	e2:SetCountLimit(1)
	e2:SetCost(s.spcost)
	e2:SetTarget(s.sptg)
	e2:SetOperation(s.spop)
	A.register(c,e2)
	--Protect this card itself if it is a Machine in a Main Monster Zone.
	--Do not make it immune to negation just because it is in an Extra Monster Zone.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_CANNOT_DISABLE)
	e3:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE)
	e3:SetRange(LOCATION_MZONE)
	e3:SetCondition(function(e) return s.mainmachine(nil,e:GetHandler()) end)
	A.register(c,e3)
	--Machine monsters in YOUR Main Monster Zones cannot have their effects negated.
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_FIELD)
	e4:SetCode(EFFECT_CANNOT_DISABLE)
	e4:SetRange(LOCATION_MZONE)
	e4:SetTargetRange(LOCATION_MZONE,0)
	e4:SetTarget(s.mainmachine)
	A.register(c,e4)
	--Protect their activated effects and their activations as well.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD)
	e5:SetCode(EFFECT_CANNOT_DISEFFECT)
	e5:SetRange(LOCATION_MZONE)
	e5:SetValue(s.chainfilter)
	A.register(c,e5)
	local e6=e5:Clone()
	e6:SetCode(EFFECT_CANNOT_INACTIVATE)
	A.register(c,e6)
	A.bindProcedures(c)
end

s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.matfilter(c,lc,stype,tp)
	if not (s.istrain(c) or s.isdragon(c)) then return false end
	local V=aux.AdaptagonVirtual
	if V and V.linktarget(c) then
		return V.linkmaterialallowed and V.linkmaterialallowed(c,tp) or false
	end
	return true
end
function s.mainmachine(e,c)
	return c:IsFaceup() and c:IsLocation(LOCATION_MZONE)
		and c:GetSequence()<5 and c:IsRace(RACE_MACHINE)
end
function s.chainfilter(e,ct)
	--Use the triggering zone/race/controller rather than the monster's current
	--location: a monster may leave its zone as its activation cost.
	local re,p,loc,seq,race=Duel.GetChainInfo(ct,
		CHAININFO_TRIGGERING_EFFECT,CHAININFO_TRIGGERING_CONTROLER,
		CHAININFO_TRIGGERING_LOCATION,CHAININFO_TRIGGERING_SEQUENCE,
		CHAININFO_TRIGGERING_RACE)
	return re~=nil and re:IsMonsterEffect()
		and p==e:GetHandlerPlayer() and loc~=nil and (loc&LOCATION_MZONE)~=0
		and seq~=nil and seq>=0 and seq<5 and race~=nil and (race&RACE_MACHINE)~=0
end
function s.summonmark(e,tp,eg,ep,ev,re,r,rp)
	e:GetHandler():RegisterFlagEffect(SUMMON_FLAG,
		RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1)
end

function s.copyfilter(c)
	return s.istrain(c) and c:IsMonster()
		and not c:IsCode(id) and c:IsAbleToGraveAsCost()
end
function s.copycost(e,tp,eg,ep,ev,re,r,rp,chk)
	local loc=LOCATION_HAND|LOCATION_DECK
	if chk==0 then return Duel.IsExistingMatchingCard(s.copyfilter,tp,loc,0,1,nil) end
	e:SetLabel(0,0,0)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local tc=Duel.SelectMatchingCard(tp,s.copyfilter,tp,loc,0,1,1,nil):GetFirst()
	if not tc then return end
	local code,attr,typ=tc:GetOriginalCode(),tc:GetOriginalAttribute(),tc:GetOriginalType()
	if Duel.SendtoGrave(tc,REASON_COST)>0 and tc:IsLocation(LOCATION_GRAVE) then
		e:SetLabel(code,attr,typ)
	end
end
function s.copystate(c)
	local st=s.copies[c]
	if c:GetFlagEffect(COPY_FLAG)==0 or not st then
		st={effects={},attrs={},attr_effect=nil}
		s.copies[c]=st
		c:RegisterFlagEffect(COPY_FLAG,COPY_RESET,0,1)
	end
	return st
end
function s.copyop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local code,attr,typ=e:GetLabel()
	if code==0 or not c:IsRelateToEffect(e) or not c:IsFaceup()
		or not c:IsLocation(LOCATION_MZONE) then return end
	local st=s.copystate(c)
	--Use the engine's native effect copying. Original effects on Holomotora
	--are not replaced; copied effects have no End Phase reset.
	if COPY_MODE=="replace_all" then
		for _,cid in pairs(st.effects) do c:ResetEffect(cid,RESET_COPY) end
		st.effects={}
	end
	if not st.effects[code] and (typ&TYPE_EFFECT)~=0 then
		local oldops={}
		if code>=660100 and code<=660105 and Card.GetOwnEffects then
			for _,ce in ipairs({c:GetOwnEffects()}) do
				if ce:GetCode()==EVENT_CHAIN_SOLVING and ce:GetOperation() then
					oldops[ce:GetOperation()]=true
				end
			end
		end
		local cid=c:CopyEffect(code,COPY_RESET,1)
		if type(cid)=="number" and cid>=0 then
			st.effects[code]=cid
			--The six original trains' swap effect must also work with an Extra Deck monster.
			if code>=660100 and code<=660105 then s.adaptcopyswap(c,code,oldops) end
		end
	end
	if code>=660100 and code<=660105 and c:GetFlagEffect(SUMMON_FLAG)>0
		and c:GetFlagEffect(code)==0 then
		c:RegisterFlagEffect(code,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1)
	end
	if attr==0 then return end
	local ea=Effect.CreateEffect(c)
	ea:SetType(EFFECT_TYPE_SINGLE)
	ea:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	ea:SetRange(LOCATION_MZONE)
	ea:SetReset(COPY_RESET)
	ea:SetValue(attr)
	if COPY_MODE=="accumulate_attributes" then
		if st.attrs[attr] then return end
		ea:SetCode(EFFECT_ADD_ATTRIBUTE)
		st.attrs[attr]=true
	else
		if st.attr_effect then st.attr_effect:Reset() end
		ea:SetCode(EFFECT_CHANGE_ATTRIBUTE)
		st.attr_effect=ea
	end
	A.register(c,ea)
end

--Keep the copied swapping effect functional on a Link Monster. A Link
--returns to the Extra Deck instead of the hand; use that legal destination
--and then carry out the original train's replacement Summon.
local SWAP_EXCLUDE={
	[660100]=ATTRIBUTE_WIND,[660101]=ATTRIBUTE_WATER,[660102]=ATTRIBUTE_FIRE,
	[660103]=ATTRIBUTE_EARTH,[660104]=ATTRIBUTE_LIGHT,[660105]=ATTRIBUTE_LIGHT
}
function s.adaptcopyswap(c,code,oldops)
	if not Card.GetOwnEffects then return end
	for _,ce in ipairs({c:GetOwnEffects()}) do
		if ce:GetCode()==EVENT_CHAIN_SOLVING and not oldops[ce:GetOperation()]
			and (ce:GetType()&EFFECT_TYPE_CONTINUOUS)~=0 then
			local attr=SWAP_EXCLUDE[code]
			local con=function(e,tp,eg,ep,ev,re,r,rp)
				return s.swapcon(e,tp,eg,ep,ev,re,r,rp,attr)
			end
			local op=function(e,tp,eg,ep,ev,re,r,rp)
				s.swapop(e,tp,eg,ep,ev,re,r,rp,attr,code)
			end
			ce:SetCondition(con)
			ce:SetOperation(op)
		end
	end
end
function s.equipgroup(c)
	local V=aux.AdaptagonVirtual
	if V and V.group then return V.group(c) end
	return c:GetEquipGroup()
end
function s.swapfilter(c,e,tp,attr)
	return s.istrain(c) and c:IsMonster() and not c:IsAttribute(attr)
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.swapcon(e,tp,eg,ep,ev,re,r,rp,attr)
	local c=e:GetHandler()
	return re and re:IsActivated() and re:GetHandler()~=c and c:IsFaceup()
		and #s.equipgroup(c)==0 and c:IsAbleToDeck() and Duel.GetMZoneCount(tp,c)>0
		and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.swapfilter),tp,
			LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp,attr)
end
function s.swapop(e,tp,eg,ep,ev,re,r,rp,attr,code)
	local c=e:GetHandler()
	if not s.swapcon(e,tp,eg,ep,ev,re,r,rp,attr)
		or not Duel.SelectEffectYesNo(tp,c,aux.Stringid(code,0)) then return end
	Duel.Hint(HINT_CARD,0,code)
	if Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)==0
		or not c:IsLocation(LOCATION_EXTRA) then return end
	local ge=Effect.CreateEffect(c)
	ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
	ge:SetCode(EVENT_CHAIN_SOLVED)
	ge:SetLabel(ev,attr)
	ge:SetCondition(s.swapaftercon)
	ge:SetOperation(s.swapafterop)
	ge:SetReset(RESET_CHAIN)
	A.regduel(ge,tp)
end
function s.swapaftercon(e,tp,eg,ep,ev,re,r,rp)
	local n=e:GetLabel()
	return n==ev
end
function s.swapafterop(e,tp,eg,ep,ev,re,r,rp)
	local _,attr=e:GetLabel()
	if Duel.GetLocationCount(tp,LOCATION_MZONE)>0 then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.swapfilter),tp,
			LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil,e,tp,attr)
		if #g>0 then Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP) end
	end
	e:Reset()
end

--The cost accepts both native Equip Cards and linked Adaptagons in a Monster
--Zone, including an Adaptagon equipped from the opponent's Spell/Trap Zone.
function s.spcostfilter(c,tp)
	if not s.isdragon(c) or (c:GetOriginalType()&TYPE_MONSTER)==0
		or not c:IsAbleToGraveAsCost() then return false end
	return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		or (c:IsControler(tp) and c:IsLocation(LOCATION_MZONE)
			and c:GetSequence()<5 and Duel.GetMZoneCount(tp,c)>0)
end
function s.spcost(e,tp,eg,ep,ev,re,r,rp,chk)
	local g=s.equipgroup(e:GetHandler()):Filter(s.spcostfilter,nil,tp)
	if chk==0 then return #g>0 end
	e:SetLabel(0)
	if #g==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local tc=g:Select(tp,1,1,nil):GetFirst()
	if tc and Duel.SendtoGrave(tc,REASON_COST)>0 and tc:IsLocation(LOCATION_GRAVE) then
		e:SetLabel(1)
	end
end
function s.spfilter(c,e,tp)
	return s.istrain(c) and c:IsMonster()
		and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP)
end
function s.sptg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(aux.NecroValleyFilter(s.spfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK|LOCATION_GRAVE)
end
function s.spop(e,tp,eg,ep,ev,re,r,rp)
	if e:GetLabel()~=1 or Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(s.spfilter),
		tp,LOCATION_DECK|LOCATION_GRAVE,0,1,1,nil,e,tp)
	if #g>0 then Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP) end
end
