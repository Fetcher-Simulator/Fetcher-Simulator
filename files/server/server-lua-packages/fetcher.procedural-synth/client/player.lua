local mp = require('openmw.mp')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local ui = require('openmw.ui')
local input = require('openmw.input')
local util=require('openmw.util')
local stageLayout=require('scripts.multiplayer.fetcher.procedural-synth.shared.band-layout')
local StagePreflight=require('scripts.multiplayer.fetcher.procedural-synth.client.stage-preflight')(nearby,util,stageLayout)
local supported, synth = pcall(require,'openmw.synth')
if not supported or (synth.version and synth.version<36) then
    return {eventHandlers={Synth_Activate=function()
        ui.showMessage('This synthesizer requires an OpenMW client with openmw.synth API version 36.')
    end}}
end
local schema = require('scripts.multiplayer.fetcher.procedural-synth.shared.schema')
local Project=require('scripts.multiplayer.fetcher.procedural-synth.shared.project')(schema)
local Editor = require('scripts.multiplayer.fetcher.procedural-synth.client.editor')
local MIDI = require('scripts.multiplayer.fetcher.procedural-synth.client.midi')
local Workstation = require('scripts.multiplayer.fetcher.procedural-synth.client.workstation')
local Studio = require('scripts.multiplayer.fetcher.procedural-synth.client.studio')
local Performance = require('scripts.multiplayer.fetcher.procedural-synth.client.performance')
local vfs = require('openmw.vfs')
local Recorder=require('scripts.multiplayer.fetcher.procedural-synth.client.recorder')
local Samples=require('scripts.multiplayer.fetcher.procedural-synth.client.samples')
local NativeTransport=require('scripts.multiplayer.fetcher.procedural-synth.client.transport')
local HostedMidi=require('scripts.multiplayer.fetcher.procedural-synth.client.hosted-midi')
local object
local Actors=require('scripts.multiplayer.fetcher.procedural-synth.client.actors')
local PerformerPanel=require('scripts.multiplayer.fetcher.procedural-synth.client.performer-panel')
local calibration=require('scripts.multiplayer.fetcher.procedural-synth.client.pose-calibration')(
    require('scripts.multiplayer.fetcher.procedural-synth.client.instrument-profiles'),require('openmw.util'),require('openmw.storage').playerSection('ProceduralSynthPoseTuning'))
local PoseEditor=require('scripts.multiplayer.fetcher.procedural-synth.client.pose-editor')
local actors=Actors.new(mp,nearby,self,calibration)
local tuner,openTuner
local function closeTuner() if tuner then local old=tuner;tuner=nil;old:destroy() end end
local listening=require('scripts.multiplayer.fetcher.procedural-synth.client.listening')(synth,nearby,require('openmw.util'),require('openmw.storage').playerSection('ProceduralSynthListening'))
local ListeningPanel=require('scripts.multiplayer.fetcher.procedural-synth.client.listening-panel')
local listeningPanel,openListening
local function closeListening() if listeningPanel then local old=listeningPanel;listeningPanel=nil;old:destroy() end end
local performerState={held='',available={}}
local panel,lastPerformerRequest=nil,-10
local function performerCommand(op,args)
    local data={version=1,op=op};for k,value in pairs(args or {}) do data[k]=value end
    mp.sendToServer('Synth_Request',data)
end
local function closePanel() if panel then panel:destroy();panel=nil end end
local transport=NativeTransport.new(synth,mp,core,function(message) ui.showMessage(message);print('[SynthStudio] '..message) end,function(id,runtime) return runtime and actors:source(runtime) or (not runtime and object(id)) end)
local instances, editor, session = {}, nil, nil
local connected, lastSync, lastHeartbeat, lastEdit = false, -10, 0, 0
local dirty
local songs,selectedSong,playback,loading,scanned={},1,nil,nil,false
local Library=require('scripts.multiplayer.fetcher.procedural-synth.client.library')
local SampleLibrary=require('scripts.multiplayer.fetcher.procedural-synth.client.sample-library')
local exportedSongs={}
local installedSongs,hosted={}
local function refreshExports()
    local selected=loading and loading.path or songs[selectedSong];local seen={};songs={};exportedSongs={}
    local function add(path) if not seen[path] then songs[#songs+1]=path;seen[path]=true end end
    for _,path in ipairs(installedSongs) do add(path) end
    if hosted then for path in pairs(hosted.catalog) do add(path) end end
    if synth.listMidiExports then
        local ok,names=pcall(synth.listMidiExports)
        if ok then for _,name in ipairs(names) do
            local path='midi/__studio_exports__/'..name;exportedSongs[path]=name;add(path)
        end end
    end
    table.sort(songs);selectedSong=1
    for n,path in ipairs(songs) do if path==selected then selectedSong=n;break end end
end
local function scanSongs()
    installedSongs={};selectedSong=1;scanned=true
    for path in vfs.pathsWithPrefix('midi/') do
        if path:lower():match('%.mid[i]?$') then installedSongs[#installedSongs+1]=path;if #installedSongs>=1024 then break end end
    end
    refreshExports()
end
local stopPlayback,playSong,showEditor,switchPage,makeWorkstation
local Window=require('scripts.multiplayer.fetcher.procedural-synth.client.window')
local function silence(i)
    i.audio:allNotesOff(); i.notes={}
    transport:each(i,function(a) a:stop() end)
    for _,channel in pairs(i.channels or {}) do if channel.audio then channel.audio:allNotesOff() end end
end
local function send(op, extra)
    if not session then return end
    session.inSeq=session.inSeq+1
    local out={version=1,op=op,id=session.id,epoch=session.epoch,seq=session.inSeq}
    for k,v in pairs(extra or {}) do out[k]=v end
    mp.sendToServer('Synth_Request',out)
end
hosted=HostedMidi.new{send=send,now=core.getRealTime,changed=refreshExports}
local function captureEditor()
    if not editor or editor.kind=='studio' then return end
    local view={name=editor.name,selected=editor.selected,entries=editor.entries,page=editor.page,bank=editor.bank,browserPage=editor.browserPage}
    session.views[session.editTrack]=view
    if session.editTrack==0 then session.view=view end
end
local function hideEditor()
    if not editor then return end
    if session.workstation.recorder then session.workstation.recorder:disconnect() end
    captureEditor()
    editor:destroy(); editor=nil
    ui.showMessage('Synth performance continues. Press F8 or activate the synth to reopen. Use Finish to end the session.')
end
openTuner=function(instrument)
    if not calibration:profile(instrument or 'lute') then return false end
    hideEditor();closePanel();closeTuner();closeListening()
    tuner=PoseEditor.new(calibration,actors,closeTuner,function() closeTuner();showEditor() end,instrument)
    return true
end
openListening=function()
    hideEditor();closePanel();closeTuner();closeListening()
    listeningPanel=ListeningPanel.new(listening,closeListening,function() closeListening();showEditor() end);return true
end
local function closeEditor(notify)
    if stopPlayback then stopPlayback() end
    if editor then editor:destroy(); editor=nil end
    if session then
        if session.workstation and session.workstation.recorder then session.workstation.recorder:close() end
        local instance=instances[session.id]
        if instance then silence(instance) end
        if notify then send('close') end
        hosted:bind(nil,nil)
        session=nil; dirty=nil
    end
end
local function destroy(id)
    local i=instances[id]
    if session and session.id==id then closeEditor(false) end
    if i then
        if i.pose and not i.pose.missing then pcall(i.pose.clear,i.pose) end
        i.audio:close()
        for _,channel in pairs(i.channels or {}) do if channel.audio then channel.audio:close() end end
        transport:close(i);actors:clearInstance(i)
        transport.downloads[id]=nil
        instances[id]=nil
    end
end
object=function(id)
    for _,list in ipairs{nearby.activators,nearby.items or {}} do for _,o in ipairs(list) do
        if (o.recordId=='fetcher_procedural_synth_v1' or o.recordId=='fetcher_procedural_keyboard_v1') and mp.getObjectMpNum(o)==id then return o end
    end end
end
local function apply(instance, params)
    for name in pairs(schema.specs) do instance.audio:set(name,params[name]) end
    local supported=transport:supports(params.sample)
    if instance.audio.sample then instance.audio:sample(supported and params.sample or nil) end
    if not supported then instance.audio:allNotesOff();instance.audio:set('volume',0) end
    instance.params=params
end
local function applyChannel(i,n,params,level,mixer,audible)
    local channel=i.channels[n] or {};i.channels[n]=channel
    channel.params=params;channel.level=level;channel.audible=audible~=false;channel.mixer=Project.mixer(mixer) or Project.mixer()
    if channel.audio then
        if i.studio then transport:configure(i,n);return end
        for name in pairs(schema.specs) do channel.audio:set(name,name=='polyphony' and math.min(8,params[name]) or params[name]) end
        channel.audio:set('volume',params.volume*level*(channel.audible and 1 or 0))
    end
end
local function applyEffects(i,effects,master,masterMixer)
    i.effects=Project.effects(effects) or Project.effects();i.master=master or 0.7;i.masterMixer=Project.bus(masterMixer) or Project.bus()
    transport:applyEffects(i)
end
local function channelAudio(i,n,create)
    if n==0 then return i.audio end
    local channel=i.channels[n];if not channel then return end
    if not channel.audio and create then
        if synth.createStudio then
            local ok,audio=pcall(transport.audio,transport,i,n)
            if not ok then ui.showMessage(tostring(audio));return end
            channel.audio=audio;return audio
        end
        local ok,audio=pcall(synth.create,i.source)
        if not ok then ui.showMessage('DAW audio source unavailable: '..tostring(audio));return end
        channel.audio=audio;applyChannel(i,n,channel.params,channel.level,channel.mixer,channel.audible)
    end
    return channel.audio
end
local function playNote(i,channel,note,velocity,expression)
    if expression~=nil then expression=schema.strike(expression);if not expression then return false end end
    local params=channel==0 and i.params or i.channels[channel] and i.channels[channel].params
    if params and not transport:supports(params.sample) then return false end
    if params and params.drumType==3 then
        -- Every listener applies the same kit choke locally from the note event.
        for n,c in pairs(i.channels) do if c.params.drumType==4 and c.audio then
            c.audio:allNotesOff()
            for key in pairs(i.notes) do if math.floor(key/128)==n then i.notes[key]=nil end end
        end end
        if i.params.drumType==4 then i.audio:allNotesOff();for key in pairs(i.notes) do if key<128 then i.notes[key]=nil end end end
    end
    local audio=channelAudio(i,channel,true);if not audio then return false end
    if expression then
        if not audio.strike or audio:strike(note,velocity,expression)==false then return false end
    elseif audio:noteOn(note,velocity)==false then return false end
    i.notes[channel*128+note]=true;i.strikes=(i.strikes or 0)+1;return true
end
local function releaseNote(i,channel,note)
    local audio=channelAudio(i,channel,false);if audio then audio:noteOff(note) end
    i.notes[channel*128+note]=nil
end
local function flushEdit()
    if not dirty or not session then return end
    if session.editTrack>0 then session.workstation:configure(session.editTrack)
    else send('edit',{params=instances[session.id].params}) end
    dirty=nil
end
local function songLabel()
    local name=songs[selectedSong]
    if loading then
        local transfer=hosted.pending
        if transfer then return string.format('Downloading server MIDI… %d%%',math.floor(100*(transfer.offset or 0)/transfer.entry.size)) end
        return 'Loading MIDI…'
    end
    if #songs==0 and hosted.listing then return 'Loading server MIDI list…' end
    if session and session.workstation.project.composition and not session.songSelection then return 'Song: '..session.workstation.project.name end
    local active=playback or session and session.workstation and session.workstation.playing and session.workstation
    if active then
        local path=session and session.workstation.project.midi
        if path and name and name~=path then return (name:match('([^/]+)$') or name)..' [selected]' end
        return string.format('Playing %s  %.1fs',name and name:match('([^/]+)$') or 'MIDI',active.time)
    end
    return name and name:match('([^/]+)$'):gsub('%.mid[i]?$','') or 'No MIDI files installed'
end
stopPlayback=function(force)
    hosted:cancel()
    loading=nil
    if playback then local old=playback;playback=nil;old:stop() end
    if session and session.workstation then session.workstation:stop(force) end
end
local function startSong(song,request)
    if not session or session~=request.session then return false end
    if editor then editor:releaseAll() end
    local w=session.workstation
    if request.intent=='restore' then
        if w.project.midi~=request.path then return false end
        w.song=song;w:cacheSpans();w.revision=w.revision+1;return true
    end
    if request.generation and w.generation~=request.generation then ui.showMessage('Newer edits kept; import cancelled.');return false end
    if not w:import(song,request.path) then return false end
    session.songSelection=request.path
    if request.intent=='import' then return true end
    return w:play('song')
end
playSong=function(path,intent,approved)
    if not session then return false end
    path=path or songs[selectedSong]
    local allowed=false
    for n,p in ipairs(songs) do if p==path then allowed=true;selectedSong=n;break end end
    -- Project replies can arrive before the paged server catalogue. Preserve
    -- that trusted restore request instead of permanently losing its source.
    if not allowed and intent=='restore' and session.workstation.project.midi==path and hosted.listing then allowed=true end
    if not allowed then return false end
    if session.library and intent~='restore' and not approved then
        return session.library:guard(function() playSong(path,intent,true) end,'replace notes with MIDI import')
    end
    stopPlayback()
    loading={path=path,intent=intent or 'play',session=session,generation=intent~='restore' and session.workstation.generation or nil,co=coroutine.create(function()
        while intent=='restore' and hosted.listing do coroutine.yield() end
        if exportedSongs[path] then return MIDI.parse(synth.readMidiExport(exportedSongs[path]),function() coroutine.yield() end) end
        if hosted:has(path) then return MIDI.parse(hosted:load(path),function() coroutine.yield() end) end
        local file,err=vfs.open(path)
        assert(file,err or 'Cannot open MIDI')
        local bytes=file:read(512*1024+1);file:close()
        return MIDI.parse(bytes,function() coroutine.yield() end)
    end)}
    return true
end
local function playSelected()
    if not session then return false end
    local w=session.workstation
    local path=session.songSelection or (w.project.midi~='' and w.project.midi) or songs[selectedSong]
    stopPlayback()
    if w.project.composition and not session.songSelection then return w:play('song') end
    if path==w.project.midi and w:hasSong() then return w:play('song') end
    return playSong(path,'play')
end
local function transportAction(action)
    if not session then return false end
    local w=session.workstation
    if w.recording or w.failedTake then return w:transportAction(action) end
    -- A newly selected file must still pass the normal import/save guard.
    if not w.playing and not w.paused and session.songSelection and session.songSelection~=w.project.midi then return playSelected() end
    if not w:hasSong() and not w.clipEdit and (#w.project.tracks==0 or w:needsMidi()) then return playSelected() end
    return w:transportAction(action)
end
makeWorkstation=function(i)
    local tokens,last=80,core.getRealTime()
    local channelTokens,channelAt=16,core.getRealTime()
    local bandAt=-10
    i.pendingChannels={};i.pendingMemberBuses={}
    local function flushChannels()
        local now=core.getRealTime()
        if i.pendingBand and now-bandAt>=0.5 then send('band',i.pendingBand);i.pendingBand=nil;bandAt=now end
        channelTokens=math.min(16,channelTokens+math.max(0,now-channelAt)*10);channelAt=now
        for n=0,Project.maxTracks do if i.pendingChannels[n] and channelTokens>=1 then
            channelTokens=channelTokens-1;send(n==0 and 'effects' or 'channel',i.pendingChannels[n]);i.pendingChannels[n]=nil
        end end
        for slot=1,Project.maxMembers do if i.pendingMemberBuses[slot] and channelTokens>=1 then
            channelTokens=channelTokens-1;send('memberMixer',{slot=slot,mixer=i.pendingMemberBuses[slot]});i.pendingMemberBuses[slot]=nil
        end end
    end
    local w=Workstation.new{
        documentChanged=function() loading=nil;if session and session.id==i.id then session.songSelection=nil end end,
        now=core.getRealTime,
        sampleStatus=function(reference) return Samples.status(synth,reference) end,
        exportMidi=function(name,bytes)
            local result=synth.exportMidi(name,bytes);refreshExports();return result.path
        end,
        samples=function() return Samples.new(synth,vfs,self,core.dialogue) end,
        canMonitor=function(channel)
            local params=i.channels[channel] and i.channels[channel].params
            return (not params or not params.sample or Samples.status(synth,params.sample).status=='Ready')
                and channelAudio(i,channel,true) and (not synth.createStudio or transport:laneStudio(i,channel,true))~=nil
        end,
        band=function(band,routes,leaderPlays,conductor)
            i.leaderPlays=leaderPlays~=false;i.conductor=conductor==true
            local values={tostring(i.leaderPlays),tostring(i.conductor)}
            for n,m in ipairs(band) do
                local t=m.target;values[#values+1]=m.name;values[#values+1]=Project.targetKey(t)
                values[#values+1]=t and t.cell or '';values[#values+1]=t and t.refId or ''
                values[#values+1]=m.level;values[#values+1]=tostring(m.mute)
                for _,name in ipairs(Project.mixerOrder) do values[#values+1]=(m.mixer or Project.bus())[name] end
                local current=i.band and i.band[n]
                if current and Project.targetKey(current.target)==Project.targetKey(m.target) then
                    current.level=m.level;current.mute=m.mute;current.mixer=Project.bus(m.mixer)
                end
            end
            for _,slot in ipairs(routes) do values[#values+1]=slot end
            local signature=table.concat(values,'|')
            transport:applyEffects(i)
            if signature~=i.bandSignature then i.bandSignature=signature;i.pendingBand={band=Project.band(band),routes=Project.routes(routes),leaderPlays=i.leaderPlays,conductor=i.conductor};flushChannels() end
        end,
        bandStatus=function(slot)
            local status=i.availability and i.availability[slot] or 'Unbound'
            local performer=i.performers and i.performers[slot]
            if status=='Ready' and performer and not actors:hasModel(performer.instrument) then return 'Ready / model missing' end
            return status
        end,
        refreshBand=function() i.bandSignature=nil;i.workstation:configureBand();send('roster') end,
        refreshTargets=function() send('roster') end,
        setupBand=function(requestId,restage,project,clear,hireSlot,hireInstrument)
            local document=i.workstation.project
            local message={requestId=requestId,project=not restage and project or nil,band=restage and project.band or nil,
                stageLayout=document.stageLayout or 'standing',formation=restage and project.formation or nil,hireSlot=hireSlot,instrument=hireInstrument}
            local op=clear and 'clearBand' or restage and 'stageBand' or 'autoBand'
            if clear then send(op,message);return end
            local position=self.position;local _,yaw=self.rotation:getAnglesXZ()
            local anchor={x=position.x,y=position.y,z=position.z,rz=yaw}
            if not restage and document.leaderPlays~=false then
                local types=require('openmw.types')
                local record=i.source.recordId=='fetcher_procedural_keyboard_v1' and types.Miscellaneous.record(i.source) or types.Activator.record(i.source)
                if record.model:lower():gsub('\\','/'):find('keyboard%-stand%.nif$') then
                    local p=i.source.position;local _,rz=i.source.rotation:getAnglesXZ()
                    anchor={x=p.x-math.sin(rz)*50,y=p.y-math.cos(rz)*50,z=p.z,rz=rz}
                end
            end
            local plan=restage and stageLayout.bound(project.band,nil,hireSlot,hireInstrument,true) or stageLayout.plan(project)
            local count=#plan;local wide=plan.wideSpacing
            local home=i.source.position;if home then home={x=home.x,y=home.y,z=home.z} end
            i.stageCheck=StagePreflight.new(anchor,count,function(ground,error)
                i.stageCheck=nil
                local w=i.workstation;if not w.bandSetup or w.bandSetup.requestId~=requestId then return end
                if error then w:receiveBandSetup{requestId=requestId,error=error};return end
                message.ground=ground;send(op,message)
            end,wide,plan,document.formation,home)
        end,
        dismiss=function(slot) send('dismiss',{slot=slot}) end,
        invite=function(slot) send('invite',{slot=slot}) end,
        instruments=function()
            local choices={}
            for _,list in ipairs{nearby.activators,nearby.items or {}} do for _,o in ipairs(list) do
                local id=mp.getObjectMpNum(o)
                if id and id~=i.id and (o.recordId=='fetcher_procedural_synth_v1' or o.recordId=='fetcher_procedural_keyboard_v1') then
                    local target={mpNum=id,cell=i.serverCell,refId=o.recordId};choices[#choices+1]={id=Project.targetKey(target),label='Keyboard #'..id,target=target}
                end
            end end
            for _,entry in ipairs(i.roster or {}) do choices[#choices+1]={id=Project.targetKey(entry.target),label=entry.label,target=entry.target} end
            table.sort(choices,function(a,b) return a.label<b.label end);return choices
        end,
        flushChannels=flushChannels,
        memberMixer=function(slot,mixer)
            transport:memberMixer(i,slot,mixer);i.pendingMemberBuses[slot]=mixer;flushChannels()
        end,
        busMeters=function(slot) return transport:busMetrics(i,slot) end,
        effects=function(effects,master,masterMixer)
            effects=effects or Project.effects();masterMixer=masterMixer or Project.bus()
            local values={master};for _,name in ipairs(Project.effectsOrder) do values[#values+1]=effects[name] end
            for _,name in ipairs(Project.mixerOrder) do values[#values+1]=masterMixer[name] end
            local signature=table.concat(values,',');if i.effectsSignature==signature then return end
            applyEffects(i,effects,master,masterMixer);i.effectsSignature=signature
            i.pendingChannels[0]={effects=effects,master=master,masterMixer=masterMixer};flushChannels()
        end,
        schedule=synth.createStudio and function(plan,replace) return transport:queue(i,plan,replace,send) end or nil,
        stopSequence=function() transport:stop(i,send) end,
        progress=function()
            local a,t=i.studio,i.transport
            return a and a.playing or false,a and a.audiblePosition or 0,a and a.fault or 0,
                a and t and not t.loop and not a.playing and a.position>=t.length/48000 or false
        end,
        configure=function(n,params,level,mixer,audible)
            local values={level,tostring(audible~=false)};for _,name in ipairs(schema.order) do values[#values+1]=params[name] end
            values[#values+1]=schema.sampleKey(params.sample)
            for _,name in ipairs(Project.mixerOrder) do values[#values+1]=(mixer or Project.mixer())[name] end
            local signature=table.concat(values,',')
            if i.channels[n] and i.channels[n].signature==signature then return end
            applyChannel(i,n,params,level,mixer,audible);i.channels[n].signature=signature
            i.pendingChannels[n]={channel=n,params=params,level=level,mixer=i.channels[n].mixer,audible=audible~=false};flushChannels()
        end,
        currentParams=function() return i.params end,
        manualParameter=function(name,value)
            if not session or session.id~=i.id or not schema.valid(name,value) then return false end
            i.params[name]=value;i.presetId='';local audio=channelAudio(i,0,false)
            if audio then audio:set(name,value) end
            if editor and editor.kind~='studio' and session.editTrack==0 and editor.controls[name] then editor.controls[name]() end
            dirty=true;return true
        end,
        prune=function(count)
            for n,channel in pairs(i.channels) do if n>count then i.pendingChannels[n]=nil;if channel.audio then channel.audio:close() end;i.channels[n]=nil;send('channelRemove',{channel=n}) end end
        end,
        on=function(channel,note,velocity,expression)
            local now=core.getRealTime();tokens=math.min(80,tokens+math.max(0,now-last)*40);last=now
            if tokens<1 then stopPlayback();ui.showMessage('DAW note density exceeds the multiplayer limit.');return false end
            tokens=tokens-1
            if not playNote(i,channel,note,velocity,expression) then stopPlayback();return false end
            send('on',{channel=channel,note=note,velocity=velocity,expression=expression});return true
        end,
        off=function(channel,note) releaseNote(i,channel,note);send('off',{channel=channel,note=note}) end,
        panic=function() silence(i);send('panic') end,
        save=function(project,generation)
            if session.library then return session.library:save(false) else send('dawSave',{project=project,saveRevision=generation}) end
        end,
        importMidi=function(path) playSong(path,'restore') end,
        message=ui.showMessage,
        stageDiagnostic=function(message) print('[SynthStage] keyboard='..i.id..' cell='..tostring(i.serverCell)..' error='..message) end,
        returnMeters=function()
            local delay,reverb=0,0
            transport:each(i,function(a) delay=math.max(delay,a.delayPeak or 0);reverb=math.max(reverb,a.reverbPeak or 0) end)
            return delay,reverb
        end,
        meters=function(n) return transport:metrics(i,n) end,
        audition=function(n) transport:audition(i,n) end,
        meter=function(n) local audio=channelAudio(i,n,false);return audio and audio.peak or 0 end,
    }
    w.recorder=Recorder.new(w,synth,core,self,require('openmw.storage').playerSection('ProceduralSynthRecording'),ui.showMessage)
    w.cb.recordOptions=function() return Recorder.options(w.recorder.settings) end
    w.cb.recordStart=function(r) return w.recorder:start(r) end
    w.cb.recordEnd=function() w.recorder:ended() end
    i.workstation=w;return w
end
switchPage=function(page,track)
    if not session then return end
    if session.workstation.recorder then session.workstation.recorder:releaseInput() end
    flushEdit();captureEditor()
    if editor then editor:destroy();editor=nil end
    session.page=page
    if track~=nil then session.editTrack=track end
    showEditor()
end
local function midiChoices()
    local choices={};for _,path in ipairs(songs) do
        local label=(path:match('([^/]+)$') or path):gsub('%.mid[i]?$','')
        choices[#choices+1]={id=path,label=label..(hosted:has(path) and ' [Server]' or ''),search=path}
    end;return choices
end
local function midiSelect(path)
    for n,p in ipairs(songs) do if p==path then stopPlayback();selectedSong=n;if session then session.songSelection=path end;return true end end
    return false
end
local function pickupKeyboard()
    if not session or session.pickup then return false end
    flushEdit()
    local w=session.workstation
    local snapshot=w.dirty and Project.project(w.project) or nil
    if w.dirty and not snapshot then ui.showMessage('Project contains unsupported data; keyboard was left in place.');return false end
    stopPlayback(true)
    if editor then captureEditor();editor:destroy();editor=nil end
    session.pickup=true;session.pickupAt=core.getRealTime()
    send('pickup',{project=snapshot})
    return true
end
showEditor=function()
    closeTuner()
    closeListening()
    closePanel()
    if editor or not session or session.pickup then return false end
    local i=instances[session.id];if not i then return false end
    local w=session.workstation
    if session.page=='studio' then
        editor=Studio.new(w,{
            tunePose=openTuner,
            listening=openListening,
            hide=hideEditor,close=function() session.library:guard(function() closeEditor(true) end,'finish the session') end,
            pickup=function() session.library:guard(pickupKeyboard,'pick up the keyboard') end,
            synth=function() switchPage('synth',w.project.tracks[w.selected] and w.selected or 0) end,
            sound=function(index) w.selected=index;switchPage('synth',index) end,
            playSong=playSelected,
            transport=transportAction,
            newSong=function(bpm,numerator,denominator,bars) return session.library:guard(function() if editor then editor:releaseAll() end;w:newSong(bpm,numerator,denominator,bars) end,'create a new song') end,
            exercise=function(id,setId) return session.library:guard(function() if editor then editor:releaseAll() end;w:loadExercise(id,setId) end,'open a band sound check') end,
            playClips=function() stopPlayback();if w.clipEdit then w:playClip() else w:play('clips') end end,
            stop=function() stopPlayback(true) end,
            load=function() w.page='projects';w.revision=w.revision+1;session.library:list() end,
            import=function() playSong(nil,'import') end,
            cycleMidi=function(step) if #songs>0 then midiSelect(songs[(selectedSong-1+step)%#songs+1]) end end,
            midiLabel=songLabel,midiChoices=midiChoices,midiSelected=function() return songs[selectedSong] end,midiSelect=midiSelect,
        })
        return true
    end
    local track=session.editTrack>0 and w.project.tracks[session.editTrack]
    if session.editTrack>0 and not track then session.editTrack=0 end
    local params=track and track.params or i.params
    editor=Editor.new(params,{
        subtitle=track and ('TRACK '..session.editTrack..' / '..track.name) or 'MANUAL INSTRUMENT',
        noteOn=function(note,velocity)
            stopPlayback();velocity=velocity or 0.8
            if playNote(i,session.editTrack,note,velocity) then send('on',{channel=session.editTrack,note=note,velocity=velocity}) end
        end,
        noteOff=function(note) releaseNote(i,session.editTrack,note);send('off',{channel=session.editTrack,note=note}) end,
        panic=function() stopPlayback();silence(i);send('panic') end,
        change=function(name,value)
            if track and name=='polyphony' then value=math.min(8,value);track.params[name]=value end
            local channel=session.editTrack
            local audio=channelAudio(i,channel,false)
            if audio then
                local level=channel>0 and i.channels[channel].level or 1
                audio:set(name,name=='volume' and value*(i.studio and 1 or level) or (name=='polyphony' and channel>0 and math.min(8,value) or value))
            end
            if track then track.presetId='';w:touch('sound:'..session.editTrack..':'..name) end
            dirty=true
        end,
        command=function(op,args)
            flushEdit()
            if track and (op=='load' or op=='reset') then
                editor:releaseAll()
                if op=='reset' then w.project.soundSet='';track.params=schema.state({polyphony=8});track.presetId='';w:configure(session.editTrack);w:touch()
                else w:preset(session.editTrack,args.presetId) end
                editor:state(track.params,args and args.presetId);return
            end
            if op=='load' or op=='reset' then stopPlayback() end
            args=args or {};args.channel=session.editTrack
            send(op,args)
        end,
        hide=hideEditor,close=function() session.library:guard(function() closeEditor(true) end,'finish the session') end,
            pickup=function() session.library:guard(pickupKeyboard,'pick up the keyboard') end,
        projects=function() w.page='projects';w.revision=w.revision+1;session.library:list();switchPage('studio') end,
        navigate=function(page)
            local valid=false;for _,entry in ipairs(Window.pages) do if entry[1]==page and page~='synth' then valid=true end end
            if not valid then return end
            w:endAutomationWrite()
            if page=='arrange' and not w:leaveClip() then return end
            w.page=page;w.revision=w.revision+1
            if page=='band' and w.cb.refreshTargets then w.cb.refreshTargets() end
            switchPage('studio')
        end,
        meter=function() local audio=channelAudio(i,session.editTrack,false);return audio and audio.peak or 0,audio and audio.voices or 0 end,
        midiLabel=songLabel,midiChoices=midiChoices,midiSelected=function() return songs[selectedSong] end,midiSelect=midiSelect,
        midiCycle=function(step) if #songs>0 then midiSelect(songs[(selectedSong-1+step)%#songs+1]) end end,
        midiPlay=playSelected,midiStop=function() stopPlayback(true) end,transport=transportAction,
    })
    local view=session.views[session.editTrack] or session.editTrack==0 and session.view
    if view then
        editor.name=view.name;editor.selected=view.selected;editor.page=view.page
        editor.bank=view.bank;editor.browserPage=view.browserPage;editor:render()
    end
    editor:catalog(w.catalog)
    if track and not view then editor.name=w:presetName(track);editor.selected=track.presetId;editor:refreshName() end
    return true
end
local function message(data)
    if not mp.isConnected() or type(data)~='table' or data.version~=1 then return end
    if hosted:receive(data) then return end
    if data.op=='performer' then performerState=data;if panel then panel:update(data) end;return end
    if data.op=='inviteNotice' then ui.showMessage(data.leader..' invites you to play '..data.instrument..'. Press F9 to accept or decline.');return end
    if data.op=='roster' then
        local current=instances[data.id];if current and current.epoch==data.epoch then current.roster=data.choices or {};if current.workstation then current.workstation.revision=current.workstation.revision+1 end end
        return
    end
    if data.op=='npcDismissed' then
        if session and session.id==data.id and session.epoch==data.epoch then
            local w=session.workstation;local old=w.project.band[data.slot]
            if old and old.target and old.target.mpNum==data.mpNum then w:setMember(data.slot,{name=old.name,level=old.level,mute=old.mute});w.revision=w.revision+1 end
        end
        return
    end
    if data.op=='bandSetup' then
        if session and session.id==data.id and session.epoch==data.epoch then session.workstation:receiveBandSetup(data) end
        return
    end
    if data.op=='npcCreated' then
        if session and session.id==data.id and session.epoch==data.epoch then
            local w=session.workstation;local old=w.project.band[data.slot]
            if old then w:setMember(data.slot,{name=old.name,level=old.level,mute=old.mute,target=data.target});w.revision=w.revision+1 end
        end
        return
    end
    if transport:receive(data,instances) then return end
    if data.op=='error' then
        ui.showMessage(data.message)
        if data.pickupFailed then print('[SynthPickup] '..tostring(data.message)) end
        if data.pickupFailed and session and session.id==data.id and session.epoch==data.epoch then session.pickup=nil;showEditor() end
        return
    end
    if data.op=='pickedUp' then
        if session and session.id==data.id and session.epoch==data.epoch then ui.showMessage('Keyboard added to inventory. Place it from inventory to perform again.');closeEditor(false) end
        return
    end
    if data.op=='sampleResult' then
        if session and data.id==session.id and data.epoch==session.epoch then session.sampleLibrary:receive(data) end
        return
    end
    if data.op=='libResult' then
        if session and data.id==session.id and data.epoch==session.epoch then session.library:receive(data) end
        return
    end
    if data.op=='dawSaved' then
        if session and data.id==session.id and data.epoch==session.epoch then
            local w=session.workstation
            if data.saveRevision==w.generation then w.dirty=false end
            ui.showMessage(w.dirty and 'Project snapshot saved; newer edits remain unsaved.' or 'Project saved to your character.')
        end
        return
    end
    if data.op=='dawProject' then if session and data.id==session.id and data.epoch==session.epoch then
        loading=nil;session.editTrack=0;session.songSelection=nil
        for n,path in ipairs(songs) do if path==data.project.midi then selectedSong=n;break end end
        session.workstation:load(data.project)
    end;return end
    if data.op=='catalog' then
        if session then session.workstation:setCatalog(data.entries) end
        if session then
            session.view=session.view or {name='Untitled'}
            session.view.entries=data.entries or {}
        end
        if editor and editor.kind~='studio' then editor:catalog(data.entries) end
        return
    end
    if data.op=='saved' then
        local channel=data.channel or 0
        if session then
            if channel>0 then
                local t=session.workstation.project.tracks[channel]
                if t then
                    if data.action=='save' or data.action=='saveAs' then t.presetId=data.presetId
                    elseif data.deleted and t.presetId==data.presetId then t.presetId='' end
                    session.workstation:touch()
                end
            end
            local view=session.views[channel] or (channel==0 and session.view) or {name='Untitled',entries={}}
            view.selected=not data.deleted and data.presetId or nil;session.views[channel]=view
            if channel==0 then session.view=view end
        end
        if editor and editor.kind~='studio' and session and session.editTrack==channel then editor:saved(data.presetId,data.deleted) end
        ui.showMessage(data.deleted and 'Preset deleted.' or 'Preset saved.');return
    end
    if type(data.id)~='number' or type(data.epoch)~='number' or type(data.seq)~='number' then return end
    local i=instances[data.id]
    if i and (data.epoch<i.epoch or (data.epoch==i.epoch and data.seq<=i.seq)) then return end
    if data.op=='close' then destroy(data.id); return end
    if data.op=='state' or data.op=='granted' then
        local params=schema.state(data.params)
        local source=object(data.id)
        if not source or not params then return end
        if i then destroy(data.id) end
        local ok,audio=pcall(synth.create,source)
        if not ok then ui.showMessage(tostring(audio)); return end
        i={id=data.id,audio=audio,source=source,cell=self.cell,owner=data.owner,leaderPlays=data.leaderPlays~=false,conductor=data.conductor==true,notes={},channels={},epoch=data.epoch,seq=data.seq,seen=core.getRealTime(),serverCell=data.cell}
        instances[data.id]=i;apply(i,params);applyEffects(i,data.effects,data.master,data.masterMixer);transport:band(i,data.band,data.routes,data.availability,data.performers)
        for n,channel in pairs(data.channels or {}) do
            local state=schema.state(channel.params)
            if type(n)=='number' and n>=1 and n<=Project.maxTracks and n%1==0 and state then applyChannel(i,n,state,channel.level or 1,channel.mixer,channel.audible) end
        end
        if data.op=='granted' then
            refreshExports()
            closeEditor(true)
            session={id=data.id,epoch=data.epoch,inSeq=0,editTrack=0,views={},page='synth',transportLast=core.getRealTime()}
            hosted:bind(session.id,session.epoch);hosted:list()
            session.workstation=makeWorkstation(i)
            session.library=Library.new(session.workstation,{send=send,now=core.getRealTime,session=session.epoch,message=ui.showMessage,
                show=function() if session.page~='studio' then switchPage('studio') end end})
            session.sampleLibrary=SampleLibrary.new(session.workstation,{send=send,now=core.getRealTime})
            showEditor();session.library:list()
            send('roster');send('list'); lastHeartbeat=core.getRealTime()
        end
        return
    end
    if not i or i.epoch~=data.epoch then return end
    i.seq=data.seq; i.seen=core.getRealTime(); i.audio:keepAlive()
    local channel=data.channel or 0
    if data.op=='band' then
        if data.leaderPlays~=nil then i.leaderPlays=data.leaderPlays~=false end
        if data.conductor~=nil then i.conductor=data.conductor==true end
        local statusChanged=false
        for slot=1,Project.maxMembers do if (i.availability or {})[slot]~=(data.availability or {})[slot] then statusChanged=true end end
        if i.workstation then
            data.band=Project.band(data.band) or data.band
            for slot,m in ipairs(data.band or {}) do
                local localMember=i.workstation.project.band[slot]
                if localMember and Project.targetKey(m.target)==Project.targetKey(localMember.target) then
                    if i.pendingBand then m.level=localMember.level;m.mute=localMember.mute end
                    m.mixer=Project.bus(localMember.mixer)
                end
            end
        end
        local ok,err=pcall(transport.band,transport,i,data.band,data.routes,data.availability,data.performers)
        if not ok then transport:stop(i);ui.showMessage(tostring(err)) end
        if i.workstation and statusChanged then i.workstation.revision=i.workstation.revision+1 end
    elseif data.op=='memberMixer' then
        local state=Project.bus(data.mixer)
        if state and type(data.slot)=='number' and data.slot%1==0 and data.slot>=1 and data.slot<=Project.maxMembers then transport:memberMixer(i,data.slot,state) end
    elseif data.op=='channelRemove' then
        local old=i.channels[channel]
        if old and old.audio then old.audio:close() end;i.channels[channel]=nil
        for key in pairs(i.notes) do if math.floor(key/128)==channel then i.notes[key]=nil end end
    elseif data.op=='channel' then
        local params=schema.state(data.params)
        if params and channel>=1 and channel<=Project.maxTracks and channel%1==0 then applyChannel(i,channel,params,data.level,data.mixer,data.audible) end
    elseif data.op=='effects' then applyEffects(i,data.effects,data.master,data.masterMixer)
    elseif data.op=='on' then playNote(i,channel,data.note,data.velocity,data.expression)
    elseif data.op=='off' then releaseNote(i,channel,data.note)
    elseif data.op=='panic' then if session and session.id==data.id then stopPlayback() end;silence(i)
    elseif data.op=='params' or data.op=='preset' then
        local params=schema.state(data.params)
        if params then
            if data.op=='preset' then if session and session.id==data.id then stopPlayback() end;silence(i) end
            apply(i,params)
            if session and session.id==data.id then
                if data.presetId then
                    session.view=session.view or {name='Untitled',entries={}}
                    session.view.selected=data.presetId
                    for _,p in ipairs(session.view.entries or {}) do
                        if p.id==data.presetId then session.view.name=p.name end
                    end
                end
                if editor and editor.kind~='studio' and session.editTrack==0 then editor:state(params,data.presetId) end
                dirty=nil
            end
        end
    end
end
local function frame(dt)
    dt=dt or 0
    if not scanned then scanSongs() end
    local now=core.getRealTime()
    if not mp.isConnected() then
        if connected or hosted.scope then hosted:clear();refreshExports() end
        transport.offset=nil;transport.rtt=nil;transport.lastClock=-10;transport.downloads={};transport.pings={};transport.samples=0
        for id in pairs(instances) do destroy(id) end
        closeEditor(false);closePanel();closeTuner();closeListening();if connected or listening.scope then listening:reset() end;actors:clearAll();performerState={held='',available={}};connected=false; return
    end
    hosted:frame()
    if not connected or now-lastSync>5 then
        connected=true; lastSync=now
        -- Request only when there are no instances: a snapshot never restarts held notes.
        if next(instances)==nil then mp.sendToServer('Synth_Request',{version=1,op='sync'}) end
    end
    for _,i in pairs(instances) do i.beatClock=transport:beatClock(i) end
    actors.previewInstrument=tuner and tuner.instrument
    actors:frame(instances,dt,now)
    for _,i in pairs(instances) do if i.stageCheck then i.stageCheck:frame() end end
    listening:frame(instances,session,performerState,transport,now,self.cell)
    if listeningPanel then listeningPanel:frame(now) end
    if tuner then tuner:frame(now) end
    if panel then
        panel:frame()
        if now-lastPerformerRequest>5 then performerCommand('performer');lastPerformerRequest=now end
    end
    if session and session.workstation.cb.flushChannels then session.workstation.cb.flushChannels() end
    if synth.createStudio then transport:frame(instances) end
    for id,i in pairs(instances) do
        local exterior=self.cell and i.cell and self.cell.isExterior and i.cell.isExterior
        local ownerSession=session and session.id==id
        local compatibleCell=self.cell==i.cell or exterior and (not ownerSession or i.leaderPlays==false)
        if not i.source:isValid() or not compatibleCell or now-i.seen>7 or i.audio.closed then destroy(id)
        else
            if now-(i.sampleCheckAt or -10)>0.5 and synth.sampleInfo then
                i.sampleCheckAt=now;i.sampleStates=i.sampleStates or {}
                for n=0,Project.maxTracks do
                    local params=n==0 and i.params or i.channels[n] and i.channels[n].params
                    local ref=params and params.sample
                    if ref then
                        local info=Samples.status(synth,ref);local key=schema.sampleKey(ref)..info.status
                        if i.sampleStates[n]~=key then
                            i.sampleStates[n]=key
                            print('[SynthSample] '..id..' part '..n..': '..info.status..' '..ref.path)
                            if info.status=='Unavailable' or info.status=='Mismatch' then
                                ui.showMessage('Sample part '..n..': '..info.status..' / '..ref.path)
                            elseif info.status=='Ready' then
                                if n==0 then i.audio:sample(ref) elseif i.channels[n].audio then transport:configure(i,n) end
                            end
                        end
                    else i.sampleStates[n]=nil end
                end
            end
            if now-i.seen<5 then
                i.audio:keepAlive()
                for _,channel in pairs(i.channels) do if channel.audio then channel.audio:keepAlive() end end
            end
            local ownerHeld=false
            for slot,r in pairs(i.performers or {}) do if r.kind=='player' and r.guid==i.owner and i.availability[slot]=='Ready' then ownerHeld=true end end
            if (ownerHeld or i.leaderPlays==false) and i.pose then if not i.pose.missing then pcall(i.pose.clear,i.pose) end;i.pose=nil end
            if mp.getPlayerObject and i.owner and not ownerHeld and i.leaderPlays~=false then
                local actor=mp.getPlayerObject(i.owner)
                if i.pose and i.pose.actor~=actor then
                    if not i.pose.missing then pcall(i.pose.clear,i.pose) end
                    i.pose=nil
                end
                if actor and actor:isValid() then
                    if not i.pose then i.pose=Performance.new(actor,calibration) end
                    if i.pose and not i.pose.missing then
                        local notes=i.notes;local strikes=i.strikes or 0
                        if i.studio then
                            notes=i.studio:notes();strikes=strikes+i.studio.strikes
                            for key in pairs(i.notes) do if key<128 or transport:destination(i,math.floor(key/128))==0 then notes[key]=true end end
                        end
                        i.pose:frame(dt,i.source,notes,now,strikes,nil,nil,i.beatClock)
                    end
                end
            end
        end
    end
    if not session then return end
    local i=instances[session.id]
    if not i then closeEditor(true); return end
    if session.pickup and now-session.pickupAt>8 then session.pickup=nil;showEditor();ui.showMessage('Keyboard pickup timed out; check your inventory before retrying.') end
    -- The owner receives server liveness too; disconnected transport cannot sustain notes indefinitely.
    if now-lastHeartbeat>=2 then send('heartbeat'); lastHeartbeat=now end
    if dirty and now-lastEdit>=0.1 then flushEdit();lastEdit=now end
    if loading then
        local request=loading;local ok,result=coroutine.resume(request.co)
        if not ok then loading=nil;ui.showMessage('MIDI: '..tostring(result))
        elseif coroutine.status(request.co)=='dead' then loading=nil;startSong(result,request) end
    end
    if playback then
        local current=playback;current:update(dt)
        if not current.playing and playback==current then playback=nil end
    end
    local transportDt=math.max(0,now-session.transportLast);session.transportLast=now
    local w=session.workstation
    if w.recorder then
        local studio=editor and editor.kind=='studio'
        w.recorder:frame(editor and (studio and w.page or 'synth') or false,studio and w.selected or session.editTrack)
    end
    session.workstation:frame(transportDt)
    session.library:frame(now)
    session.sampleLibrary:frame(now)
    if editor then editor:frame(now) end
end
return {
    interfaceName='ProceduralSynth',
    interface={
        version=36,
        status=function()
            local out={}
            for id,i in pairs(instances) do
                local voices,peak=i.audio.voices,i.audio.peak
                local channels={}
                for _,channel in pairs(i.channels) do if channel.audio then voices=voices+channel.audio.voices;peak=math.max(peak,channel.audio.peak) end end
                for n,channel in pairs(i.channels) do channels[#channels+1]={id=n,voices=channel.audio and channel.audio.voices or 0,peak=channel.audio and channel.audio.peak or 0,wave1=channel.params.wave1,cutoff=channel.params.cutoff,
                    instrumentType=channel.params.instrumentType,driveType=channel.params.driveType,drive=channel.params.drive,cabinet=channel.params.cabinet,stringMute=channel.params.stringMute,mixer=channel.mixer,output=i.routes and i.routes[n] or 0,rms=select(2,transport:metrics(i,n)),reduction=select(3,transport:metrics(i,n))} end
                local outputs={}
                transport:each(i,function(a,slot) outputs[#outputs+1]={slot=slot,id=slot==0 and i.id or ((i.performers or {})[slot] and (i.performers[slot].guid or i.performers[slot].mpNum) or i.band[slot].target.mpNum),kind=(i.performers or {})[slot] and i.performers[slot].kind or 'keyboard',
                    playing=a.playing,voices=a.voices,position=a.audiblePosition,peak=a.peak,memberPeak=a.memberPeak,memberRms=a.memberRms,memberReduction=a.memberReduction,masterReduction=a.masterReduction} end)
                local w=session and session.id==id and session.workstation
                local phaseError=0
                if i.studio and i.transport and transport.offset then
                    phaseError=i.studio.audiblePosition-math.max(0,core.getRealTime()+transport.offset-i.transport.started)
                    if i.transport.loop then local period=i.transport.length/48000;phaseError=(phaseError+period/2)%period-period/2 end
                end
                out[#out+1]={id=id,owner=i.owner,voices=voices,peak=peak,effects=i.effects,master=i.master,masterMixer=i.masterMixer,delayPeak=i.studio and i.studio.delayPeak or 0,reverbPeak=i.studio and i.studio.reverbPeak or 0,mixPeak=i.studio and i.studio.mixPeak or 0,masterRms=i.studio and i.studio.masterRms or 0,
                editing=session~=nil and session.id==id,editorVisible=editor~=nil and session.id==id,epoch=i.epoch,seq=i.seq,
                cutoff=i.params.cutoff,wave1=i.params.wave1,poseBones=i.pose and i.pose.applied or 0,poseFingers=i.pose and i.pose.fingers or 0,
                poseError=i.pose and i.pose.error or 0,poseReachError=i.pose and i.pose.reachError or 0,midi=(playback~=nil and playback.playing) or (w and w.playing and w.mode=='song') or false,
                channels=channels,outputs=outputs,band=i.band,availability=i.availability,performers=i.performers,tracks=w and #w.project.tracks or 0,transport=w and w.playing or false,transportTime=w and w.time or 0,
                nativePlaying=i.studio and i.studio.playing or false,nativePosition=i.studio and i.studio.position or 0,
                nativeStrikes=i.studio and i.studio.strikes or 0,nativeFault=i.studio and i.studio.fault or 0,
                phaseError=phaseError,clockRtt=transport.rtt or -1} end
            return out
        end,
        noteOn=function(note,velocity) if editor and editor.kind~='studio' then editor:note(note,true,velocity) end end,
        noteOff=function(note) if editor and editor.kind~='studio' then editor:note(note,false) end end,
        setParameter=function(name,value)
            if editor and editor.kind~='studio' and schema.valid(name,value) then
                editor.params[name]=value; dirty=true
                editor.cb.change(name,value)
                if editor.controls[name] then editor.controls[name]() end
                editor:plots()
                return true
            end
            return false
        end,
        presetCommand=function(op,args) if editor and editor.kind~='studio' then editor.cb.command(op,args) end end,
        close=function() closeEditor(true) end,
        pickupKeyboard=pickupKeyboard,
        performer=function() return performerState end,
        readyInstrument=function(instrument) performerCommand('hold',{instrument=instrument}) end,
        respondToInvite=function(accept) if performerState.invitation then performerCommand('respond',{token=performerState.invitation.token,accept=accept}) end end,
        leaveBand=function() performerCommand('leaveBand') end,
        performers=function() return actors:status() end,
        poseTuner=openTuner,
        listening=openListening,
        listeningState=function() return listening end,
        poseCalibration=function() return calibration end,
        poseTunerState=function() return tuner end,
        hide=hideEditor,
        show=showEditor,
        midiSongs=function() local out={};for n,p in ipairs(songs) do out[n]=p end;return out end,
        projectLibrary=function() return session and session.library end,
        sampleLibrary=function() return session and session.sampleLibrary end,
        saveProject=function() return session and session.workstation:save() end,
        loadProject=function() if session then
            stopPlayback();if session.library.active>0 then return session.library:open(session.library.active,false,true) else send('dawLoad') end
        end end,
        studio=function() switchPage('studio') end,
        sound=function(index)
            if session and type(index)=='number' and index%1==0 and index>=0 and index<=#session.workstation.project.tracks then switchPage('synth',index);return true end
            return false
        end,
        workstation=function() return session and session.workstation end,
        importMidi=function(path) return playSong(path,'import',true) end,
        playMidi=function(path) return playSong(path,'play',true) end,
        selectMidi=midiSelect,
        playSelected=playSelected,
        stopMidi=function() stopPlayback(true) end,
    },
    engineHandlers={onFrame=frame,onInit=scanSongs,onKeyPress=function(e)
        if e.code==input.KEY.F9 then
            closeTuner();closeListening()
            if panel then closePanel() else hideEditor();panel=PerformerPanel.new(performerState,performerCommand,closePanel,openTuner,openListening);performerCommand('performer') end
        elseif listeningPanel and e.code==input.KEY.Escape then closeListening()
        elseif listeningPanel and e.code==input.KEY.F8 then closeListening();showEditor()
        elseif tuner and e.code==input.KEY.Escape then if tuner.dropdown then require('scripts.multiplayer.fetcher.procedural-synth.client.dropdown').close(tuner) else closeTuner() end
        elseif tuner and e.code==input.KEY.F8 then closeTuner();showEditor()
        elseif panel and e.code==input.KEY.Escape then closePanel()
        elseif session and e.code==input.KEY.F8 then
            if editor then hideEditor() else showEditor() end
        elseif editor then editor:key(e.code,true) end
    end,
        onMouseWheel=function(vertical) if listeningPanel and listeningPanel.dropdown then listeningPanel.dropdown:wheel(vertical) elseif tuner and tuner.dropdown then tuner.dropdown:wheel(vertical) elseif editor and editor.dropdown then editor.dropdown:wheel(vertical) elseif editor and editor.wheel then editor:wheel(vertical) end end,
        onKeyRelease=function(e) if editor then editor:key(e.code,false) end end},
    eventHandlers={Synth_Message=message,Synth_Activate=function(data)
        if session and session.id==data.id then showEditor();return end
        mp.sendToServer('Synth_Request',{version=1,op='acquire',id=data.id})
    end},
}
