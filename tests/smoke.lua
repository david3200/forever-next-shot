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
function CreateFrame(kind,name)
 local obj={GetParent=function() return kind end,shown=true,scripts={},SetScript=function(self,key,fn) self.scripts[key]=fn end,
 Show=function(self) self.shown=true end,Hide=function(self) self.shown=false end,
 IsShown=function(self) return self.shown end,IsVisible=function(self) return self.shown end,
 GetVertexColor=function() return 1,1,1 end,GetCenter=function() return 0,0 end,
 CreateTexture=CreateFrame,CreateFrame=CreateFrame,CreateMaskTexture=CreateFrame,CreateFontString=CreateFrame,CreateAnimationGroup=CreateFrame,CreateAnimation=CreateFrame,
 SetCooldownFromDurationObject=function(self,d) native=d end}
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
assert(f.shown and reads==2)
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(reads==2)
local q=queued
event('UNIT_AURA','target',{addedAuras={{spellId=42}}})
assert(queued==q)
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(reads==4)
cd={isEnabled=true,isActive=true,startTime='SECRET',duration='SECRET'}
event('SPELL_UPDATE_COOLDOWN');pending()
assert(native=='native')
cd={isEnabled=true,isActive=true,startTime=100,duration=3}
event('SPELL_UPDATE_COOLDOWN');pending()
assert(#timers>=2)
local tick=timers[#timers]
t=100.11;tick.fn();assert(reads==4)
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

print('Forever Next Shot smoke tests passed')
