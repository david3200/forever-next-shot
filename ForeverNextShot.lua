if select(2,UnitClass('player'))~='HUNTER' then return end
local F=CreateFrame('Frame','ForeverNextShotFrame',UIParent)
local spells={mark={'Hunter\'s Mark',14325,120},sting={'Serpent Sting',25295,15},arcane={'Arcane Shot',14287,6},aimed={'Aimed Shot',20904,6},sniper={'Sniper Shot',1310786,15}}
spells.hawk={'Hawk',1293241,6}
-- A login during combat can defer the first spellbook scan.
for _,spell in pairs(spells) do spell.id,spell.known=spell[2],false end
local ends, targets, byID={}, {}, {}
local db,epoch=nil,0
local function public(v) return not issecretvalue or not issecretvalue(v) end
-- Optional APIs can be absent or return a secret. Surface actual API errors.
local function read(fn,...)
 if fn then
  local value=fn(...)
  if public(value) then return value end
 end
 return nil
end
local function now() return GetTime() end
local work={auras={},ranges={},unknown={},texts={}}
function work.wake(at)
 if at and at<math.huge and at>now() and (not work.deadline or at<work.deadline) then work.deadline=at end
end
function work.countdown(text,remaining,step)
 if remaining<=0 then text:SetText(''); return end
 work.texts[text]={finish=now()+remaining,step=step}
end
-- Only touch timer labels between actual display changes.
function work.tick()
 local delay
 for text,item in pairs(work.texts) do
  local left=item.finish-now()
  if left<=0 then text:SetText(''); work.texts[text]=nil
  else
   local n=math.ceil(left/item.step)
   text:SetText(item.step==1 and tostring(n) or ('%.1f'):format(n*item.step))
   delay=math.min(delay or 1,left-(n-1)*item.step)
  end
 end
 work.clock=delay and C_Timer.NewTimer(math.max(.02,delay+.002),work.tick) or nil
end
-- Keep the same record if the target GUID becomes restricted on combat entry.
-- Forget the association on every target change, including unknown targets.
local currentGUID
local function targetKey()
 if currentGUID then return currentGUID end
 -- Combat can restrict aura scans while still allowing a public target GUID.
 local ok,guid=pcall(read,UnitGUID,'target')
 if not ok or not guid then return epoch end
 if targets[epoch] then
  local record=targets[guid] or {}
  for k,v in pairs(targets[epoch]) do record[k]=v end
  targets[guid],targets[epoch]=record,nil
 end
 currentGUID=guid
 return guid
end
-- Aura restrictions can outlast combat lockdown. Check before any scan.
function work.canScan()
 if C_Secrets and C_Secrets.ShouldAurasBeSecret then
  return read(C_Secrets.ShouldAurasBeSecret)==false
 end
 return not InCombatLockdown()
end
-- Ascending rank order. Keep all ranks indexed for downranked casts and auras.
local registry={
 mark={1130,14323,14324,14325},
 sting={1978,13549,13550,13551,13552,13553,13554,13555,25295},
 arcane={3044,14281,14282,14283,14284,14285,14286,14287},
 aimed={19434,20900,20901,20902,20903,20904},
 multi={2643,14288,14289,14290,25294},
 sniper={1310785,1310786}, -- Other ranks resolve through the client's localized name.
 hawk={1293241,1293525,1293526,1293527},
 rapid={3045}, wrath={19574},
 trueshot={1299346,1299348,19506,20905,20906},
 aspect={13165,14318,14319,14320,14321,14322,25296},
 otherAspect={13163,5118,13159,20043,20190,13161},
 freezing={1499,14310,14311}, frost={13809},
 explosive={13813,14316,14317}, immolation={13795,14302,14303,14304,14305},
}
local localized={}
local function family(id,name)
 return (id and byID[id]) or (name and localized[name])
end
local trueshotID,aspectID
local buffsScanned,missingTrueshot,missingAspect
local scanStatus='not scanned'
local buffTextures={}
-- Remember public instance IDs so a cancellation can be handled even when
-- the client no longer permits a full player scan.
work.buffIDs={}
function work.rememberBuff(key,a)
 if key~='trueshot' and key~='aspect' then return end
 local id=a.auraInstanceID
 work.buffIDs[key]=public(id) and id or nil
 if key=='trueshot' then missingTrueshot=false else missingAspect=false end
end
function work.playerBuffChange(info)
 buffsScanned=false
 if not public(info) or type(info)~='table' then return end
 local removed=info.removedAuraInstanceIDs
 if public(removed) and type(removed)=='table' then
  for _,id in ipairs(removed) do
   if public(id) then
    if id==work.buffIDs.trueshot then missingTrueshot=true; work.buffIDs.trueshot=nil end
    if id==work.buffIDs.aspect then missingAspect=true; work.buffIDs.aspect=nil end
   end
  end
 end
 local added=info.addedAuras
 if public(added) and type(added)=='table' then
  for _,a in ipairs(added) do
   if public(a) then
    work.rememberBuff(family(public(a.spellId) and a.spellId,public(a.name) and a.name),a)
   end
  end
 end
end
local function scanBuffs()
 if not trueshotID and not aspectID then return end
 if buffsScanned then return end
 buffsScanned=true
 scanStatus='limited scan (last known or estimated)'
 if not C_UnitAuras or not work.canScan() then return end
 -- A direct hit is conclusive. A miss may be a lower rank from another hunter.
 if C_UnitAuras.GetPlayerAuraBySpellID and not InCombatLockdown() then
  local function present(key)
   for _,id in ipairs(registry[key]) do
    local a=read(C_UnitAuras.GetPlayerAuraBySpellID,id)
    if a then work.rememberBuff(key,a); return true end
   end
   work.buffIDs[key]=nil
   return false
  end
  missingTrueshot=trueshotID and not present('trueshot')
  missingAspect=aspectID and not present('aspect')
  scanStatus='player aura lookup'
  return
 end
 if not C_UnitAuras.GetAuraDataByIndex then return end
 local trueshot,aspect,complete=false,false,true
 for i=1,255 do
  local a=C_UnitAuras.GetAuraDataByIndex('player',i,'HELPFUL')
  if not public(a) then
   complete=false
  elseif not a then
   -- An empty list in combat can mean the client withheld aura data.
   if complete and (i>1 or not InCombatLockdown()) then
    missingTrueshot,missingAspect=not trueshot,not aspect
    scanStatus='readable scan'
   end
   break
  else
   local id=public(a.spellId) and a.spellId
   local name=public(a.name) and a.name
   local key=family(id,name)
   work.rememberBuff(key,a)
   if key=='trueshot' then trueshot=true
   elseif key=='aspect' then aspect=true
   elseif not id and not name then complete=false end
  end
  if trueshot and aspect then break end
 end
 -- A partial scan can confirm presence, but cannot establish absence.
 if trueshot then missingTrueshot=false end
 if aspect then missingAspect=false end
 if trueshot and aspect then
  scanStatus='both buffs visible'
 end
end
local function buffCast(key)
 if key=='trueshot' then missingTrueshot=false
 elseif key=='aspect' then missingAspect=false
 elseif key=='otherAspect' then missingAspect=true
 else return end
 buffsScanned=false
end
local burstIDs={}
-- db.spec is the live profile. Previewing a profile never changes saved mode.
function work.editProfile()
 return work.preview or db.spec
end
function work.profile()
 if work.preview and not InCombatLockdown() then return work.preview end
 return db.spec
end
function work.selectProfile()
 if db.specMode=='mm' or db.specMode=='bm' then
  db.spec=db.specMode
 elseif spells.hawk.known~=spells.sniper.known then
  db.spec=spells.hawk.known and 'bm' or 'mm'
 end
 -- Both or neither learned: retain the last live profile.
end
local pendingResolve=false
local traps={}
local function resolve()
 if InCombatLockdown() then pendingResolve=true; return end
 local book=C_SpellBook
 if not book then return end
 local bank=Enum.SpellBookSpellBank.Player
 local learned,excluded,selected={},{},{}
 byID,localized={},{}
 for key,ranks in pairs(registry) do
  for _,id in ipairs(ranks) do
   byID[id]=key
   local name=read(C_Spell.GetSpellName,id)
   if name and name~='' then localized[name]=key end
  end
 end
 -- Check item metadata before falling back to known spells absent from the book.
 local count=book.GetNumSpellBookSkillLines and book.GetNumSpellBookSkillLines() or 0
 for i=1,count do
  local line=book.GetSpellBookSkillLineInfo(i)
  if line then
   for j=line.itemIndexOffset+1,line.itemIndexOffset+line.numSpellBookItems do
    local info=book.GetSpellBookItemInfo(j,bank)
    local id=info and info.spellID
    if id then
     if info.itemType==Enum.SpellBookItemType.Spell and not info.isPassive and not info.isOffSpec then
      learned[id]=true
      if not byID[id] then
       local key=localized[read(C_Spell.GetSpellName,id)]
       if key then byID[id]=key; selected[key]=id end
      end
     else excluded[id]=true end
    end
   end
  end
 end
 for key,ranks in pairs(registry) do
  for rank=#ranks,1,-1 do
   local id=ranks[rank]
   if learned[id] or (not excluded[id] and book.IsSpellKnown and book.IsSpellKnown(id,bank)) then
    selected[key]=id
    break
   end
  end
 end
 for k,s in pairs(spells) do
  s.id=selected[k] or s[2]
  s.known=selected[k]~=nil
 end
 wipe(work.auras)
 if C_Spell.EnableSpellRangeCheck then
  local wanted={}
  for _,key in ipairs({'arcane','aimed','sniper','hawk'}) do
   if selected[key] then wanted[selected[key]]=true end
  end
  for id in pairs(work.ranges) do if not wanted[id] then C_Spell.EnableSpellRangeCheck(id,false) end end
  for id in pairs(wanted) do if not work.ranges[id] then C_Spell.EnableSpellRangeCheck(id,true) end end
  work.ranges=wanted
 end
 traps={}
 for _,key in ipairs({'freezing','frost','explosive','immolation'}) do
  if selected[key] then traps[#traps+1]=selected[key] end
 end
 work.selectProfile()
 burstIDs.rapid,burstIDs.wrath=selected.rapid,selected.wrath
 trueshotID,aspectID=selected.trueshot,selected.aspect
 buffsScanned=false
 missingTrueshot,missingAspect=nil,nil
 for _,id in pairs({trueshotID,aspectID}) do
  buffTextures[id]=read(C_Spell.GetSpellTexture,id) or buffTextures[id]
 end
end
-- Keep the original interval so a swipe starts at the correct angle even
-- when a shot first becomes visible partway through its cooldown.
local durations,swipeStarts,swipeLengths={},{},{}
local function cooldown(k)
 local s=spells[k]
 local c=read(C_Spell.GetSpellCooldown,s.id)
 work.unknown[k]=nil
 if c and public(c.isEnabled) and (c.isEnabled==false or c.isEnabled==0) then
  work.unknown[k]=true
  return math.huge
 end
 if c and public(c.isActive) and c.isActive==false then
  ends[k],durations[k]=nil,nil
  return 0
 end
 local finish=ends[k] or 0
 local length=durations[k] or s[3]
 if c and public(c.startTime) and public(c.duration) and type(c.startTime)=='number' and type(c.duration)=='number' then
  local stop=c.startTime+c.duration
  if c.duration==0 or c.duration>1.6 then
   finish=c.duration==0 and 0 or stop
   length=c.duration
   ends[k],durations[k]=finish,length
  elseif stop>finish then
   -- Show the GCD without overwriting a longer cast-based estimate.
   finish,length=stop,c.duration
  end
 end
 if c and public(c.isActive) and c.isActive==true and finish<=now() then
  work.unknown[k]=true
  return math.huge
 end
 work.wake(finish)
 swipeStarts[k],swipeLengths[k]=finish-length,length
 return math.max(0,finish-now())
end
local function enabled(k) return db.profiles[work.profile()][k]~=false end
local function shotDelay(k,rangePreview)
 local s=spells[k]
 if not enabled(k) then return nil,'disabled' end
 if not s.known then return nil,'not learned' end
 local blocked=read(C_Spell.IsSpellInRange,s.id,'target')==false
 if blocked~=rangePreview then return nil,blocked and 'out of range' or 'not in range preview' end
 if not blocked and read(C_Spell.IsSpellUsable,s.id)==false then return nil,'unusable' end
 local delay=cooldown(k)
 if delay==math.huge then return delay,'cooldown timing unavailable' end
 return delay
end
local stingStatus='not scanned'
function work.rememberAura(a)
 if not public(a) or not a then return end
 local k=family(public(a.spellId) and a.spellId,public(a.name) and a.name)
 if k~='mark' and k~='sting' then return end
 if k=='sting' and (not public(a.sourceUnit) or a.sourceUnit~='player') then return end
 local key=targetKey()
 local record=targets[key] or {}
 targets[key]=record
 local expiry=a.expirationTime
 local timed=public(expiry) and type(expiry)=='number' and expiry>0
 if timed and expiry<=now() then return end
 record[k]=timed and expiry or now()+spells[k][3]
 record[k..'Observed']=now()
 record[k..'Instance']=public(a.auraInstanceID) and a.auraInstanceID or nil
 record[k..'Pending']=nil
end
local function applyDebuffs(info)
 if not public(info) or type(info)~='table' then return end
 -- Consume readable deltas immediately, before the next-frame scan. The
 -- indexed list may be restricted even when the update was identifiable.
 local added=info.addedAuras
 if public(added) and type(added)=='table' then
  for _,a in ipairs(added) do work.rememberAura(a) end
 end
 local changed=info.updatedAuraInstanceIDs
 if public(changed) and type(changed)=='table' and work.canScan() and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
  for _,id in ipairs(changed) do
   if public(id) then work.rememberAura(C_UnitAuras.GetAuraDataByAuraInstanceID('target',id)) end
  end
 end
 local removed=info.removedAuraInstanceIDs
 if not public(removed) or type(removed)~='table' then return end
 local record=targets[targetKey()]
 if not record then return end
 for _,id in ipairs(removed) do
  if public(id) then
   if id==record.stingInstance then
    record.sting,record.stingInstance,record.stingPending=nil,nil,nil
   end
   if id==record.markInstance then record.mark,record.markInstance,record.markPending=nil,nil,nil end
  end
 end
end
-- Skip unrelated target changes only when the delta is fully readable.
function work.targetChanged(info)
 if not public(info) or type(info)~='table' or not public(info.isFullUpdate) or info.isFullUpdate then return true end
 if not public(info.addedAuras) or not public(info.updatedAuraInstanceIDs) or not public(info.removedAuraInstanceIDs) then return true end
 if not info.addedAuras and not info.updatedAuraInstanceIDs and not info.removedAuraInstanceIDs then return true end
 local mark,sting=work.auras.mark,work.auras.sting
 if not mark or not sting or (mark.active and not mark.instance) or (sting.active and not sting.instance) then return true end
 local added=info.addedAuras
 if added then
  for _,a in ipairs(added) do
   if not public(a) or not public(a.spellId) or not a.spellId then return true end
   local key=byID[a.spellId]
   if not key and public(a.name) then key=localized[a.name] end
   if key=='mark' or key=='sting' then return true end
  end
 end
 for _,field in ipairs({'updatedAuraInstanceIDs','removedAuraInstanceIDs'}) do
  local ids=info[field]
  if ids then
   for _,id in ipairs(ids) do
    -- An update can be the first readable notification after application.
    if field=='updatedAuraInstanceIDs' or not public(id) or id==mark.instance or id==sting.instance then return true end
   end
  end
 end
 return false
end
local function scanTargetAura(k)
 local s=spells[k]
 local key=targetKey()
 local t=targets[key] or {}
 targets[key]=t
 local time=now()
 local sting=k=='sting'
 local readable,complete=true,false
 if work.canScan() and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
  -- Some clients omit Sting from the player-filtered list. Accept the
  -- unfiltered fallback only when the source explicitly identifies us.
  for pass=1,sting and 2 or 1 do
   local playerFilter=sting and pass==1
   for i=1,40 do
    local a=C_UnitAuras.GetAuraDataByIndex('target',i,playerFilter and 'HARMFUL|PLAYER' or 'HARMFUL')
    if not public(a) then
     readable=false
    elseif not a then
     complete=readable
     break
    else
     local named=public(a.name) and type(a.name)=='string'
     local identified=public(a.spellId) and type(a.spellId)=='number'
     if not named and not identified then readable=false end
     local own=not sting or playerFilter or (public(a.sourceUnit) and a.sourceUnit=='player')
     if own and family(identified and a.spellId,named and a.name)==k then
      -- A readable match confirms presence even without a timer.
      local expiry=a.expirationTime
      local timed=public(expiry) and type(expiry)=='number' and expiry>0
      if not timed or expiry>time then
       -- Repeated scans of the same aura aren't new applications.
       if (timed and expiry~=t[k]) or (public(a.auraInstanceID) and a.auraInstanceID~=t[k..'Instance']) then
        t[k..'Observed']=time
       end
       if timed then t[k]=expiry
       elseif not t[k] then t[k]=time+s[3] end
       if not sting then
        t.markPending=nil
        if public(a.auraInstanceID) then t.markInstance=a.auraInstanceID end
       end
       if sting then
        t.stingPending=nil
        if public(a.auraInstanceID) then t.stingInstance=a.auraInstanceID end
        stingStatus=timed and 'active (confirmed)' or 'active (expiration hidden)'
       end
       return true,t[k],not timed,public(a.auraInstanceID) and a.auraInstanceID
      end
     end
    end
   end
  end
 end
 -- Do not erase an opening cast before the projectile reaches the target.
 local pending=(t[k..'Pending'] or 0)>time
 -- A partial combat list can contain other debuffs while omitting ours.
 -- Only a matching removal, expiry or readable out-of-combat scan clears a cast.
 if complete and not pending and not InCombatLockdown() then
  t[k]=nil
  t[k..'Instance'],t[k..'Pending'],t[k..'Observed']=nil,nil,nil
 end
 local active=(t[k] or 0)>time
 if sting then
  if active then stingStatus=pending and 'waiting for impact' or 'active (estimated)'
  elseif complete and not InCombatLockdown() then stingStatus='missing'
  else stingStatus='unconfirmed (no active timer)' end
 end
 return active,t[k],true
end
local function aura(k)
 local cached=work.auras[k]
 -- A retarget can precede readable aura data. Retry uncertain combat
 -- results even when no further UNIT_AURA arrives during a kite.
 if not cached or (cached.refresh and cached.refresh<=now()) or (not cached.active and now()-cached.checked>=.5) then
  local active,expiry,estimated,instance=scanTargetAura(k)
  local record=targets[targetKey()]
  local pending=record and record[k..'Pending'] and work.canScan() and record[k..'Pending']
  cached={active=active,expiry=expiry,estimated=estimated,instance=instance,checked=now()}
  if active and expiry and expiry>now() then cached.refresh=expiry end
  if estimated and InCombatLockdown() then
   local delay=now()<(work.targetRetryUntil or 0) and .5 or 2
   cached.refresh=math.min(cached.refresh or math.huge,now()+delay)
  end
  if pending and pending>now() then cached.refresh=math.min(pending,now()+.25) end
  work.auras[k]=cached
 end
 work.wake(cached.refresh)
 return cached.active,cached.expiry,cached.estimated
end
F:SetSize(64,64); F:SetPoint('CENTER',UIParent,'CENTER',0,-120); F:SetMovable(true); F:EnableMouse(false); F:RegisterForDrag('LeftButton'); F:SetClampedToScreen(true)
local tex=F:CreateTexture(nil,'ARTWORK'); tex:SetAllPoints(); tex:SetTexCoord(.07,.93,.07,.93)
local border=F:CreateTexture(nil,'BACKGROUND'); border:SetPoint('TOPLEFT',-2,2); border:SetPoint('BOTTOMRIGHT',2,-2); border:SetColorTexture(0,0,0,1)
local label=F:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); label:SetPoint('TOP',F,'BOTTOM',0,-3)
-- Create masks once. Switching back to square removes them from the textures.
local shaped,swipes={},{}
local function shapeTexture(parent,texture)
 local mask=parent:CreateMaskTexture()
 mask:SetAtlas('CircleMask')
 mask:SetAllPoints(texture)
 shaped[#shaped+1]={texture,mask}
end
shapeTexture(F,tex)
local function portraitRing(parent)
 local ring=parent:CreateTexture(nil,'OVERLAY')
 ring:SetAtlas('UI-HUD-UnitFrame-TotemFrame')
 ring:Hide()
 return ring
end
local mainRing=portraitRing(F)
local function cooldownOverlay(parent,icon)
 local swipe=CreateFrame('Cooldown',nil,parent,'CooldownFrameTemplate')
 if not icon then swipes[#swipes+1]={swipe,parent} end
 swipe:SetAllPoints(icon or parent)
 swipe:EnableMouse(false)
 swipe:SetDrawSwipe(true)
 swipe:SetDrawEdge(true)
 swipe:SetSwipeColor(0,0,0,.58)
 swipe:SetHideCountdownNumbers(true)
 swipe:Hide()
 local textLayer=CreateFrame('Frame',nil,parent)
 textLayer:SetAllPoints(parent)
 textLayer:SetFrameLevel(swipe:GetFrameLevel()+1)
 textLayer:EnableMouse(false)
 local timer=textLayer:CreateFontString(nil,'OVERLAY','GameFontNormal')
 timer:SetPoint('CENTER')
 timer:SetShadowOffset(1,-1)
 local lastStart,lastLength
 local function paint(k,remaining)
  if not k or not remaining or remaining<=0 then
   if swipe:IsShown() then swipe:Clear(); swipe:Hide() end
   lastStart,lastLength=nil,nil
   return
  end
  if swipe.SetCooldownFromDurationObject and C_Spell.GetSpellCooldownDuration then
   local duration=C_Spell.GetSpellCooldownDuration(spells[k].id)
   if duration then
    swipe:SetCooldownFromDurationObject(duration)
    swipe:Show()
    lastStart,lastLength=nil,nil
    return
   end
  end
  if work.unknown[k] then swipe:Hide(); lastStart=nil; return end
  local start,length=swipeStarts[k],swipeLengths[k]
  if start~=lastStart or length~=lastLength then
   swipe:SetCooldown(start,length)
   swipe:Show()
   lastStart,lastLength=start,length
  end
 end
 return paint,timer
end
local function cornerBadge(anchor,r,g,b)
 local frame=CreateFrame('Frame',nil,F)
 local right=anchor=='TOPRIGHT' or anchor=='BOTTOMRIGHT'
 local edge=anchor:gsub('RIGHT','LEFT')
 if not right then edge=anchor:gsub('LEFT','RIGHT') end
 local function layout()
  local width=F:GetHeight()
  local size=math.max(12,math.floor(width*.36+.5))
  -- Clear the outermost glow layer by two UI units.
  local gap=math.ceil(4+6*math.max(1,width/48))
  frame:SetSize(size,size)
  frame:ClearAllPoints()
  frame:SetPoint(edge,F,anchor,right and gap or -gap,0)
 end
 F:HookScript('OnSizeChanged',layout)
 layout()
 frame:EnableMouse(false)
 frame:Hide()
 local rim=frame:CreateTexture(nil,'BACKGROUND')
 rim:SetAllPoints()
 rim:SetColorTexture(r,g,b,1)
 local icon=frame:CreateTexture(nil,'ARTWORK')
 icon:SetPoint('TOPLEFT',1,-1)
 icon:SetPoint('BOTTOMRIGHT',-1,1)
 icon:SetTexCoord(.07,.93,.07,.93)
 shapeTexture(frame,rim)
 shapeTexture(frame,icon)
 return frame,icon
end
local badge,badgeIcon=cornerBadge('TOPRIGHT',1,.79,.24)
local buffBadge,buffIcon=cornerBadge('TOPLEFT',1,1,1)
-- Fade outward behind the buff rim without pulsing.
for inset,alpha in ipairs({.95,.72,.48,.32,.2,.12,.06,.03}) do
 local halo=buffBadge:CreateTexture(nil,'BACKGROUND',nil,-1)
 halo:SetPoint('TOPLEFT',-inset,inset)
 halo:SetPoint('BOTTOMRIGHT',inset,-inset)
 halo:SetColorTexture(.1,.85,1,alpha)
 shapeTexture(buffBadge,halo)
end
local function updateBuffBadge()
 local id
 if trueshotID or aspectID then

  if trueshotID and enabled('trueshot') and missingTrueshot then id=trueshotID
  elseif aspectID and enabled('aspect') and missingAspect then id=aspectID end
 end
 local icon=id and (buffTextures[id] or read(C_Spell.GetSpellTexture,id))
 if not icon then buffBadge:Hide(); return end
 buffIcon:SetTexture(icon)
 buffBadge:Show()
 return true
end
local function offCooldown(start,duration)
 return public(start) and public(duration) and type(start)=='number' and type(duration)=='number'
  and (duration==0 or start+duration<=now())
end
-- Badges advertise personal readiness. Match both timestamps when an
-- item or older spell API does not explicitly identify the global cooldown.
local function matchesGCD(start,duration)
 if not public(start) or not public(duration) or type(start)~='number'
  or type(duration)~='number' or duration<=0 or start+duration<=now() then return false end
 local gcd=read(C_Spell.GetSpellCooldown,61304)
 return gcd and public(gcd.startTime) and public(gcd.duration)
  and gcd.startTime==start and gcd.duration==duration
end
local function spellStatus(cd)
 if not cd then return false,'cooldown unavailable' end
 if public(cd.isEnabled) and (cd.isEnabled==false or cd.isEnabled==0) then return false,'inactive' end
 if public(cd.isOnGCD) and cd.isOnGCD==true then return true,'global cooldown' end
 if (not public(cd.isOnGCD) or cd.isOnGCD==nil) and matchesGCD(cd.startTime,cd.duration) then
  return true,'global cooldown'
 end
 -- Combat can hide both timestamps while leaving the cooldown state public.
 if public(cd.isActive) and type(cd.isActive)=='boolean' then
  return not cd.isActive,cd.isActive and 'on cooldown' or 'ready'
 end
 if not public(cd.isEnabled) then return false,'restricted' end
 return offCooldown(cd.startTime,cd.duration)
end
local function readySpell(id)
 return spellStatus(read(C_Spell.GetSpellCooldown,id))
end
local function burstIcon(key)
 local id=burstIDs[key]
 if not id or not enabled(key) then return end
 if not readySpell(id) then return end
 if read(C_Spell.IsSpellUsable,id)==false then return end
 return read(C_Spell.GetSpellTexture,id)
end
local function trinketIcon(slot)
 local id=read(GetInventoryItemID,'player',slot)
 if not id or not read(C_Item and C_Item.GetItemSpell or GetItemSpell,id) then return end
 if not GetInventoryItemCooldown then return end
 local start,duration,active=GetInventoryItemCooldown('player',slot)
 if not public(active) or (active~=1 and active~=true) then return end
 if not offCooldown(start,duration) and not matchesGCD(start,duration) then return end
 local usable=C_Item and C_Item.IsUsableItem or IsUsableItem
 if usable and read(usable,id)~=true then return end
 return read(GetInventoryItemTexture,'player',slot)
end
-- Show the first ready ability or item in priority order.
local function updateBadge()
 local icon=burstIcon('wrath') or burstIcon('rapid')
 if not icon and enabled('trinkets') then
  icon=trinketIcon(13) or trinketIcon(14)
 end
 if not icon then badge:Hide(); return end
 badgeIcon:SetTexture(icon)
 badge:Show()
end
-- Two halves meet behind the opaque icon. Fade outward without animation.
local glowLayers={}
local function glowPair(circle)
 local layers={}
 for i=1,6 do
  local pair={}
  for side=1,2 do
   local t=F:CreateTexture(nil,'BACKGROUND',nil,-i)
   t:Hide()
   pair[side]=t
  end
  if circle then
   local mask=F:CreateMaskTexture()
   mask:SetAtlas('CircleMask')
   pair[1]:AddMaskTexture(mask)
   pair[2]:AddMaskTexture(mask)
   pair.mask=mask
  end
  layers[i]=pair
 end
 return layers
end
glowLayers[1]=glowPair(false)
local glowAlpha={.88,.54,.32,.18,.09,.04}
local poison={{.76,.96,.02,.94},{.49,.78,.01,.78},{.27,.56,.02,.63},
 {.16,.39,.02,.48},{.10,.29,.02,.31},{.07,.21,.01,.16}}
-- Keep the bubbles on the Sting half even when both debuffs are missing.
local bubbles={{-.34,.105},{-.22,.06},{.27,.07},{.39,.10}}
for _,spot in ipairs(bubbles) do
 local t=F:CreateTexture(nil,'BACKGROUND',nil,1)
 t:SetTexture('Interface/AddOns/ForeverNextShot/StingBubble')
 t:Hide()
 spot.texture=t
end
-- Reminders belong to the target. Only the shot icons reflect range.
local lastRed,lastGreen,lastWidth
local function glow(red,green)
 local width=F:GetHeight()
 local dual=F:GetWidth()>width
 if red==lastRed and green==lastGreen and width==lastWidth then return end
 lastRed,lastGreen,lastWidth=red,green,width
 local round=db.roundIcons
 local radius=width/2
 for _,spot in ipairs(bubbles) do
  local t=spot.texture
  if green then
   local size=math.max(3,width*spot[2])
   t:SetSize(size,size)
   t:ClearAllPoints()
   local x,y=F:GetWidth()*spot[1],-2-math.max(1,width/48)*2.6
   if round then
    local center=dual and (F:GetWidth()-width)/2 or 0
    local dx=x-(x<0 and -center or center)
    y=y+radius-math.sqrt(math.max(0,radius*radius-dx*dx))
   end
   t:SetPoint('CENTER',F,'BOTTOM',x,y)
   t:Show()
  else t:Hide() end
 end
 if round and not glowLayers[2] then
  glowLayers[2]=glowPair(true)
  glowLayers[3]=glowPair(true)
 end
 for index,layers in ipairs(glowLayers) do
  local active=(not round and index==1) or (round and (index==2 or (index==3 and dual)))
  local left=index==3 and F:GetWidth()-width or 0
  local right=round and left+width or F:GetWidth()
  for i,pair in ipairs(layers) do
   local pad=2+math.max(1,width/48)*i
   local x1,x2=left-pad,right+pad
   if active and pair.mask then
    pair.mask:ClearAllPoints()
    pair.mask:SetPoint('TOPLEFT',F,'TOPLEFT',left-pad,pad)
    pair.mask:SetSize(width+2*pad,width+2*pad)
   end
   for side,t in ipairs(pair) do
    if active and (red or green) then
     t:ClearAllPoints()
     t:SetPoint('TOPLEFT',F,side==1 and 'TOPLEFT' or 'LEFT',x1,side==1 and pad or 0)
     t:SetPoint('BOTTOMRIGHT',F,side==1 and 'LEFT' or 'BOTTOMLEFT',x2,side==1 and 0 or -pad)
     if red and (side==1 or not green) then
      t:SetColorTexture(1,.08,.06,glowAlpha[i])
     else
      local p=poison[i]
      t:SetColorTexture(p[1],p[2],p[3],p[4])
     end
     t:Show()
    else t:Hide() end
   end
  end
 end
end
local dragging,positioning,editing=false,false,false
local function endPlacement()
 positioning=false
 F:EnableMouse(editing or not db.locked)
end
local function stopDragging()
 if not dragging then return end
 dragging=false
 F:StopMovingOrSizing()
 local p,_,r,x,y=F:GetPoint()
 db.point={p,r,x,y}
 if positioning then endPlacement() end
end
local function setLocked(locked)
 if locked then stopDragging(); endPlacement() end
 db.locked=locked
 F:EnableMouse(editing or not locked)
end
F:SetScript('OnDragStart',function(self)
 if db and (editing or positioning or not db.locked) then self:StartMoving(); dragging=true end
end)
F:SetScript('OnDragStop',stopDragging)
F:SetScript('OnHide',stopDragging)
local function syncMini()
 local name='ForeverNextShot'
 local icon=LibStub('LibDBIcon-1.0')
 local broker=LibStub('LibDataBroker-1.1')
 if not work.launcher then
  db.icon=db.icon or {minimapPos=math.deg(db.minimapAngle or math.rad(220))%360}
  db.icon.hide=db.minimap==false
  work.launcher=broker:NewDataObject(name,{
   type='launcher',label='Forever Next Shot',icon='Interface/Icons/Ability_Hunter_CriticalShot',
   OnClick=work.toggleSettings,
   OnTooltipShow=function(tip) tip:AddLine('Forever Next Shot'); tip:AddLine('Click for settings. Drag to move.') end,
  })
  icon:Register(name,work.launcher,db.icon)
 end
 db.icon.hide=db.minimap==false
 if db.icon.hide then icon:Hide(name) else icon:Show(name) end
end
local tiles={mm={'arcane','aimed'},bm={'hawk','aimed'}}
-- Both profiles use the same pair of independently timed tiles.
function work.addPool(slot,mask)
 local pool=slot:CreateTexture(nil,'ARTWORK',nil,1)
 pool:SetTexture('Interface/AddOns/ForeverNextShot/ManaPool')
 pool:SetAllPoints(slot.icon)
 if mask then pool:AddMaskTexture(mask) else shapeTexture(slot,pool) end
 pool:Hide()
 slot.pool=pool
end

-- Range takes priority. Only an explicit power failure gets the blue pool.
function work.paintShot(slot,id,delay,preview)
 local outside=not preview and read(C_Spell.IsSpellInRange,id,'target')==false
 local mana,blocked=false,outside
 if not preview and not outside and C_Spell.IsSpellUsable then
  local usable,lowPower=C_Spell.IsSpellUsable(id)
  mana=public(lowPower) and lowPower==true
  blocked=mana or (public(usable) and usable==false)
 end
 local icon=slot.icon
 icon:SetTexture(read(C_Spell.GetSpellTexture,id) or 134400)
 if icon.SetDesaturation then
  icon:SetDesaturation((outside or mana) and 1 or delay>0 and .5 or 0)
 else
  icon:SetDesaturated(outside or mana)
 end
 slot.pool:SetShown(mana)
 if mana then
  icon:SetVertexColor(.14,.65,1)
 else
  local brightness=outside and .85 or blocked and .5 or delay>0 and .82 or 1
  icon:SetVertexColor(brightness,brightness,brightness)
 end
 return blocked
end

local function reminderTile(side)
 local tile=CreateFrame('Frame',nil,F)
 tile:SetPoint(side,F,side,0,0)
 tile:EnableMouse(false)
 tile.icon=tile:CreateTexture(nil,'ARTWORK')
 tile.icon:SetAllPoints()
 shapeTexture(tile,tile.icon)
 tile.ring=portraitRing(tile)
 tile.icon:SetTexCoord(.07,.93,.07,.93)
 work.addPool(tile)
 tile.swipe,tile.timer=cooldownOverlay(tile)
 tile.name=tile:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 tile.name:SetPoint('TOP',tile,'BOTTOM',0,-3)
 tile:Hide()
 return tile
end
local leftTile=reminderTile('LEFT')
local rightTile=reminderTile('RIGHT')
-- Never reparent, move or fade Blizzard buttons. Restore only a row we hid.
local hiddenRow,hookedRow,hawkStatus
local function rowLocked(row)
 return InCombatLockdown() and (not row.IsProtected or row:IsProtected())
end
local function syncHawks()
 local want=db.spec=='bm' and db.profiles.bm.hideBlizzardRow==true
 if not want and not hiddenRow then hawkStatus='unchanged'; return end
 local row=TotemFrame or (PlayerFrame and PlayerFrame.TotemFrame)
 if hiddenRow and (not want or hiddenRow~=row) then
  if rowLocked(hiddenRow) then hawkStatus='restore after combat'; return end
  local old=hiddenRow
  hiddenRow=nil
  if not old:IsShown() then old:Show() end
 end
 if not want then hawkStatus='unchanged'; return end
 if not row then hawkStatus='unavailable'; return end
 -- Blizzard may show the row again on every summon, including in combat.
 if rowLocked(row) then
  hawkStatus=row:IsShown() and 'protected until combat ends' or 'hidden'
  return
 end
 if hookedRow~=row then
  row:HookScript('OnShow',syncHawks)
  hookedRow=row
 end
 if row:IsShown() then
  row:Hide()
  hiddenRow=row
 end
 hawkStatus='hidden'
end
local appliedRound
local function applyShape(round)
 if appliedRound==round then return end
 for _,entry in ipairs(shaped) do
  if round then entry[1]:AddMaskTexture(entry[2])
  elseif appliedRound then entry[1]:RemoveMaskTexture(entry[2]) end
 end
 if round or appliedRound then
  local atlas=round and C_Texture.GetAtlasInfo('CircleMask')
  for _,entry in ipairs(swipes) do
   local swipe=entry[1]
   if atlas then
    swipe:SetSwipeTexture(atlas.file or atlas.filename)
    swipe:SetTexCoordRange({x=atlas.leftTexCoord,y=atlas.topTexCoord},{x=atlas.rightTexCoord,y=atlas.bottomTexCoord})
   else
    swipe:SetSwipeTexture('Interface/Buttons/WHITE8X8')
    swipe:SetTexCoordRange({x=0,y=0},{x=1,y=1})
   end
   if swipe.SetUseCircularEdge then swipe:SetUseCircularEdge(round) end
  end
 end
 border:SetShown(not round)
 appliedRound=round
end
local layoutSize,layoutSlots,layoutRound,layoutSpec
local function layoutTiles(slots)
 local size=db.size or 64
 local round=db.roundIcons==true
 if layoutSize==size and layoutSlots==slots and layoutRound==round and layoutSpec==work.profile() then return end
 applyShape(round)
 layoutRound,layoutSpec=round,work.profile()
 layoutSize,layoutSlots=size,slots
 F:SetSize(slots==2 and size*2+4 or size,size)
 leftTile:SetSize(size,size)
 rightTile:SetSize(size,size)
 local inset=round and size*.075 or 0
 local function fit(region,parent)
  region:ClearAllPoints()
  region:SetPoint('TOPLEFT',parent,'TOPLEFT',inset,-inset)
  region:SetPoint('BOTTOMRIGHT',parent,'BOTTOMRIGHT',-inset,inset)
 end
 fit(tex,F)
 fit(leftTile.icon,leftTile)
 fit(rightTile.icon,rightTile)
 for _,entry in ipairs(swipes) do fit(entry[1],entry[2]) end
 for _,ring in ipairs({mainRing,leftTile.ring,rightTile.ring}) do
  ring:SetSize(size*1.16,size*1.16)
  ring:ClearAllPoints()
  ring:SetPoint('CENTER',size*.039,-size*.058)
  ring:SetShown(round and ring~=mainRing)
 end
 local scale=math.max(.7,math.min(1.6,size/58))

 leftTile.timer:SetScale(scale)
 rightTile.timer:SetScale(scale)
end
-- Keep the two most recent successful summons as a fallback when the
-- client cannot identify the native slots. Arcane never consumes a Hawk.
local olderHawk,newerHawk,castAt=0,0,-1
-- Arcane uses the filler slot until the next successful summon.
local hawkNext=false
local liveHawks,hawkSource,nextScan=0,'estimated',0
local firstExpiry
local hawkTimes={}
local function clearHawks()
 wipe(hawkTimes)
 firstExpiry=nil
 hawkNext=false
 olderHawk,newerHawk,castAt=0,0,-1
 liveHawks,hawkSource,nextScan=0,'estimated',0
end
local function activeHawks()
 local t=now()
 if t<nextScan then work.wake(nextScan); return liveHawks end
 nextScan=math.huge
 wipe(hawkTimes)
 local estimated=(olderHawk>t and 1 or 0)+(newerHawk>t and 1 or 0)
 local found,complete=0,true
 local earliest,timed=nil,0
 if GetTotemInfo then
  for slot=1,MAX_TOTEMS or 4 do
   local active,name,start,duration,_,_,id=GetTotemInfo(slot)
   if not public(active) or active==nil then
    complete=false
   elseif active then
    local named=public(name) and type(name)=='string' and name~=''
    local knownID=public(id) and type(id)=='number' and id>0
    if family(knownID and id,named and name)=='hawk' then
     if public(start) and public(duration) and type(start)=='number' and type(duration)=='number' then
      local expiry=start+duration
      if expiry>t then
       found,timed=found+1,timed+1
       if found<=2 then hawkTimes[found],hawkTimes[found+2]=expiry,duration end
       earliest=math.min(earliest or expiry,expiry)
      end
     else found=found+1 end
    elseif not named and not knownID then complete=false end
   end
  end
 else complete=false end
 -- Let a new summon reach the native row before trusting a smaller count.
 if found>=2 or (complete and t-castAt>.5 and (found>0 or hawkSource=='Blizzard')) then
  liveHawks,hawkSource=math.min(found,2),'Blizzard'
 else
  liveHawks,hawkSource=math.max(found,estimated),'estimated'
 end
 firstExpiry=nil
 if liveHawks>=2 then
  if timed>=2 then firstExpiry=earliest
  elseif estimated>=2 then firstExpiry=math.min(earliest or olderHawk,olderHawk) end
 end
 if earliest then nextScan=earliest end
 if hawkSource=='estimated' then
  for _,expiry in ipairs({olderHawk,newerHawk,castAt+.51}) do
   if expiry>t then nextScan=math.min(nextScan,expiry) end
  end
 end
 if nextScan<math.huge then work.wake(nextScan) end
 return liveHawks
end
local function arcaneWindow(delay)
 -- Two 18s Hawks summoned 6s apart leave 6s at the normal filler slot.
 -- Allow one second of drift before reserving this cast for a refresh.
 if activeHawks()<2 or not firstExpiry then return false end
 local cutoff=firstExpiry-spells.hawk[3]+1
 work.wake(cutoff+.01)
 return now()+delay<=cutoff
end
local function paintTile(tile,k,preview)
 local s=spells[k]
 local source=k
 local delay=preview and 0 or cooldown(k)
 if not preview and k=='hawk' and spells.arcane.known then
  local shared=cooldown('arcane')
  if shared>delay then source,delay='arcane',shared end
  if not hawkNext and enabled('arcane') and arcaneWindow(delay) then
   k,s='arcane',spells.arcane
  end
 end
 work.paintShot(tile,s.id,delay,preview)
 tile.swipe(source,delay)
 work.countdown(tile.timer,delay<math.huge and delay or 0,1)
 tile.name:SetText(db.labels and not preview and (k=='hawk' and 'Hawk' or k=='arcane' and 'Arcane' or 'Aimed') or '')
 tile:Show()
end
local function showTiles(preview)
 local order=tiles[work.profile()]
 local first,second=order[1],order[2]
 local left=enabled(first) and (preview or spells[first].known)
 local right=enabled(second) and (preview or spells[second].known)
 layoutTiles(left and right and 2 or 1)
 mainRing:SetShown(db.roundIcons and not (left or right) or false)
 tex:SetTexture(nil)
 label:SetText('')
 border:SetAlpha(1)
 if left then paintTile(leftTile,first,preview) else leftTile:Hide() end
 if right then paintTile(rightTile,second,preview) else rightTile:Hide() end
 if not left and not right then return false end
 F:Show()
 return true
end
local trapBadge,trapIcon=cornerBadge('BOTTOMRIGHT',1,.58,.18)
local trapSlot=0
local function updateTrapBadge()
 if enabled('traps') then
  for index,id in ipairs(traps) do
   local icon=readySpell(id) and read(C_Spell.GetSpellTexture,id)
   if icon then
    trapSlot=index
    trapIcon:SetTexture(icon)
    trapBadge:Show()
    return true
   end
  end
 end
 trapSlot=0
 trapBadge:Hide()
 return false
end
local grip=CreateFrame('Button',nil,F)
grip:SetSize(18,18)
grip:SetPoint('BOTTOMRIGHT',F,'BOTTOMRIGHT',4,-4)
grip:SetNormalTexture('Interface/ChatFrame/UI-ChatIM-SizeGrabber-Up')
grip:SetHighlightTexture('Interface/ChatFrame/UI-ChatIM-SizeGrabber-Highlight')
grip:SetPushedTexture('Interface/ChatFrame/UI-ChatIM-SizeGrabber-Down')
grip:Hide()
-- Preview slots independently of readiness. Never change live rotation state.
local samples={buffs={},cooldowns={},traps={}}
local previewStart=0
local function buildSamples()
 previewStart=now()
 samples={buffs={},cooldowns={},traps={}}
 local function add(list,key,texture)
  if texture then list[#list+1]={key,texture} end
 end
 local function spell(list,key,id)
  if id then add(list,key,read(C_Spell.GetSpellTexture,id)) end
 end
 spell(samples.buffs,'trueshot',trueshotID)
 spell(samples.buffs,'aspect',aspectID)
 spell(samples.cooldowns,'wrath',burstIDs.wrath)
 spell(samples.cooldowns,'rapid',burstIDs.rapid)
 for slot=13,14 do
  local id=read(GetInventoryItemID,'player',slot)
  if id and read(C_Item and C_Item.GetItemSpell or GetItemSpell,id) then
   add(samples.cooldowns,'trinkets',read(GetInventoryItemTexture,'player',slot))
  end
 end
 for _,id in ipairs(traps) do spell(samples.traps,'traps',id) end
end
local function previewBadges()
 local step=math.floor((now()-previewStart)/2)
 local function sample(frame,icon,list,fallback)
  local item=#list>0 and list[list==samples.buffs and step%#list+1 or 1]
  icon:SetTexture(item and item[2] or fallback)
  frame:SetAlpha(item and enabled(item[1]) and 1 or .5)
  frame:Show()
 end
 sample(buffBadge,buffIcon,samples.buffs,'Interface/Icons/Ability_TrueShot')
 sample(badge,badgeIcon,samples.cooldowns,'Interface/Icons/Ability_Hunter_RunningShot')
 sample(trapBadge,trapIcon,samples.traps,'Interface/Icons/Spell_Frost_FreezingBreath')
 glow(enabled('mark'),enabled('sting'))
end
-- The preview and debuff timers share the native Hawk portrait styling.
local function portraitRow(parent,single)
 local row=CreateFrame('Frame',nil,parent)
 row:SetSize(single and 31 or 68,37)
 row:EnableMouse(false)
 row:Hide()
 row.slots={}
 for i=1,single and 1 or 2 do
  local slot=CreateFrame('Frame',nil,row)
  slot:SetSize(31,37)
  slot:SetPoint('CENTER',row,'CENTER',single and 0 or (i-1.5)*31,0)
  slot:EnableMouse(false)
  local icon=slot:CreateTexture(nil,'ARTWORK')
  icon:SetSize(22,22)
  icon:SetPoint('CENTER')
  local mask=slot:CreateMaskTexture()
  mask:SetAtlas('CircleMask')
  mask:SetAllPoints(icon)
  icon:AddMaskTexture(mask)
  local rim=slot:CreateTexture(nil,'OVERLAY')
  rim:SetAtlas('UI-HUD-UnitFrame-TotemFrame')
  rim:SetSize(30,30)
  rim:SetPoint('CENTER',icon,'CENTER',1,-1.5)
  local text=slot:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  text:SetPoint('TOP',slot,'BOTTOM',0,5)
  text:SetShadowOffset(1,-1)
  slot.icon,slot.text=icon,text
  if single then work.addPool(slot,mask) end
  row.slots[i]=slot
 end
 return row
end
local hawkRow=portraitRow(leftTile)
for _,slot in ipairs(hawkRow.slots) do
 local swipe=CreateFrame('Cooldown',nil,slot,'CooldownFrameTemplate')
 swipe:SetAllPoints(slot.icon)
 swipe:EnableMouse(false)
 swipe:SetHideCountdownNumbers(true)
 swipe:SetDrawEdge(false)
 swipe:SetSwipeColor(0,0,0,.55)
 slot.swipe=swipe
end
local sniperRow=portraitRow(F,true)
do
 local slot=sniperRow.slots[1]
 slot.paint=cooldownOverlay(slot,slot.icon)
end
local function paintSniper(preview)
 if work.profile()~='mm' or not enabled('sniper') or (not preview and not spells.sniper.known) then
  sniperRow:Hide()
  return false
 end
 local size=F:GetHeight()
 local scale=math.min(1,math.max(.65,size/60))
 local gap=math.max(db.labels and 19 or 0,math.ceil(5+6*math.max(1,size/48)))
 local paired=leftTile:IsShown() and rightTile:IsShown()
 local offset=not paired and enabled('debuffTimers') and (leftTile:IsShown() or rightTile:IsShown()) and -32*scale or 0
 sniperRow:SetScale(scale)
 sniperRow:ClearAllPoints()
 sniperRow:SetPoint('TOP',F,'BOTTOMLEFT',(size/2+offset)/scale,-gap/scale)
 local slot=sniperRow.slots[1]
 local id=spells.sniper.id
 local delay=preview and 0 or cooldown('sniper')
 local blocked=work.paintShot(slot,id,delay,preview)
 slot.paint('sniper',delay)
 if preview then
  slot.text:SetTextColor(1,1,1)
  slot.text:SetText('8')
 elseif delay>0 and delay<math.huge then
  slot.text:SetTextColor(1,1,1)
  work.countdown(slot.text,delay,1)
 elseif delay>0 or blocked then
  slot.text:SetText('')
 else
  slot.text:SetTextColor(.45,1,.45)
  slot.text:SetText('Ready')
 end
 sniperRow:Show()
 return true
end
local debuffs=portraitRow(F)
local function paintDebuff(slot,k,active,expires,estimated)
 if slot.native then slot.native:Hide() end
 if not active then slot:Hide(); return end
 local remaining=math.ceil((expires or 0)-now())
 local value='?'
 if remaining>0 then
  if remaining>=60 then value=string.format('%d:%02d',math.floor(remaining/60),remaining%60)
  else value=remaining..' s' end
  if estimated then value='~'..value end
 end
 slot.icon:SetTexture(read(C_Spell.GetSpellTexture,spells[k].id) or 134400)
 -- Route restricted aura durations straight into a native countdown widget.
 local entry=work.auras[k]
 if estimated and entry and entry.instance and C_UnitAuras and C_UnitAuras.GetAuraDuration then
  if not slot.native then
   local cd=CreateFrame('Cooldown',nil,slot,'CooldownFrameTemplate')
   cd:SetAllPoints(slot.icon)
   cd:EnableMouse(false)
   cd:SetDrawEdge(false)
   cd:SetDrawSwipe(false)
   cd:SetHideCountdownNumbers(false)
   cd:Hide()
   slot.native=cd
  end
  if slot.native.SetCooldownFromDurationObject then
   local obj=C_UnitAuras.GetAuraDuration('target',entry.instance)
   if obj then
    slot.native:SetCooldownFromDurationObject(obj)
    slot.native:Show()
    value=''
   end
  end
 end
 if value~='' and remaining>0 and (not editing or InCombatLockdown()) then work.wake(expires-remaining+1) end
 slot.text:SetText(value)
 slot.text:SetScale(#value>=5 and .82 or 1)
 if remaining>0 and remaining<=3 then slot.text:SetTextColor(1,.67,.2)
 else slot.text:SetTextColor(1,1,1) end
 slot:Show()
end
local function positionDebuffs()
 local singleMM=work.profile()=='mm' and leftTile:IsShown() and not rightTile:IsShown()
 if not enabled('debuffTimers') or not (rightTile:IsShown() or singleMM) then
  debuffs:Hide()
  return false
 end
 local size=F:GetHeight()
 local scale=math.min(1,math.max(.65,size/60))
 local gap=math.max(db.labels and 19 or 0,math.ceil(5+6*math.max(1,size/48)))
 local offset=0
 if work.profile()=='mm' and sniperRow:IsShown() then
  offset=leftTile:IsShown() and rightTile:IsShown() and math.max(0,51*scale-size-4) or 19*scale
 elseif work.profile()=='bm' and enabled('hawkCount') and leftTile:IsShown() then
  offset=math.max(0,62*scale+2-size-4)
 end
 if debuffs.size~=size or debuffs.scaleFactor~=scale or debuffs.gap~=gap or debuffs.offset~=offset then
  debuffs:SetScale(scale)
  debuffs:ClearAllPoints()
  debuffs:SetPoint('TOP',F,'BOTTOMRIGHT',(offset-size/2)/scale,-gap/scale)
  debuffs.size,debuffs.scaleFactor,debuffs.gap,debuffs.offset=size,scale,gap,offset
 end
 debuffs:Show()
 return true
end
-- Keep recent combat changes across pulls and Feign Death, without chat spam.
work.history={}
function work.logChange(message)
 local rows=work.history
 if #rows>=96 then table.remove(rows,1) end
 rows[#rows+1]=('%.1f %s'):format(now(),message)
end
local function logDebuffs(mark,sting)
 if not InCombatLockdown() then return end
 local record=targets[currentGUID or epoch]
 local range=read(C_Spell.IsSpellInRange,spells.sting.id,'target')
 local scan=work.canScan()
 local m=mark and work.auras.mark
 local s=sting and work.auras.sting
 local last=work.lastSnapshot
 if last and last.epoch==epoch and last.record==record and last.range==range and last.scan==scan
  and last.mark==(m and m.active) and last.sting==(s and s.active)
  and last.me==(m and m.estimated) and last.se==(s and s.estimated)
  and last.mt==(m and m.expiry) and last.st==(s and s.expiry) then return end
 work.lastSnapshot={epoch=epoch,record=record,range=range,scan=scan,
  mark=m and m.active,sting=s and s.active,me=m and m.estimated,se=s and s.estimated,
  mt=m and m.expiry,st=s and s.expiry}
 local function status(a)
  if not a then return 'off' end
  if not a.active then return 'missing' end
  return (a.estimated and '~' or '=')..math.ceil(math.max(0,(a.expiry or now())-now()))
 end
 if record and not record.logID then record.logID=epoch end
 local target=currentGUID and record and ('T'..record.logID) or ('?'..epoch)
 work.logChange(target..(scan and ' scan' or ' restricted')..
  (range==true and ' in' or range==false and ' out' or ' range?')..
  ' HM '..status(m)..' SS '..status(s))
end
local function targetReminders()
 local showTimers=positionDebuffs()
 local mark=enabled('mark') and spells.mark.known
 local sting=enabled('sting') and spells.sting.known
 local marked,expires,estimated
 if mark then marked,expires,estimated=aura('mark') end
 if showTimers then paintDebuff(debuffs.slots[1],'mark',mark and marked,expires,estimated) end
 local stung
 if sting then stung,expires,estimated=aura('sting') end
 logDebuffs(mark,sting)
 if showTimers then paintDebuff(debuffs.slots[2],'sting',sting and stung,expires,estimated) end
 return mark and not marked,sting and not stung
end
local function paintHawks(preview)
 if work.profile()~='bm' or not enabled('hawkCount') or not leftTile:IsVisible() then
  hawkRow:Hide()
  return
 end
 local n=preview and 2 or activeHawks()
 if n==0 then hawkRow:Hide(); return end
 local size=F:GetHeight()
 local scale=math.min(1,math.max(.65,size/60))
 local gap=math.max(db.labels and 19 or 0,math.ceil(5+6*math.max(1,size/48)))
 if hawkRow.scale~=scale or hawkRow.gap~=gap then
  hawkRow:SetScale(scale)
  hawkRow:ClearAllPoints()
  hawkRow:SetPoint('TOP',leftTile,'BOTTOM',0,-gap/scale)
  hawkRow.scale,hawkRow.gap=scale,gap
 end
 local t=now()
 for i,slot in ipairs(hawkRow.slots) do
  local expires,length=hawkTimes[i],hawkTimes[i+2]
  local estimate=false
  if preview then expires=t+(i==1 and 4 or 10)
  elseif not expires and hawkSource=='estimated' then
   expires,length,estimate=(i==n and newerHawk or olderHawk),18,true
   if hawkTimes[1] and math.abs(expires-hawkTimes[1])<.5 then expires=olderHawk end
  end
  paintDebuff(slot,'hawk',i<=n,expires,estimate)
  if i<=n and not preview and expires and expires>t and length and length>0 then
   if slot.expiry~=expires or slot.length~=length then
    slot.swipe:SetCooldown(expires-length,length)
    slot.expiry,slot.length=expires,length
   end
   slot.swipe:Show()
  else
   slot.swipe:Hide()
   slot.expiry=nil
  end
 end
 hawkRow:Show()
end
local function previewIcon()
 local pair=showTiles(true)
 paintSniper(true)
 if editing then
  previewBadges()
  if positionDebuffs() then
   paintDebuff(debuffs.slots[1],'mark',enabled('mark'),now()+83,false)
   paintDebuff(debuffs.slots[2],'sting',enabled('sting'),now()+9,false)
  end
 else
  debuffs:Hide()
  trapBadge:Hide(); sniperRow:Hide(); badge:Hide(); buffBadge:Hide()
  glow(false,false)
 end
 if not pair then tex:SetTexture(read(C_Spell.GetSpellTexture,spells.arcane.id) or 134400) end
 tex:SetDesaturated(false)
 tex:SetVertexColor(1,1,1)
 border:SetAlpha(1)
 label:SetText(editing and pair and '' or positioning and 'Drag to position' or (InCombatLockdown() and 'Preview' or 'Preview - drag corner to resize'))
 F:Show()
end
local function updateDisplay()
 if not db then return end
 local combat=InCombatLockdown()
 local edit=editing and not combat
 if edit then grip:Show() else grip:Hide() end
 if positioning then
  if not combat then previewIcon(); return end
  stopDragging()
  endPlacement()
 end
 if edit then previewIcon(); return end
 -- Cache player buffs before combat, even if the target HUD is hidden.
 scanBuffs()
 work.dead=read(UnitIsDeadOrGhost,'target')==true
 if not UnitExists('target') or read(UnitCanAttack,'player','target')~=true or work.dead or (db.combat and not combat) then
  F:Hide()
  return
 end
 local hasTiles=showTiles(false)
 local sniperVisible=paintSniper(false)
 local needsBuff=updateBuffBadge()
 local red,green=targetReminders()
 updateBadge()
 local trapReady=updateTrapBadge()
 glow(red,green)
 if hasTiles then return end
 if trapReady or sniperVisible or needsBuff or red or green then
  border:SetAlpha(.25)
  F:Show()
 else F:Hide() end
end
local function update()
 if work.timer then work.timer:Cancel(); work.timer=nil end
 if work.clock then work.clock:Cancel(); work.clock=nil end
 work.deadline=nil
 wipe(work.texts)
 updateDisplay()
 local preview=editing and not InCombatLockdown()
 if db then syncHawks(); paintHawks(preview) end
 if preview then work.wake(previewStart+(math.floor((now()-previewStart)/2)+1)*2) end
 if work.deadline then
  work.timer=C_Timer.NewTimer(math.max(.01,work.deadline-now()+.003),work.queue)
 end
 if next(work.texts) then work.tick() end
end
function work.flush()
 work.queued=nil
 if pendingResolve and not InCombatLockdown() then
  pendingResolve=false
  resolve()
  if editing then buildSamples(); work.refreshSettings() end
 end
 update()
end
function work.queue()
 if work.queued then return end
 work.queued=true
 C_Timer.After(0,work.flush)
end
work.sent={}
F:SetScript('OnEvent',function(self,event,unit,cast,id,sentID)
 -- Both cast events are registered for the player only. SENT includes a
 -- target name before the cast GUID. Never count a request as a success.
 if event=='UNIT_SPELLCAST_SENT' then
  -- Requests can overlap across target swaps. Retire unconfirmed casts
  -- on subsequent sends so failed requests don't accumulate.
  local time=now()
  for guid,request in pairs(work.sent) do
   if time-request.time>30 then work.sent[guid]=nil end
  end
  if public(id) and id and public(sentID) and sentID then
   local request={id=sentID,epoch=epoch,time=time}
   work.sent[id]=request
   local spell=byID[sentID]
   if spell=='sting' or spell=='mark' then
    request.target=targetKey()
   end
  end
  return
 end
 if event=='UNIT_HEALTH' and work.dead==(read(UnitIsDeadOrGhost,'target')==true) then return end
 if event=='UNIT_AURA' then
  if public(unit) and unit=='player' then work.playerBuffChange(cast)
  elseif public(unit) and unit=='target' then
   if not work.targetChanged(cast) then return end
   wipe(work.auras)
  else buffsScanned=false; wipe(work.auras) end
 elseif event=='PLAYER_REGEN_ENABLED' or event=='PLAYER_REGEN_DISABLED' or event=='PLAYER_ENTERING_WORLD' then
  if event=='PLAYER_REGEN_ENABLED' then work.logChange('combat ended') end
  work.lastSnapshot=nil
  buffsScanned=false
  nextScan=0
  wipe(work.auras)
 end
 if event=='PLAYER_LOGIN' then
  ForeverNextShotDB=ForeverNextShotDB or {}; db=ForeverNextShotDB; db.display=nil; db.lookahead=nil; db.spec=db.spec=='bm' and 'bm' or 'mm'
  if db.specMode~='mm' and db.specMode~='bm' then db.specMode='auto' end
  work.selectProfile()
  db.profiles=db.profiles or {mm={mark=db.mark~=false},bm={}}; db.profiles.mm=db.profiles.mm or {}; db.profiles.bm=db.profiles.bm or {};  if db.locked==nil then db.locked=false end; if db.mark==nil then db.mark=true end; if db.labels==nil then db.labels=false end; if db.combat==nil then db.combat=false end; self:SetSize(db.size or 64,db.size or 64); if db.point then self:ClearAllPoints(); self:SetPoint(db.point[1],UIParent,db.point[2],db.point[3],db.point[4]) end; setLocked(db.locked); resolve()
  db.aimedFirst=nil
  for _,profile in ipairs({db.profiles.mm,db.profiles.bm}) do
   profile.order,profile.auto,profile.recommendSting=nil,nil,nil
  end
  syncMini()
 elseif not db then return
 elseif event=='SPELLS_CHANGED' or event=='PLAYER_TALENT_UPDATE' then
  pendingResolve=true
 elseif event=='PLAYER_DEAD' then clearHawks()
 elseif event=='PLAYER_TOTEM_UPDATE' then
  nextScan=0
 elseif event=='SPELL_RANGE_CHECK_UPDATE' then
  wipe(work.auras)
 elseif event=='PLAYER_TARGET_CHANGED' then
  if InCombatLockdown() and not UnitExists('target') then work.logChange('target cleared') end
  wipe(work.auras)
  work.targetRetryUntil=now()+2
  -- Anonymous records cannot survive a target switch. Keep GUIDs only
  -- while a debuff or in-flight Sting can still matter on a return visit.
  local time=now()
  for key,record in pairs(targets) do
   if key==epoch or math.max(record.mark or 0,record.sting or 0,record.stingPending or 0)<=time then
    targets[key]=nil
   end
  end
  currentGUID=nil
  epoch=epoch+1
 elseif event=='UNIT_AURA' and public(unit) and unit=='target' then
  applyDebuffs(cast)
 elseif event=='UNIT_SPELLCAST_SUCCEEDED' then
  local sent=public(cast) and work.sent[cast]
  if sent then work.sent[cast]=nil end
  if not public(id) or not id or id==0 then id=sent and sent.id or nil end
  if not id then
   work.lastCast='unidentified'
   if InCombatLockdown() then work.logChange('unidentified cast') end
   wipe(work.auras)
   work.queue()
   return
  end
  local key=byID[id] or localized[read(C_Spell.GetSpellName,id)]
  work.lastCast=key or 'other'
  buffCast(key)
  local k=key=='multi' and 'aimed' or key
  local s=spells[k]
  if s then
   if k=='sting' or k=='mark' then
    if InCombatLockdown() then
     work.logChange('cast '..k..(sent and sent.epoch~=epoch and ' after target switch' or ''))
    end
    local key
    if sent and sent.epoch~=epoch then
     -- A late success belongs to the original target. Anonymous keys
     -- only identify a target until the next switch.
     if not sent.target or sent.target==sent.epoch then return end
     key=sent.target
    else
     key=targetKey()
    end
    targets[key]=targets[key] or {}
    work.auras[k]=nil
    -- UNIT_AURA can arrive before SUCCEEDED. Keep its expiry and removal
    -- ID. Without a readable SENT event, allow a short ordering window.
    local record,time=targets[key],now()
    local observed=record[k..'Observed']
    if not observed or observed<(sent and sent.time or time-.5) or (record[k] or 0)<=time then
     record[k]=time+s[3]
     record[k..'Pending']=time+(k=='sting' and 1.5 or .5)
     record[k..'Instance'],record[k..'Observed']=nil,nil
    end
   else
    -- Use the actual cast rank, including Multi-Shot on the Aimed Shot timer.
    local cd=read(C_Spell.GetSpellCooldown,id)
    local base=read(C_Spell.GetSpellBaseCooldown or GetSpellBaseCooldown,id)
    local duration=type(base)=='number' and base>0 and base/1000 or s[3]
    local start=now()
    if cd and public(cd.duration) and type(cd.duration)=='number' and cd.duration>1.6 then
     duration=cd.duration
     if public(cd.startTime) and type(cd.startTime)=='number' and cd.startTime>0 then start=cd.startTime end
    end
    ends[k],durations[k]=start+duration,duration
    if k=='hawk' then
     hawkNext=false
     castAt=now()
     olderHawk,newerHawk= newerHawk,castAt+18
     nextScan=0
     ends.arcane,durations.arcane=ends.hawk,duration
    elseif k=='arcane' then
     hawkNext=true
     ends.hawk,durations.hawk=ends.arcane,duration
    end
   end
  end
 end
 work.queue()
end)
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_DEAD','PLAYER_TOTEM_UPDATE','PLAYER_ENTERING_WORLD',
 'SPELLS_CHANGED','PLAYER_TALENT_UPDATE','PLAYER_TARGET_CHANGED','SPELL_UPDATE_COOLDOWN',
 'SPELL_UPDATE_USABLE','BAG_UPDATE_COOLDOWN','PLAYER_EQUIPMENT_CHANGED','PLAYER_REGEN_ENABLED',
 'PLAYER_REGEN_DISABLED','PLAYER_ALIVE','PLAYER_UNGHOST'}) do
 F:RegisterEvent(e)
end
if C_Spell.EnableSpellRangeCheck then F:RegisterEvent('SPELL_RANGE_CHECK_UPDATE') end
F:RegisterUnitEvent('UNIT_AURA','player','target')
F:RegisterUnitEvent('UNIT_SPELLCAST_SUCCEEDED','player')
F:RegisterUnitEvent('UNIT_SPELLCAST_SENT','player')
F:RegisterUnitEvent('UNIT_FLAGS','target','player')
F:RegisterUnitEvent('UNIT_FACTION','target','player')
F:RegisterUnitEvent('UNIT_HEALTH','target')
local panel=CreateFrame('Frame','ForeverNextShotSettings',UIParent,'PortraitFrameTemplate')
panel:SetSize(696,498)
local settingsTitle='Forever Next Shot - Options'
if panel.SetTitle then panel:SetTitle(settingsTitle)
elseif panel.TitleText then panel.TitleText:SetText(settingsTitle) end
local portraitIcon=read(C_Spell.GetSpellTexture,spells.arcane.id) or 132218
if panel.SetPortraitToAsset then panel:SetPortraitToAsset(portraitIcon)
elseif panel.SetPortraitToTexture then panel:SetPortraitToTexture(portraitIcon)
elseif panel.portrait then panel.portrait:SetTexture(portraitIcon) end
panel:SetClampedToScreen(true)
panel:SetFrameStrata('DIALOG')
panel:Hide()
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag('LeftButton')
table.insert(UISpecialFrames,'ForeverNextShotSettings')
panel:SetScript('OnDragStart',function(self)
 self.dragging=true
 self:StartMoving()
end)
local function finishPanelDrag(self)
 if not self.dragging then return end
 self.dragging=nil
 self:StopMovingOrSizing()
 local x,y=self:GetCenter()
 local cx,cy=UIParent:GetCenter()
 if x and y and cx and cy then db.panelOffset={x-cx,y-cy} end
end
panel:SetScript('OnDragStop',finishPanelDrag)
local refresh
local function createSettings()
 local names={mm='Marksmanship',bm='Beast Mastery'}
 local pages,tabs,rows={},{},{}
 local active='General'
 local function text(parent,x,y,value,font)
  local label=parent:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlight')
  label:SetPoint('TOPLEFT',x,-y)
  label:SetText(value)
  return label
 end
 local function hover(parent)
  local t=parent:CreateTexture(nil,'HIGHLIGHT')
  t:SetAllPoints()
  t:SetColorTexture(1,.86,.55,.075)
 end
 local function button(parent,x,y,w,label,click)
  local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
  b:SetSize(w,24)
  b:SetPoint('TOPLEFT',x,-y)
  b:SetText(label)
  b:SetScript('OnClick',click)
  return b
 end
 text(panel,78,48,'Editing profile','GameFontNormal')
 local status=text(panel,392,48,'')
 local selector=CreateFrame('Button',nil,panel,'BackdropTemplate')
 selector:SetPoint('TOPLEFT',183,-41)
 selector:SetSize(184,28)
 local function field(frame)
  frame:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,
   insets={left=3,right=3,top=3,bottom=3}})
  frame:SetBackdropColor(.055,.04,.025,1)
  frame:SetBackdropBorderColor(.88,.68,.38)
 end
 field(selector)
 selector:SetFontString(text(selector,11,7,''))
 hover(selector)
 local arrow=selector:CreateTexture(nil,'ARTWORK')
 arrow:SetTexture('Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up')
 arrow:SetSize(24,24)
 arrow:SetPoint('RIGHT',-3,0)
 local menu=CreateFrame('Frame',nil,panel,'BackdropTemplate')
 menu:SetPoint('TOPLEFT',selector,'BOTTOMLEFT',0,0)
 menu:SetSize(184,54)
 menu:SetFrameStrata('FULLSCREEN_DIALOG')
 menu:EnableMouse(true)
 field(menu)
 menu:SetBackdropColor(.015,.01,.005,.96)
 menu:Hide()
 panel:SetScript('OnMouseDown',function() menu:Hide() end)
 selector:SetScript('OnClick',function() menu:SetShown(not menu:IsShown()) end)
 for i,key in ipairs({'mm','bm'}) do
  local row=CreateFrame('Button',nil,menu)
  row:SetSize(174,22)
  row:SetPoint('TOPLEFT',5,-5-(i-1)*22)
  row:SetFontString(text(row,6,4,names[key]))
  row:SetText(names[key])
  local highlight=row:CreateTexture(nil,'HIGHLIGHT')
  highlight:SetAllPoints()
  highlight:SetTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight')
  highlight:SetBlendMode('ADD')
  row:SetScript('OnClick',function()
   menu:Hide()
   work.preview=key~=db.spec and key or nil
   refresh()
   update()
  end)
 end
 local function showPage(name)
  menu:Hide()
  active=name
  for id,page in pairs(pages) do
   page:SetShown(id==name)
   local tab=tabs[id]
   tab.bg:SetShown(id==name)
   if id==name then tab.label:SetTextColor(1,1,1)
   else tab.label:SetTextColor(1,.82,0) end
  end
 end
 local sidebar=CreateFrame('Frame',nil,panel,'InsetFrameTemplate')
 sidebar:SetPoint('TOPLEFT',9,-79)
 sidebar:SetSize(157,380)
 for i,name in ipairs({'General','Abilities','Auras','Cooldowns','Appearance'}) do
  local tab=CreateFrame('Button',nil,sidebar)
  tab:SetSize(149,30)
  tab:SetPoint('TOPLEFT',4,-7-(i-1)*30)
  local selected=tab:CreateTexture(nil,'BACKGROUND')
  selected:SetAllPoints()
  selected:SetTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight')
  selected:SetBlendMode('ADD')
  tabs[name]={bg=selected,label=text(tab,10,8,name,'GameFontNormal')}
  hover(tab)
  tab:SetScript('OnClick',function() showPage(name) end)
  local page=CreateFrame('Frame',nil,panel,'InsetFrameTemplate')
  pages[name]=page
  page:SetSize(518,380)
  page:SetPoint('TOPLEFT',169,-79)
  text(page,22,17,name,'GameFontNormalLarge')
  local rule=page:CreateTexture(nil,'ARTWORK')
  rule:SetPoint('TOPLEFT',22,-42)
  rule:SetSize(474,1)
  rule:SetColorTexture(.7,.54,.27,.5)
 end
 showPage(active)
 text(panel,19,472,'Changes are saved immediately.','GameFontDisableSmall')
 button(panel,582,465,104,'Close',function() panel:Hide() end)
 function work.setMode(choice)
  db.specMode=choice
  work.selectProfile()
  work.preview=nil
  if editing then refresh() end
  update()
 end
 local function option(page,index,title,hint,get,set,profile)
  local c=CreateFrame('CheckButton',nil,pages[page],'UICheckButtonTemplate')
  c:SetPoint('TOPLEFT',14,-52-(index-1)*62)
  c:SetSize(32,32)
  c:SetHitRectInsets(0,-452,0,-18)
  text(c,36,9,title)
  text(c,36,29,hint,'GameFontHighlightSmall'):SetTextColor(.76,.73,.66)
  c:SetScript('OnClick',function(self)
   menu:Hide()
   set(not not self:GetChecked())
   refresh()
   update()
  end)
  rows[#rows+1]={control=c,get=get,profile=profile}
 end
 local function setting(page,index,key,title,hint,profile)
  option(page,index,title,hint,function() return db.profiles[work.editProfile()][key]~=false end,
   function(value) db.profiles[work.editProfile()][key]=value end,profile)
 end
 option('General',1,'Auto-detect specialization','Switch the HUD when your specialization changes.',
  function() return db.specMode=='auto' end,
  function(value)
   if value then work.setMode('auto') else db.specMode=db.spec end
  end)
 local guidance=text(pages.General,18,310,'','GameFontHighlightSmall')
 local apply=button(pages.General,18,301,299,'',function() work.setMode(work.editProfile()) end)
 option('General',2,'Show outside combat','Show the HUD when you have a hostile target.',
  function() return not db.combat end,function(v) db.combat=not v end)
 option('General',3,'Show minimap button','Open settings from the minimap.',
  function() return db.minimap~=false end,function(v) db.minimap=v; syncMini() end)
 option('General',4,'Lock HUD position','Prevent dragging when settings are closed.',
  function() return db.locked end,setLocked)
 setting('Abilities',1,'arcane','Arcane Shot','Show the Arcane Shot tile.','mm')
 setting('Abilities',1,'hawk','Summon Hawk','Show the Summon Hawk tile.','bm')
 setting('Abilities',2,'aimed','Aimed Shot','Show the Aimed Shot tile.')
 setting('Abilities',3,'sniper','Sniper Shot cooldown','Show the timer below the left tile.','mm')
 setting('Abilities',3,'arcane','Arcane Shot with two Hawks','Replace Summon Hawk while two Hawks are active.','bm')
 setting('Auras',1,'trueshot','Trueshot Aura','Show a reminder at the top left when missing.')
 setting('Auras',2,'aspect','Aspect of the Hawk','Show a reminder at the top left when missing.')
 setting('Auras',3,'mark',"Hunter's Mark",'A red glow means your target needs a mark.')
 setting('Auras',4,'sting','Serpent Sting','A green glow means your target needs a sting.')
 setting('Auras',5,'debuffTimers','Show Mark and Sting timers','Show remaining time below the shot icons.')
 setting('Cooldowns',1,'wrath','Bestial Wrath','Show when Bestial Wrath is ready.')
 setting('Cooldowns',2,'rapid','Rapid Fire','Show when Rapid Fire is ready.')
 setting('Cooldowns',3,'trinkets','On-use trinkets','Show equipped trinkets with a usable effect.')
 setting('Cooldowns',4,'traps','Traps','Show traps when available.')
 option('Appearance',2,'Round icons','Use circular icons for both specializations.',
  function() return db.roundIcons==true end,function(v) db.roundIcons=v end)
 setting('Appearance',3,'hawkCount','Hawk timers','Show remaining summon times below the Hawk tile.','bm')
 option('Appearance',4,'Hide Blizzard Hawk row','Hide the default summon display.',
  function() return db.profiles.bm.hideBlizzardRow==true end,
  function(v) db.profiles.bm.hideBlizzardRow=v end,'bm')
 local function sync()
  local profile=work.editProfile()
  selector:SetText(names[profile])
  status:SetText('|cffffd100Active HUD|r   '..names[db.spec])
  local manual=db.specMode~='auto'
  guidance:SetText('Choose another profile above to switch the active HUD.')
  guidance:SetShown(manual and profile==db.spec)
  apply:SetShown(manual and profile~=db.spec)
  apply:SetText('Use '..names[profile]..' for gameplay')
  for _,row in ipairs(rows) do
   row.control:SetShown(not row.profile or row.profile==profile)
   local on=row.get()
   row.control:SetChecked(on)
  end
 end
 return pages.Appearance,sync,menu
end
local appearance,syncSettings,profileMenu=createSettings()
local function moveIcon()
 if positioning then
  stopDragging()
  endPlacement()
 elseif InCombatLockdown() then
  print('FNS: Move the icon after combat.')
  return
 else
  panel:Hide()
  positioning=true
  F:EnableMouse(true)
 end
 update()
end
local sizeText=appearance:CreateFontString(nil,'OVERLAY','GameFontNormal')
sizeText:SetPoint('TOPLEFT',18,-66)
local sizeSlider=CreateFrame('Slider','ForeverNextShotSizeSlider',appearance,'OptionsSliderTemplate')
sizeSlider:SetPoint('TOPLEFT',153,-65)
sizeSlider:SetSize(275,17)
if ForeverNextShotSizeSliderLow then ForeverNextShotSizeSliderLow:SetText('24') end
if ForeverNextShotSizeSliderHigh then ForeverNextShotSizeSliderHigh:SetText('200') end
sizeSlider:SetOrientation('HORIZONTAL')
sizeSlider:SetMinMaxValues(24,200)
sizeSlider:SetValueStep(1)
sizeSlider:SetObeyStepOnDrag(true)
local function resizeIcon(value)
 local size=math.max(24,math.min(200,math.floor(value+.5)))
 db.size=size
 layoutTiles(layoutSlots or 1)

 sizeText:SetText('Icon size  '..size)
end
local syncingSize=false
sizeSlider:SetScript('OnValueChanged',function(_,value)
 if syncingSize or not db then return end
 resizeIcon(value)
 update()
end)
local function finishResize()
 grip:SetScript('OnUpdate',nil)
end
grip:RegisterForDrag('LeftButton')
grip:SetScript('OnDragStart',function()
 local x,y=GetCursorPosition()
 local startSize=F:GetHeight()
 local scale=F:GetEffectiveScale()
 grip:SetScript('OnUpdate',function()
  local cx,cy=GetCursorPosition()
  local size=math.floor(startSize+((cx-x)+(y-cy))/scale+.5)
  sizeSlider:SetValue(math.max(24,math.min(200,size)))
 end)
end)
grip:SetScript('OnDragStop',finishResize)
grip:SetScript('OnHide',finishResize)
panel:SetScript('OnShow',function(self)
 local offset=db.panelOffset
 self:ClearAllPoints()
 if type(offset)=='table' and type(offset[1])=='number' and type(offset[2])=='number' then
  self:SetPoint('CENTER',UIParent,'CENTER',offset[1],offset[2])
 else
  self:SetPoint('CENTER',UIParent,'CENTER',-260,0)
 end
 editing=true
 refresh()
 endPlacement()
 buildSamples()
 update()
end)
panel:SetScript('OnHide',function(self)
 finishPanelDrag(self)
 profileMenu:Hide()
 hawkRow:Hide()
 for _,frame in ipairs({badge,buffBadge,sniperRow,trapBadge}) do frame:SetAlpha(1); frame:Hide() end
 editing=false
 work.preview=nil
 stopDragging()
 endPlacement()
 finishResize()
 update()
end)
refresh=function()
 syncingSize=true
 local size=db.size or 64
 sizeSlider:SetValue(size)
 sizeText:SetText('Icon size  '..size)

 syncingSize=false

 syncSettings()
end
work.refreshSettings=refresh
local function toggleSettings()
 if panel:IsShown() then panel:Hide() else panel:Show() end
end
work.toggleSettings=toggleSettings
SLASH_FOREVERNEXTSHOT1='/fns'; SlashCmdList.FOREVERNEXTSHOT=function(msg)
 if not db then return end
 local cmd,arg=msg:match('^(%S*)%s*(.-)$'); cmd=cmd:lower()
 if cmd=='history' then
  local rows=work.history
  if #rows==0 then print('FNS has no combat history yet.'); return end
  local pages=math.ceil(#rows/12)
  local page=math.min(pages,math.max(1,math.floor(tonumber(arg) or 1)))
  local finish=#rows-(page-1)*12
  print('FNS history '..page..'/'..pages..'  ~ estimated, = confirmed, ? unknown ID, range for Sting')
  for i=math.max(1,finish-11),finish do print(rows[i]) end
  return
 end
 if cmd=='cds' then
  local function timing(start,duration,active)
   if not public(start) or not public(duration) or not public(active) then return 'restricted' end
   if active==false or active==0 then return 'inactive' end
   if type(start)~='number' or type(duration)~='number' then return 'timing unavailable' end
   if offCooldown(start,duration) then return 'ready' end
   return ('%.1fs remaining (%.1fs total)'):format(start+duration-now(),duration)
  end
  local function describe(cd)
   local _,state=spellStatus(cd)
   if not cd then return state end
   local detail=timing(cd.startTime,cd.duration,cd.isEnabled)
   return state and state~=detail and (state..' ('..detail..')') or detail
  end
  print('FNS',work.profile(),'combat',InCombatLockdown(),'display',F:IsShown(),'badge',badge:IsShown(),'attackable target',read(UnitCanAttack,'player','target')==true)
  for key,name in pairs({wrath='Bestial Wrath',rapid='Rapid Fire'}) do
   local id=burstIDs[key]
   local cd=id and read(C_Spell.GetSpellCooldown,id)
   print(name,not enabled(key) and 'disabled' or not id and 'not found in spellbook'
    or describe(cd),
    'usable',id and tostring((read(C_Spell.IsSpellUsable,id))) or 'unknown')
  end
  print('Traps',enabled('traps') and 'enabled' or 'disabled','found',#traps,'badge',trapBadge:IsShown())
  for index,id in ipairs(traps) do
   local cd=read(C_Spell.GetSpellCooldown,id)
   print(read(C_Spell.GetSpellName,id) or id,
    describe(cd),
    'icon',read(C_Spell.GetSpellTexture,id)~=nil,'selected',index==trapSlot)
  end
  for slot=13,14 do
   local id=read(GetInventoryItemID,'player',slot)
   local start,duration,active
   if GetInventoryItemCooldown then start,duration,active=GetInventoryItemCooldown('player',slot) end
   print('Trinket',slot,not enabled('trinkets') and 'disabled' or not id and 'empty'
    or not read(C_Item and C_Item.GetItemSpell or GetItemSpell,id) and 'no use spell found'
    or not GetInventoryItemCooldown and 'cooldown unavailable' or timing(start,duration,active),
    'eligible',trinketIcon(slot)~=nil)
  end
  return
 end
 if cmd=='debuffs' then
  if not UnitExists('target') then print('FNS: no target'); return end
  print('FNS 1.36.0 combat',InCombatLockdown(),'last player cast',work.lastCast or 'none',
   'aura scan',work.canScan() and 'allowed' or 'restricted','target ID',currentGUID and 'known' or 'unknown')
  -- Report the existing state even if a subsequent UI refresh fails.
  local record=targets[currentGUID or epoch] or {}
  for _,key in ipairs({'mark','sting'}) do
   local expiry=record[key]
   local cached=work.auras[key]
   local state=expiry and expiry>now() and 'estimated' or 'not detected'
   if cached and cached.active and not cached.estimated then state='confirmed' end
   print(spells[key][1],enabled(key) and 'enabled' or 'disabled',spells[key].known and 'learned' or 'not learned',state,
    expiry and ('%.1fs'):format(math.max(0,expiry-now())) or '')
  end
  return
 end
 if cmd=='buffs' then
  buffsScanned=false
  scanBuffs()
  update()
  local function status(key,id,missing)
   if not enabled(key) then return 'disabled' end
   if not id then return 'not found in spellbook' end
   if missing==nil then return 'unknown' end
   return missing and 'missing' or 'active'
  end
  print('FNS 1.36.0',scanStatus)
  print('Trueshot Aura',status('trueshot',trueshotID,missingTrueshot))
  print('Aspect of the Hawk',status('aspect',aspectID,missingAspect))
  if not enabled('sting') then print('Serpent Sting disabled')
  elseif not UnitExists('target') then print('Serpent Sting: no target')
  else
   aura('sting')
   print('Serpent Sting',stingStatus)
  end
  return
 elseif cmd=='why' then
  print('FNS 1.36.0',work.profile(),table.concat(tiles[work.profile()],' + '))
  if UnitExists('target') then
   print('Mark',aura('mark') and 'active' or 'missing','Sting',aura('sting') and 'active' or 'missing')
  end
  if work.profile()=='bm' then
   print('Summon Hawk',spells.hawk.known and spells.hawk.id or 'not learned')
   nextScan=0
   local n=activeHawks()
   print('Active Hawks',n,hawkSource,'first expiry',firstExpiry and ('%.1fs'):format(firstExpiry-now()) or 'unknown')
   if hawkNext then print('Arcane used, waiting for next Summon Hawk') end
   print('Blizzard summon row',hawkStatus)
  end
  if work.profile()=='mm' then
   local delay,reason=shotDelay('sniper',false)
   print('Sniper Shot (below left tile)',reason or (delay==0 and 'ready' or string.format('%.1fs',delay)))
  end
  return
 elseif cmd=='move' then moveIcon(); return
 elseif cmd=='unlock' then
  setLocked(false)
  if not F:IsShown() and not InCombatLockdown() then moveIcon(); return end
 elseif cmd=='lock' then setLocked(true)
 elseif cmd=='size' then resizeIcon(tonumber(arg) or 64)
 elseif cmd=='mm' or cmd=='bm' then work.setMode(cmd); return
 elseif cmd=='toggle' or cmd=='trueshot' or spells[cmd] or cmd=='ss' or cmd=='hm' then local k=cmd=='toggle' and arg or cmd; if k=='ss' then k='sting' elseif k=='hm' then k='mark' end; if spells[k] or k=='trueshot' or k=='aspect' or k=='traps' then db.profiles[work.profile()][k]=not enabled(k); print('FNS '..k..':',enabled(k)) end
 elseif cmd=='labels' then db.labels=not db.labels
 elseif cmd=='combat' then db.combat=not db.combat
 elseif cmd=='reset' then clearHawks(); wipe(work.auras); targets={}; ends,durations={},{}; F:ClearAllPoints(); F:SetPoint('CENTER',UIParent,'CENTER',0,-120); db.point=nil
 elseif cmd=='minimap' then db.minimap=db.minimap==false; syncMini()
 elseif cmd=='' or cmd=='settings' then toggleSettings(); return
 else print('/fns | buffs | why | mm | bm | toggle <spell> | move | unlock | lock | size | labels | combat | minimap | reset') end
 if panel:IsShown() then refresh() end
 update()
end
F:Hide()
