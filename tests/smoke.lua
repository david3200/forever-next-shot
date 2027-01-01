-- Run from the project root with Lua 5.1: lua tests/smoke.lua
local function loadAddon()
 for file in io.lines('ForeverNextShot.toc') do
  file=file:gsub('\r$','')
  if file:match('%.lua$') then dofile(file) end
 end
end
function UnitClass() return 'Mage','MAGE' end
loadAddon()
assert(not LibStub and not ForeverNextShotFrame)

function UnitClass() return 'Hunter','HUNTER' end
strmatch=string.match; strfind=string.find; strsub=string.sub
tinsert=table.insert; tremove=table.remove; format=string.format; max=math.max; min=math.min
function noop() end
function wipe(x) for k in pairs(x) do x[k]=nil end end
function securecallfunction(fn,...) return fn(...) end
local outlines,beads={},{}
local frames,buttons,autoSpec={},{}
local options={}
local hawkSwipes={}
function CreateFrame(kind,name,layer,template,level)
 local obj={GetParent=function() return kind end,shown=true,scripts={},SetScript=function(self,key,fn) self.scripts[key]=fn end,
 Show=function(self) self.shown=true end,Hide=function(self) self.shown=false end,
 IsShown=function(self) return self.shown end,IsVisible=function(self) return self.shown end,
 GetVertexColor=function() return 1,1,1 end,GetCenter=function() return 0,0 end,
 CreateTexture=CreateFrame,CreateFrame=CreateFrame,CreateMaskTexture=CreateFrame,CreateFontString=CreateFrame,CreateAnimationGroup=CreateFrame,CreateAnimation=CreateFrame,
 SetCooldownFromDurationObject=function(self,d) native=d end}
 obj.template,obj.parent=template,layer
 if kind=='Cooldown' then
  if type(layer)=='table' then layer.testSwipe=obj end
  obj.SetCooldown=function(self,start,length) self.start,self.length=start,length end
  obj.SetCooldownFromDurationObject=function(self,d) native=d; self.start,self.length=nil,nil end
  obj.SetDrawEdge=function(self,enabled)
   if not enabled then hawkSwipes[#hawkSwipes+1]=self end
  end
  obj.SetSwipeTexture=function(self,path) self.swipePath=path end
 end
 obj.SetTexture=function(self,value)
  self.texture=value
  if type(kind)=='table' and kind.anchor then kind.badgeTexture=value end
 end
 obj.SetDesaturation=function(self,value) self.saturationLoss=value; self.gray=value==1 end
 obj.SetDesaturated=function(self,value) self.gray=value end
 obj.SetText=function(self,value)
  self.textValue=value
  if type(kind)=='table' and kind.anchor then kind.lastText=value end
  if type(kind)=='table' and kind.parent and type(kind.parent)=='table' and kind.parent.template=='InsetFrameTemplate' then
   kind.caption=value
  end
  if type(kind)=='table' and kind.isOption then options[value]=kind end
  if value=='Auto-detect specialization' then autoSpec=kind end
 end
 obj.GetText=function(self) return self.textValue end
 obj.SetChecked=function(self,value) self.checked=value end
 obj.isOption=kind=='CheckButton'
 obj.SetShown=function(self,value) self.shown=value end
 obj.GetChecked=function(self) return self.checked end
 obj.SetPoint=function(self,point,relative,anchor,x,y) self.point,self.anchor,self.relative,self.x,self.y=point,anchor,relative,x,y end
 obj.SetSize=function(self,w,h) self.width,self.height=w,h end
 obj.GetWidth=function(self) return self.width or 64 end
 obj.GetHeight=function(self) return self.height or 64 end
 if kind=='Frame' then table.insert(frames,obj) end
 if kind=='Button' then table.insert(buttons,obj) end
 if kind==ForeverNextShotFrame and layer=='BACKGROUND' and level==1 then table.insert(beads,obj) end
 if kind==ForeverNextShotFrame and layer=='BACKGROUND' and (level==-1 or level==-2) then
  table.insert(outlines,obj)
  obj.SetVertexColor=function(self,r,g,b,a) self.red=r>g; self.green=g>r; self.intensity=a end
  obj.SetTexCoord=function(self,l,r,top,bottom) self.u1,self.u2,self.top,self.bottom=l,r,top,bottom end
 end
 if type(name)=='string' then _G[name]=obj end
 return setmetatable(obj,{__index=function(_,k)
 if k:match('^Get') then return function() return 64 end end
 if k:match('^[A-Z]') then return noop end end})
end
Minimap=CreateFrame()
UIParent=CreateFrame()
SlashCmdList={}
UISpecialFrames={}
t=100
function GetTime() return t end
function InCombatLockdown() return false end
function UnitExists() return target end
function UnitCanAttack() return true end
function UnitIsDeadOrGhost() return false end
function UnitGUID() return 'a' end
function issecretvalue(x) return x=='SECRET' end
Enum={SpellBookSpellBank={Player=0},SpellBookItemType={Spell=1}}
C_SpellBook={IsSpellKnown=function(id) return id==14287 or id==14325 or id==25295 end}
C_Spell={EnableSpellRangeCheck=noop,GetSpellTexture=function() return 42 end,
 GetSpellCooldown=function() return cd or {isActive=false} end,GetSpellCooldownDuration=function() return 'native' end}
reads=0
C_UnitAuras={GetAuraDataByIndex=function() reads=reads+1 end}
queued=0
timers={}
C_Timer={After=function(delay,f) queued=queued+1; pending=f end,
 NewTimer=function(delay,f) local tm={delay=delay,fn=f,Cancel=function(self) self.canceled=true end}; table.insert(timers,tm);return tm end}
ForeverNextShotDB={profiles={mm={order={'aimed','arcane'},auto=true}},minimapAngle=math.pi/2,minimap=false}

loadAddon()

local f=ForeverNextShotFrame
local function event(...) f.scripts.OnEvent(f,...) end
event('PLAYER_LOGIN')
assert(ForeverNextShotDB.specMode=='auto' and ForeverNextShotDB.spec=='mm')
event('SPELL_UPDATE_COOLDOWN')
assert(queued==1)
pending()
assert(#timers==0 and reads==0 and not f.shown)
local button=LibStub('LibDBIcon-1.0'):GetMinimapButton('ForeverNextShot')
assert(button.dataObject.icon=='Interface/AddOns/ForeverNextShot/ForeverNextShot')
assert(button and not button.shown and ForeverNextShotDB.icon.minimapPos==90)
SlashCmdList.FOREVERNEXTSHOT('minimap')
assert(button.shown)
target=true
event('PLAYER_TARGET_CHANGED'); pending()
assert(f.shown and reads==3)
do
 local before=queued
 for i=1,20 do event('SPELL_RANGE_CHECK_UPDATE',99999,true,true) end
 assert(queued==before,'unrelated range checks queued redraws')
 event('SPELL_RANGE_CHECK_UPDATE',14287,false,true)
 assert(queued==before+1,'Arcane range update ignored')
 pending()
 assert(reads==3,'range updates invalidated aura cache')
end
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(reads==3)
local q=queued
event('UNIT_AURA','target',{addedAuras={{spellId=42}}})
assert(queued==q)
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(reads==6)
-- Target auras can become readable through updated IDs alone, without addedAuras.
local empty=C_UnitAuras.GetAuraDataByIndex
assert(outlines[1].shown and outlines[1].red and outlines[2].shown and outlines[2].green)
-- First sight of another hunter's Mark, with no local cast or UNIT_AURA.
do
 local guid=UnitGUID
 function UnitGUID() return 'already-marked' end
 local mark={spellId=14325,sourceUnit='party1',auraInstanceID=70,expirationTime=t+30}
 C_UnitAuras.GetAuraDataByIndex=function(unit,i,filter)
  if unit=='target' and i==1 and filter=='HARMFUL' then return mark end
 end
 event('PLAYER_TARGET_CHANGED'); pending()
 local timer
 for _,row in ipairs(frames) do
  if row.shown and row.slots and #row.slots==2 and row.slots[1].shown then
   timer=row.slots[1].text
  end
 end
 assert(timer and timer.textValue=='30 s' and not outlines[1].shown,'foreign Mark remaining time')
 t=t+1
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(timer.textValue=='29 s','foreign Mark countdown')
 function UnitGUID() return 'hidden-expiration' end
 mark.expirationTime='SECRET'
 event('PLAYER_TARGET_CHANGED'); pending()
 assert(timer.textValue=='2:00','foreign Mark without a readable timer')
 UnitGUID=guid
 C_UnitAuras.GetAuraDataByIndex=function() end
 event('PLAYER_TARGET_CHANGED'); pending()
 assert(outlines[1].red,'foreign Mark leaked to next target')
end
local effects={{spellId=14325,auraInstanceID=71,expirationTime=t+120}}
C_UnitAuras.GetAuraDataByIndex=function(_,i,filter)
 if filter=='HARMFUL|PLAYER' then return effects[i+1] end
 return effects[i]
end
event('UNIT_AURA','target',{updatedAuraInstanceIDs={71}}); pending()
assert(not outlines[1].shown and outlines[2].shown and outlines[2].green,'Mark glow stuck')
effects[2]={spellId=25295,auraInstanceID=72,expirationTime=t+15}
event('UNIT_AURA','target',{updatedAuraInstanceIDs={72}}); pending()
assert(not outlines[1].shown and not outlines[2].shown,'Sting glow stuck')
effects={}
event('UNIT_AURA','target',{removedAuraInstanceIDs={71,72}}); pending()
assert(outlines[1].shown and outlines[1].red and outlines[2].shown and outlines[2].green)
event('UNIT_SPELLCAST_SUCCEEDED','player','cast1',14325)
event('UNIT_SPELLCAST_SUCCEEDED','player','cast2',25295)
pending()
assert(not outlines[1].shown and not outlines[2].shown,'cast pending')
local retry=timers[#timers]
assert(retry.delay<.3)
effects={{spellId=14325,auraInstanceID=73,expirationTime=t+120},
         {spellId=25295,auraInstanceID=74,expirationTime=t+15}}
t=t+retry.delay
retry.fn(); pending()
assert(not outlines[1].shown and not outlines[2].shown,'delayed application')
C_UnitAuras.GetAuraDataByIndex=empty
cd={isEnabled=true,isActive=true,startTime='SECRET',duration='SECRET'}
event('SPELL_UPDATE_COOLDOWN');pending()
assert(native=='native')
cd={isEnabled=true,isActive=true,startTime=100,duration=3}
event('SPELL_UPDATE_COOLDOWN');pending()
assert(#timers>=2)
local tick=timers[#timers]
t=t+.11;tick.fn();assert(reads==6)
target=false;event('PLAYER_TARGET_CHANGED');pending()
assert(not f.shown and timers[#timers].canceled)

-- A public instance ID does not grant access to a secret aura duration.
target=true
cd={isActive=false}
C_SpellBook.IsSpellKnown=function(id) return id==20904 or id==14325 or id==25295 end
C_UnitAuras.GetAuraDataByIndex=function(unit,index)
 if unit=='target' and index==1 then
  return {spellId=14325,sourceUnit='party1',auraInstanceID=19,expirationTime='SECRET'}
 end
end
C_UnitAuras.GetAuraDuration=function() error('restricted aura duration requested') end
event('SPELLS_CHANGED')
event('PLAYER_TARGET_CHANGED')
pending()
SlashCmdList.FOREVERNEXTSHOT('bm')
local function debuffText(index)
 for _,row in ipairs(frames) do
  if row.shown and row.slots and row.slots[index].shown and row.slots[index].displayID==({14325,25295})[index] then
   return row.slots[index].text.textValue
  end
 end
end
assert(debuffText(1)=='2:00','restricted Mark estimate missing')
local function diagnostic(index)
 local rows,original={},print
 print=function(...) rows[#rows+1]={...} end
 SlashCmdList.FOREVERNEXTSHOT('debuffs')
 print=original
 return rows[index]
end
local function tracked(index)
 local state=diagnostic(index)[4]
 return state=='estimated' or state=='confirmed'
end
local function unknownTarget()
 return outlines[1].shown and outlines[2].shown and diagnostic(2)[4]=='unknown' and diagnostic(3)[4]=='unknown'
end

-- Combat can hide the success ID and omit our debuffs from a nonempty list.
SlashCmdList.FOREVERNEXTSHOT('mm')
function InCombatLockdown() return true end
function UnitGUID() error('combat GUID query') end
C_Secrets={ShouldAurasBeSecret=function() return true end}
C_UnitAuras.GetAuraDataByIndex=function() error('combat aura query') end
C_UnitAuras.GetAuraDataByAuraInstanceID=C_UnitAuras.GetAuraDataByIndex
event('PLAYER_TARGET_CHANGED')
event('PLAYER_REGEN_DISABLED')
pending()
assert(unknownTarget())
event('UNIT_SPELLCAST_SENT','player','SECRET','mark1',14325)
event('UNIT_SPELLCAST_SUCCEEDED','player','mark1','SECRET')
pending()
assert(tracked(2) and not outlines[1].shown,'combat Mark')
event('UNIT_SPELLCAST_SENT','player','SECRET','sting1',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','sting1','SECRET')
pending()
assert(not outlines[1].shown and not outlines[2].shown,'combat Sting')
local messages={}
local output=print
print=function(...) messages[#messages+1]={...} end
SlashCmdList.FOREVERNEXTSHOT('debuffs')
print=output
assert(#messages==3 and messages[2][4]=='estimated' and messages[3][4]=='estimated','combat diagnostic incomplete')
event('UNIT_AURA','target',{updatedAuraInstanceIDs={99}}); pending()
t=t+2
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(not outlines[1].shown,'unrelated combat aura erased estimate')
t=t+14
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(not outlines[1].shown and outlines[2].shown and outlines[2].green,'Sting expiry')
event('UNIT_SPELLCAST_SENT','player','SECRET','sting2',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','other','SECRET'); pending()
assert(outlines[2].shown,'unmatched cast counted')
event('PLAYER_TARGET_CHANGED'); pending()
assert(unknownTarget(),'old target estimates carried over')

-- Combat may hide auras while still exposing a stable target GUID.
local combatGUID
function UnitGUID() return combatGUID end
local function switchTarget(guid)
 combatGUID=guid
 event('PLAYER_TARGET_CHANGED'); pending()
end
do
 -- SENT can expose only the cast GUID. The matching success belongs to A.
 switchTarget('hidden-A')
 event('UNIT_SPELLCAST_SENT','player','SECRET','hidden','SECRET')
 switchTarget('hidden-B')
 event('UNIT_SPELLCAST_SUCCEEDED','player','hidden',25295); pending()
 assert(unknownTarget(),'hidden send leaked to B')
 switchTarget('hidden-A')
 assert(diagnostic(3)[5]=='15.0s','hidden send lost original target')

 switchTarget('delta')
 local mark={spellId=14325,sourceUnit='party1',auraInstanceID=401,expirationTime=t+30}
 local sting={spellId=25295,sourceUnit='player',auraInstanceID=402,expirationTime=t+5}
 event('UNIT_AURA','target',{addedAuras={mark,sting}}); pending()
 assert(debuffText(1)=='30 s' and debuffText(2)=='5 s','delta timers missing')
 local restricted=C_UnitAuras.GetAuraDataByIndex
 C_Secrets.ShouldAurasBeSecret=function() return false end
 C_UnitAuras.GetAuraDataByIndex=function() end
 C_UnitAuras.GetAuraDataByAuraInstanceID=function(_,id) return id==401 and mark or sting end
 t=t+1
 mark.expirationTime,sting.expirationTime='SECRET','SECRET'
 event('UNIT_AURA','target',{updatedAuraInstanceIDs={401,402}}); pending()
 assert(debuffText(1)=='29 s' and debuffText(2)=='4 s','restricted countdown stalled')
 assert(diagnostic(2)[5]=='29.0s' and diagnostic(3)[5]=='4.0s','hidden update restarted timers')

 sting.expirationTime=t+.5
 C_UnitAuras.GetAuraDataByIndex=function(unit,i)
  if unit=='target' and i==1 then return sting end
 end
 event('UNIT_AURA','target',{isFullUpdate=true}); pending()
 event('UNIT_SPELLCAST_SENT','player','SECRET','reapply',25295)
 event('UNIT_SPELLCAST_SUCCEEDED','player','reapply',25295); pending()
 assert(diagnostic(3)[5]=='15.0s','pre-impact Sting replaced refresh')
 C_Secrets.ShouldAurasBeSecret=function() return true end
 C_UnitAuras.GetAuraDataByIndex=restricted
 C_UnitAuras.GetAuraDataByAuraInstanceID=restricted
 t=t+1
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(diagnostic(3)[5]=='14.0s','old Sting expired during refresh')
 event('UNIT_SPELLCAST_SENT','player','SECRET','sameMark',14325)
 event('UNIT_SPELLCAST_SUCCEEDED','player','sameMark',14325); pending()
 event('UNIT_AURA','target',{updatedAuraInstanceIDs={401,402}}); pending()
 event('UNIT_AURA','target',{removedAuraInstanceIDs={401,402}}); pending()
 assert(not tracked(2) and not tracked(3) and outlines[1].shown and outlines[1].red and outlines[2].green,
  'removal after refresh lost instance IDs')

 switchTarget('dispel')
 event('UNIT_SPELLCAST_SENT','player','SECRET','dispelled',25295)
 sting.expirationTime=t+15
 event('UNIT_AURA','target',{addedAuras={sting}}); pending()
 event('UNIT_AURA','target',{removedAuraInstanceIDs={402}}); pending()
 switchTarget('during-dispel')
 event('UNIT_SPELLCAST_SUCCEEDED','player','dispelled',25295); pending()
 switchTarget('dispel')
 assert(not tracked(3) and outlines[1].shown and outlines[2].shown and outlines[2].green,'late success resurrected Sting')
 event('UNIT_SPELLCAST_SENT','player','SECRET','newcast',25295)
 event('UNIT_SPELLCAST_SUCCEEDED','player','newcast',25295); pending()
 assert(tracked(3),'dispel blocked a new application')

 -- A readable ownership flag can be the only evidence after a hidden cast.
 switchTarget('sting-owner')
 event('UNIT_AURA','target',{addedAuras={mark,sting}}); pending()
 event('UNIT_AURA','target',{removedAuraInstanceIDs={402}}); pending()
 assert(not outlines[1].shown and outlines[2].shown and outlines[2].green)
 local hidden={spellId=25295,sourceUnit='SECRET',auraInstanceID=403,
  isFromPlayerOrPlayerPet=true,expirationTime=t+12}
 event('UNIT_AURA','target',{addedAuras={hidden}}); pending()
 assert(not outlines[2].shown and diagnostic(3)[5]=='12.0s','hidden caster lost player Sting')
 local timer
 for _,row in ipairs(frames) do
  if row.shown and row.slots and row.slots[2] and row.slots[2].shown
     and row.slots[2].text.textValue=='12 s' then timer=row.slots[2] end
 end
 assert(timer,'player Sting countdown missing from HUD')
 t=t+1
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(timer.shown and timer.text.textValue=='11 s','hidden caster countdown stalled')
 event('UNIT_AURA','target',{removedAuraInstanceIDs={403}}); pending()
 assert(not timer.shown and not outlines[1].shown and outlines[2].shown and outlines[2].green,'Sting removal left timer visible')
 hidden.isFromPlayerOrPlayerPet='SECRET'
 event('UNIT_AURA','target',{addedAuras={hidden}}); pending()
 assert(not tracked(3),'unverified caster counted as player')

 -- Natural expiry of the previous Sting can arrive while its refresh travels.
 sting.expirationTime=t+.25
 event('UNIT_AURA','target',{addedAuras={sting}}); pending()
 event('UNIT_SPELLCAST_SENT','player','SECRET','lastSecond',25295)
 event('UNIT_SPELLCAST_SUCCEEDED','player','lastSecond',25295); pending()
 t=t+.3
 event('UNIT_AURA','target',{removedAuraInstanceIDs={402}}); pending()
 assert(not outlines[2].shown and diagnostic(3)[5]=='14.7s','old expiry erased in-flight Sting')
end
switchTarget('combat-A')
event('UNIT_SPELLCAST_SENT','player','SECRET','markA',14325)
event('UNIT_SPELLCAST_SUCCEEDED','player','markA','SECRET'); pending()
event('UNIT_SPELLCAST_SENT','player','SECRET','stingA',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','stingA','SECRET'); pending()
assert(not outlines[1].shown and not outlines[2].shown,'initial combat timers')
switchTarget('combat-B')
assert(unknownTarget(),'A timers leaked to B')
switchTarget('combat-A')
assert(not outlines[1].shown and not outlines[2].shown,'lost timers on return to A')
switchTarget('SECRET')
assert(unknownTarget(),'A timers leaked to unknown target')
event('UNIT_AURA','target',{addedAuras={{spellId=14325,auraInstanceID=90}}}); pending()
assert(tracked(2),'anonymous Mark missing')
switchTarget('SECRET')
assert(unknownTarget(),'secret GUID reused across targets')
t=t+16
switchTarget('combat-A')
assert(not outlines[1].shown and outlines[2].shown and outlines[2].green,'Sting expired while away from A')
event('UNIT_SPELLCAST_SENT','player','SECRET','lateA',25295)
switchTarget('combat-B')
event('UNIT_SPELLCAST_SUCCEEDED','player','lateA','SECRET')
switchTarget('combat-A')
assert(not outlines[1].shown,'lost Sting confirmed after switching away')
switchTarget('combat-B')
event('UNIT_SPELLCAST_SUCCEEDED','player','markB',14325); pending()
assert(tracked(2) and not tracked(3),'late Sting leaked to B')
t=t+16
switchTarget('combat-A')
assert(not outlines[1].shown and outlines[2].shown and outlines[2].green,'late Sting failed to expire')
switchTarget('combat-C')
event('UNIT_SPELLCAST_SENT','player','SECRET','lateMark',14325)
switchTarget('combat-D')
event('UNIT_SPELLCAST_SENT','player','SECRET','nextSting',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','lateMark','SECRET'); pending()
assert(unknownTarget(),'late Mark leaked to D')
event('UNIT_SPELLCAST_SUCCEEDED','player','nextSting','SECRET'); pending()
assert(tracked(3) and not tracked(2),'lost D Sting after late Mark')
t=t+7
switchTarget('combat-C')
assert(tracked(2) and not tracked(3),'lost Mark after overlapping casts')
messages={}
print=function(...) messages[#messages+1]={...} end
SlashCmdList.FOREVERNEXTSHOT('debuffs')
print=output
assert(messages[2][5]=='113.0s','Mark countdown restarted on return')
switchTarget('SECRET')

-- A combat delta may be the only readable evidence of an application.
event('UNIT_AURA','target',{addedAuras={
 {spellId=14325,auraInstanceID=91},
 {spellId=25295,auraInstanceID=92,sourceUnit='party1'},
}}); pending()
assert(tracked(2) and not tracked(3),'delta Mark or foreign Sting')
event('UNIT_AURA','target',{addedAuras={
 {spellId=25295,auraInstanceID=93,sourceUnit='player'},
}}); pending()
assert(not outlines[2].shown,'delta-only player Sting')
event('UNIT_AURA','target',{removedAuraInstanceIDs={91,93}}); pending()
assert(outlines[1].red and outlines[2].shown and outlines[2].green,'delta-only removal')

-- Aura first, then success, with and without a readable SENT event.
event('UNIT_SPELLCAST_SENT','player','SECRET','earlyMark',14325)
event('UNIT_AURA','target',{addedAuras={
 {spellId=14325,auraInstanceID=95,expirationTime=t+108},
 {spellId=25295,auraInstanceID=96,sourceUnit='player',expirationTime=t+13},
}})
event('UNIT_SPELLCAST_SUCCEEDED','player','earlyMark',14325)
event('UNIT_SPELLCAST_SUCCEEDED','player','earlySting',25295); pending()
messages={}
print=function(...) messages[#messages+1]={...} end
SlashCmdList.FOREVERNEXTSHOT('debuffs')
print=output
assert(messages[2][5]=='108.0s' and messages[3][5]=='13.0s','success replaced aura expiry')
event('UNIT_AURA','target',{removedAuraInstanceIDs={95,96}}); pending()
assert(outlines[1].shown and outlines[1].red and outlines[2].shown and outlines[2].green,'success lost removal IDs')

event('UNIT_AURA','target',{addedAuras={
 {spellId=25295,auraInstanceID=97,sourceUnit='player',expirationTime=t+3},
}})
t=t+2
event('UNIT_SPELLCAST_SENT','player','SECRET','refresh',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','refresh',25295)
t=t+2
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(tracked(3),'old aura prevented a fresh Sting estimate')
switchTarget('SECRET')

C_Secrets.ShouldAurasBeSecret=function() return false end
C_UnitAuras.GetAuraDataByIndex=function(_,index,filter)
 if filter=='HARMFUL' and index==1 then
  return {spellId=25295,sourceUnit='player',auraInstanceID=94,expirationTime=t+15}
 end
end
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(outlines[1].shown and outlines[1].red and not outlines[2].shown,'unfiltered player Sting')
do
 local visible=false
 C_Secrets.ShouldAurasBeSecret=function() return not visible end
 C_UnitAuras.GetAuraDataByIndex=function(unit,i)
  assert(visible,'restricted retarget scan')
  if unit=='target' and i==1 then return {spellId=14325,expirationTime=t+80,auraInstanceID=101} end
  if unit=='target' and i==2 then return {spellId=25295,sourceUnit='player',expirationTime=t+10,auraInstanceID=102} end
 end
 switchTarget('kite-A')
 event('UNIT_SPELLCAST_SUCCEEDED','player','kiteMark',14325); pending()
 switchTarget('kite-B')
 local first=#timers+1
 switchTarget('kite-A')
 local retry=timers[first]
 assert(retry and retry.delay<=.51,'no prompt retarget retry')
 visible=true
 t=t+retry.delay
 retry.fn(); pending()
 assert(not outlines[1].shown,'missed Sting after delayed retarget')
 event('UNIT_AURA','target',{removedAuraInstanceIDs={101,102}})
 visible=false
 pending()
 assert(outlines[1].red and outlines[2].shown and outlines[2].green,'retry missed confirmed Mark ID')
 visible=true
 event('SPELL_RANGE_CHECK_UPDATE'); pending()
 assert(not outlines[1].shown,'range change did not rescan')
 C_Secrets.ShouldAurasBeSecret=function() return false end
end
-- Check the actual tile textures, order and lower portrait across profiles.
function InCombatLockdown() return false end
target=false
event('PLAYER_REGEN_ENABLED'); pending()
event('PLAYER_TARGET_CHANGED'); pending()
messages={}
print=function(...) messages[#messages+1]={...} end
SlashCmdList.FOREVERNEXTSHOT('history')
print=output
local historyText={}
for i,row in ipairs(messages) do historyText[i]=row[1] end
local report=table.concat(historyText,'\n')
assert(#messages<=13 and report:find('combat ended') and report:find('restricted')
 and report:find('HM =80 SS =10',1,true),'post-combat history lost retarget details')
target=true
do
 local scan=C_UnitAuras.GetAuraDataByIndex
 C_Secrets.ShouldAurasBeSecret=function() return true end
 switchTarget('post-combat')
 event('PLAYER_REGEN_ENABLED'); pending()
 assert(unknownTarget(),'restricted post-combat scan lost reminders')
 local retry=timers[#timers]
 assert(not retry.canceled and retry.delay<.51,'missing post-combat retry')
 C_Secrets.ShouldAurasBeSecret=function() return false end
 C_UnitAuras.GetAuraDataByIndex=function(unit,i,filter)
  if unit=='target' and filter=='HARMFUL' and i==1 then
   return {spellId=14325,sourceUnit='party1',expirationTime=t+27,auraInstanceID=405}
  end
 end
 t=t+retry.delay
 retry.fn(); pending()
 assert(diagnostic(2)[4]=='confirmed' and not outlines[1].shown and outlines[2].shown and outlines[2].green,'post-combat retry missed foreign Mark')
 C_UnitAuras.GetAuraDataByIndex=scan
end
function UnitGUID() return 'b' end
C_UnitAuras.GetAuraDataByIndex=empty
C_SpellBook.IsSpellKnown=function(id)
 return id==14287 or id==20904 or id==1310786 or id==1293526
end
C_Spell.GetSpellTexture=function(id) return id end
local finish=t+15
C_Spell.GetSpellCooldown=function(id)
 if id==1310786 and t<finish then return {isActive=true,startTime=finish-15,duration=15} end
 return {isActive=false}
end
event('SPELLS_CHANGED'); pending()
local left,right,sniper
for _,frame in ipairs(frames) do
 if frame.timer and frame.point=='LEFT' then left=frame end
 if frame.timer and frame.point=='RIGHT' then right=frame end
 if frame.slots and #frame.slots==1 then sniper=frame end
end
assert(left.icon.texture==20904 and right.icon.texture==14287 and f.width==132)
local slot=sniper.slots[1]
assert(sniper.shown and sniper.relative==left and sniper.anchor=='BOTTOM' and sniper.x==0)
assert(slot.icon.texture==1310786 and slot.text.textValue=='15 s')
t=t+1.1; timers[#timers].fn(); pending()
assert(slot.text.textValue=='14 s')
t=finish; event('SPELL_UPDATE_COOLDOWN'); pending()
assert(not sniper.shown,'secondary timer visible when both ready')
do
 local saved=C_Spell.GetSpellCooldown
 C_Spell.GetSpellCooldown=function() return {isActive=true,isOnGCD=true,startTime=t,duration=1.5} end
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(left.timer.textValue=='' and right.timer.textValue=='' and not sniper.shown,'GCD flashed shot numbers')
 local swipe=left.testSwipe
 local duration=2250
 function UnitCastingInfo(unit)
  assert(unit=='player')
  return 'shot',nil,nil,t*1000,t*1000+duration
 end
 for _,id in ipairs({20904,1310786}) do
  duration=2250
  event('UNIT_SPELLCAST_START','player','shot',id); pending()
  assert(left.icon.texture==id and swipe.shown and swipe.start==t and swipe.length==2.25)
  assert(not right.testSwipe.length)
  duration=2750
  event('UNIT_SPELLCAST_DELAYED','player','shot',id); pending()
  assert(swipe.length==2.75)
  event('UNIT_SPELLCAST_INTERRUPTED','player','shot',id); pending()
  assert(swipe.shown and not swipe.length and left.icon.texture==20904)
 end
 C_Spell.GetSpellCooldown=noop
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(not sniper.shown,'missing data advertised Sniper ready')
 C_Spell.GetSpellCooldown=saved
 for _,ending in ipairs({'STOP','FAILED','INTERRUPTED'}) do
  event('UNIT_SPELLCAST_START','player','sniper-cast',1310786); pending()
  assert(left.icon.texture==1310786 and not sniper.shown)
  event('UNIT_SPELLCAST_'..ending,'player','sniper-cast',1310786); pending()
  assert(left.icon.texture==20904 and not sniper.shown)
 end
 event('UNIT_SPELLCAST_START','player','sniper-cast',1310786); pending()
 assert(swipe.shown and swipe.length==2.75)
 event('UNIT_SPELLCAST_SUCCEEDED','player','sniper-cast',1310786); pending()
 assert(left.icon.texture==20904 and sniper.shown and not swipe.shown)
 UnitCastingInfo=nil
 event('UNIT_SPELLCAST_SUCCEEDED','player','multi-cast',25294); pending()
 assert(sniper.shown and slot.text.textValue=='15 s' and left.timer.textValue=='6','stale readiness erased fresh casts')
 C_Spell.GetSpellCooldown=function() return {isActive='SECRET',startTime='SECRET',duration='SECRET'} end
 t=t+1.1
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(sniper.shown and slot.text.textValue=='14 s' and left.timer.textValue=='5','restricted cooldown erased cast estimates')
 C_Spell.GetSpellCooldown=saved
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(not sniper.shown and left.timer.textValue=='','cooldown reset ignored')
end
do
 local saved=C_Spell.GetSpellCooldown
 local start,gcd=t,0
 C_Spell.GetSpellCooldown=function(id)
  if id==20904 and t<start+6 then return {isActive=true,isOnGCD=true,startTime=start,duration=6} end
  if gcd>0 then return {isActive=true,isOnGCD=true,startTime=t,duration=gcd} end
  return {isActive=false}
 end
 local function check(promoted)
  event('SPELL_UPDATE_COOLDOWN'); pending()
  assert(left.icon.texture==(promoted and 1310786 or 20904) and right.icon.texture==14287)
  assert(sniper.shown==promoted and (not promoted or slot.icon.texture==20904))
 end
 check(true)
 assert(slot.text.textValue=='6 s' and left.timer.textValue=='')
 -- Sniper stays up through the final fraction of Aimed's cooldown, even on GCD.
 t=start+5.95
 gcd=1
 check(true)
 assert(left.timer.textValue=='' and slot.text.textValue=='1 s')
 t=start+6
 check(false)
 assert(not sniper.shown and left.timer.textValue=='')
 C_Spell.GetSpellCooldown=saved
 check(false)
end
assert(not ForeverNextShotDB.profiles.mm.order and not ForeverNextShotDB.profiles.mm.auto)
SlashCmdList.FOREVERNEXTSHOT('toggle aimed')
assert(right.shown and not sniper.shown and left.icon.texture==1310786)
C_Texture={GetAtlasInfo=function(name)
 if name=='CircleMask' then return {file='circle',leftTexCoord=0,topTexCoord=0,rightTexCoord=1,bottomTexCoord=1} end
end}
ForeverNextShotDB.roundIcons=true
SlashCmdList.FOREVERNEXTSHOT('toggle aimed')
assert(#hawkSwipes==2)
for _,swipe in ipairs(hawkSwipes) do assert(swipe.swipePath=='circle') end
assert(right.shown and not sniper.shown and left.icon.texture==20904)
ForeverNextShotDB.roundIcons=false
SlashCmdList.FOREVERNEXTSHOT('toggle arcane')
for _,swipe in ipairs(hawkSwipes) do assert(swipe.swipePath=='Interface/Buttons/WHITE8X8') end
assert(left.shown and not right.shown and f.width==64 and not sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(not sniper.shown and left.timer.point=='CENTER')
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
SlashCmdList.FOREVERNEXTSHOT('bm')
assert(not sniper.shown and left.icon.texture==1293526 and right.icon.texture==20904)
do
 local row
 for _,frame in ipairs(frames) do
  if frame.parent==left and frame.slots and #frame.slots==2 then row=frame end
 end
 local first=t
 local mode='one'
 function GetTotemInfo(i)
  if mode=='newest' then
   if i==2 then return true,'Hawk',first+6,18,nil,nil,1293526 end
   return false
  end
  if mode=='reverse' and i<=2 then return true,'Hawk',first+(i==1 and 6 or 0),18,nil,nil,1293526 end
  if i==1 and mode~='hidden' then return true,'Hawk',first,18,nil,nil,1293526 end
  if mode~='one' and i<=2 then return true,'Hawk','SECRET','SECRET',nil,nil,1293526 end
  return false
 end
 event('UNIT_SPELLCAST_SUCCEEDED','player','hawk-one',1293526)
 assert(row.shown and row.slots[1].text.textValue=='18 s','first Hawk waited for queued HUD')
 pending()
 t=t+6
 event('UNIT_SPELLCAST_SUCCEEDED','player','hawk-two',1293526)
 assert(row.slots[2].shown and row.slots[2].text.textValue=='18 s','second Hawk missing on cast')
 t=t+2
 f.scripts.OnUpdate(f,2)
 local function checkBoth()
  assert(row.slots[1].shown and row.slots[1].text.textValue=='10 s','older Hawk countdown lost')
  assert(row.slots[2].shown and row.slots[2].text.textValue=='16 s','newer Hawk countdown lost')
 end
 checkBoth()
 pending()
 for _,state in ipairs({'one','partial','hidden','newest','reverse'}) do
  mode=state
  event('PLAYER_TOTEM_UPDATE'); pending()
  checkBoth()
 end
 GetTotemInfo=nil
 t=first+12.25
 SlashCmdList.FOREVERNEXTSHOT('grace 0')
 assert(left.icon.texture==1293526,'strict grace allowed late Arcane')
 SlashCmdList.FOREVERNEXTSHOT('grace 0.5')
 assert(left.icon.texture==14287,'half-second grace rejected Arcane')
 t=first+12.75
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(left.icon.texture==1293526,'half-second grace allowed late Arcane')
 SlashCmdList.FOREVERNEXTSHOT('grace 1')
 assert(left.icon.texture==14287,'original grace behavior changed')
 t=first+18.1
 event('PLAYER_TOTEM_UPDATE'); pending()
 assert(row.shown and row.slots[1].text.textValue=='6 s' and not row.slots[2].shown,'second Hawk lost after first expiry')
 t=first+24.1
 f.scripts.OnUpdate(f,6)
 assert(not row.shown,'expired Hawk still visible')
 pending()
end
-- Preview the MM profile on a hunter who has not learned Sniper or Aimed.
C_SpellBook.IsSpellKnown=function(id) return id==14287 or id==1293526 end
event('SPELLS_CHANGED'); pending()
SlashCmdList.FOREVERNEXTSHOT('mm')
SlashCmdList.FOREVERNEXTSHOT('toggle arcane')
assert(not sniper.shown and not left.shown and right.shown)
local panel=ForeverNextShotSettings
panel.scripts.OnShow(panel)
assert(left.shown and right.shown and sniper.shown)
assert(slot.icon.texture==1310786 and slot.text.textValue=='8 s')
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(not sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(sniper.shown)
panel.scripts.OnHide(panel)
assert(not sniper.shown and not left.shown and right.shown)
local db=ForeverNextShotDB
local function click(label)
 for _,button in ipairs(buttons) do
  if button.textValue==label then
   button.scripts.OnClick(button)
   if label=='Marksmanship' or label=='Beast Mastery' then
    assert(not button.template and not button.parent.shown,'profile menu did not close or uses a button skin')
   end
   return
  end
 end
 error('Missing button '..label)
end
local hawk,snipe=true,false
C_SpellBook.IsSpellKnown=function(id)
 return id==14287 or id==20904 or (id==1293241 and hawk) or (id==1310785 and snipe)
end
event('SPELLS_CHANGED'); pending()
assert(db.spec=='mm' and db.specMode=='mm','manual override lost')
local function setAuto(value)
 autoSpec:SetChecked(value)
 autoSpec.scripts.OnClick(autoSpec)
 assert(autoSpec:GetChecked()==value)
end
panel.scripts.OnShow(panel)
setAuto(true)
assert(db.specMode=='auto' and db.spec=='bm' and left.icon.texture==1293241)
click('Marksmanship')
assert(sniper.shown and db.spec=='bm' and db.specMode=='auto')
function InCombatLockdown() return true end
event('PLAYER_REGEN_DISABLED'); pending()
assert(left.icon.texture==1293241 and not sniper.shown,'preview replaced combat HUD')
assert(options['Arcane Shot'].shown,'combat switched the editor')
function InCombatLockdown() return false end
event('PLAYER_REGEN_ENABLED'); pending()
assert(sniper.shown,'preview did not resume')
panel.scripts.OnHide(panel)
assert(not sniper.shown and left.icon.texture==1293241)
snipe=true
event('PLAYER_TALENT_UPDATE'); pending()
assert(db.spec=='bm','both known should retain previous profile')
hawk=false
event('PLAYER_TALENT_UPDATE'); pending()
assert(db.spec=='mm' and not sniper.shown and left.icon.texture==20904 and right.icon.texture==14287)
snipe=false
event('SPELLS_CHANGED'); pending()
assert(db.spec=='mm','neither known should retain previous profile')
function InCombatLockdown() return true end
hawk=true
event('PLAYER_TALENT_UPDATE'); pending()
assert(db.spec=='mm')
function InCombatLockdown() return false end
event('PLAYER_REGEN_ENABLED'); pending()
assert(db.spec=='bm')
panel.scripts.OnShow(panel)
setAuto(false)
click('Marksmanship')
assert(db.specMode=='bm' and db.spec=='bm','editing changed the manual HUD')
local mark=options["Hunter's Mark"]
local bmMark=db.profiles.bm.mark
mark:SetChecked(false)
mark.scripts.OnClick(mark)
assert(db.profiles.mm.mark==false and db.profiles.bm.mark==bmMark)
assert(not mark:GetChecked(),'disabled Mark switch reverted')
assert(mark.template=='UICheckButtonTemplate' and panel.template=='PortraitFrameTemplate')
click('Beast Mastery')
assert(mark:GetChecked()==(bmMark~=false),'switch did not load BM value')
click('Marksmanship')
assert(not mark:GetChecked(),'switch did not restore MM value')
mark:SetChecked(true)
mark.scripts.OnClick(mark)
assert(mark:GetChecked(),'enabled checkbox did not update')
click('Use Marksmanship for gameplay')
assert(db.specMode=='mm' and db.spec=='mm')
assert(options['Arcane Shot'].shown and options['Sniper Shot cooldown'].shown)
assert(not options['Summon Hawk'].shown and not options['Auto fallback'])
assert(not options['0.5 s'].shown,'Hawk grace visible in MM')
assert(options['Aimed Shot'].shown and options['Show Mark and Sting timers'].shown)
for _,b in ipairs(buttons) do
 assert(b.textValue~='Up' and b.textValue~='Down' and b.textValue~='Reset order')
end
click('Beast Mastery')
assert(db.specMode=='mm' and db.spec=='mm','editing changed the manual HUD')
assert(options['1 s (default)'].shown and options['1 s (default)']:GetChecked())
for i,label in ipairs({'0 s (strict)','0.5 s','1 s (default)'}) do
 local choice=options[label]
 choice.scripts.OnClick(choice)
 assert(db.profiles.bm.hawkGrace==(i-1)/2 and choice:GetChecked(),'BM grace choice failed')
 assert(options['0.5 s']:GetChecked()==(i==2) and not db.profiles.mm.hawkGrace,'grace did not stay exclusive to BM')
end
click('Use Beast Mastery for gameplay')
assert(db.specMode=='bm' and db.spec=='bm')
assert(options['Summon Hawk'].shown and options['Hawk timers'].shown)
assert(not options['Arcane Shot'].shown and not options['Sniper Shot cooldown'].shown)
assert(options['Aimed Shot'].shown and options['Show Mark and Sting timers'].shown)
setAuto(true)
assert(db.specMode=='auto' and db.spec=='bm')
panel:Show()
for _,name in ipairs({'Abilities','Auras','Cooldowns','Appearance','General'}) do
 local found=false
 for _,button in ipairs(buttons) do
  if button.caption==name then button.scripts.OnClick(button); found=true; break end
 end
 assert(found,'missing sidebar entry '..name)
 assert(mark.parent.shown==(name=='Auras'),'wrong aura page visibility')
 assert(ForeverNextShotSizeSlider.parent.shown==(name=='Appearance'),'wrong size slider visibility')
end
click('Close')
assert(not panel:IsShown(),'Close left the options panel open')
panel.scripts.OnHide(panel)
-- Shot range affects individual icons, never the shared target reminders.
do
 local protected=false
 TotemFrame=CreateFrame('Frame')
 function TotemFrame:IsProtected() return protected end
 function TotemFrame:HookScript(event,fn) self.scripts[event]=fn end
 function TotemFrame:Show()
  self.shown=true
  if self.scripts.OnShow then self.scripts.OnShow(self) end
 end
 local hide=options['Hide Blizzard Hawk row']
 db.profiles.bm.hawkCount=false
 hide:SetChecked(true)
 hide.scripts.OnClick(hide)
 assert(not TotemFrame.shown,'Blizzard row depends on addon timers')
 function InCombatLockdown() return true end
 TotemFrame:Show()
 assert(not TotemFrame.shown,'summoning in combat revealed the row')
 protected=true
 TotemFrame:Show()
 assert(TotemFrame.shown,'protected row modified during combat')
 function InCombatLockdown() return false end
 event('PLAYER_REGEN_ENABLED'); pending()
 assert(not TotemFrame.shown,'protected row still visible after combat')
 db.profiles.bm.hawkCount=nil
 hide:SetChecked(false)
 hide.scripts.OnClick(hide)
 assert(TotemFrame.shown,'Blizzard row not restored')
 TotemFrame=nil
end
C_SpellBook.IsSpellKnown=function(id)
 return id==14287 or id==20904 or id==1293241 or id==14325 or id==25295 or id==1310786
end
local blocked=20904
C_Spell.IsSpellInRange=function(id) return id~=blocked end
C_UnitAuras.GetAuraDataByIndex=empty
db.roundIcons=true
event('SPELLS_CHANGED'); pending()
for _,spec in ipairs({'mm','bm'}) do
 SlashCmdList.FOREVERNEXTSHOT(spec)
 if spec=='mm' then
  local oldSize,saved=db.size,C_Spell.GetSpellCooldown
  C_Spell.GetSpellCooldown=function(id)
   if id==1310786 then return {isActive=true,startTime=t,duration=15} end
   return saved(id)
  end
  for _,size in ipairs({24,64,200}) do
   db.size=size
   event('SPELL_UPDATE_COOLDOWN'); pending()
   assert(sniper.shown and sniper.relative==left and sniper.x==0 and sniper.y<0)
   assert(slot.text.textValue=='15 s' and right.icon.texture==14287)
  end
  db.size,C_Spell.GetSpellCooldown=oldSize,saved
  event('SPELL_UPDATE_COOLDOWN'); pending()
 end
 for _,id in ipairs({left.icon.texture,right.icon.texture}) do
  blocked=id
  event('SPELL_RANGE_CHECK_UPDATE',id,false,true); pending()
  assert(left.icon.gray==(blocked==left.icon.texture) and right.icon.gray==(blocked==right.icon.texture))
  assert(not left.pool.shown and not right.pool.shown)
  local usable=C_Spell.IsSpellUsable
  C_Spell.IsSpellUsable=function() return false,true end
  event('SPELL_UPDATE_USABLE'); pending()
  assert(left.icon.gray and right.icon.gray)
  assert(left.pool.shown==(blocked~=left.icon.texture) and right.pool.shown==(blocked~=right.icon.texture))
  C_Spell.IsSpellUsable=function() return false,false end
  event('SPELL_UPDATE_USABLE'); pending()
  assert(not left.pool.shown and not right.pool.shown)
  C_Spell.IsSpellUsable=usable
  for _,i in ipairs({3,5}) do
   assert(outlines[i].shown and outlines[i].red,'missing Mark glow on '..spec)
   assert(outlines[i+1].shown and outlines[i+1].green,'missing Sting glow on '..spec)
  end
  C_UnitAuras.GetAuraDataByIndex=function(_,index,filter)
   if index==1 and filter=='HARMFUL' then return {spellId=14325,expirationTime=t+120} end
  end
  event('UNIT_AURA','target',{isFullUpdate=true}); pending()
  for i=3,6,2 do
   assert(not outlines[i].shown and outlines[i+1].shown and outlines[i+1].green,'Sting-only glow on '..spec)
  end
  C_UnitAuras.GetAuraDataByIndex=empty
  event('UNIT_AURA','target',{isFullUpdate=true}); pending()
 end
end
-- The two colors share one footprint. Solo reminders use the full, softer glow.
do
 local profile=db.profiles.bm
 local oldSize,aimed,mark,sting=db.size,profile.aimed,profile.mark,profile.sting
 for _,size in ipairs({24,64,200}) do
  for _,dual in ipairs({true,false}) do
   db.size,profile.aimed=size,dual
   local diameter
   for state=3,0,-1 do
    profile.mark,profile.sting=state>=2,state%2==1
    event('SPELL_UPDATE_COOLDOWN'); pending()
    for j=1,2 do
     local red,green=outlines[2*j+1],outlines[2*j+2]
     local visible=dual or j==1
     local tile=j==1 and left or right
     assert(tile.ring.texture:match('/ShotRim$') and tile.ring.relative==tile)
     assert(tile.ring.width==size and tile.ring.x==0 and tile.ring.y==0,'offset gold rim')
     assert(red.texture:match('/GlowDisc$') and green.texture==red.texture)
     assert(red.shown==(visible and profile.mark) and green.shown==(visible and profile.sting))
     if visible and state>0 then
      local outer=green.shown and green or red
      assert(outer.x==(j==1 and size/2 or f.width-size/2) and outer.y==0,'off-center halo')
      diameter=diameter or outer.width
      assert(outer.height==diameter and outer.width==diameter,'glow footprint changed')
      assert(outer.u1==0 and outer.u2==.25,'incorrect round glow')
      if state==3 then
       assert(red.x==green.x and red.y==green.y and red.width==green.width and red.height==green.height)
       assert(red.top==.5 and red.bottom==1 and green.top==1 and green.bottom==.5)
       assert(red.intensity==1 and green.intensity==1)
      else
       assert(outer.top==0 and outer.bottom==.5 and outer.intensity<1,'solo halo clipped or too bright')
      end
     end
     for b=2*j-1,2*j do
      local bead=beads[b]
      assert(bead.shown==(green.shown and (size>=32 or b==1 or b==4)),'Sting drop leaked')
      if bead.shown then
       assert(bead.y<0 and (bead.x>green.x)==(b%2==0),'Sting drop outside lower arc')
       local r=math.sqrt((bead.x-green.x)^2+bead.y^2)
       assert(r>size/2 and r<green.width/2,'Sting drop outside glow')
       assert(-bead.y+bead.height/2<size/2+math.ceil(4+6*math.max(1,size/48)),'Sting drop reached timer')
      end
     end
    end
   end
  end
 end
 db.size,profile.aimed,profile.mark,profile.sting=oldSize,aimed,mark,sting
end
db.roundIcons=false
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(outlines[1].red and outlines[2].green and outlines[1].width==outlines[2].width,'square reminders lost color')
assert(outlines[1].u1==.5 and outlines[2].u2==1 and outlines[1].top==.5 and outlines[2].top==1)
for i=1,4 do assert(beads[i].shown and beads[i].y<0,'square mode lost bottom drop') end
-- Opening with Hawk restricts aura scans without changing the target.
do
 local lockdown,secrets,guid=InCombatLockdown,C_Secrets.ShouldAurasBeSecret,UnitGUID
 assert(outlines[1].shown and outlines[2].shown)
 InCombatLockdown=function() return true end
 C_Secrets.ShouldAurasBeSecret=function() return true end
 event('UNIT_SPELLCAST_SUCCEEDED','player','pullHawk',1293241)
 event('PLAYER_REGEN_DISABLED'); pending()
 assert(outlines[1].shown and outlines[1].red and outlines[2].shown and outlines[2].green,
  'Hawk pull erased known missing debuffs')
 t=t+2
 event('UNIT_AURA','target',{isFullUpdate=true}); pending()
 assert(outlines[1].shown and outlines[1].red and outlines[2].green,'restricted retry lost reminders')
 event('UNIT_AURA','target',{addedAuras={{spellId=14325,sourceUnit='party1',expirationTime=t+30}}}); pending()
 assert(not outlines[1].shown and outlines[2].shown and outlines[2].green,'teammate Mark should leave Sting reminder')
 event('UNIT_SPELLCAST_SUCCEEDED','player','pullSting',25295); pending()
 assert(not outlines[1].shown and not outlines[2].shown,'Sting did not clear last reminder')
 UnitGUID=function() return 'different-mob' end
 event('PLAYER_TARGET_CHANGED'); pending()
 assert(unknownTarget(),'new target missing reminders')
 InCombatLockdown,C_Secrets.ShouldAurasBeSecret,UnitGUID=lockdown,secrets,guid
 event('PLAYER_TARGET_CHANGED'); event('PLAYER_REGEN_ENABLED'); pending()
end
-- Trueshot must return after cancellation, including during restricted scans.
local buff
for _,frame in ipairs(frames) do
 if frame.anchor=='TOPLEFT' and frame.point=='TOPRIGHT' then buff=frame end
end
assert(buff,'missing buff badge')
local rank,active=1299348,true
C_SpellBook.IsSpellKnown=function(id) return id==rank or id==20904 end
C_UnitAuras.GetPlayerAuraBySpellID=function(id)
 if id==rank and active then return {spellId=rank,auraInstanceID=777} end
end
for _,id in ipairs({1299346,1299348,19506,20905,20906}) do
 rank=id
 event('SPELLS_CHANGED'); pending()
 assert(not buff.shown)
 active=false
 event('UNIT_AURA','player',{removedAuraInstanceIDs={777}}); pending()
 assert(buff.shown and buff.badgeTexture==rank,'missing Trueshot '..rank)
 active=true
 event('UNIT_AURA','player',{addedAuras={{spellId=rank,auraInstanceID=777}}}); pending()
 assert(not buff.shown)
end
C_Secrets.ShouldAurasBeSecret=function() return true end
-- Aura access may be restricted before lockdown begins.
do
 assert(not InCombatLockdown())
 local indexed,direct=C_UnitAuras.GetAuraDataByIndex,C_UnitAuras.GetPlayerAuraBySpellID
 local function restricted() error('secret aura query outside lockdown') end
 C_UnitAuras.GetAuraDataByIndex=restricted
 C_UnitAuras.GetPlayerAuraBySpellID=restricted
 event('UNIT_AURA','player',{isFullUpdate=true}); pending()
 assert(not buff.shown)
 C_UnitAuras.GetAuraDataByIndex=indexed
 C_UnitAuras.GetPlayerAuraBySpellID=direct
end
function InCombatLockdown() return true end
event('PLAYER_REGEN_DISABLED'); pending()
event('UNIT_AURA','player',{removedAuraInstanceIDs={778}}); pending()
assert(not buff.shown)
event('UNIT_AURA','player',{removedAuraInstanceIDs={777}}); pending()
assert(buff.shown and buff.badgeTexture==rank,'Trueshot removal in combat')
event('UNIT_AURA','player',{addedAuras={{spellId=rank,auraInstanceID=779}}}); pending()
assert(not buff.shown)
-- Combat ends before aura secrecy. No player event follows the restriction.
do
 active=false
 event('UNIT_AURA','player',{isFullUpdate=true}); pending()
 function InCombatLockdown() return false end
 event('PLAYER_REGEN_ENABLED'); pending()
 assert(not buff.shown,'restricted scan guessed Trueshot was missing')
 local retry=timers[#timers]
 assert(not retry.canceled and retry.delay<=.51,'missing post-combat buff retry')
 C_Secrets.ShouldAurasBeSecret=function() return false end
 t=t+retry.delay
 retry.fn(); pending()
 assert(buff.shown and buff.badgeTexture==rank,'Trueshot stayed hidden after secrecy lifted')
 active=true
end
-- Cheetah is deliberate. Only the missing Hawk prompt should go quiet.
do
 local lookup=C_UnitAuras.GetPlayerAuraBySpellID
 local profile=db.profiles[db.spec]
 function InCombatLockdown() return false end
 C_Secrets.ShouldAurasBeSecret=function() return false end
 C_SpellBook.IsSpellKnown=function(id) return id==rank or id==20904 or id==25296 end
 C_UnitAuras.GetPlayerAuraBySpellID=function(id)
  if id==5118 then return {spellId=id,auraInstanceID=780} end
  return lookup(id)
 end
 event('SPELLS_CHANGED'); pending()
 assert(not buff.shown,'Hawk nagged during Cheetah on initial scan')
 profile.quietCheetah=false
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(buff.shown and buff.badgeTexture==25296,'quiet mode toggle ignored')
 profile.quietCheetah=nil
 function InCombatLockdown() return true end
 C_Secrets.ShouldAurasBeSecret=function() return true end
 event('PLAYER_REGEN_DISABLED'); pending()
 assert(not buff.shown,'combat entry discarded Cheetah')
 event('UNIT_AURA','player',{removedAuraInstanceIDs={777}}); pending()
 assert(buff.shown and buff.badgeTexture==rank,'Cheetah hid missing Trueshot')
 event('UNIT_AURA','player',{addedAuras={{spellId=rank,auraInstanceID=781}}}); pending()
 assert(not buff.shown,'Hawk returned while Cheetah still active')
 event('UNIT_AURA','player',{removedAuraInstanceIDs={780}}); pending()
 assert(buff.shown and buff.badgeTexture==25296,'Hawk reminder missing after Cheetah ended')
 event('UNIT_SPELLCAST_SUCCEEDED','player','cheetah',5118); pending()
 assert(not buff.shown,'restricted Cheetah cast ignored')
 event('UNIT_SPELLCAST_SUCCEEDED','player','other',13163); pending()
 assert(buff.shown,'quiet mode suppressed unrelated aspect')
 C_UnitAuras.GetPlayerAuraBySpellID=lookup
end
-- Time and the GCD must not change ready badges.
local burst,trap
for _,frame in ipairs(frames) do
 if frame.anchor=='TOPRIGHT' and frame.point=='TOPLEFT' then
  assert(frame.relative==f and not burst,'extra cooldown badge')
  burst=frame
 end
 if frame.anchor=='BOTTOMRIGHT' and frame.point=='BOTTOMLEFT' then trap=frame end
end
local function splitShows(first,second)
 local a,b=burst.halves[1].art,burst.halves[2].art
 return burst.shown and burst.split and a.shown and b.shown and a.texture==first and b.texture==second
end
local gcd,real,used=0,false,false
C_SpellBook.IsSpellKnown=function(id) return id==19574 or id==3045 or id==13809 or id==1499 or id==20904 end
C_Spell.GetSpellCooldown=function(id)
 if id==61304 then return {startTime=t,duration=gcd} end
 if id==19574 or id==3045 or id==13809 or id==1499 then
  if real or (used and (id==19574 or id==1499)) then return {isActive=true,startTime=t,duration=30} end
  if id==19574 then return {isActive=gcd>0,isOnGCD=gcd>0,startTime='SECRET',duration='SECRET'} end
  return {isActive=gcd>0,startTime=t,duration=gcd}
 end
 return {isActive=false}
end
function GetInventoryItemID(_,slot) if slot==13 then return 123 end end
function GetItemSpell() return 'Use' end
function GetInventoryItemTexture() return 456 end
function GetInventoryItemCooldown() return t,real and 60 or gcd,1 end
function InCombatLockdown() return false end
event('SPELLS_CHANGED'); pending()
assert(splitShows(19574,3045) and trap.shown,'initial readiness')
assert(burst.splitRound==false,'square split mask missing')
assert(burst.halves[1].mask.texture:match('CooldownSplitSquare$') and burst.halves[2].mask.texture:match('CooldownSplitSquareLower$'))
db.roundIcons=true
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(burst.splitRound and splitShows(19574,3045),'round split mask missing')
assert(burst.halves[1].mask.texture:match('CooldownSplit$') and burst.halves[2].mask.texture:match('CooldownSplitLower$'))
db.roundIcons=false
function InCombatLockdown() return true end
gcd=1.5
for i=1,3 do
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(splitShows(19574,3045) and trap.shown and trap.badgeTexture==1499,'badge changed on tick '..i)
 t=t+2.1
end
used=true
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(splitShows(3045,456) and trap.badgeTexture==13809,'badges did not switch after use')
used=false
real=true
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(not burst.shown and not trap.shown,'real cooldown ignored during GCD')
function GetInventoryItemCooldown() return t-.25,gcd,1 end
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(not burst.shown,'unrelated short trinket cooldown treated as GCD')
real=false
gcd=0
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(burst.shown and trap.shown,'badges did not return after cooldown')
do
 local savedCD,lookup,itemCD= C_Spell.GetSpellCooldown,GetItemSpell,GetInventoryItemCooldown
 local inventory,texture=GetInventoryItemID,GetInventoryItemTexture
 local start=t
 function GetInventoryItemID(_,slot) return slot end
 local checkedItem
 C_Item={IsUsableItem=function(id) checkedItem=id; return id==13 or id==14 end}
 function GetInventoryItemTexture(_,slot) return 500+slot end
 function GetItemSpell(item) return 'Use',9000+item end
 function GetInventoryItemCooldown() return 0,0,1 end
 -- Same-frame macro. No personal cooldown data until after success.
 gcd=1.5
 event('UNIT_SPELLCAST_SENT','player','SECRET','use13',9013)
 assert(splitShows(19574,3045),'send alone changed badge')
 event('UNIT_SPELLCAST_SUCCEEDED','player','use13','SECRET')
 local retry=timers[#timers]
 event('UNIT_SPELLCAST_SUCCEEDED','player','bw',19574)
 assert(splitShows(3045,514),'Wrath or used trinket stayed lit')
 assert(checkedItem==14,'usability check needs the equipped item ID')
 C_Item=nil
 event('UNIT_SPELLCAST_SUCCEEDED','player','rf',3045)
 assert(burst.shown and not burst.split and burst.badgeTexture==514,'Rapid stayed lit before HUD refresh')
 pending()
 assert(burst.shown and not burst.split and burst.badgeTexture==514,'stale GCD restored used icons')
 -- A shared lockout becomes readable without a second bag event.
 function GetInventoryItemCooldown() return start,20,1 end
 t=t+retry.delay
 retry.fn()
 local nextRetry=timers[#timers]
 pending()
 assert(not burst.shown,'shared lockout missed by burst retry')
 C_Spell.GetSpellCooldown=function(id)
  if id==19574 or id==3045 then return {isActive=true,isOnGCD=true,startTime=start,duration=60} end
  return savedCD(id)
 end
 t=start+2
 nextRetry.fn(); pending()
 assert(not burst.shown,'GCD overrode a readable personal cooldown')
 -- When the item cast is hidden, the bag event can precede cooldown data.
 function GetItemSpell() return 'Use','SECRET' end
 function GetInventoryItemCooldown() return 0,0,1 end
 event('BAG_UPDATE_COOLDOWN')
 local bagRetry=timers[#timers]
 pending()
 assert(splitShows(513,514),'invisible item spell ID hid ready trinkets')
 function GetInventoryItemCooldown() return start,20,1 end
 t=t+bagRetry.delay
 bagRetry.fn(); pending()
 assert(not burst.shown,'stale bag snapshot left trinkets on screen')
 C_Spell.GetSpellCooldown,GetItemSpell,GetInventoryItemCooldown=savedCD,lookup,itemCD
 GetInventoryItemID,GetInventoryItemTexture=inventory,texture
 gcd=0
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(splitShows(19574,3045),'ready icons did not recover')
end
do
 function InCombatLockdown() return false end
 local start=t
 C_Spell.GetSpellCooldown=function(id)
  if id==3045 then return {isActive=t<start+8,startTime=start,duration=8} end
  return {isActive=false}
 end
 function GetInventoryItemID(_,index) return index end
 function GetInventoryItemTexture(_,index) return 500+index end
 function GetInventoryItemCooldown() return start,10,1 end
 for _,spec in ipairs({'mm','bm'}) do
  start=t
  SlashCmdList.FOREVERNEXTSHOT(spec)
  local profile=db.profiles[spec]
  for _,key in ipairs({'arcane','aimed','hawk','sniper','mark','sting','traps','wrath'}) do profile[key]=false end
  profile.rapid,profile.trinkets=true,true
  event('SPELLS_CHANGED'); pending()
  assert(not f.shown and not burst.shown,'early warning outside 3s window')
  local wake=timers[#timers]
  assert(not wake.canceled and math.abs(wake.delay-5)<.01,'missing advance warning wake')
  t=t+wake.delay; wake.fn(); pending()
  assert(f.shown and burst.shown and burst.badgeTexture==3045 and burst.lastText=='3' and burst.brightness<1,'no upcoming Rapid Fire')
  local shared=GetInventoryItemCooldown
  GetInventoryItemCooldown=function(_,index)
   if index==13 then return 0,0,1 end
   return shared()
  end
  event('BAG_UPDATE_COOLDOWN'); pending()
  assert(splitShows(3045,513) and burst.halves[1].brightness<1 and burst.halves[2].brightness==1,
   'held trinket suppressed Rapid warning')
  GetInventoryItemCooldown=shared
  profile.burstWarning=false
  event('SPELL_UPDATE_COOLDOWN'); pending()
  assert(not f.shown,'disabled warning still visible')
  wake=timers[#timers]
  assert(math.abs(wake.delay-3)<.01,'missing cooldown-only expiry wake')
  t=t+wake.delay; wake.fn(); pending()
  assert(f.shown and burst.shown and burst.brightness==1 and not burst.split and not burst.halves[1].art.shown and not burst.halves[2].art.shown,'cooldown-only HUD or shared lockout')
  profile.burstWarning=true
  event('BAG_UPDATE_COOLDOWN'); pending()
  assert(splitShows(3045,513) and burst.halves[1].brightness==1 and burst.halves[2].brightness<1,
   'held Rapid suppressed trinket countdown')
  t=start+10.1
  event('BAG_UPDATE_COOLDOWN'); pending()
  assert(splitShows(3045,513) and burst.halves[2].brightness==1,'trinket did not light up beside Rapid')
  profile.rapid=false
  event('SPELL_UPDATE_COOLDOWN'); pending()
  assert(splitShows(513,514),'dual trinket order')
  profile.doubleBurst=false
  event('SPELL_UPDATE_COOLDOWN'); pending()
  assert(burst.shown and burst.badgeTexture==513 and not burst.split and not burst.halves[1].art.shown and not burst.halves[2].art.shown,'single badge setting')
  profile.trinkets,profile.rapid,profile.burstWarning=false,true,true
  local saved=C_Spell.GetSpellCooldown
  C_Spell.GetSpellCooldown=function() return {isActive=true,startTime='SECRET',duration='SECRET'} end
  event('SPELL_UPDATE_COOLDOWN'); pending()
  assert(not burst.shown,'restricted cooldown generated a warning')
  C_Spell.GetSpellCooldown=saved
 end
end
-- Start with fresh addon locals, as on /reload. No second target or spell
-- change event should be needed to start the first Sting countdown.
do
 local combat,ready
 function InCombatLockdown() return combat end
 function UnitGUID() return 'first-mob' end
 C_Secrets.ShouldAurasBeSecret=function() return combat end
 C_UnitAuras.GetAuraDataByIndex=noop
 C_SpellBook={IsSpellKnown=function(id) return ready and (id==14287 or id==1978) end}
 for _,mode in ipairs({'combat','world','cast','opener'}) do
  local locked=mode=='combat'
  combat,ready=locked,false
  target=true
  ForeverNextShotDB={}
  ForeverNextShotRanks=nil
  local first=#frames+1
  LibStub=nil
  loadAddon()
  f=ForeverNextShotFrame
  event('PLAYER_LOGIN'); pending()
  ready=mode=='world'
  event('PLAYER_ENTERING_WORLD',false,true); pending()
  event('PLAYER_TARGET_CHANGED'); pending()
  if ready then assert(diagnostic(3)[3]=='learned','late spellbook missed first target') end
  combat=mode~='opener'
  event('UNIT_SPELLCAST_SENT','player','SECRET','first',1978)
  if mode=='opener' then event('SPELLS_CHANGED') end
  event('UNIT_SPELLCAST_SUCCEEDED','player','first','SECRET'); pending()
  assert(diagnostic(3)[5]=='15.0s','first Sting lost on reload')
  local timer
  for i=first,#frames do
   local row=frames[i]
   if row.shown and row.slots and row.slots[2] and row.slots[2].text.textValue=='15 s' then
    timer=row.slots[2]
   end
  end
  assert(f.shown and timer and timer.shown,'first Sting not visible after reload')
  if mode=='opener' then
   combat=true
   event('PLAYER_REGEN_DISABLED'); pending()
   assert(f.shown and timer.shown and diagnostic(3)[3]=='learned','lost Sting on combat entry')
  end
  t=t+1
  combat,ready=false,true
  event('PLAYER_REGEN_ENABLED'); pending()
  assert(diagnostic(3)[5]=='14.0s','deferred spellbook scan lost pending Sting')
  if mode=='world' then
   -- Begin with a green reminder and hold the queued HUD update after
   -- success. The current target's timer and glow must still agree.
   t=t+16
   event('UNIT_AURA','target',{isFullUpdate=true}); pending()
   combat=true
   event('PLAYER_REGEN_DISABLED')
   event('UNIT_SPELLCAST_SUCCEEDED','player','mark',14325)
   t=t+2.6
   event('UNIT_SPELLCAST_SUCCEEDED','player','sting',1978)
   local castHUD=diagnostic(1)
   assert(timer.shown and timer.text.textValue=='15 s' and castHUD[#castHUD]=='off',
    'cast recorded while timer hidden and green glow still on')
   t=t+4
   f.scripts.OnUpdate(f,4)
   local hud=diagnostic(1)
   assert(diagnostic(2)[5]=='113.4s' and diagnostic(3)[5]=='11.0s','restricted target estimates')
   assert(hud[#hud-2]=='11 s' and hud[#hud]=='off','Sting HUD disagrees with estimate')
   pending()
   assert(timer.shown and timer.text.textValue=='11 s','late HUD update erased Sting')
   t=t+11.1
   f.scripts.OnUpdate(f,11.1)
   local expired=diagnostic(1)
   assert(not timer.shown and expired[#expired]=='on','fallback did not restore the expired Sting reminder')
   event('PLAYER_TARGET_CHANGED')
   f.scripts.OnUpdate(f,.01)
   assert(not f.scripts.OnUpdate,'old target reminder callback survived target switch')
   pending()
  end
 end
end
-- Combat reloads use only this character's saved ranks until a safe scan.
do
 local locked=false
 function InCombatLockdown() return locked end
 C_Secrets.ShouldAurasBeSecret=InCombatLockdown
 C_SpellBook={IsSpellKnown=function(id)
  assert(not locked,'spellbook queried in lockdown')
  return id==20904 or id==14287 or id==1310786
 end}
 C_Spell.GetSpellCooldown=function() return {isActive=false} end
 C_Spell.GetSpellTexture=function(id) return id end
 local function login()
  local first=#frames+1
  LibStub=nil
  loadAddon()
  f=ForeverNextShotFrame
  event('PLAYER_LOGIN'); pending()
  event('PLAYER_ENTERING_WORLD'); pending()
  local l,r
  for i=first,#frames do
   local frame=frames[i]
   if frame.timer and frame.point=='LEFT' then l=frame end
   if frame.timer and frame.point=='RIGHT' then r=frame end
  end
  return l,r
 end
 ForeverNextShotDB,ForeverNextShotRanks={},nil
 target=true
 login()
 locked=true
 local l,r=login()
 assert(f.shown and l.shown and l.icon.texture==20904 and r.shown and r.icon.texture==14287)
 ForeverNextShotRanks=nil
 l,r=login()
 event('UNIT_SPELLCAST_SUCCEEDED','player','multi',25294); pending()
 assert(not l.shown,'Multi-Shot incorrectly granted Aimed')
 event('UNIT_SPELLCAST_SUCCEEDED','player','aimed',20904); pending()
 assert(f.shown and l.shown and l.icon.texture==20904,'uncached Aimed cast lost in combat')
 event('UNIT_SPELLCAST_SUCCEEDED','player','hawk',1293241); pending()
 assert(l.icon.texture==1293241 and ForeverNextShotDB.spec=='bm','Hawk cast did not recover BM')
 locked=false
 event('PLAYER_REGEN_ENABLED'); pending()
 assert(ForeverNextShotDB.spec=='mm' and r.icon.texture==14287,'safe scan did not replace combat fallback')
end
print('Forever Next Shot smoke tests passed')
