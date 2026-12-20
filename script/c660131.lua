--Adaptrain Clonvoy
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

function s.initial_effect(c)
	A.registerTrainMonster(c,id)
	c:EnableReviveLimit()
	Link.AddProcedure(c,s.matfilter,1,3)
	c:SetUniqueOnField(1,0,id)
	--Its Special Summon cannot be negated.
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_CANNOT_DISABLE_SPSUMMON)
	A.register(c,e0)
	--When Special Summoned, target a linked Adaptrain and transfer its equipment.
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(id,0))
	e1:SetCategory(CATEGORY_EQUIP)
	e1:SetType(EFFECT_TYPE_SINGLE|EFFECT_TYPE_TRIGGER_F)
	e1:SetProperty(EFFECT_FLAG_DELAY|EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetTarget(s.taketg)
	e1:SetOperation(s.takeop)
	A.register(c,e1)
	--When another Adaptrain attacks, transfer this card's equipment to it.
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetCategory(CATEGORY_EQUIP)
	e2:SetType(EFFECT_TYPE_QUICK_O)
	e2:SetCode(EVENT_ATTACK_ANNOUNCE)
	e2:SetRange(LOCATION_MZONE)
	e2:SetCondition(s.givecon)
	e2:SetTarget(s.givetg)
	e2:SetOperation(s.giveop)
	A.register(c,e2)
	--This card and monsters it points to cannot have their effects negated.
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_CANNOT_DISABLE)
	e3:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_SINGLE_RANGE)
	e3:SetRange(LOCATION_MZONE)
	A.register(c,e3)
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_FIELD)
	e4:SetCode(EFFECT_CANNOT_DISABLE)
	e4:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e4:SetRange(LOCATION_MZONE)
	e4:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	e4:SetTarget(s.prottg)
	A.register(c,e4)
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_FIELD)
	e5:SetCode(EFFECT_CANNOT_DISEFFECT)
	e5:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e5:SetRange(LOCATION_MZONE)
	e5:SetValue(s.chainfilter)
	A.register(c,e5)
	local e6=e5:Clone()
	e6:SetCode(EFFECT_CANNOT_INACTIVATE)
	A.register(c,e6)
	--Treat as Level 3 while pointing to a face-up Fusion Monster.
	--The core hard-codes original Link monsters' general Level to zero.
	--Register all standard material-level effects and install card-specific
	--Lua compatibility for procedures and effects that read Level in Lua.
	for _,code in ipairs({EFFECT_CHANGE_LEVEL,EFFECT_SYNCHRO_LEVEL,EFFECT_XYZ_LEVEL,EFFECT_RITUAL_LEVEL}) do
		local el=Effect.CreateEffect(c)
		el:SetType(EFFECT_TYPE_SINGLE)
		el:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
		el:SetCode(code)
		el:SetRange(LOCATION_MZONE)
		el:SetCondition(s.levelcon)
		el:SetValue(3)
		A.register(c,el)
	end
	local er=Effect.CreateEffect(c)
	er:SetType(EFFECT_TYPE_SINGLE)
	er:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	er:SetCode(EFFECT_EXTRA_RITUAL_MATERIAL)
	er:SetRange(LOCATION_MZONE)
	er:SetCondition(s.levelcon)
	er:SetValue(1)
	A.register(c,er)
	-- While face-up, the controller may use equipped monster cards as
	-- additional Link Materials. This is not an activated effect.
	local elink=Effect.CreateEffect(c)
	elink:SetType(EFFECT_TYPE_FIELD)
	elink:SetCode(EFFECT_EXTRA_MATERIAL)
	elink:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	elink:SetRange(LOCATION_MZONE)
	elink:SetTargetRange(1,0)
	elink:SetLabel(id)
	elink:SetValue(s.linkextra)
	A.register(c,elink)
	s.installlevelcompat()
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
function s.trainmon(c)
	return c and c:IsFaceup() and c:IsLocation(LOCATION_MZONE) and c:IsMonster() and s.istrain(c)
end
function s.eqgroup(c)
	local V=aux.AdaptagonVirtual
	if V and V.group then return V.group(c) end
	return c:GetEquipGroup()
end
function s.cantransfer(ec,from,to)
	if not ec or not s.trainmon(to) or from==to or ec:IsForbidden() then return false end
	local V=aux.AdaptagonVirtual
	if V and V.linktarget(ec)==from then
		return s.isdragon(ec) and V.istrain(to)
	end
	if not ec:IsLocation(LOCATION_SZONE) or not ec:IsFaceup() or ec:GetEquipTarget()~=from then return false end
	--Adaptagons accept any Adaptrain. Other Equip Cards must permit the new target.
	return s.isdragon(ec) or ec:CheckEquipTarget(to)
end
function s.hastransfer(from,to)
	return s.eqgroup(from):IsExists(s.cantransfer,1,nil,from,to)
end
function s.takefilter(tc,c)
	return tc~=c and s.trainmon(tc) and c:GetLinkedGroup():IsContains(tc)
		and s.hastransfer(tc,c)
end
function s.taketg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	local c=e:GetHandler()
	if chkc then return s.takefilter(chkc,c) end
	if chk==0 then return Duel.IsExistingTarget(s.takefilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil,c) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
	local tc=Duel.SelectTarget(tp,s.takefilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil,c):GetFirst()
	if not tc then return end
	local g=s.eqgroup(tc):Filter(s.cantransfer,nil,tc,c)
	if #g>0 then Duel.SetOperationInfo(0,CATEGORY_EQUIP,g,#g,0,0) end
end
function s.takeop(e,tp,eg,ep,ev,re,r,rp)
	local c,tc=e:GetHandler(),Duel.GetFirstTarget()
	if not tc or not c:IsRelateToEffect(e) or not tc:IsRelateToEffect(e)
		or not s.trainmon(c) or not s.takefilter(tc,c) then return end
	s.transferall(e,tc,c)
end
function s.givecon(e,tp,eg,ep,ev,re,r,rp)
	local c,tc=e:GetHandler(),Duel.GetAttacker()
	return s.trainmon(c) and s.trainmon(tc) and tc~=c and s.hastransfer(c,tc)
end
function s.givetg(e,tp,eg,ep,ev,re,r,rp,chk)
	local c,tc=e:GetHandler(),Duel.GetAttacker()
	if chk==0 then return s.givecon(e,tp,eg,ep,ev,re,r,rp) end
	e:SetLabelObject(tc)
	e:SetLabel(tc:GetFieldID())
	local g=s.eqgroup(c):Filter(s.cantransfer,nil,c,tc)
	if #g>0 then Duel.SetOperationInfo(0,CATEGORY_EQUIP,g,#g,0,0) end
end
function s.giveop(e,tp,eg,ep,ev,re,r,rp)
	local c,tc=e:GetHandler(),e:GetLabelObject()
	if not tc or not c:IsRelateToEffect(e) or not s.trainmon(c) or not s.trainmon(tc)
		or tc:GetFieldID()~=e:GetLabel() then return end
	s.transferall(e,c,tc)
end
--Transfer normal Equip Cards without changing their controller or zone.
--Update only the Adaptagon's old target-bound native Equip Limit where present.
function s.boundlimits(ec,from,to)
	local changed={}
	if not Card.GetOwnEffects then return changed end
	for _,el in ipairs({ec:GetOwnEffects()}) do
		if el:GetCode()==EFFECT_EQUIP_LIMIT and el:GetLabelObject()==from then
			el:SetLabelObject(to)
			changed[#changed+1]=el
		end
	end
	return changed
end
function s.transferall(e,from,to)
	local g=s.eqgroup(from):Filter(s.cantransfer,nil,from,to)
	local native_count=0
	local virtualg=Group.CreateGroup()
	for ec in aux.Next(g) do
		if s.trainmon(from) and s.trainmon(to) and s.cantransfer(ec,from,to) then
			local V=aux.AdaptagonVirtual
			if V and V.linktarget(ec)==from then
				--Keep virtual equipment in its Monster Zone. Establish the new
				--relationship before cancelling the old one so cleanup never sees a gap.
				ec:SetCardTarget(to)
				V.links[ec]=to
				ec:CancelCardTarget(from)
				virtualg:AddCard(ec)
			else
				local changed={}
				if s.isdragon(ec) then changed=s.boundlimits(ec,from,to) end
				if Duel.Equip(ec:GetControler(),ec,to,true,true) then
					native_count=native_count+1
				else
					--A failed transfer must leave the original Equip Limit intact.
					for _,el in ipairs(changed) do el:SetLabelObject(from) end
				end
			end
		end
	end
	if native_count>0 then Duel.EquipComplete() end
	-- Notify Prime Trascendmotor of newly transferred virtual equipment.
	-- Native Equip Cards already generate EVENT_EQUIP, so exclude them.
	if #virtualg>0 and to:IsCode(660135) then
		Duel.RaiseEvent(virtualg,EVENT_CUSTOM+660135,e,REASON_EFFECT,
			e:GetHandlerPlayer(),to:GetControler(),0)
	end
end

function s.prottg(e,c)
	return c:IsFaceup() and e:GetHandler():GetLinkedGroup():IsContains(c)
end
function s.chainfilter(e,ct)
	local c=e:GetHandler()
	local re,p,loc,seq=Duel.GetChainInfo(ct,CHAININFO_TRIGGERING_EFFECT,
		CHAININFO_TRIGGERING_CONTROLER,CHAININFO_TRIGGERING_LOCATION,CHAININFO_TRIGGERING_SEQUENCE)
	if not re or not re:IsMonsterEffect() then return false end
	local rc=re:GetHandler()
	if rc==c or c:GetLinkedGroup():IsContains(rc) then return true end
	--A linked monster that left its linked zone as the activation cost is
	--recognized using the zone where its effect was activated.
	return p~=nil and loc~=nil and (loc&LOCATION_MZONE)~=0
		and seq~=nil and seq>=0 and seq<=6 and (c:GetLinkedZone(p)&(1<<seq))~=0
end

function s.fusionfilter(c)
	return c:IsFaceup() and c:IsLocation(LOCATION_MZONE) and c:IsType(TYPE_FUSION)
end
function s.levelcon(e)
	local c=e:GetHandler()
	return c:IsFaceup() and c:IsLocation(LOCATION_MZONE)
		and c:GetLinkedGroup():IsExists(s.fusionfilter,1,nil)
end
function s.levelactive(c)
	return c and c:GetOriginalCode()==id and c:IsFaceup() and c:IsLocation(LOCATION_MZONE)
		and c:GetLinkedGroup():IsExists(s.fusionfilter,1,nil) and not c:IsDisabled()
end
function s.contains3(...)
	for i=1,select("#",...) do
		local v=select(i,...)
		if v==3 then return true end
		if type(v)=="table" then
			for _,n in pairs(v) do if n==3 then return true end end
		end
	end
	return false
end
--The wrappers affect ONLY this card ID, during the defined condition, and
--leave all other cards and original-Level queries untouched. They cannot
--alter internal C++ Level checks. Explicit material/release prohibitions remain.
function s.mateligible(c,sc,player,deny)
	if not s.levelactive(c) or c:IsForbidden() or c:IsStatus(STATUS_BATTLE_DESTROYED) then return false end
	if c:IsHasEffect(EFFECT_CANNOT_BE_MATERIAL) or c:IsHasEffect(deny) then return false end
	if sc and sc:GetControler()~=c:GetControler() then return false end
	if player~=nil and player~=PLAYER_NONE and player~=c:GetControler() then return false end
	return true
end
function s.ritualeligible(c)
	if not s.levelactive(c) or c:IsForbidden() or c:IsStatus(STATUS_BATTLE_DESTROYED)
		or c:IsHasEffect(EFFECT_CANNOT_BE_MATERIAL)
		or c:IsHasEffect(EFFECT_UNRELEASABLE_EFFECT)
		or c:IsHasEffect(EFFECT_UNRELEASABLE_NONSUM) then return false end
	return type(Card.IsReleasable)=="function" and c:IsReleasable()
end
function s.installlevelcompat()
	if aux.AdaptrainClonvoyLevelInstalled then return end
	aux.AdaptrainClonvoyLevelInstalled=true
	local active=s.levelactive
	local function wrap(name,fn)
		local old=Card[name]
		if type(old)~="function" then return end
		Card[name]=function(c,...)
			if active(c) then return fn(c,...) end
			return old(c,...)
		end
	end
	for _,n in ipairs({"GetLevel","GetSynchroLevel","GetRitualLevel"}) do
		wrap(n,function() return 3 end)
	end
	wrap("HasLevel",function() return true end)
	wrap("IsLevel",function(c,...) return s.contains3(...) end)
	wrap("IsLevelBelow",function(c,n) return type(n)=="number" and 3<=n end)
	wrap("IsLevelAbove",function(c,n) return type(n)=="number" and 3>=n end)
	wrap("IsXyzLevel",function(c,xc,lv) return lv==3 end)
	--The default Lua Synchro/Xyz procedures first test native eligibility.
	--Allow this one exception for the active Clonvoy, but not if an explicit
	--effect prevents its use or the player does not control it.
	local syn=Card.IsCanBeSynchroMaterial
	if type(syn)=="function" then
		Card.IsCanBeSynchroMaterial=function(c,...)
			if syn(c,...) then return true end
			local sc,tuner,p=...
			return s.mateligible(c,sc,p,EFFECT_CANNOT_BE_SYNCHRO_MATERIAL)
		end
	end
	local xyz=Card.IsCanBeXyzMaterial
	if type(xyz)=="function" then
		Card.IsCanBeXyzMaterial=function(c,...)
			if xyz(c,...) then return true end
			local xc,p,reason=...
			if reason and (reason&REASON_XYZ)==0 then return false end
			if xc and not xc:IsType(TYPE_XYZ) then return false end
			return s.mateligible(c,xc,p,EFFECT_CANNOT_BE_XYZ_MATERIAL)
		end
	end
	--Many Ritual procedures obtain their group from the native helper,
	--which may exclude a Link with no native Level. Only add an eligible
	--face-up Clonvoy controlled by the Ritual player; the spell's own
	--material tests still apply.
	local ritual=Duel.GetRitualMaterial
	if type(ritual)=="function" then
		Duel.GetRitualMaterial=function(tp,...)
			local g=ritual(tp,...)
			if g then
				local extra=Duel.GetMatchingGroup(s.ritualeligible,tp,LOCATION_MZONE,0,nil)
				g:Merge(extra)
			end
			return g
		end
	end
end

-- Actual equipped Monster Cards in the Spell & Trap Zone (not original
-- Equip Spells, Pendulum scales, or Monster Cards that are merely placed there).
function s.equippedmaterial(c)
	return c:IsFaceup() and c:IsLocation(LOCATION_SZONE)
		and (c:GetOriginalType()&TYPE_MONSTER)~=0
		and c:GetEquipTarget()~=nil and not c:IsForbidden()
end
-- Expose printed monster properties for the Link material check, without
-- moving or permanently changing the equipment's type.
function s.assumeLinkOriginal(c)
	if not c.AssumeProperty then return end
	if ASSUME_TYPE then c:AssumeProperty(ASSUME_TYPE,c:GetOriginalType()) end
	if ASSUME_ATTRIBUTE then c:AssumeProperty(ASSUME_ATTRIBUTE,c:GetOriginalAttribute()) end
	if ASSUME_RACE then c:AssumeProperty(ASSUME_RACE,c:GetOriginalRace()) end
	if ASSUME_LEVEL then c:AssumeProperty(ASSUME_LEVEL,c:GetOriginalLevel()) end
	if ASSUME_ATTACK then c:AssumeProperty(ASSUME_ATTACK,c:GetTextAttack()) end
	if ASSUME_DEFENSE then c:AssumeProperty(ASSUME_DEFENSE,c:GetTextDefense()) end
end
function s.linkextra(mode,sumtype,e,tp,sc)
	if mode~=0 then return end
	if type(sumtype)~="number" or (sumtype&SUMMON_TYPE_LINK)~=SUMMON_TYPE_LINK then
		return Group.CreateGroup()
	end
	-- Virtual equipment in Monster Zones is already included by Link's normal
	-- material selection once V.materiallimit grants the Link-only exception.
	local g=Duel.GetMatchingGroup(s.equippedmaterial,tp,LOCATION_SZONE,0,nil)
	for tc in aux.Next(g) do s.assumeLinkOriginal(tc) end
	return g
end
