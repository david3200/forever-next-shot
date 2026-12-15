local F=CreateFrame('Frame','ForeverNextShotFrame',UIParent)
local spells={mark={'Hunter\'s Mark',14325,120},sting={'Serpent Sting',25295,15},arcane={'Arcane Shot',14287,6},aimed={'Aimed Shot',20904,6},sniper={'Sniper Shot',1310786,15}}
spells.hawk={'Hawk',0,6}
local ends, targets, byID={}, {}, {}
local db, current, epoch, elapsed=nil,nil,0,0
local function public(v) return not issecretvalue or not issecretvalue(v) end
local function safe(fn,...) if not fn then return nil end local ok,v=pcall(fn,...) if ok and public(v) then return v end end
local function now() return GetTime() end
-- Keep the same record if the target GUID becomes restricted on combat entry.
-- Forget the association on every target change, including unknown targets.
local currentGUID
local function targetKey()
 local guid=safe(UnitGUID,'target')
 if guid and not currentGUID and targets[epoch] then
  targets[guid],targets[epoch]=targets[epoch],nil
 end
 currentGUID=guid or currentGUID
 return currentGUID or epoch
end
local function matches(k,s,name) return name==s[1] or (k=='hawk' and (name=='Summon Hawk' or name=='Call Hawk')) end
local trueshotID,aspectID,autoID
local buffsScanned,missingTrueshot,missingAspect
local buffRetry,scanStatus=0,'not scanned'
local buffTextures={}
local function scanBuffs()
 if not trueshotID and not aspectID then return end
 if buffsScanned and (not buffRetry or now()<buffRetry) then return end
 buffsScanned=true
 buffRetry=now()+1
 scanStatus='limited scan (last known or estimated)'
 if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return end
 local trueshot,aspect,complete=false,false,true
 for i=1,255 do
  local ok,a=pcall(C_UnitAuras.GetAuraDataByIndex,'player',i,'HELPFUL')
  if not ok then break end
  if not public(a) then
   complete=false
  elseif not a then
   -- An empty list in combat can mean the client withheld aura data.
   if complete and (i>1 or not InCombatLockdown()) then
    missingTrueshot,missingAspect=not trueshot,not aspect
    scanStatus='readable scan'
    buffRetry=nil
   end
   break
  elseif not public(a.name) or type(a.name)~='string' then
   complete=false
  elseif a.name=='Trueshot Aura' then trueshot=true
  elseif a.name=='Aspect of the Hawk' then aspect=true end
  if trueshot and aspect then break end
 end
 -- A partial scan can confirm presence, but cannot establish absence.
 if trueshot then missingTrueshot=false end
 if aspect then missingAspect=false end
 if trueshot and aspect then
  buffRetry=nil
  scanStatus='both buffs visible'
 end
end
local function buffCast(id)
 local name=safe(C_Spell.GetSpellName,id)
 if id==trueshotID or name=='Trueshot Aura' then
  missingTrueshot=false
 elseif id==aspectID or name=='Aspect of the Hawk' then
  missingAspect=false
 elseif type(name)=='string' and name:match('^Aspect of the ') then
  missingAspect=true
 else return end
 buffsScanned=false
end
local burstIDs={}
local pendingResolve=false
local traps,trapIndex={},{}
local function resolve()
 burstIDs={}
 traps,trapIndex={},{}
 local oldTrue,oldHawk=trueshotID,aspectID
 trueshotID,aspectID,autoID=nil,nil,nil
 buffsScanned=false
 byID={}
 for k,s in pairs(spells) do s.id=s[2]; s.known=false end
 if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
  for i=1,C_SpellBook.GetNumSpellBookSkillLines() do
   local line=C_SpellBook.GetSpellBookSkillLineInfo(i)
   if line then for j=line.itemIndexOffset+1,line.itemIndexOffset+line.numSpellBookItems do
    local info=C_SpellBook.GetSpellBookItemInfo(j,Enum.SpellBookSpellBank.Player)
    if info and info.spellID then
     local name=safe(C_Spell.GetSpellName,info.spellID)
     -- Keep one entry per learned trap, using the last rank in spellbook order.
     if type(name)=='string' and name:match(' Trap$') and safe(C_Spell.IsSpellPassive,info.spellID)~=true then
      local index=trapIndex[name] or (#traps+1)
      trapIndex[name]=index
      traps[index]=info.spellID
     end
     if name=='Rapid Fire' then burstIDs.rapid=info.spellID end
     if name=='Bestial Wrath' then burstIDs.wrath=info.spellID end
     if name=='Auto Shot' then autoID=info.spellID end
     if name=='Aspect of the Hawk' then aspectID=info.spellID end
     if name=='Trueshot Aura' then trueshotID=info.spellID end
     for k,s in pairs(spells) do if matches(k,s,name) then s.id=info.spellID; s.known=true; byID[info.spellID]=k end end
    end
   end end
  end
 end
 if InCombatLockdown() then
  trueshotID=trueshotID or oldTrue
  aspectID=aspectID or oldHawk
 end
 if trueshotID then buffTextures[trueshotID]=safe(C_Spell.GetSpellTexture,trueshotID) or buffTextures[trueshotID] end
 if aspectID then buffTextures[aspectID]=safe(C_Spell.GetSpellTexture,aspectID) or buffTextures[aspectID] end
 for k,s in pairs(spells) do if not s.known and s.id>0 then s.known=safe(IsPlayerSpell,s.id) or safe(IsSpellKnown,s.id) or false end; byID[s.id]=k end
end
-- Keep the original interval so a swipe starts at the correct angle even
-- when a shot first becomes visible partway through its cooldown.
local durations,swipeStarts,swipeLengths={},{},{}
local function cooldown(k)
 local s=spells[k]
 local c=safe(C_Spell.GetSpellCooldown,s.id)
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
 swipeStarts[k],swipeLengths[k]=finish-length,length
 return math.max(0,finish-now())
end
local function enabled(k) return db.profiles[db.spec][k]~=false end
local function shotDelay(k,rangePreview)
 local s=spells[k]
 if not enabled(k) then return nil,'disabled' end
 if not s.known then return nil,'not learned' end
 local blocked=safe(C_Spell.IsSpellInRange,s.id,'target')==false
 if blocked~=rangePreview then return nil,blocked and 'out of range' or 'not in range preview' end
 if not blocked and safe(C_Spell.IsSpellUsable,s.id)==false then return nil,'unusable' end
 return cooldown(k)
end
local stingStatus='not scanned'
local function removedDebuffs(info)
 if not public(info) or type(info)~='table' then return end
 local removed=info.removedAuraInstanceIDs
 if not public(removed) or type(removed)~='table' then return end
 local record=targets[targetKey()]
 if not record then return end
 for _,id in ipairs(removed) do
  if public(id) then
   if id==record.stingInstance then
    record.sting,record.stingInstance,record.stingPending=nil,nil,nil
   end
   if id==record.markInstance then record.mark,record.markInstance=nil,nil end
  end
 end
end
local function aura(k)
 local s=spells[k]
 local key=targetKey()
 local t=targets[key] or {}
 targets[key]=t
 local time=now()
 local sting=k=='sting'
 local readable,complete,nonempty=true,false,false
 if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
  for i=1,40 do
   local ok,a=pcall(C_UnitAuras.GetAuraDataByIndex,'target',i,sting and 'HARMFUL|PLAYER' or 'HARMFUL')
   if not ok then break end
   if not public(a) then
    readable=false
   elseif not a then
    complete=readable
    break
   else
    nonempty=true
    local named=public(a.name) and type(a.name)=='string'
    local identified=public(a.spellId) and type(a.spellId)=='number'
    if not named and not identified then readable=false end
    if (named and a.name==s[1]) or (identified and (a.spellId==s.id or byID[a.spellId]==k)) then
     -- A readable player-filtered match confirms presence even without a timer.
     local expiry=a.expirationTime
     local timed=public(expiry) and type(expiry)=='number' and expiry>0
     if not timed or expiry>time then
      if timed then t[k]=expiry
      elseif not t[k] then t[k]=time+s[3] end
      if not sting and public(a.auraInstanceID) then t.markInstance=a.auraInstanceID end
      if sting then
       t.stingPending=nil
       if public(a.auraInstanceID) then t.stingInstance=a.auraInstanceID end
       stingStatus=timed and 'active (confirmed)' or 'active (expiration hidden)'
      end
      return true,t[k],not timed
     end
    end
   end
  end
 end
 -- Do not erase an opening cast before the projectile reaches the target.
 local pending=sting and (t.stingPending or 0)>time
 if complete and not pending and (not InCombatLockdown() or (sting and nonempty)) then
  t[k]=nil
  if sting then t.stingInstance,t.stingPending=nil,nil end
 end
 local active=(t[k] or 0)>time
 if sting then
  if active then stingStatus=pending and 'waiting for impact' or 'active (estimated)'
  elseif complete and (nonempty or not InCombatLockdown()) then stingStatus='missing'
  else stingStatus='unconfirmed (no active timer)' end
 end
 return active,t[k],true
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
local function cooldownOverlay(parent)
 local swipe=CreateFrame('Cooldown',nil,parent,'CooldownFrameTemplate')
 swipes[#swipes+1]={swipe,parent}
 swipe:SetAllPoints(parent)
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
   if lastStart then swipe:Clear(); swipe:Hide() end
   lastStart,lastLength=nil,nil
   return
  end
  local start,length=swipeStarts[k],swipeLengths[k]
  if start~=lastStart or length~=lastLength then
   swipe:SetCooldown(start,length)
   swipe:Show()
   lastStart,lastLength=start,length
  end
 end
 return paint,timer
end
local mainSwipe,hint=cooldownOverlay(F)
local rangeTint=F:CreateTexture(nil,'ARTWORK',nil,1)
rangeTint:SetAllPoints()
shapeTexture(F,rangeTint)
rangeTint:SetTexCoord(.07,.93,.07,.93)
rangeTint:SetAlpha(.55)
rangeTint:Hide()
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
local buffBadge,buffIcon=cornerBadge('TOPLEFT',.82,.92,1)
local function updateBuffBadge()
 local id
 if trueshotID or aspectID then

  if trueshotID and enabled('trueshot') and missingTrueshot then id=trueshotID
  elseif aspectID and enabled('aspect') and missingAspect then id=aspectID end
 end
 local icon=id and (buffTextures[id] or safe(C_Spell.GetSpellTexture,id))
 if not icon then buffBadge:Hide(); return end
 buffIcon:SetTexture(icon)
 buffBadge:Show()
 return true
end
local function offCooldown(start,duration)
 return public(start) and public(duration) and type(start)=='number' and type(duration)=='number'
  and (duration==0 or start+duration<=now())
end
local function spellStatus(cd)
 if not cd then return false,'cooldown unavailable' end
 if public(cd.isEnabled) and (cd.isEnabled==false or cd.isEnabled==0) then return false,'inactive' end
 -- Combat can hide both timestamps while leaving the cooldown state public.
 if public(cd.isActive) and type(cd.isActive)=='boolean' then
  return not cd.isActive,cd.isActive and 'on cooldown' or 'ready'
 end
 if not public(cd.isEnabled) then return false,'restricted' end
 return offCooldown(cd.startTime,cd.duration)
end
local function readySpell(id)
 return spellStatus(safe(C_Spell.GetSpellCooldown,id))
end
local function burstIcon(key)
 local id=burstIDs[key]
 if not id or not enabled(key) then return end
 if not readySpell(id) then return end
 if safe(C_Spell.IsSpellUsable,id)==false then return end
 return safe(C_Spell.GetSpellTexture,id)
end
local function trinketIcon(slot)
 local id=safe(GetInventoryItemID,'player',slot)
 if not id or not safe(C_Item and C_Item.GetItemSpell or GetItemSpell,id) then return end
 if not GetInventoryItemCooldown then return end
 local ok,start,duration,active=pcall(GetInventoryItemCooldown,'player',slot)
 if not ok or not public(active) or (active~=1 and active~=true) then return end
 if not offCooldown(start,duration) then return end
 local usable=C_Item and C_Item.IsUsableItem or IsUsableItem
 if usable and safe(usable,id)~=true then return end
 return safe(GetInventoryItemTexture,'player',slot)
end
-- Keep a stable slot order and rotate only while several cooldowns are ready.
local icons={}
local selected,rotateAt=0,0
local function updateBadge()
 icons[1]=burstIcon('wrath')
 icons[2]=burstIcon('rapid')
 icons[3]=enabled('trinkets') and trinketIcon(13)
 icons[4]=enabled('trinkets') and trinketIcon(14)
 local time=now()
 if not icons[selected] or time>=rotateAt then
  local first=icons[selected] and selected or 0
  selected=0
  for offset=0,3 do
   local index=(first+offset)%4+1
   if icons[index] then selected=index; break end
  end
  rotateAt=time+2
 end
 if selected==0 then badge:Hide(); return end
 badgeIcon:SetTexture(icons[selected])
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
local lastRed,lastGreen,lastWidth,lastLeftGray,lastRightGray
local function glow(red,green,leftGray,rightGray)
 local width=F:GetHeight()
 local dual=F:GetWidth()>width
 leftGray=leftGray==true
 if not dual then rightGray=leftGray end
 rightGray=rightGray==true
 if red==lastRed and green==lastGreen and width==lastWidth
    and leftGray==lastLeftGray and rightGray==lastRightGray then return end
 lastRed,lastGreen,lastWidth=red,green,width
 lastLeftGray,lastRightGray=leftGray,rightGray
 local round=db.roundIcons
 local radius=width/2
 for _,spot in ipairs(bubbles) do
  local t=spot.texture
  if green then
   local gray=(spot[1]<0 and leftGray) or (spot[1]>=0 and rightGray)
   t:SetDesaturated(gray)
   t:SetAlpha(gray and .45 or 1)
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
 -- Split the shared square outline only when the two shots differ in range.
 local split=not round and dual and leftGray~=rightGray
 if round or split then
  if not glowLayers[2] then glowLayers[2]=glowPair(true); glowLayers[3]=glowPair(true) end
  if split and not glowLayers[4] then glowLayers[4]=glowPair(false) end
 end
 for index,layers in ipairs(glowLayers) do
  local active=(not round and index==1) or (round and (index==2 or (index==3 and dual))) or (split and index==4)
  local rightSide=index==3 or index==4
  local gray=(rightSide and rightGray) or (not rightSide and leftGray)
  local left=index==3 and F:GetWidth()-width or 0
  local right=round and left+width or F:GetWidth()
  for i,pair in ipairs(layers) do
   local pad=2+math.max(1,width/48)*i
   local x1,x2=left-pad,right+pad
   if split then
    if rightSide then x1=F:GetWidth()/2 else x2=F:GetWidth()/2 end
   end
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
     if gray then
      t:SetColorTexture(.55,.55,.55,glowAlpha[i]*.7)
     elseif red and (side==1 or not green) then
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
local function show(k,delay,auraOnly,outOfRange)

 current=k
 mainSwipe(k,delay)
 local waiting=delay and delay>0
 local id=k and spells[k].id or (not auraOnly and autoID)
 local icon=id and safe(C_Spell.GetSpellTexture,id)
 border:SetAlpha(auraOnly and .25 or 1)
 tex:SetTexture(icon or (k and 134400 or nil))
 if outOfRange and icon and not waiting then
  rangeTint:SetTexture(icon)
  rangeTint:SetDesaturated(true)
  rangeTint:Show()
 else rangeTint:Hide() end
 tex:SetDesaturated(not not waiting)
 local brightness=waiting and .9 or 1
 tex:SetVertexColor(brightness,brightness,brightness)
 label:SetText(not auraOnly and db.labels and (k and spells[k][1] or (id and 'Auto Shot' or 'Wait')) or '')
 hint:SetText(waiting and string.format('%.1f',math.ceil(delay*10)/10) or '')
 F:Show()
end
local mini=CreateFrame('Button','ForeverNextShotMinimapButton',Minimap)
mini:Hide()
mini:SetSize(32,32)
mini:SetFrameStrata('MEDIUM')
mini:SetFrameLevel(Minimap:GetFrameLevel()+10)
mini:RegisterForDrag('LeftButton')
mini:SetHighlightTexture('Interface/Minimap/UI-Minimap-ZoomButton-Highlight')
local miniIcon=mini:CreateTexture(nil,'ARTWORK')
miniIcon:SetSize(20,20)
miniIcon:SetPoint('CENTER')
miniIcon:SetTexture('Interface/Icons/Ability_Hunter_CriticalShot')
local ring=mini:CreateTexture(nil,'OVERLAY')
ring:SetSize(54,54)
ring:SetPoint('TOPLEFT')
ring:SetTexture('Interface/Minimap/MiniMap-TrackingBorder')
local function positionMini()
 local angle=db.minimapAngle or math.rad(220)
 mini:ClearAllPoints()
 mini:SetPoint('CENTER',Minimap,'CENTER',math.cos(angle)*Minimap:GetWidth()/2,math.sin(angle)*Minimap:GetHeight()/2)
end
local function dragMini()
 local x,y=GetCursorPosition()
 local cx,cy=Minimap:GetCenter()
 local scale=Minimap:GetEffectiveScale()
 if not cx or not cy then return end
 db.minimapAngle=math.atan2(y/scale-cy,x/scale-cx)
 positionMini()
end
mini:SetScript('OnDragStart',function(self) self:SetScript('OnUpdate',dragMini) end)
mini:SetScript('OnDragStop',function(self) self:SetScript('OnUpdate',nil) end)
mini:SetScript('OnHide',function(self) self:SetScript('OnUpdate',nil) end)
mini:SetScript('OnEnter',function(self)
 GameTooltip:SetOwner(self,'ANCHOR_LEFT')
 GameTooltip:SetText('Forever Next Shot')
 GameTooltip:AddLine('Click for settings. Drag to move.',1,1,1)
 GameTooltip:Show()
end)
mini:SetScript('OnLeave',function() GameTooltip:Hide() end)
local function syncMini()
 if db.minimap==false then mini:Hide() else positionMini(); mini:Show() end
end
local defaults={mm={'arcane','aimed'},bm={'hawk','aimed'}}
local function initOrder(spec)
 local profile=db.profiles[spec]
 local order,allowed={},{}
 for _,k in ipairs(defaults[spec]) do allowed[k]=true end
 profile.recommendSting=nil
 local saved=spec=='mm' and profile.order
 if type(saved)~='table' then
  saved=spec=='mm' and db.aimedFirst and {'aimed','arcane'} or {}
 end
 for _,list in ipairs({saved,defaults[spec]}) do
  for _,k in ipairs(list) do
   if allowed[k] then order[#order+1]=k; allowed[k]=nil end
  end
 end
 profile.order=order
end
-- BM is a fixed pair of reminders. Each tile owns its own text and texture.
local function reminderTile(side)
 local tile=CreateFrame('Frame',nil,F)
 tile:SetPoint(side,F,side,0,0)
 tile:EnableMouse(false)
 tile.icon=tile:CreateTexture(nil,'ARTWORK')
 tile.icon:SetAllPoints()
 shapeTexture(tile,tile.icon)
 tile.ring=portraitRing(tile)
 tile.icon:SetTexCoord(.07,.93,.07,.93)
 tile.swipe,tile.timer=cooldownOverlay(tile)
 tile.name=tile:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 tile.name:SetPoint('TOP',tile,'BOTTOM',0,-3)
 tile:Hide()
 return tile
end
local hawkTile=reminderTile('LEFT')
local aimedTile=reminderTile('RIGHT')
-- The native summon buttons are pooled and laid out by TotemFrame:Update().
-- Anchor the row as a unit, without reading combat-restricted summon data.
local nativeRow,originalPoints,hookedRow
local hiddenAlpha
local function syncRowVisibility(row,visible)
 if visible then
  if hiddenAlpha~=nil then
   row:SetAlpha(hiddenAlpha)
   hiddenAlpha=nil
  end
 else
  local alpha=row:GetAlpha()
  if public(alpha) and alpha>0 then
   hiddenAlpha=alpha
   row:SetAlpha(0)
  end
 end
end
local hawkStatus='waiting for Blizzard summon frame'
local nextHawkCheck=0
local function rowAnchor(row)
 if row:GetNumPoints()==0 then return false end
 local point,relative,edge,x,y=row:GetPoint(1)
 if not public(relative) or not public(point) or not public(edge)
    or not public(x) or not public(y) then return nil end
 return relative==F,point,edge,x,y
end
local function capturePoints(row)
 local points={}
 for i=1,row:GetNumPoints() do
  local point,relative,edge,x,y=row:GetPoint(i)
  if not public(point) or not public(relative) or not public(edge)
     or not public(x) or not public(y) then return end
  points[i]={point,relative,edge,x,y}
 end
 if #points>0 then return points end
end
local function restoreRow(row)
 row:ClearAllPoints()
 for _,p in ipairs(originalPoints) do row:SetPoint(p[1],p[2],p[3],p[4],p[5]) end
end
local function layoutNativeRow(row,want)
 if row.IsForbidden and row:IsForbidden() then return 'frame unavailable' end
 local attached,point,edge,x,y=rowAnchor(row)
 if attached==nil then return 'anchor unavailable' end
 if not want or not attached then syncRowVisibility(row,true) end
 if not want and not attached then
  nativeRow,originalPoints=nil,nil
  return 'Blizzard position'
 end
 -- Center the visible portraits below the left tile, excluding native padding.
 local scale=F:GetEffectiveScale()/row:GetEffectiveScale()
 local size=F:GetHeight()
 local padding=type(row.leftPadding)=='number' and row.leftPadding or 0
 local offsetX=(size*scale-padding)/2
 local gap=math.ceil(5+6*math.max(1,size/48))
 local offsetY=-math.max(gap,db.labels and 19 or 0)*scale
 if want and attached and point=='TOP' and edge=='BOTTOMLEFT' and math.abs(x-offsetX)<.1 and math.abs(y-offsetY)<.1 then
  syncRowVisibility(row,F:IsShown())
  return row:IsShown() and 'attached, row shown' or 'attached, waiting for summons'
 end
 if InCombatLockdown() and row:IsProtected() then return 'protected, retrying after combat' end
 if not want then
  if not originalPoints then return 'original position unavailable' end
  restoreRow(row)
  nativeRow,originalPoints=nil,nil
  return 'restored'
 end
 if not attached then
  local points=capturePoints(row)
  if not points then return 'waiting for Blizzard layout' end
  nativeRow,originalPoints=row,points
 end
 row:ClearAllPoints()
 local ok=pcall(row.SetPoint,row,'TOP',F,'BOTTOMLEFT',offsetX,offsetY)
 if not ok or not rowAnchor(row) then
  if originalPoints then restoreRow(row) end
  return 'anchor rejected, kept Blizzard position'
 end
 syncRowVisibility(row,F:IsShown())
 return row:IsShown() and 'attached, row shown' or 'attached, waiting for summons'
end
local function markHawkLayoutDirty()
 nextHawkCheck=0
end
local function syncHawks()
 local want=db.spec=='bm' and enabled('hawk') and enabled('hawkCount')
 if not want and not nativeRow then
  hawkStatus='disabled'
  nextHawkCheck=0
  return
 end
 if want and now()<nextHawkCheck and (not nativeRow or F:IsShown()==(hiddenAlpha==nil)) then return end
 nextHawkCheck=want and now()+.25 or 0
 local host=TotemFrame or (PlayerFrame and PlayerFrame.TotemFrame)
 local row=nativeRow or host
 if not row then hawkStatus='TotemFrame not loaded'; return end
 if row~=hookedRow and hooksecurefunc and type(row.Update)=='function' then
  if pcall(hooksecurefunc,row,'Update',markHawkLayoutDirty) then hookedRow=row end
 end
 -- Keep Blizzard's summon updates running while the HUD is hidden.
 local ok,status=pcall(layoutNativeRow,row,want and row==host)
 hawkStatus=ok and status or 'could not access the native layout'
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
 if layoutSize==size and layoutSlots==slots and layoutRound==round and layoutSpec==db.spec then return end
 applyShape(round)
 layoutRound,layoutSpec=round,db.spec
 layoutSize,layoutSlots=size,slots
 F:SetSize(slots==2 and size*2+4 or size,size)
 hawkTile:SetSize(size,size)
 aimedTile:SetSize(size,size)
 local inset=round and size*.075 or 0
 local function fit(region,parent)
  region:ClearAllPoints()
  region:SetPoint('TOPLEFT',parent,'TOPLEFT',inset,-inset)
  region:SetPoint('BOTTOMRIGHT',parent,'BOTTOMRIGHT',-inset,inset)
 end
 fit(tex,F)
 fit(rangeTint,F)
 fit(hawkTile.icon,hawkTile)
 fit(aimedTile.icon,aimedTile)
 for _,entry in ipairs(swipes) do fit(entry[1],entry[2]) end
 for _,ring in ipairs({mainRing,hawkTile.ring,aimedTile.ring}) do
  ring:SetSize(size*1.16,size*1.16)
  ring:ClearAllPoints()
  ring:SetPoint('CENTER',size*.039,-size*.058)
  ring:SetShown(round and (ring~=mainRing or db.spec~='bm'))
 end
 local scale=math.max(.7,math.min(1.6,size/58))

 hawkTile.timer:SetScale(scale)
 aimedTile.timer:SetScale(scale)
 lastWidth=nil
end
-- Keep the two most recent successful summons as a fallback when the
-- client cannot identify the native slots. Arcane never consumes a Hawk.
local olderHawk,newerHawk,castAt=0,0,-1
-- Arcane uses the filler slot until the next successful summon.
local hawkNext=false
local liveHawks,hawkSource,nextScan=0,'estimated',0
local firstExpiry
local function clearHawks()
 firstExpiry=nil
 hawkNext=false
 olderHawk,newerHawk,castAt=0,0,-1
 liveHawks,hawkSource,nextScan=0,'estimated',0
end
local function activeHawks()
 local t=now()
 if t<nextScan then return liveHawks end
 nextScan=t+.2
 local estimated=(olderHawk>t and 1 or 0)+(newerHawk>t and 1 or 0)
 local found,complete=0,true
 local earliest,timed=nil,0
 if GetTotemInfo then
  for slot=1,MAX_TOTEMS or 4 do
   local ok,active,name,start,duration,_,_,id=pcall(GetTotemInfo,slot)
   if not ok or not public(active) or active==nil then
    complete=false
   elseif active then
    local named=public(name) and type(name)=='string' and name~=''
    local knownID=public(id) and type(id)=='number' and id>0
    if (named and matches('hawk',spells.hawk,name)) or
       (knownID and (byID[id]=='hawk' or id==1293241 or matches('hawk',spells.hawk,safe(C_Spell.GetSpellName,id)))) then
     if public(start) and public(duration) and type(start)=='number' and type(duration)=='number' then
      local expiry=start+duration
      if expiry>t then
       found,timed=found+1,timed+1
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
 return liveHawks
end
local function arcaneWindow(delay)
 -- Two 18s Hawks summoned 6s apart leave 6s at the normal filler slot.
 -- Allow one second of drift before reserving this cast for a refresh.
 return activeHawks()>=2 and firstExpiry~=nil and firstExpiry-now()-delay>=spells.hawk[3]-1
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
 tile.outOfRange=not preview and safe(C_Spell.IsSpellInRange,s.id,'target')==false
 local blocked=tile.outOfRange or (not preview and safe(C_Spell.IsSpellUsable,s.id)==false)
 tile.icon:SetTexture(safe(C_Spell.GetSpellTexture,s.id) or 134400)
 tile.icon:SetDesaturated(delay>0 or blocked)
 tile.swipe(source,delay)
 -- Keep the icon opaque so the aura glow cannot tint gray pixels.
 local brightness=delay>0 and .9 or (blocked and .75 or 1)
 tile.icon:SetVertexColor(brightness,brightness,brightness)
 local seconds=math.ceil(delay)
 tile.timer:SetText(delay>0 and tostring(seconds) or '')
 tile.name:SetText(db.labels and not preview and (k=='hawk' and 'Hawk' or k=='arcane' and 'Arcane' or 'Aimed') or '')
 tile:Show()
end
local function showBM(preview)
 mainSwipe(nil)
 local hawk=enabled('hawk') and spells.hawk.known
 local aimed=enabled('aimed') and spells.aimed.known
 layoutTiles(hawk and aimed and 2 or 1)
 current=nil
 tex:SetTexture(nil)
 rangeTint:Hide()
 hint:SetText('')
 label:SetText('')
 border:SetAlpha(1)
 if hawk then
  paintTile(hawkTile,'hawk',preview)

 else hawkTile:Hide() end
 if aimed then paintTile(aimedTile,'aimed',preview) else aimedTile:Hide() end
 if not hawk and not aimed then return false end
 F:Show()
 return true
end
local function nextShot(rangePreview)
 local first,delay
 for _,k in ipairs(db.profiles.mm.order) do
  local remaining=shotDelay(k,rangePreview)
  if remaining==0 then return k,0 end
  if remaining and (not delay or remaining<delay-.001) then
   first,delay=k,remaining
  end
 end
 return first,delay
end

local sniperBadge,sniperIcon=cornerBadge('BOTTOMLEFT',.45,.78,1)
local function updateSniperBadge()
 if db.spec~='mm' or shotDelay('sniper',false)~=0 then
  sniperBadge:Hide()
  return false
 end
 sniperIcon:SetTexture(safe(C_Spell.GetSpellTexture,spells.sniper.id) or 134400)
 sniperBadge:Show()
 return true
end
local trapBadge,trapIcon=cornerBadge('BOTTOMRIGHT',1,.58,.18)
local trapSlot,trapRotateAt=0,0
local function updateTrapBadge()
 if enabled('traps') then
  local time=now()
  local first=trapSlot>0 and time<trapRotateAt and trapSlot-1 or trapSlot
  for offset=0,#traps-1 do
   local index=(first+offset)%#traps+1
   local id=traps[index]
   local icon=readySpell(id) and safe(C_Spell.GetSpellTexture,id)
   if icon then
    if index~=trapSlot or time>=trapRotateAt then trapRotateAt=time+2 end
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
  if id then add(list,key,safe(C_Spell.GetSpellTexture,id)) end
 end
 spell(samples.buffs,'trueshot',trueshotID)
 spell(samples.buffs,'aspect',aspectID)
 spell(samples.cooldowns,'wrath',burstIDs.wrath)
 spell(samples.cooldowns,'rapid',burstIDs.rapid)
 for slot=13,14 do
  local id=safe(GetInventoryItemID,'player',slot)
  if id and safe(C_Item and C_Item.GetItemSpell or GetItemSpell,id) then
   add(samples.cooldowns,'trinkets',safe(GetInventoryItemTexture,'player',slot))
  end
 end
 for _,id in ipairs(traps) do spell(samples.traps,'traps',id) end
end
local function previewBadges()
 local step=math.floor((now()-previewStart)/2)
 local function sample(frame,icon,list,fallback)
  local item=#list>0 and list[step%#list+1]
  icon:SetTexture(item and item[2] or fallback)
  frame:SetAlpha(item and enabled(item[1]) and 1 or .5)
  frame:Show()
 end
 sample(buffBadge,buffIcon,samples.buffs,'Interface/Icons/Ability_TrueShot')
 sample(badge,badgeIcon,samples.cooldowns,'Interface/Icons/Ability_Hunter_RunningShot')
 sample(trapBadge,trapIcon,samples.traps,'Interface/Icons/Spell_Frost_FreezingBreath')
 sniperIcon:SetTexture(safe(C_Spell.GetSpellTexture,spells.sniper.id) or 134400)
 sniperBadge:SetAlpha(db.spec=='mm' and enabled('sniper') and spells.sniper.known and 1 or .5)
 sniperBadge:Show()
 glow(enabled('mark'),enabled('sting'))
end
-- The preview and debuff timers share the native Hawk portrait styling.
local function portraitRow(parent)
 local row=CreateFrame('Frame',nil,parent)
 row:SetSize(68,37)
 row:EnableMouse(false)
 row:Hide()
 row.slots={}
 for i=1,2 do
  local slot=CreateFrame('Frame',nil,row)
  slot:SetSize(31,37)
  slot:SetPoint('CENTER',row,'CENTER',(i-1.5)*31,0)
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
  row.slots[i]=slot
 end
 return row
end
local sampleRow=portraitRow(hawkTile)
sampleRow.slots[1].text:SetText('4 s')
sampleRow.slots[2].text:SetText('10 s')
local debuffs=portraitRow(aimedTile)
local function paintDebuff(slot,k,active,expires,estimated)
 if not active then slot:Hide(); return end
 local remaining=math.ceil((expires or 0)-now())
 local value='?'
 if remaining>0 then
  if remaining>=60 then value=string.format('%d:%02d',math.floor(remaining/60),remaining%60)
  else value=remaining..' s' end
  if estimated then value='~'..value end
 end
 slot.icon:SetTexture(safe(C_Spell.GetSpellTexture,spells[k].id) or 134400)
 slot.text:SetText(value)
 slot.text:SetScale(#value>=5 and .82 or 1)
 if remaining>0 and remaining<=3 then slot.text:SetTextColor(1,.67,.2)
 else slot.text:SetTextColor(1,1,1) end
 slot:Show()
end
local function positionDebuffs()
 if db.spec~='bm' or not enabled('debuffTimers') or not aimedTile:IsShown() then
  debuffs:Hide()
  return false
 end
 local row=TotemFrame or (PlayerFrame and PlayerFrame.TotemFrame)
 local nativeScale=(row and safe(row.GetEffectiveScale,row) or F:GetEffectiveScale())/F:GetEffectiveScale()
 local size=F:GetHeight()
 local scale=math.min(nativeScale,math.max(.65,size/60))
 local gap=math.max(db.labels and 19 or 0,math.ceil(5+6*math.max(1,size/48)))
 local offset=0
 if enabled('hawkCount') and hawkTile:IsShown() then
  offset=math.max(0,31*(nativeScale+scale)+2-size-4)
 end
 if debuffs.size~=size or debuffs.scaleFactor~=scale or debuffs.gap~=gap or debuffs.offset~=offset then
  debuffs:SetScale(scale)
  debuffs:ClearAllPoints()
  debuffs:SetPoint('TOP',aimedTile,'BOTTOM',offset/scale,-gap/scale)
  debuffs.size,debuffs.scaleFactor,debuffs.gap,debuffs.offset=size,scale,gap,offset
 end
 debuffs:Show()
 return true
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
 if showTimers then paintDebuff(debuffs.slots[2],'sting',sting and stung,expires,estimated) end
 return mark and not marked,sting and not stung
end
local function previewHawks()
 local row=TotemFrame or (PlayerFrame and PlayerFrame.TotemFrame)
 if db.spec~='bm' or not enabled('hawkCount') or not hawkTile:IsShown()
    or (row and safe(row.IsShown,row)) then
  sampleRow:Hide()
  return
 end
 local scale=(row and safe(row.GetEffectiveScale,row) or F:GetEffectiveScale())/F:GetEffectiveScale()
 local gap=math.ceil(5+6*math.max(1,F:GetHeight()/48))
 sampleRow:SetScale(scale)
 sampleRow:ClearAllPoints()
 sampleRow:SetPoint('TOP',F,'BOTTOMLEFT',F:GetHeight()/(2*scale),-math.max(gap,db.labels and 19 or 0)/scale)
 local icon=safe(C_Spell.GetSpellTexture,spells.hawk.id) or 'Interface/Icons/Ability_Hunter_AnimalHandler'
 for _,slot in ipairs(sampleRow.slots) do slot.icon:SetTexture(icon) end
 sampleRow:Show()
end
local function previewIcon()
 mainSwipe(nil)
 local pair=db.spec=='bm' and showBM(true)
 if editing then
  previewBadges()
  previewHawks()
  if positionDebuffs() then
   paintDebuff(debuffs.slots[1],'mark',enabled('mark'),now()+83,false)
   paintDebuff(debuffs.slots[2],'sting',enabled('sting'),now()+9,false)
  end
 else
  debuffs:Hide()
  trapBadge:Hide(); sniperBadge:Hide(); badge:Hide(); buffBadge:Hide()
  glow(false,false)
 end
 rangeTint:Hide()
 if not pair then tex:SetTexture(safe(C_Spell.GetSpellTexture,spells.arcane.id) or 134400) end
 tex:SetDesaturated(false)
 tex:SetVertexColor(1,1,1)
 border:SetAlpha(1)
 hint:SetText('')
 label:SetText(editing and pair and '' or positioning and 'Drag to position' or (InCombatLockdown() and 'Preview' or 'Preview - drag corner to resize'))
 F:Show()
end
local function updateDisplay()
 if not db then return end
 scanBuffs()
 if db.spec~='bm' then
  hawkTile:Hide(); aimedTile:Hide(); layoutTiles(1)
 end
 local combat=InCombatLockdown()
 local edit=editing and not combat
 if edit then grip:Show() else grip:Hide() end
 if positioning then
  if not combat then previewIcon(); return end
  stopDragging()
  endPlacement()
 end
 if editing then previewIcon(); return end
 if not UnitExists('target') or safe(UnitCanAttack,'player','target')~=true or safe(UnitIsDeadOrGhost,'target')==true or (db.combat and not combat) then
  F:Hide()
  return
 end
 local bmActive=db.spec=='bm'
 local hasTiles=bmActive and showBM(false)
 local needsBuff=updateBuffBadge()
 local red,green=targetReminders()
 updateBadge()
 local sniperReady=updateSniperBadge()
 local trapReady=updateTrapBadge()
 if bmActive then
  local left=hawkTile:IsShown() and hawkTile or aimedTile
  glow(red,green,hasTiles and left.outOfRange,hasTiles and aimedTile.outOfRange)
  if not hasTiles then
   if trapReady or needsBuff or red or green or badge:IsShown() then show(nil,nil,true)
   else F:Hide() end
  end
  return
 end
 local upcoming,delay=nextShot(false)
 if upcoming then glow(red,green,false,nil); show(upcoming,delay); return end
 -- Only preview a blocked shot when no in-range rotation candidate exists.
 upcoming,delay=nextShot(true)
 if upcoming then glow(red,green,true,nil); show(upcoming,delay,false,true); return end
 local autoBlocked=autoID and safe(C_Spell.IsSpellInRange,autoID,'target')==false
 glow(red,green,autoBlocked,nil)
 if enabled('auto') and autoID and (autoBlocked or safe(C_Spell.IsSpellUsable,autoID)~=false) then show(nil,nil,false,autoBlocked)
 elseif trapReady or sniperReady or needsBuff or red or green then show(nil,nil,true)
 else F:Hide() end
end
local function update()
 updateDisplay()
 if db then syncHawks() end
end
F:SetScript('OnEvent',function(self,event,unit,cast,id)
 if (event=='UNIT_AURA' and (not public(unit) or unit=='player')) or event=='PLAYER_REGEN_ENABLED' or event=='PLAYER_REGEN_DISABLED' or event=='PLAYER_ENTERING_WORLD' then
  buffsScanned=false
 end
 if event=='PLAYER_LOGIN' then
  local _,class=UnitClass('player'); if class~='HUNTER' then self:Hide(); return end
  ForeverNextShotDB=ForeverNextShotDB or {}; db=ForeverNextShotDB; db.display=nil; db.lookahead=nil; db.spec=db.spec or 'mm'; db.profiles=db.profiles or {mm={mark=db.mark~=false},bm={}}; db.profiles.mm=db.profiles.mm or {}; db.profiles.bm=db.profiles.bm or {};  if db.locked==nil then db.locked=false end; if db.mark==nil then db.mark=true end; if db.labels==nil then db.labels=false end; if db.combat==nil then db.combat=false end; self:SetSize(db.size or 64,db.size or 64); if db.point then self:ClearAllPoints(); self:SetPoint(db.point[1],UIParent,db.point[2],db.point[3],db.point[4]) end; setLocked(db.locked); resolve()
  initOrder('mm'); initOrder('bm')
  syncMini()
 elseif not db then return
 elseif event=='SPELLS_CHANGED' or event=='PLAYER_TALENT_UPDATE' then
  pendingResolve=InCombatLockdown()
  if not pendingResolve then resolve() end
 elseif event=='PLAYER_DEAD' then clearHawks()
 elseif event=='PLAYER_TOTEM_UPDATE' or event=='PLAYER_REGEN_ENABLED' then
  if event=='PLAYER_REGEN_ENABLED' and pendingResolve then
   pendingResolve=false
   resolve()
  end
  nextHawkCheck=0; nextScan=0
 elseif event=='PLAYER_TARGET_CHANGED' then
  targets[epoch]=nil
  currentGUID=nil
  epoch=epoch+1
 elseif event=='UNIT_AURA' and public(unit) and unit=='target' then
  removedDebuffs(cast)
 elseif event=='UNIT_SPELLCAST_SUCCEEDED' and public(unit) and unit=='player' and public(id) and id then
  buffCast(id)
  local k=byID[id]; if not k then local name=safe(C_Spell.GetSpellName,id); for key,s in pairs(spells) do if matches(key,s,name) then k=key; break end end end
  if k then
   local s=spells[k]
   if k=='sting' or k=='mark' then
    local key=targetKey()
    targets[key]=targets[key] or {}
    targets[key][k]=now()+s[3]
    if k=='sting' then
     targets[key].stingPending=now()+1.5
     targets[key].stingInstance=nil
    end
   else
    local base=safe(C_Spell.GetSpellBaseCooldown,s.id)
    local duration=type(base)=='number' and base>0 and base/1000 or s[3]
    ends[k],durations[k]=now()+duration,duration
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
  elseif safe(C_Spell.GetSpellName,id)=='Multi-Shot' then ends.aimed,durations.aimed=now()+6,6 end
 end
 update()
end)
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_DEAD','PLAYER_TOTEM_UPDATE','PLAYER_ENTERING_WORLD','SPELLS_CHANGED','PLAYER_TALENT_UPDATE','PLAYER_TARGET_CHANGED','UNIT_AURA','UNIT_SPELLCAST_SUCCEEDED','SPELL_UPDATE_COOLDOWN','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED'}) do F:RegisterEvent(e) end
local driver=CreateFrame('Frame')
driver:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt; if elapsed>=.12 then elapsed=0; update() end end)
local panel=CreateFrame('Frame','ForeverNextShotSettings',UIParent,'BasicFrameTemplateWithInset')
panel:SetSize(330,682); panel:SetPoint('CENTER',UIParent,'CENTER',-260,0); panel:SetClampedToScreen(true); panel:SetFrameStrata('DIALOG'); panel:Hide(); panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag('LeftButton'); panel:SetScript('OnDragStart',panel.StartMoving); panel:SetScript('OnDragStop',panel.StopMovingOrSizing)
local heading=panel:CreateFontString(nil,'OVERLAY','GameFontHighlight'); heading:SetPoint('TOP',0,-8); heading:SetText('Forever Next Shot')
local checks={}; local refresh
local function button(text,x,y,fn)
 local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate'); b:SetSize(130,26); b:SetPoint('TOPLEFT',x,y); b:SetText(text); b:SetScript('OnClick',fn); return b
end
local mm=button('Marksmanship',18,-38,function() db.spec='mm'; refresh(); update() end)
local bm=button('Beast Mastery',180,-38,function() db.spec='bm'; refresh(); update() end)
local mode=panel:CreateFontString(nil,'OVERLAY','GameFontNormal'); mode:SetPoint('TOPLEFT',20,-75)
local rows={}
local function move(i,delta)
 local order=db.profiles[db.spec].order
 local j=i+delta
 if not order[j] then return end
 order[i],order[j]=order[j],order[i]
 refresh(); update()
end
for i=1,2 do
 local index=i
 local y=-96-(i-1)*30
 local up=button('Up',210,y,function() move(index,-1) end)
 local down=button('Down',250,y,function() move(index,1) end)
 up:SetWidth(40); down:SetWidth(60)
 rows[i]={up=up,down=down}
end
local resetPriority=button('Reset priority',180,-155,function()
 db.profiles[db.spec].order={}
 initOrder(db.spec)
 refresh(); update()
end)
local function displayOption(text,y,click)
 local c=CreateFrame('CheckButton',nil,panel,'UICheckButtonTemplate')
 c:SetPoint('TOPLEFT',18,y)
 local t=c:CreateFontString(nil,'OVERLAY','GameFontHighlight')
 t:SetPoint('LEFT',c,'RIGHT',4,0)
 t:SetText(text)
 c:SetScript('OnClick',click)
 return c
end
local function section(title,y)
 local t=panel:CreateFontString(nil,'OVERLAY','GameFontNormal')
 t:SetPoint('TOPLEFT',20,y)
 t:SetText(title)
end
section('Aura Reminders',-253)
section('Ready Cooldowns',-405)
section('Display Settings',-495)
local fixed={sniper=-182,auto=-152,trueshot=-270,aspect=-300,mark=-330,sting=-360}
local labels={
 sniper='Sniper Shot ready (bottom left)', auto='Auto Shot / wait', hawk='Summon Hawk',
 trueshot='Trueshot Aura (top left)', aspect='Aspect of the Hawk (top left)',
 mark="Hunter's Mark |cffff6666(red glow)|r",
 sting='Serpent Sting |cffc2f505(poison glow)|r'
}
for _,k in ipairs({'arcane','aimed','sniper','hawk','auto','trueshot','aspect','mark','sting'}) do
 local key=k
 checks[k]=displayOption(labels[k] or spells[k][1],fixed[k] or -92,function(self)
  db.profiles[db.spec][key]=not not self:GetChecked()
  update()
 end)
end
local arcaneSwap=displayOption('Show Arcane Shot with two Hawks',-182,function(self)
 db.profiles.bm.arcane=not not self:GetChecked()
 update()
end)
local timerOption=displayOption('Show Mark and Sting timers',-212,function(self)
 db.profiles.bm.debuffTimers=not not self:GetChecked()
 update()
end)
local countOption=displayOption('Move Blizzard summon row here',-152,function(self)
 db.profiles.bm.hawkCount=not not self:GetChecked()
 update()
end)
local cooldownChecks={}
local function cooldownOption(key,text,x,y)
 local c=displayOption(text,y,function(self)
  db.profiles[db.spec][key]=not not self:GetChecked()
  update()
 end)
 c:ClearAllPoints()
 c:SetPoint('TOPLEFT',x,y)
 cooldownChecks[key]=c
end
cooldownOption('wrath','Bestial Wrath',18,-422)
cooldownOption('rapid','Rapid Fire',173,-422)
cooldownOption('trinkets','On-use trinkets',18,-452)
cooldownOption('traps','Traps',173,-452)
local targetOption=displayOption('Show on hostile target out of combat',-514,function(self)
 db.combat=not self:GetChecked()
 update()
end)
local miniOption=displayOption('Show minimap button',-544,function(self)
 db.minimap=not not self:GetChecked()
 syncMini()
end)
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
local lockOption=displayOption('Lock icon when settings are closed',-574,function(self)
 setLocked(not not self:GetChecked())
end)

local roundOption=displayOption('Round icons',-604,function(self)
 db.roundIcons=not not self:GetChecked()
 update()
end)
local sizeText=panel:CreateFontString(nil,'OVERLAY','GameFontHighlight')
sizeText:SetPoint('TOPLEFT',24,-646)
local sizeSlider=CreateFrame('Slider',nil,panel)
sizeSlider:SetPoint('TOPLEFT',136,-640)
sizeSlider:SetSize(170,24)
sizeSlider:SetOrientation('HORIZONTAL')
sizeSlider:SetMinMaxValues(24,200)
sizeSlider:SetValueStep(1)
sizeSlider:SetObeyStepOnDrag(true)
local rail=sizeSlider:CreateTexture(nil,'BACKGROUND')
rail:SetPoint('CENTER')
rail:SetSize(166,4)
rail:SetColorTexture(.48,.42,.3,1)
local thumb=sizeSlider:CreateTexture(nil,'ARTWORK')
thumb:SetSize(12,20)
thumb:SetColorTexture(1,.8,.28,1)
sizeSlider:SetThumbTexture(thumb)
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
panel:SetScript('OnShow',function()
 editing=true
 endPlacement()
 buildSamples()
 update()
end)
panel:SetScript('OnHide',function()
 sampleRow:Hide()
 for _,frame in ipairs({badge,buffBadge,sniperBadge,trapBadge}) do frame:SetAlpha(1); frame:Hide() end
 editing=false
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

 for key,c in pairs(cooldownChecks) do c:SetChecked(enabled(key)) end
 roundOption:SetChecked(db.roundIcons==true)
 lockOption:SetChecked(db.locked)
 local bmActive=db.spec=='bm'
 mode:SetText(bmActive and 'Fixed Reminders - Beast Mastery' or 'Rotation Priority - Marksmanship')
 checks.auto:ClearAllPoints()
 checks.auto:SetPoint('TOPLEFT',18,bmActive and -182 or -152)
 if bmActive then
  resetPriority:Hide(); checks.sniper:Hide(); checks.auto:Hide()
  countOption:SetChecked(enabled('hawkCount')); countOption:Show()
  arcaneSwap:SetChecked(enabled('arcane')); arcaneSwap:Show()
  timerOption:SetChecked(enabled('debuffTimers')); timerOption:Show()
 else
  resetPriority:Show(); checks.sniper:Show(); checks.auto:Show(); countOption:Hide(); arcaneSwap:Hide(); timerOption:Hide()
 end
 targetOption:SetChecked(not db.combat)
 miniOption:SetChecked(db.minimap~=false)
 for k,c in pairs(checks) do
  c:SetChecked(enabled(k))
  if not fixed[k] then c:Hide() end
 end
 local order=db.profiles[db.spec].order
 for i,row in ipairs(rows) do
  local k=order[i]
  if k then
   local c=checks[k]
   c:ClearAllPoints(); c:SetPoint('TOPLEFT',18,-92-(i-1)*30); c:Show()
  end
  for delta,b in pairs({[-1]=row.up,[1]=row.down}) do
   local other=order[i+delta]
   if k and other and not bmActive then b:Show() else b:Hide() end
  end
 end
end
local function toggleSettings()
 if panel:IsShown() then panel:Hide() else refresh(); panel:Show() end
end
mini:SetScript('OnClick',toggleSettings)
SLASH_FOREVERNEXTSHOT1='/fns'; SlashCmdList.FOREVERNEXTSHOT=function(msg)
 if not db then return end
 local cmd,arg=msg:match('^(%S*)%s*(.-)$'); cmd=cmd:lower()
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
  print('FNS',db.spec,'combat',InCombatLockdown(),'display',F:IsShown(),'badge',badge:IsShown(),'attackable target',safe(UnitCanAttack,'player','target')==true)
  for key,name in pairs({wrath='Bestial Wrath',rapid='Rapid Fire'}) do
   local id=burstIDs[key]
   local cd=id and safe(C_Spell.GetSpellCooldown,id)
   print(name,not enabled(key) and 'disabled' or not id and 'not found in spellbook'
    or describe(cd),
    'usable',id and tostring((safe(C_Spell.IsSpellUsable,id))) or 'unknown')
  end
  print('Traps',enabled('traps') and 'enabled' or 'disabled','found',#traps,'badge',trapBadge:IsShown())
  for index,id in ipairs(traps) do
   local cd=safe(C_Spell.GetSpellCooldown,id)
   print(safe(C_Spell.GetSpellName,id) or id,
    describe(cd),
    'icon',safe(C_Spell.GetSpellTexture,id)~=nil,'selected',index==trapSlot)
  end
  for slot=13,14 do
   local id=safe(GetInventoryItemID,'player',slot)
   local ok,start,duration,active=pcall(GetInventoryItemCooldown,'player',slot)
   print('Trinket',slot,not enabled('trinkets') and 'disabled' or not id and 'empty'
    or not safe(C_Item and C_Item.GetItemSpell or GetItemSpell,id) and 'no use spell found'
    or not ok and 'cooldown unavailable' or timing(start,duration,active),
    'eligible',trinketIcon(slot)~=nil)
  end
  return
 end
 if cmd=='buffs' then
  buffsScanned=false
  update()
  local function status(key,id,missing)
   if not enabled(key) then return 'disabled' end
   if not id then return 'not found in spellbook' end
   if missing==nil then return 'unknown' end
   return missing and 'missing' or 'active'
  end
  print('FNS 1.28.5',scanStatus)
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
  print('FNS 1.28.5',db.spec,table.concat(db.profiles[db.spec].order,db.spec=='bm' and ' + ' or ' > '))
  if UnitExists('target') then
   print('Mark',aura('mark') and 'active' or 'missing','Sting',aura('sting') and 'active' or 'missing')
  end
  if db.spec=='bm' then
   print('Summon Hawk',spells.hawk.known and spells.hawk.id or 'not learned')
   nextScan=0
   local n=activeHawks()
   print('Active Hawks',n,hawkSource,'first expiry',firstExpiry and ('%.1fs'):format(firstExpiry-now()) or 'unknown')
   if hawkNext then print('Arcane used, waiting for next Summon Hawk') end
   nextHawkCheck=0
   syncHawks()
   print('Blizzard summon row',hawkStatus)
   if nativeRow and safe(rowAnchor,nativeRow) and safe(nativeRow.IsShown,nativeRow) then
    local ax,ay=nativeRow:GetCenter()
    local bx,by=F:GetCenter()
    if public(ax) and public(ay) and public(bx) and public(by) and ax and ay and bx and by then
     local ratio=nativeRow:GetEffectiveScale()/F:GetEffectiveScale()
     print(string.format('Row offset from BM center: %.0f, %.0f',ax*ratio-bx,ay*ratio-by))
    end
   end
  end
  if db.spec=='mm' then
   local delay,reason=shotDelay('sniper',false)
   print('Sniper Shot (bottom left)',reason or (delay==0 and 'ready' or string.format('%.1fs',delay)))
  end
  return
 elseif cmd=='move' then moveIcon(); return
 elseif cmd=='unlock' then
  setLocked(false)
  if not F:IsShown() and not InCombatLockdown() then moveIcon(); return end
 elseif cmd=='lock' then setLocked(true)
 elseif cmd=='size' then resizeIcon(tonumber(arg) or 64)
 elseif cmd=='mm' or cmd=='bm' then db.spec=cmd
 elseif cmd=='toggle' or cmd=='trueshot' or spells[cmd] or cmd=='auto' or cmd=='ss' or cmd=='hm' then local k=cmd=='toggle' and arg or cmd; if k=='ss' then k='sting' elseif k=='hm' then k='mark' end; if spells[k] or k=='trueshot' or k=='aspect' or k=='traps' or k=='auto' then db.profiles[db.spec][k]=not enabled(k); print('FNS '..k..':',enabled(k)) end
 elseif cmd=='labels' then db.labels=not db.labels
 elseif cmd=='combat' then db.combat=not db.combat
 elseif cmd=='priority' then
  if arg~='aimed' and arg~='arcane' then print('/fns priority aimed | arcane'); return end
  local order=db.profiles.mm.order
  local first,last
  for i,k in ipairs(order) do
   if k=='aimed' or k=='arcane' then
    if first then last=i else first=i end
   end
  end
  if order[first]~=arg then order[first],order[last]=order[last],order[first] end
  db.aimedFirst=arg=='aimed'
  print('FNS MM priority:',table.concat(order,' > '))
 elseif cmd=='reset' then clearHawks(); targets={}; ends,durations={},{}; F:ClearAllPoints(); F:SetPoint('CENTER',UIParent,'CENTER',0,-120); db.point=nil
 elseif cmd=='minimap' then db.minimap=db.minimap==false; syncMini()
 elseif cmd=='' or cmd=='settings' then toggleSettings(); return
 else print('/fns | buffs | why | mm | bm | toggle <spell> | move | unlock | lock | size | labels | combat | minimap | priority | reset') end
 if panel:IsShown() then refresh() end
 update()
end
F:Hide()
