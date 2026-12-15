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
local outlines={}
local frames={}
function CreateFrame(kind,name,layer,_,level)
 local obj={GetParent=function() return kind end,shown=true,scripts={},SetScript=function(self,key,fn) self.scripts[key]=fn end,
 Show=function(self) self.shown=true end,Hide=function(self) self.shown=false end,
 IsShown=function(self) return self.shown end,IsVisible=function(self) return self.shown end,
 GetVertexColor=function() return 1,1,1 end,GetCenter=function() return 0,0 end,
 CreateTexture=CreateFrame,CreateFrame=CreateFrame,CreateMaskTexture=CreateFrame,CreateFontString=CreateFrame,CreateAnimationGroup=CreateFrame,CreateAnimation=CreateFrame,
 SetCooldownFromDurationObject=function(self,d) native=d end}
 obj.SetTexture=function(self,value) self.texture=value end
 obj.SetText=function(self,value) self.textValue=value end
 obj.SetPoint=function(self,point,relative,anchor) self.point,self.anchor=point,anchor end
 obj.SetSize=function(self,w,h) self.width,self.height=w,h end
 obj.GetWidth=function(self) return self.width or 64 end
 obj.GetHeight=function(self) return self.height or 64 end
 if kind=='Frame' then table.insert(frames,obj) end
 if kind==ForeverNextShotFrame and layer=='BACKGROUND' and level==-1 then
  table.insert(outlines,obj)
  obj.SetColorTexture=function(self,r,g) self.red=r>g end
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
ForeverNextShotDB={minimapAngle=math.pi/2,minimap=false}

loadAddon()

local f=ForeverNextShotFrame
local function event(...) f.scripts.OnEvent(f,...) end
event('PLAYER_LOGIN')
event('SPELL_UPDATE_COOLDOWN')
assert(queued==1)
pending()
assert(#timers==0 and reads==0 and not f.shown)
local button=LibStub('LibDBIcon-1.0'):GetMinimapButton('ForeverNextShot')
assert(button and not button.shown and ForeverNextShotDB.icon.minimapPos==90)
SlashCmdList.FOREVERNEXTSHOT('minimap')
assert(button.shown)
target=true
event('PLAYER_TARGET_CHANGED'); pending()
assert(f.shown and reads==3)
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(reads==3)
local q=queued
event('UNIT_AURA','target',{addedAuras={{spellId=42}}})
assert(queued==q)
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(reads==6)
-- Target auras can become readable through updated IDs alone, without addedAuras.
local empty=C_UnitAuras.GetAuraDataByIndex
assert(outlines[1].shown and outlines[1].red and not outlines[2].red)
local effects={{spellId=14325,auraInstanceID=71,expirationTime=t+120}}
C_UnitAuras.GetAuraDataByIndex=function(_,i,filter)
 if filter=='HARMFUL|PLAYER' then return effects[i+1] end
 return effects[i]
end
event('UNIT_AURA','target',{updatedAuraInstanceIDs={71}}); pending()
assert(outlines[1].shown and not outlines[1].red,'Mark glow stuck')
effects[2]={spellId=25295,auraInstanceID=72,expirationTime=t+15}
event('UNIT_AURA','target',{updatedAuraInstanceIDs={72}}); pending()
assert(not outlines[1].shown and not outlines[2].shown,'Sting glow stuck')
effects={}
event('UNIT_AURA','target',{removedAuraInstanceIDs={71,72}}); pending()
assert(outlines[1].shown and outlines[1].red and not outlines[2].red)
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

-- In BM, restricted aura times go directly into native duration widgets.
target=true
cd={isActive=false}
C_SpellBook.IsSpellKnown=function(id) return id==20904 or id==14325 or id==25295 end
C_UnitAuras.GetAuraDataByIndex=function(unit,index)
 if unit=='target' and index==1 then
  return {spellId=14325,auraInstanceID=19,expirationTime='SECRET'}
 end
end
C_UnitAuras.GetAuraDuration=function(unit,id)
 assert(unit=='target' and id==19)
 return 'mark duration'
end
event('SPELLS_CHANGED')
event('PLAYER_TARGET_CHANGED')
pending()
SlashCmdList.FOREVERNEXTSHOT('bm')
assert(native=='mark duration')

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
assert(outlines[1].shown and outlines[1].red and not outlines[2].red)
event('UNIT_SPELLCAST_SENT','player','SECRET','mark1',14325)
event('UNIT_SPELLCAST_SUCCEEDED','player','mark1','SECRET')
pending()
assert(outlines[1].shown and not outlines[1].red,'combat Mark')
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
assert(outlines[1].shown and not outlines[1].red,'Sting expiry')
event('UNIT_SPELLCAST_SENT','player','SECRET','sting2',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','other','SECRET'); pending()
assert(outlines[1].shown,'unmatched cast counted')
event('PLAYER_TARGET_CHANGED'); pending()
assert(outlines[1].red and not outlines[2].red,'old target estimates carried over')

-- A combat delta may be the only readable evidence of an application.
event('UNIT_AURA','target',{addedAuras={
 {spellId=14325,auraInstanceID=91},
 {spellId=25295,auraInstanceID=92,sourceUnit='party1'},
}}); pending()
assert(outlines[1].shown and not outlines[1].red,'delta Mark or foreign Sting')
event('UNIT_AURA','target',{addedAuras={
 {spellId=25295,auraInstanceID=93,sourceUnit='player'},
}}); pending()
assert(not outlines[1].shown,'delta-only player Sting')
event('UNIT_AURA','target',{removedAuraInstanceIDs={91,93}}); pending()
assert(outlines[1].red and not outlines[2].red,'delta-only removal')

C_Secrets.ShouldAurasBeSecret=function() return false end
C_UnitAuras.GetAuraDataByIndex=function(_,index,filter)
 if filter=='HARMFUL' and index==1 then
  return {spellId=25295,sourceUnit='player',auraInstanceID=94,expirationTime=t+15}
 end
end
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(outlines[1].red and outlines[2].red,'unfiltered player Sting')
-- Check the actual tile textures, order and lower portrait across profiles.
function InCombatLockdown() return false end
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
assert(left.icon.texture==14287 and right.icon.texture==20904 and f.width==132)
assert(sniper.shown and sniper.anchor=='BOTTOMLEFT')
local slot=sniper.slots[1]
assert(slot.icon.texture==1310786 and slot.text.textValue=='15')
t=t+1.1; timers[#timers].fn()
assert(slot.text.textValue=='14')
t=finish; event('SPELL_UPDATE_COOLDOWN'); pending()
assert(slot.text.textValue=='Ready')
SlashCmdList.FOREVERNEXTSHOT('priority aimed')
assert(left.icon.texture==20904 and right.icon.texture==14287)
SlashCmdList.FOREVERNEXTSHOT('toggle arcane')
assert(left.shown and not right.shown and f.width==64 and sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(not sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
SlashCmdList.FOREVERNEXTSHOT('bm')
assert(not sniper.shown and left.icon.texture==1293526 and right.icon.texture==20904)
print('Forever Next Shot smoke tests passed')
