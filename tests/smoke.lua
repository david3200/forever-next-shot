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
local frames,buttons,autoSpec={},{}
local options={}
function CreateFrame(kind,name,layer,template,level)
 local obj={GetParent=function() return kind end,shown=true,scripts={},SetScript=function(self,key,fn) self.scripts[key]=fn end,
 Show=function(self) self.shown=true end,Hide=function(self) self.shown=false end,
 IsShown=function(self) return self.shown end,IsVisible=function(self) return self.shown end,
 GetVertexColor=function() return 1,1,1 end,GetCenter=function() return 0,0 end,
 CreateTexture=CreateFrame,CreateFrame=CreateFrame,CreateMaskTexture=CreateFrame,CreateFontString=CreateFrame,CreateAnimationGroup=CreateFrame,CreateAnimation=CreateFrame,
 SetCooldownFromDurationObject=function(self,d) native=d end}
 obj.template,obj.parent=template,layer
 obj.SetTexture=function(self,value)
  self.texture=value
  if type(kind)=='table' and kind.anchor then kind.badgeTexture=value end
 end
 obj.SetDesaturation=function(self,value) self.saturationLoss=value; self.gray=value==1 end
 obj.SetDesaturated=function(self,value) self.gray=value end
 obj.SetText=function(self,value)
  self.textValue=value
  if type(kind)=='table' and kind.parent and type(kind.parent)=='table' and kind.parent.template=='InsetFrameTemplate' then
   kind.caption=value
  end
  if type(kind)=='table' and kind.isOption then options[value]=kind end
  if value=='Auto-detect specialization' then autoSpec=kind end
 end
 obj.SetChecked=function(self,value) self.checked=value end
 obj.isOption=kind=='CheckButton'
 obj.SetShown=function(self,value) self.shown=value end
 obj.GetChecked=function(self) return self.checked end
 obj.SetPoint=function(self,point,relative,anchor) self.point,self.anchor,self.relative=point,anchor,relative end
 obj.SetSize=function(self,w,h) self.width,self.height=w,h end
 obj.GetWidth=function(self) return self.width or 64 end
 obj.GetHeight=function(self) return self.height or 64 end
 if kind=='Frame' then table.insert(frames,obj) end
 if kind=='Button' then table.insert(buttons,obj) end
 if kind==ForeverNextShotFrame and layer=='BACKGROUND' and level==-1 then
  table.insert(outlines,obj)
  obj.SetColorTexture=function(self,r,g) self.red=r>g; self.green=g>r end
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

-- Combat may hide auras while still exposing a stable target GUID.
local combatGUID
function UnitGUID() return combatGUID end
local function switchTarget(guid)
 combatGUID=guid
 event('PLAYER_TARGET_CHANGED'); pending()
end
switchTarget('combat-A')
event('UNIT_SPELLCAST_SENT','player','SECRET','markA',14325)
event('UNIT_SPELLCAST_SUCCEEDED','player','markA','SECRET'); pending()
event('UNIT_SPELLCAST_SENT','player','SECRET','stingA',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','stingA','SECRET'); pending()
assert(not outlines[1].shown and not outlines[2].shown,'initial combat timers')
switchTarget('combat-B')
assert(outlines[1].shown and outlines[1].red,'A timers leaked to B')
switchTarget('combat-A')
assert(not outlines[1].shown and not outlines[2].shown,'lost timers on return to A')
switchTarget('SECRET')
assert(outlines[1].shown and outlines[1].red,'A timers leaked to unknown target')
event('UNIT_AURA','target',{addedAuras={{spellId=14325,auraInstanceID=90}}}); pending()
assert(not outlines[1].red,'anonymous Mark missing')
switchTarget('SECRET')
assert(outlines[1].red,'secret GUID reused across targets')
t=t+16
switchTarget('combat-A')
assert(outlines[1].shown and not outlines[1].red,'Sting expired while away from A')
event('UNIT_SPELLCAST_SENT','player','SECRET','lateA',25295)
switchTarget('combat-B')
event('UNIT_SPELLCAST_SUCCEEDED','player','lateA','SECRET')
switchTarget('combat-A')
assert(not outlines[1].shown,'lost Sting confirmed after switching away')
switchTarget('combat-B')
event('UNIT_SPELLCAST_SUCCEEDED','player','markB',14325); pending()
assert(outlines[1].shown and not outlines[1].red,'late Sting leaked to B')
t=t+16
switchTarget('combat-A')
assert(outlines[1].shown and not outlines[1].red,'late Sting failed to expire')
switchTarget('combat-C')
event('UNIT_SPELLCAST_SENT','player','SECRET','lateMark',14325)
switchTarget('combat-D')
event('UNIT_SPELLCAST_SENT','player','SECRET','nextSting',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','lateMark','SECRET'); pending()
assert(outlines[1].red,'late Mark leaked to D')
event('UNIT_SPELLCAST_SUCCEEDED','player','nextSting','SECRET'); pending()
assert(outlines[2].red,'lost D Sting after late Mark')
t=t+7
switchTarget('combat-C')
assert(outlines[1].shown and not outlines[1].red,'lost Mark after overlapping casts')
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
assert(outlines[1].shown and not outlines[1].red,'delta Mark or foreign Sting')
event('UNIT_AURA','target',{addedAuras={
 {spellId=25295,auraInstanceID=93,sourceUnit='player'},
}}); pending()
assert(not outlines[1].shown,'delta-only player Sting')
event('UNIT_AURA','target',{removedAuraInstanceIDs={91,93}}); pending()
assert(outlines[1].red and not outlines[2].red,'delta-only removal')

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
assert(outlines[1].shown and outlines[1].red and not outlines[2].red,'success lost removal IDs')

event('UNIT_AURA','target',{addedAuras={
 {spellId=25295,auraInstanceID=97,sourceUnit='player',expirationTime=t+3},
}})
t=t+2
event('UNIT_SPELLCAST_SENT','player','SECRET','refresh',25295)
event('UNIT_SPELLCAST_SUCCEEDED','player','refresh',25295)
t=t+2
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(outlines[2].red,'old aura prevented a fresh Sting estimate')
switchTarget('SECRET')

C_Secrets.ShouldAurasBeSecret=function() return false end
C_UnitAuras.GetAuraDataByIndex=function(_,index,filter)
 if filter=='HARMFUL' and index==1 then
  return {spellId=25295,sourceUnit='player',auraInstanceID=94,expirationTime=t+15}
 end
end
event('UNIT_AURA','target',{isFullUpdate=true}); pending()
assert(outlines[1].red and outlines[2].red,'unfiltered player Sting')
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
 assert(outlines[1].red and not outlines[2].red,'retry missed confirmed Mark ID')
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
assert(slot.icon.saturationLoss==.5 and not slot.pool.shown)
assert(slot.icon.texture==1310786 and slot.text.textValue=='15')
t=t+1.1; timers[#timers].fn()
assert(slot.text.textValue=='14')
t=finish; event('SPELL_UPDATE_COOLDOWN'); pending()
assert(slot.icon.saturationLoss==0)
assert(slot.text.textValue=='Ready')
assert(not ForeverNextShotDB.profiles.mm.order and not ForeverNextShotDB.profiles.mm.auto)
SlashCmdList.FOREVERNEXTSHOT('toggle arcane')
assert(not left.shown and right.shown and f.width==64 and sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(not sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
SlashCmdList.FOREVERNEXTSHOT('bm')
assert(not sniper.shown and left.icon.texture==1293526 and right.icon.texture==20904)
-- Preview the MM profile on a hunter who has not learned Sniper or Aimed.
C_SpellBook.IsSpellKnown=function(id) return id==14287 or id==1293526 end
event('SPELLS_CHANGED'); pending()
SlashCmdList.FOREVERNEXTSHOT('mm')
SlashCmdList.FOREVERNEXTSHOT('toggle arcane')
assert(not sniper.shown and left.shown and not right.shown)
local panel=ForeverNextShotSettings
panel.scripts.OnShow(panel)
assert(left.shown and right.shown and sniper.shown)
assert(slot.icon.saturationLoss==0 and not slot.pool.shown)
assert(slot.icon.texture==1310786 and slot.text.textValue=='8')
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(not sniper.shown)
SlashCmdList.FOREVERNEXTSHOT('toggle sniper')
assert(sniper.shown)
panel.scripts.OnHide(panel)
assert(not sniper.shown and left.shown and not right.shown)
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
assert(db.spec=='mm' and sniper.shown)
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
assert(options['Aimed Shot'].shown and options['Show Mark and Sting timers'].shown)
for _,b in ipairs(buttons) do
 assert(b.textValue~='Up' and b.textValue~='Down' and b.textValue~='Reset order')
end
click('Beast Mastery')
assert(db.specMode=='mm' and db.spec=='mm','editing changed the manual HUD')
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
C_Texture={GetAtlasInfo=noop}
C_SpellBook.IsSpellKnown=function(id)
 return id==14287 or id==20904 or id==1293241 or id==14325 or id==25295
end
local blocked=20904
C_Spell.IsSpellInRange=function(id) return id~=blocked end
C_UnitAuras.GetAuraDataByIndex=empty
db.roundIcons=true
event('SPELLS_CHANGED'); pending()
for _,spec in ipairs({'mm','bm'}) do
 SlashCmdList.FOREVERNEXTSHOT(spec)
 for _,id in ipairs({20904,left.icon.texture}) do
  blocked=id
  event('SPELL_RANGE_CHECK_UPDATE'); pending()
  assert(left.icon.gray==(blocked~=20904) and right.icon.gray==(blocked==20904))
  assert(not left.pool.shown and not right.pool.shown)
  local usable=C_Spell.IsSpellUsable
  C_Spell.IsSpellUsable=function() return false,true end
  event('SPELL_UPDATE_USABLE'); pending()
  assert(left.icon.gray and right.icon.gray)
  assert(left.pool.shown==(blocked==20904) and right.pool.shown==(blocked~=20904))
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
  for i=3,6 do assert(outlines[i].shown and outlines[i].green,'Sting-only glow on '..spec) end
  C_UnitAuras.GetAuraDataByIndex=empty
  event('UNIT_AURA','target',{isFullUpdate=true}); pending()
 end
end
db.roundIcons=false
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(outlines[1].red and outlines[2].green,'square reminders lost color')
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
-- Time and the GCD must not change ready badges.
local burst,trap
for _,frame in ipairs(frames) do
 if frame.anchor=='TOPRIGHT' and frame.point=='TOPLEFT' then burst=frame end
 if frame.anchor=='BOTTOMRIGHT' and frame.point=='BOTTOMLEFT' then trap=frame end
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
assert(burst.shown and burst.badgeTexture==19574 and trap.shown,'initial readiness')
function InCombatLockdown() return true end
gcd=1.5
for i=1,3 do
 event('SPELL_UPDATE_COOLDOWN'); pending()
 assert(burst.shown and burst.badgeTexture==19574 and trap.shown and trap.badgeTexture==1499,'badge changed on tick '..i)
 t=t+2.1
end
used=true
event('SPELL_UPDATE_COOLDOWN'); pending()
assert(burst.badgeTexture==3045 and trap.badgeTexture==13809,'badges did not switch after use')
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
print('Forever Next Shot smoke tests passed')
