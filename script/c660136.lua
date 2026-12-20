--Meta-Adaptrainesis Zeromega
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
local ATTR_FLAG=66013601
local EQUIP_FLAG=66013602
local SEARCH_USED=66019901
local FORCED_ATTACK_USED=66011801
local ST_LOCK=66010901
local CHAIN_LOCK=66011701
local SIX_ATTRIBUTES=ATTRIBUTE_WIND|ATTRIBUTE_FIRE|ATTRIBUTE_EARTH|ATTRIBUTE_WATER|ATTRIBUTE_LIGHT|ATTRIBUTE_DARK
local virtual={}
s.states=setmetatable({},{__mode="k"})
s.phases=setmetatable({},{__mode="k"})
s.listed_series={SET_ADAPTRAIN,SET_ADAPTAGON}
--The original name need not start with "Adaptrain": the CDB setcode is 0x660.
--Resolve the shared virtual-equipment helper dynamically, regardless of load order.
local V={}
function V.target(c)
	local v=aux.AdaptagonVirtual
	if v and v.target then return v.target(c) end
	if c and c:IsLocation(LOCATION_SZONE) then return c:GetEquipTarget() end
end
function V.group(c)
	local v=aux.AdaptagonVirtual
	if v and v.group then return v.group(c) end
	return c:GetEquipGroup()
end
function V.register(c,ef,list)
	local v=aux.AdaptagonVirtual
	if v and v.register then return v.register(c,ef,list) end
	A.register(c,ef)
	list[#list+1]=ef
end
function V.linktarget(c)
	local v=aux.AdaptagonVirtual
	return v and v.linktarget and v.linktarget(c)
end

-- While a face-up, non-negated Zeromega grants this private player effect,
-- only that player's Adaptagon effects gain the native immunity-bypass flag.
-- This extends the shared registration helpers without replacing other scripts.
local BYPASS=66013699
function s.install_bypass()
	if A.ZeromegaBypass then return end
	local B={added=setmetatable({},{__mode="k"}),
		actor=setmetatable({},{__mode="k"}),globals=setmetatable({},{__mode="k"})}
	A.ZeromegaBypass=B
	local flag=EFFECT_FLAG_IGNORE_IMMUNE
	function B.enabled(tp)
		return (tp==0 or tp==1) and not not Duel.IsPlayerAffectedByEffect(tp,BYPASS)
	end
	function B.origin(e)
		local owner=e:GetOwner()
		return owner and A.isdragon(owner) and owner or nil
	end
	function B.eligible(e)
		-- These are not effects applied to an affected monster.
		local code=e:GetCode()
		return code~=EVENT_ADJUST and code~=EFFECT_EQUIP_LIMIT
			and code~=EFFECT_UNION_STATUS and code~=EFFECT_SPSUMMON_PROC
			and code~=EFFECT_SPSUMMON_CONDITION and code~=EFFECT_FUSION_MATERIAL
	end
	function B.sync(e,owner,tp)
		if not owner or not B.eligible(e) then return end
		local p,p2=e:GetProperty()
		-- Garras de Tormenta already uses IGNORE_IMMUNE on its targeting
		-- protection in the original script. Preserve that native flag.
		-- All other flags on the 13 original Adaptagons may be inherited
		-- from a dynamically cloned effect; remember them as temporary.
		local n=owner:GetOriginalCode()
		local native=(p&flag)~=0 and not B.added[e]
			and (e:GetCode()==EFFECT_CANNOT_BE_EFFECT_TARGET
				or n<660106 or n>660118)
		if native then return end
		if B.enabled(tp) then
			B.added[e]=true
			B.ever=true
			if (p&flag)==0 then e:SetProperty(p|flag,p2 or 0) end
		elseif (p&flag)~=0 then
			e:SetProperty(p&(~flag),p2 or 0)
			B.added[e]=nil
		else
			B.added[e]=nil
		end
	end
	-- Apply before registering any new effect on another card. This is
	-- essential for Alas's negation and Nucleo's ATK/DEF modification.
	local oldregister=A.register
	A.register=function(c,e,...)
		local owner=B.origin(e)
		if owner then
			local tp=owner:GetControler()
			if owner~=c then B.actor[e]=tp end
			B.sync(e,owner,tp)
		end
		return oldregister(c,e,...)
	end
	local oldregduel=A.regduel
	A.regduel=function(e,tp,...)
		local owner=B.origin(e)
		if owner and B.eligible(e) then
			B.sync(e,owner,tp)
			-- The actual Adaptagon duel-level negation effects only last
			-- until the end of the current Battle Phase.
			local code=e:GetCode()
			if code==EFFECT_DISABLE or code==EFFECT_DISABLE_EFFECT or code==EVENT_CHAIN_SOLVING then
				B.globals[e]={player=tp,turn=Duel.GetTurnCount()}
			end
		end
		return oldregduel(e,tp,...)
	end
	function B.refresh()
		if B.adjusting or not (B.ever or B.enabled(0) or B.enabled(1)) then return end
		B.adjusting=true
		-- Scan all live effects, including any registered before this script
		-- was initialized. Effects on other monsters retain their origin.
		local loc=LOCATION_ONFIELD|LOCATION_HAND|LOCATION_DECK|LOCATION_GRAVE|LOCATION_REMOVED|LOCATION_EXTRA
		local g=Duel.GetMatchingGroup(function(c) return c.GetOwnEffects~=nil end,0,loc,loc,nil)
		for tc in aux.Next(g) do
			for _,ef in ipairs({tc:GetOwnEffects()}) do
				local owner=B.origin(ef)
				if owner then
					local tp=B.actor[ef]
					if tp==nil then tp=owner:GetControler() end
					B.sync(ef,owner,tp)
				end
			end
		end
		-- Refresh the temporary, duel-registered negations while their
		-- Battle Phase duration is still valid. Do not retain expired effects.
		local turn,phase=Duel.GetTurnCount(),Duel.GetCurrentPhase()
		local battle=(phase&(PHASE_BATTLE_START|PHASE_BATTLE_STEP|PHASE_DAMAGE|PHASE_DAMAGE_CAL|PHASE_BATTLE))~=0
		for ef,info in pairs(B.globals) do
			if info.turn~=turn or not battle then B.globals[ef]=nil
			else
				local ok=pcall(function()
					local owner=B.origin(ef)
					if owner then B.sync(ef,owner,info.player) end
				end)
				if not ok then B.globals[ef]=nil end
			end
		end
		B.adjusting=false
	end
end

function s.initial_effect(c)
	A.registerTrainMonster(c,id)
	s.install_bypass()
	c:EnableReviveLimit()
	Xyz.AddProcedure(c,s.matfilter,12,2)
	s.installpre(c)
	--Special Summons performed by an outside card effect may bypass the Xyz procedure.
	--A continuous (non-chain) Summon-success callback provides the fallback.
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_CONTINUOUS)
	e0:SetCode(EVENT_SPSUMMON_SUCCESS)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e0:SetOperation(s.aftersp)
	A.register(c,e0)
	--Once while this Xyz Summoned monster remains face-up, equip one Adaptagon.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_EQUIP)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCondition(s.eqcon)
	e1:SetCost(s.eqcost)
	e1:SetTarget(s.eqtg)
	e1:SetOperation(s.eqop)
	A.register(c,e1)
	-- Keep the original Ignition timing on your turn. Both versions pay
	-- the same cost and share the one-use flag for this face-up Xyz.
	local e1q=e1:Clone()
	e1q:SetType(EFFECT_TYPE_QUICK_O)
	e1q:SetHintTiming(0,TIMING_MAIN_END|TIMINGS_CHECK_MONSTER_E)
	e1q:SetCondition(function(e,tp) return s.rivalturn(e,tp) and s.eqcon(e) end)
	A.register(c,e1q)
	--All cards equipped to Zeromega are unaffected by opponent effects.
	--Native and virtual equipment both qualify, in either player's zone.
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_IMMUNE_EFFECT)
	e2:SetRange(LOCATION_MZONE)
	e2:SetTargetRange(LOCATION_SZONE|LOCATION_MZONE,LOCATION_SZONE|LOCATION_MZONE)
	e2:SetTarget(s.immtg)
	e2:SetValue(s.immval)
	A.register(c,e2)
	--Once per turn, detach ALL materials to gain all six Attributes for the duel.
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(aux.Stringid(id,1))
	e3:SetType(EFFECT_TYPE_IGNITION)
	e3:SetCode(EVENT_FREE_CHAIN)
	e3:SetRange(LOCATION_MZONE)
	-- A single limit per copy per turn, even if control changes.
	e3:SetCountLimit(1,0,EFFECT_COUNT_CODE_SINGLE)
	e3:SetCost(s.attcost)
	e3:SetOperation(s.attop)
	A.register(c,e3)
	local e3q=e3:Clone()
	e3q:SetType(EFFECT_TYPE_QUICK_O)
	e3q:SetHintTiming(0,TIMING_MAIN_END|TIMINGS_CHECK_MONSTER_E)
	e3q:SetCondition(s.rivalturn)
	A.register(c,e3q)
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_SINGLE)
	e4:SetProperty(EFFECT_FLAG_SINGLE_RANGE|EFFECT_FLAG_CANNOT_DISABLE)
	e4:SetCode(EFFECT_CHANGE_ATTRIBUTE)
	e4:SetRange(LOCATION_MZONE)
	e4:SetCondition(s.attcon)
	e4:SetValue(SIX_ATTRIBUTES)
	A.register(c,e4)
	--Your Adaptagon effects can affect cards unaffected by card effects.
	--An ordinary continuous player effect: it ceases if Zeromega is negated or leaves.
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD)
	e5:SetCode(BYPASS)
	e5:SetRange(LOCATION_MZONE)
	e5:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e5:SetTargetRange(1,0)
	e5:SetValue(1)
	A.register(c,e5)
	--Update only when the underlying GY or equip relationship changes.
	aux.GlobalCheck(s,function()
		s.install_virtual_guards()
		local ge=Effect.CreateEffect(c)
		ge:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
		ge:SetCode(EVENT_ADJUST)
		ge:SetOperation(s.copyadjust)
		A.regduel(ge,0)
		for _,phase in ipairs({PHASE_DRAW,PHASE_STANDBY,PHASE_MAIN1,PHASE_BATTLE_START,PHASE_MAIN2,PHASE_END}) do
			local gp=Effect.CreateEffect(c)
			gp:SetType(EFFECT_TYPE_FIELD|EFFECT_TYPE_CONTINUOUS)
			gp:SetCode(EVENT_PHASE_START+phase)
			gp:SetOperation(s.phase_refresh)
			A.regduel(gp,0)
		end
	end)
	A.bindProcedures(c)
end

function s.istrain(c)
	return A.istrain(c)
end
function s.isdragon(c)
	return A.isdragon(c)
end
function s.protecteddragon(c)
	return c and (s.isdragon(c) or c:IsOriginalSetCard(SET_ADAPTAGON)
		or (c:GetOriginalCode()>=660106 and c:GetOriginalCode()<=660118))
end
function s.matfilter(c)
	return c:IsMonster() and s.istrain(c) and not V.linktarget(c)
end
function s.phase()
	local p=Duel.GetCurrentPhase()
	--Battle Steps belong to the Battle Phase, rather than separate Main Phases.
	if (p&(PHASE_BATTLE_START|PHASE_BATTLE_STEP|PHASE_DAMAGE|PHASE_DAMAGE_CAL|PHASE_BATTLE))~=0 then
		return PHASE_BATTLE
	end
	return p
end

--Absolute phase negation: the opponent's cards cannot hide behind immunity
--or their own anti-negation flags. Only the current phase is affected.
s.phase_locks={}
s.phase_stripped=setmetatable({},{__mode="k"})
s.phase_wrapped=setmetatable({},{__mode="k"})
local PHASE_PROTECTIONS={
	[EFFECT_CANNOT_DISABLE]=true,
	[EFFECT_CANNOT_DISEFFECT]=true,
	[EFFECT_CANNOT_INACTIVATE]=true
}
local PHASE_BITS=EFFECT_FLAG_CANNOT_DISABLE
	|(EFFECT_FLAG_CANNOT_NEGATE or 0)|(EFFECT_FLAG_CANNOT_INACTIVATE or 0)
-- These are summon/equip/material rules, not effects to negate on the field.
local PHASE_RULES={}
for _,name in ipairs({
	"EFFECT_SPSUMMON_PROC","EFFECT_SPSUMMON_PROC_G","EFFECT_SPSUMMON_CONDITION",
	"EFFECT_SUMMON_PROC","EFFECT_SUMMON_PROC_G","EFFECT_LIMIT_SUMMON_PROC",
	"EFFECT_SET_PROC","EFFECT_SET_PROC_G","EFFECT_LIMIT_SET_PROC",
	"EFFECT_REVIVE_LIMIT","EFFECT_EQUIP_LIMIT","EFFECT_UNION_STATUS",
	"EFFECT_FUSION_MATERIAL","EFFECT_SYNCHRO_MATERIAL","EFFECT_XYZ_MATERIAL",
	"EFFECT_LINK_MATERIAL","EFFECT_MATERIAL_CHECK","EFFECT_CANNOT_BE_MATERIAL",
	"EFFECT_CANNOT_BE_FUSION_MATERIAL","EFFECT_CANNOT_BE_SYNCHRO_MATERIAL",
	"EFFECT_CANNOT_BE_XYZ_MATERIAL","EFFECT_CANNOT_BE_LINK_MATERIAL",
	"EFFECT_CANNOT_BE_RITUAL_MATERIAL","EFFECT_UNIQUE_CHECK",
	"EFFECT_ADD_SETCODE","EFFECT_CHANGE_CODE","EFFECT_ADD_CODE",
	"EFFECT_CANNOT_DISABLE_SUMMON","EFFECT_CANNOT_DISABLE_SPSUMMON",
	"EFFECT_CANNOT_DISABLE_FLIP_SUMMON"
}) do
	local code=_G[name]
	if type(code)=="number" then PHASE_RULES[code]=true end
end
function s.phaseactive(tp)
	local data=s.phase_locks[tp]
	return data~=nil and data.turn==Duel.GetTurnCount() and data.phase==s.phase()
end
function s.phasevictim(tc)
	if not tc or not tc:IsLocation(LOCATION_ONFIELD) then return false end
	local tp=tc:GetControler()
	if tp~=0 and tp~=1 then return false end
	-- Your own cards remain exempt even if placed in the opponent's zones.
	return tc:GetOwner()~=1-tp and s.phaseactive(1-tp)
end
function s.phasenegtg(e,tc)
	local tp=e:GetLabel()
	return tc:IsControler(1-tp) and tc:GetOwner()~=tp
end
function s.phaseprotectedcard(e)
	local c=e:GetHandler()
	if not c then return nil end
	local t=e:GetType()
	if (t&EFFECT_TYPE_EQUIP)~=0 then return c:GetEquipTarget() end
	if EFFECT_TYPE_XMATERIAL and (t&EFFECT_TYPE_XMATERIAL)~=0 then
		return c:GetOverlayTarget() or c
	end
	return c
end
-- Exempt only the affected opponent card from anti-negation effects. This is
-- conditional, so no protection is permanently removed or reset.
function s.phasewrap(ef)
	if s.phase_wrapped[ef] or not PHASE_PROTECTIONS[ef:GetCode()] then return end
	local t=ef:GetType()
	local p=ef:GetProperty()
	if (t&EFFECT_TYPE_FIELD)~=0 then
		-- A player-target effect is not a card-target protection.
		if (p&EFFECT_FLAG_PLAYER_TARGET)~=0 then return end
		local old=ef:GetTarget()
		ef:SetTarget(function(e,tc,...)
			if s.phasevictim(tc) then return false end
			return not old or old(e,tc,...)
		end)
	elseif (t&(EFFECT_TYPE_SINGLE|EFFECT_TYPE_EQUIP|(EFFECT_TYPE_XMATERIAL or 0)))~=0 then
		local old=ef:GetCondition()
		ef:SetCondition(function(e,...)
			if s.phasevictim(s.phaseprotectedcard(e)) then return false end
			return not old or old(e,...)
		end)
	else return end
	s.phase_wrapped[ef]=true
end
function s.phase_restore(ef,data)
	-- OR back just the bits we removed: do not overwrite unrelated flags
	-- added in the meantime (notably Adaptagon's immunity bypass).
	pcall(function()
		local p,p2=ef:GetProperty()
		ef:SetProperty(p|data.bits,p2 or 0)
	end)
	s.phase_stripped[ef]=nil
end
function s.phase_refresh()
	if s.phase_adjusting then return end
	s.phase_adjusting=true
	-- Restore as soon as the phase ends OR the card leaves the opponent's
	-- field / changes controller. Reset/expired effect handles are ignored.
	for ef,data in pairs(s.phase_stripped) do
		if not s.phasevictim(data.card) then s.phase_restore(ef,data) end
	end
	if s.phaseactive(0) or s.phaseactive(1) then
		local g=Duel.GetFieldGroup(0,LOCATION_ONFIELD,LOCATION_ONFIELD)
		-- Find all local protections plus protections granted to victims
		-- from outside the field. The wrapper never disables friendly cards.
		for tc in aux.Next(g) do
			for _,ef in ipairs({tc:GetOwnEffects()}) do s.phasewrap(ef) end
			if s.phasevictim(tc) then
				for code in pairs(PHASE_PROTECTIONS) do
					for _,ef in ipairs({tc:GetCardEffect(code)}) do s.phasewrap(ef) end
					if tc.IsHasEffect then
						for _,ef in ipairs({tc:IsHasEffect(code)}) do
							if type(ef)=="userdata" or type(ef)=="table" then s.phasewrap(ef) end
						end
					end
				end
				for _,ef in ipairs({tc:GetOwnEffects()}) do
					local owner=ef:GetOwner()
					-- Leave our own equipped/granted abilities intact.
					if ef:GetHandler()==tc and not PHASE_RULES[ef:GetCode()]
						and (not owner or owner:GetOwner()~=1-tc:GetControler()) then
						local p,p2=ef:GetProperty()
						local bits=p&PHASE_BITS
						if bits~=0 then
							local data=s.phase_stripped[ef]
							if not data then
								data={card=tc,bits=0}
								s.phase_stripped[ef]=data
							end
							data.bits=data.bits|bits
							ef:SetProperty(p&(~PHASE_BITS),p2 or 0)
						end
					end
				end
			end
		end
	end
	s.phase_adjusting=false
end

function s.lockphase(c,tp)
	local phase=s.phase()
	local turn=Duel.GetTurnCount()
	local prev=s.phases[c]
	if prev and prev.turn==turn and prev.phase==phase and prev.player==tp then return end
	s.phases[c]={turn=turn,phase=phase,player=tp}
	s.phase_locks[tp]={turn=turn,phase=phase}
	-- Prepare before the Xyz Summon procedure finishes.
	s.phase_refresh()
	Duel.Hint(HINT_CARD,0,id)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_SET_AVAILABLE|EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetTargetRange(0,LOCATION_ONFIELD)
	e1:SetLabel(tp)
	e1:SetTarget(s.phasenegtg)
	e1:SetReset(RESET_PHASE|phase)
	A.regduel(e1,tp)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_DISABLE_EFFECT)
	A.regduel(e2,tp)
	--Neither player may start a card/effect activation until the phase ends.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_CANNOT_ACTIVATE)
	e3:SetProperty(EFFECT_FLAG_PLAYER_TARGET|EFFECT_FLAG_CANNOT_DISABLE)
	e3:SetTargetRange(1,1)
	e3:SetLabel(tp)
	e3:SetValue(function(e,re) return not A.sameEffect(re,e:GetLabel()) end)
	e3:SetReset(RESET_PHASE|phase)
	A.regduel(e3,tp)
	if Duel.AdjustInstantly then Duel.AdjustInstantly() end
end
function s.installpre(c)
	--Xyz.AddProcedure registers the procedure instead of returning it.
	--Wrap its operation without replacing the normal Xyz material selection.
	local wrapped={}
	local function wrap(pe)
		if not pe or wrapped[pe] then return end
		local op=pe:GetOperation()
		if not op then return end
		wrapped[pe]=true
		pe:SetOperation(function(e,tp,eg,ep,ev,re,r,rp,...)
			s.lockphase(e:GetHandler(),tp)
			return op(e,tp,eg,ep,ev,re,r,rp,...)
		end)
	end
	local effects={}
	if c.GetOwnEffects then effects={c:GetOwnEffects()} end
	if #effects==0 then effects={c:GetCardEffect(EFFECT_SPSUMMON_PROC)} end
	for _,pe in ipairs(effects) do
		if pe:GetCode()==EFFECT_SPSUMMON_PROC then
			wrap(pe)
			--The procedure's linked checker is used by card-effect Xyz Summons.
			local chk=pe:GetLabelObject()
			if chk and chk.GetOperation then wrap(chk) end
		end
	end
end
function s.aftersp(e,tp)
	s.lockphase(e:GetHandler(),tp)
end
function s.rivalturn(e,tp)
	return Duel.GetTurnPlayer()==1-tp
end
function s.eqcon(e)
	local c=e:GetHandler()
	return c:IsSummonType(SUMMON_TYPE_XYZ) and c:GetFlagEffect(EQUIP_FLAG)==0
end
function s.eqcost(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:GetFlagEffect(EQUIP_FLAG)==0 end
	c:RegisterFlagEffect(EQUIP_FLAG,RESET_EVENT|RESETS_STANDARD,0,1)
end
function s.eqfilter(c,tp)
	return s.isdragon(c) and (c:GetOriginalType()&TYPE_MONSTER)~=0
		and not c:IsForbidden() and c:CheckUniqueOnField(tp,LOCATION_SZONE)
end
function s.eqtg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsControler(tp) and chkc:IsLocation(LOCATION_HAND|LOCATION_GRAVE)
		and s.eqfilter(chkc,tp) end
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_SZONE)>0
		and Duel.IsExistingTarget(aux.NecroValleyFilter(s.eqfilter),tp,LOCATION_HAND|LOCATION_GRAVE,0,1,nil,tp) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	local g=Duel.SelectTarget(tp,aux.NecroValleyFilter(s.eqfilter),tp,LOCATION_HAND|LOCATION_GRAVE,0,1,1,nil,tp)
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,g,1,tp,0)
end
function s.eqlimit(e,c)
	return A.faceuptrain(c)
end
function s.markunion(ec,c)
	local el=Effect.CreateEffect(ec)
	el:SetType(EFFECT_TYPE_SINGLE)
	el:SetCode(EFFECT_EQUIP_LIMIT)
	el:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	el:SetLabelObject(c)
	el:SetValue(s.eqlimit)
	el:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,el)
	local eu=Effect.CreateEffect(ec)
	eu:SetType(EFFECT_TYPE_SINGLE)
	eu:SetCode(EFFECT_UNION_STATUS)
	eu:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	eu:SetValue(1)
	eu:SetReset(RESET_EVENT|RESETS_STANDARD)
	A.register(ec,eu)
end
function s.eqop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local ec=Duel.GetFirstTarget()
	if not ec or not ec:IsRelateToEffect(e) or not c:IsRelateToEffect(e)
		or not c:IsFaceup() or not c:IsLocation(LOCATION_MZONE)
		or Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
	if Duel.Equip(tp,ec,c,true,true) then
		s.markunion(ec,c)
		Duel.EquipComplete()
		--Track the chosen Adaptagon only; other equips receive immunity, not inheritance.
		s.states[c]={gear=ec,dragon={},train={},fieldid=c:GetFieldID(),player=tp}
		s.refresh()
	end
end
function s.immtg(e,ec)
	local c=e:GetHandler()
	if ec==c or not ec:IsFaceup() then return false end
	if ec:IsLocation(LOCATION_SZONE) then return ec:GetEquipTarget()==c end
	if ec:IsLocation(LOCATION_MZONE) then return V.linktarget(ec)==c end
	return false
end
function s.immval(e,re)
	return re and re:GetOwnerPlayer()~=e:GetHandlerPlayer()
end
function s.attcost(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	local n=c:GetOverlayCount()
	if chk==0 then return n>0 and c:CheckRemoveOverlayCard(tp,n,REASON_COST) end
	c:RemoveOverlayCard(tp,n,n,REASON_COST)
end
function s.attop(e,tp)
	local c=e:GetHandler()
	--No RESET_EVENT: this particular copy remembers the change if it leaves and returns.
	if c:GetFlagEffect(ATTR_FLAG)==0 then c:RegisterFlagEffect(ATTR_FLAG,0,0,1) end
end
function s.attcon(e)
	return e:GetHandler():GetFlagEffect(ATTR_FLAG)>0
end

--Inherited effects are registered individually instead of copying entire scripts.
--This prevents duplicating all shared search/equip/move procedures.
function s.resetlist(list)
	for _,ef in ipairs(list) do ef:Reset() end
end
function s.clearstate(data)
	for _,list in pairs(data.dragon) do s.resetlist(list) end
	for _,list in pairs(data.train) do s.resetlist(list) end
	data.dragon={}
	data.train={}
end
function s.active(c,data)
	local ec=data.gear
	return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() and c:GetFieldID()==data.fieldid
		and ec and ec:IsFaceup() and ec:IsLocation(LOCATION_SZONE|LOCATION_MZONE)
		and V.target(ec)==c
end
function s.makeeffects(code,recipient)
	local list={}
	local proc=virtual[code]
	if not proc then return list end
	local function reg(ef)
		if code>=660106 and code<=660118 then V.register(recipient,ef,list)
		else A.register(recipient,ef); list[#list+1]=ef end
	end
	proc.register(recipient,reg)
	return list
end
function s.syncgroup(data,want,recipient)
	for code,list in pairs(data) do
		if not want[code] then s.resetlist(list);data[code]=nil end
	end
	for code,_ in pairs(want) do
		if not data[code] then
			if A.extraCode(code) then data[code]=A.copyExtra(want[code],recipient)
			else data[code]=s.makeeffects(code,recipient) end
		end
	end
end
function s.wantcodes(g,gearcode)
	local dragon,train={},{}
	local armor=false
	for gc in aux.Next(g) do
		local code=gc:GetOriginalCode()
		if code==660118 then armor=true end
		if code>=660106 and code<=660118 and code~=gearcode then dragon[code]=true end
	end
	--If the selected gear IS Armadura de Sellos, its own native script
	--already inherits these same abilities, so do not count them twice.
	if gearcode==660118 then return {},{} end
	if armor then
		for gc in aux.Next(g) do
			local code=gc:GetOriginalCode()
			if code>=660100 and code<=660105 then train[code]=true
			elseif A.extraCode(code) and code~=id then train[code]=gc end
		end
	end
	return dragon,train
end
function s.refresh()
	if s.adjusting then return end
	s.adjusting=true
	for c,data in pairs(s.states) do
		if not s.active(c,data) then
			s.clearstate(data)
			s.states[c]=nil
		elseif c:IsDisabled() or data.gear:IsDisabled() then
			s.clearstate(data)
		else
			local tp=data.gear:GetControler()
			if tp~=data.player then s.clearstate(data);data.player=tp end
			--Same GY convention as Armadura de Sellos: the equipped card's controller.
			local g=Duel.GetMatchingGroup(Card.IsMonster,tp,LOCATION_GRAVE,0,nil)
			local dragon,train=s.wantcodes(g,data.gear:GetOriginalCode())
			s.syncgroup(data.dragon,dragon,data.gear)
			s.syncgroup(data.train,train,c)
		end
	end
	s.adjusting=false
end
function s.copyadjust()
	s.phase_refresh()
	s.refresh()
	local B=A.ZeromegaBypass
	if B then B.refresh() end
end
function s.virtual_has(c,code)
	local data=s.states[c]
	if not data or not s.active(c,data) or c:IsDisabled() or data.gear:IsDisabled()
		or not data.dragon[code] then return false end
	return Duel.IsExistingMatchingCard(function(gc)
		return gc:IsMonster() and gc:GetOriginalCode()==code
	end,data.gear:GetControler(),LOCATION_GRAVE,0,1,nil)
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
	if s.guardsInstalled then return end
	s.guardsInstalled=true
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


function s.trainmon(c) return s.istrain(c) and c:IsMonster() end
function s.originalst(c) return (c:GetOriginalType()&(TYPE_SPELL|TYPE_TRAP))~=0 end
function s.searchused(tp) return Duel.GetFlagEffect(tp,SEARCH_USED)>0 end
function s.recordsearch(tp,hg)
	if hg:IsExists(s.originalst,1,nil) and not s.searchused(tp) then
		Duel.RegisterFlagEffect(tp,SEARCH_USED,RESET_PHASE|PHASE_END,0,1)
	end
end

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


--Inherited exclusive equipment abilities of Armadura de Sellos (660118).
virtual[660118]={}
virtual[660118].register=function(c,reg)
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_EQUIP)
	e4:SetCode(EFFECT_UPDATE_ATTACK)
	e4:SetValue(1000)
	reg(e4)
	local e5=Effect.CreateEffect(c)
	e5:SetDescription(aux.Stringid(660118,3))
	e5:SetType(EFFECT_TYPE_IGNITION)
	e5:SetRange(LOCATION_SZONE)
	e5:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e5:SetCountLimit(1)
	e5:SetCondition(s.atkcon)
	e5:SetTarget(s.atktg)
	e5:SetOperation(s.atkop)
	reg(e5)
	local e6=Effect.CreateEffect(c)
	e6:SetDescription(aux.Stringid(660118,4))
	e6:SetCategory(CATEGORY_TOGRAVE|CATEGORY_TOHAND|CATEGORY_SEARCH)
	e6:SetType(EFFECT_TYPE_IGNITION)
	e6:SetRange(LOCATION_SZONE)
	e6:SetCountLimit(1)
	e6:SetCondition(s.dumpcon)
	e6:SetTarget(s.dumptg)
	e6:SetOperation(s.dumpop)
	reg(e6)
end
