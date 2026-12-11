local root=arg[1] or '.'
local checks=0
local function check(ok,message) checks=checks+1;assert(ok,message) end
local cells,players,messages,writes={},{},{},0
local sent,travels={},{}
local connected={}
local function copy(t) local r={} for k,v in pairs(t or {}) do r[k]=v end return r end
local mp={}
function mp.setGlobalPhysics(v) mp.defaults=copy(v) end
function mp.setCellPhysics(id,v) cells[id]=copy(v);writes=writes+1 end
function mp.getCellPhysics(id) return cells[id] or mp.defaults end
function mp.getPlayerPhysics(id) return players[id] or mp.defaults end
function mp.setPlayerPhysics(id,v) players[id]=copy(v);writes=writes+1 end
function mp.clearPlayerPhysics(id) players[id]=nil;writes=writes+1 end
function mp.clearCellPhysics(id) cells[id]=nil;writes=writes+1 end
function mp.send(guid,event,data) sent[#sent+1]={guid=guid,event=event,data=data} end
function mp.getPlayer(id) return connected[id] end
function mp.teleportPlayer(guid,cell,position)
 travels[#travels+1]={guid=guid,cell=cell,position=position}
 return true
end
package.preload.mp=function() return mp end
package.preload.config=function()
 return {DEFAULT_PLAYER_MARKS={
  {cell='surf_utopia_mw',position={x=40}},
  {cell='surf_mesa_mw',position={x=30}},
  {cell='surf_kitsune_mw',position={x=20}},
  {cell='surf_giza',position={x=10}},
 }}
end
local commands=assert(loadfile(root..'/apps/openmw-server/scripts/surf_commands.lua'))()
commands.onServerInit()
for _,id in ipairs{'surf_giza','surf_mesa_mw','surf_utopia_mw','surf_kitsune_mw'} do
 check(cells[id].enabled and cells[id].normalizeMovement,id..' must opt in')
 check(cells[id].referenceSpeed==100 and cells[id].referenceAthletics==100 and cells[id].referenceAcrobatics==50,id..' reference baseline')
 check(cells[id].maxAirSpeed==30,id..' uses the Giza air-speed limit')
 for key,value in pairs(cells.surf_giza) do
  check(cells[id][key]==value,id..' uses the Giza value for '..key)
 end
end
check(cells.surf_giza.gravity==1.3 and cells.surf_giza.airAccel==300 and cells.surf_giza.overbounce==3.5,'Giza tuning retained')
check(not cells.Balmora and not mp.defaults.enabled,'Ordinary cells remain unchanged')
local player={guid=1,name='Tester',cell='surf_mesa_mw',charGenComplete=true,characterId=42,health=100}
connected[1]=player
connected[2]={guid=2,characterId=99,charGenComplete=true,health=100}
function player:sendMessage(v) messages[#messages+1]=v end
local admin = false
local env={normalizeCellId=function(s) return s end,requireAdmin=function(p)
 if not admin then p:sendMessage('Permission denied.') end
 return admin
end,findPlayerByName=function() return player end}
local function chat(text) return commands.handleChat(player,{message=text},env) end
for _,command in ipairs{'/surfsettings','/surfsettings help','/surfsettings cell','/surfsettings gravity 0.1'} do
 local before=writes
 check(chat(command)==false and messages[#messages]=='Permission denied.','Admin permission required for '..command)
 check(writes==before,'Non-admin settings commands cannot write')
end
check(chat('/surf')==false and sent[1].event=='SurfMenu_Message','Public /surf opens the map picker')
for i,id in ipairs{'giza','kitsune','mesa','utopia'} do
 check(sent[1].data.maps[i].id==id,'Map cards follow showcase order')
end
commands.handleTravel{pid=2,map='giza'}
commands.handleTravel{pid=1,map='balmora'}
check(#travels==0,'Ignore requests outside a player menu or outside the course list')
commands.handleTravel{pid=1,map='utopia',guid=2,cell='Balmora',position={x=0}}
check(#travels==1 and travels[1].guid==1 and travels[1].cell=='surf_utopia_mw' and travels[1].position.x==40,
 'Travel takes its player and destination from the server')
commands.handleTravel{pid=1,map='giza'}
check(#travels==1,'A selection consumes the open menu')
admin=true
for _,text in ipairs{'/surfsettings off','/surfsettings gravity 0.1','/surfsettings clear',
    '/surfsettings player Tester on','/surfsettings self referenceSpeed 1'} do
 local before=writes;check(chat(text)==false,'Recognized command '..text)
 check(writes==before,'Map profile must reject personal mutation '..text)
 check(messages[#messages]:find('shared movement settings',1,true),'Explain shared map policy')
end
local before=writes;chat('/surfsettings');check(writes==before,'Reading physics must not mutate')
player.cell='Balmora';chat('/surfsettings gravity 1.1');check(players[1].gravity==1.1,'Personal settings work outside normalized maps')
chat('/surfsettings cell surf_mesa_mw referenceAcrobatics 75');check(cells.surf_mesa_mw.referenceAcrobatics==75,'Admin can tune reference acrobatics')
before=writes
for _,value in ipairs{'-1','101','1e999','nope'} do
 chat('/surfsettings cell surf_mesa_mw referenceSpeed '..value)
 check(writes==before,'Reject invalid reference '..value)
end
chat('/surfsettings cell surf_mesa_mw normalize off');check(cells.surf_mesa_mw.normalizeMovement==false,'Explicit administrative opt out')
commands.onPlayerDisconnect{guid=1};check(players[1]==nil,'Personal state cleared on disconnect')
print('Surf movement: '..checks..' checks passed')
