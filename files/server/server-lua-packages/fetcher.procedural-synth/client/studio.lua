local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local input=require('openmw.input')
local I=require('openmw.interfaces')
local Controls=require('scripts.multiplayer.fetcher.procedural-synth.client.controls')
local schema=require('scripts.multiplayer.fetcher.procedural-synth.shared.schema')
local SoundSets=require('scripts.multiplayer.fetcher.procedural-synth.client.soundsets')
local Project=require('scripts.multiplayer.fetcher.procedural-synth.shared.project')(schema)
local Dropdown=require('scripts.multiplayer.fetcher.procedural-synth.client.dropdown')
local Window=require('scripts.multiplayer.fetcher.procedural-synth.client.window')
local AutomationRoll=require('scripts.multiplayer.fetcher.procedural-synth.client.automation-roll')
local PianoRoll=require('scripts.multiplayer.fetcher.procedural-synth.client.piano-roll')
local Arranger=require('scripts.multiplayer.fetcher.procedural-synth.client.arranger')
local TransportKeys=require('scripts.multiplayer.fetcher.procedural-synth.client.transport-keys')
local S={};S.__index=S
local v=util.vector2
local white=ui.texture{path='white'}
local c={bg=util.color.rgb(0.035,0.045,0.063),panel=util.color.rgb(0.075,0.09,0.12),track=util.color.rgb(0.14,0.17,0.21),
    accent=util.color.rgb(0.2,0.85,0.72),text=util.color.rgb(0.85,0.89,0.94),muted=util.color.rgb(0.5,0.58,0.68),note=util.color.rgb(0.35,0.65,0.95)}
local function rect(x,y,w,h,color) return {type=ui.TYPE.Image,props={position=v(x,y),size=v(w,h),resource=white,color=color}} end
local function label(text,x,y,w,size,color)
    return {type=ui.TYPE.Text,props={text=text:gsub('#','##'),position=v(x,y),size=v(w,24),textSize=size or 13,textColor=color or c.text}}
end
local function cb(fn) return async:callback(function(...) fn(...);return false end) end
local names={'C','C#','D','D#','E','F','F#','G','G#','A','A#','B'}
local function pitch(n) return names[n%12+1]..(math.floor(n/12)-1) end
function S:button(text,x,y,w,fn,on)
    local r=rect(x,y,w,27,on and c.accent or c.track)
    r.content=ui.content{label(text,6,5,w-10,12,on and c.bg or c.text)};r.events={mouseClick=cb(fn)};return r
end
function S:pageSelector(content,key,caption,x,y,width)
    local page=math.max(0,math.min(Project.maxTracks/8-1,self.w[key] or 0))
    content[#content+1]=self:button(caption..' '..(page*8+1)..'-'..(page*8+8)..' v',x,y,width,function()
        local choices={};for n=0,Project.maxTracks/8-1 do choices[#choices+1]={id=n,label=caption..' '..(n*8+1)..'-'..(n*8+8)} end
        Dropdown.open(self,choices,page,function(value) self.w[key]=value;self.w.revision=self.w.revision+1 end,x,math.min(y+32,290),width)
    end)
end
function S:element(layout)
    local e=self.window:create(layout);self.children[#self.children+1]=e;return e
end
function S:slider(x,y,width,value,fn,get)
    local epoch=self.controlEpoch
    local fill=self:element(rect(0,0,math.max(1,width*value),14,c.accent))
    local r=rect(x,y,width,14,c.track);r.content=ui.content{fill}
    local function set(e)
        if self.uiClosed or self.controlEpoch~=epoch then return end
        local value=math.max(0,math.min(1,e.offset.x/(width*self.window.scale)))
        fn(value);fill.layout.props.size=v(math.max(1,width*value),14);self.window:update(fill)
    end
    if get then self.simpleRefresh=self.simpleRefresh or {};self.simpleRefresh[#self.simpleRefresh+1]=function()
        fill.layout.props.size=v(math.max(1,width*get()),14);self.window:update(fill)
    end end
    r.events={mousePress=cb(set),mouseMove=cb(function(e) if e.button==1 then set(e) end end)};return r
end
function S:select(delta)
    self:releaseAll()
    if self.w.clipEdit and not self.w:leaveClip() then return end
    local n=#self.w.project.tracks;if n>0 then self.w.selected=(self.w.selected-1+delta)%n+1;self.w.revision=self.w.revision+1 end
end
function S:barControls(content,y,maxBar)
    local w=self.w
    content[#content+1]=self:button('< bar',20,y,62,function() w.bar=math.max(0,w.bar-1);w.revision=w.revision+1 end)
    content[#content+1]=label('Bar '..(w.bar+1)..' / '..maxBar,90,y+4,120)
    content[#content+1]=self:button('bar >',205,y,62,function() w.bar=math.min(maxBar-1,w.bar+1);w.revision=w.revision+1 end)
    local velocity=Controls.slider(self,'velocity','Velocity',{min=0.1,max=1,unit='%',step=0.01},function() return w.velocity end,function(value) w.velocity=value end,292,y-6,180)
    content[#content+1]=velocity
end
local function choicesRange(first,last)
    local out={};for n=first,last do out[#out+1]={id=n,label=tostring(n)} end;return out
end
local function meters()
    local out={};for _,denominator in ipairs{1,2,4,8,16,32,64} do for numerator=1,32 do
        out[#out+1]={id=numerator..'/'..denominator,label=numerator..'/'..denominator}
    end end;return out
end
function S:newSong(content)
    local w=self.w
    self.songDraft=self.songDraft or {bpm=120,numerator=4,denominator=4,bars=8}
    local d=self.songDraft
    content[#content+1]=label('CREATE A NEW SONG',20,175,870,20,c.accent)
    content[#content+1]=label('Start with an empty piano part. Add melodic and drum parts on the Song page.',20,222,870,14)
    content[#content+1]=label('Undo immediately after creation restores the current arrangement.',20,252,870,12,c.muted)
    local tempo=Controls.slider(self,'newBpm','Tempo',{min=40,max=240,step=1},function() return d.bpm end,function(value) d.bpm=value end,20,310,270)
    content[#content+1]=tempo
    content[#content+1]=self:button('Meter: '..d.numerator..'/'..d.denominator..' v',320,316,200,function()
        Dropdown.open(self,meters(),d.numerator..'/'..d.denominator,function(id)
            local n,b=id:match('(%d+)/(%d+)');d.numerator=tonumber(n);d.denominator=tonumber(b);self.w.revision=self.w.revision+1
        end,320,350,390)
    end)
    content[#content+1]=self:button('Length: '..d.bars..' bars v',550,316,220,function()
        Dropdown.open(self,choicesRange(1,256),d.bars,function(value) d.bars=value;self.w.revision=self.w.revision+1 end,400,350,370)
    end)
    content[#content+1]=self:button('Create song',20,407,200,function() self.cb.newSong(d.bpm,d.numerator,d.denominator,d.bars) end)
    content[#content+1]=self:button('Back',240,407,140,function() self.w.page='song';self.w.revision=self.w.revision+1 end)
    local exercises=require('scripts.multiplayer.fetcher.procedural-synth.client.band-exercises')
    local entry=exercises.find(self.exerciseId) or exercises.entries[1]
    local setId=self.exerciseSet or entry.set;local soundSet=SoundSets.find(setId)
    content[#content+1]=label('BAND SOUND CHECKS / original editable four-bar exercises',20,467,870,16,c.accent)
    content[#content+1]=self:button(entry.name..' v',20,508,285,function()
        local choices={};for _,e in ipairs(exercises.entries) do choices[#choices+1]={id=e.id,label=e.name} end
        Dropdown.open(self,choices,entry.id,function(id) self.exerciseId=id;self.exerciseSet=nil;w.revision=w.revision+1 end,20,290,550)
    end)
    content[#content+1]=self:button((soundSet and soundSet.name or setId)..' v',320,508,335,function()
        local choices={};for _,e in ipairs(SoundSets.entries) do choices[#choices+1]={id=e.id,label=e.name} end
        Dropdown.open(self,choices,setId,function(id) self.exerciseSet=id;w.revision=w.revision+1 end,320,290,565)
    end)
    content[#content+1]=self:button('Open sound check',675,508,215,function() if self.cb.exercise then self.cb.exercise(entry.id,setId) end end)
    content[#content+1]=label(entry.description,20,553,880,12,c.muted)
    content[#content+1]=label('Opens a new unsaved project. Play song, cycle sound sets, or Focus selected to compare parts.',20,588,880,12,c.muted)
    content[#content+1]=label('Your current project uses Save / Keep recovery / Cancel before replacement. Undo restores it.',20,620,880,12,c.muted)
    content[#content+1]=label('Save stores your project on this character. Export MIDI writes a local .mid file.',20,657,880,12,c.muted)
end
function S:song(content)
    local w,p=self.w,self.w.project;local s=p.composition
    if p.timeline or w.song then content[#content+1]=self:button('Timing map >',550,157,175,function() self:openTiming() end) end
    if p.timeline then content[#content+1]=self:button('Arrange clips >',740,157,150,function() self:openArranger() end) end
    if not s then
        content[#content+1]=label(w.song and 'Imported MIDI song / timing map' or 'Create a song from scratch',20,185,870,20,c.accent)
        content[#content+1]=self:button('New Song',20,240,180,function() w.page='newsong';w.revision=w.revision+1 end)
        content[#content+1]=label('Imported MIDI parts remain editable on Piano. New Song creates an independent arrangement.',20,300,880,13,c.muted)
        return
    end
    content[#content+1]=label('SONG SETTINGS / '..s.numerator..'/'..s.denominator..' / '..s.bars..' bars',20,167,870,16,c.accent)
    content[#content+1]=self:button('Length: '..s.bars..' bars v',20,204,190,function()
        Dropdown.open(self,choicesRange(1,256),s.bars,function(value)
            w:setComposition{bars=value,loopStart=math.min(s.loopStart,value),loopEnd=s.loopEnd==s.bars and value or math.min(s.loopEnd,value)}
        end,20,237,380)
    end)
    content[#content+1]=self:button('Meter: '..s.numerator..'/'..s.denominator..' v',225,204,190,function()
        Dropdown.open(self,meters(),s.numerator..'/'..s.denominator,function(id)
            local n,d=id:match('(%d+)/(%d+)');w:setComposition{numerator=tonumber(n),denominator=tonumber(d)}
        end,225,237,380)
    end)
    content[#content+1]=self:button('Song loop',430,204,120,function() w:setComposition{loop=not s.loop} end,s.loop)
    content[#content+1]=self:button('From bar '..s.loopStart..' v',565,204,155,function()
        Dropdown.open(self,choicesRange(1,s.loopEnd),s.loopStart,function(value) w:setComposition{loopStart=value} end,500,237,380)
    end)
    content[#content+1]=self:button('To bar '..s.loopEnd..' v',735,204,155,function()
        Dropdown.open(self,choicesRange(s.loopStart,s.bars),s.loopEnd,function(value) w:setComposition{loopEnd=value} end,510,237,380)
    end)
    content[#content+1]=label('Play song uses these bounds. Shortening preserves later notes; extending reveals them again.',20,249,870,12,c.muted)
    content[#content+1]=label('Timing map adds tempo/meter changes. Notes keep quarter-note positions; each meter change starts a bar.',20,277,870,12,c.muted)
    local page=w.songPage or 0
    for row=1,8 do
        local index=page*8+row;local t=p.tracks[index]
        if t then
            local y=316+(row-1)*33
            content[#content+1]=self:button(index..'  '..t.name:sub(1,20),20,y,185,function() w.selected=index;w.revision=w.revision+1 end,w.selected==index)
            content[#content+1]=self:button('Rename',215,y,70,function() self:renameTrack(index) end)
            content[#content+1]=label(w:presetName(t),295,y+5,220,12)
            content[#content+1]=self:button('Notes',530,y,75,function() w.selected=index;w.base=math.floor(t.note/12)*12;w.page='piano';w.revision=w.revision+1 end)
            content[#content+1]=self:button('Sound',620,y,75,function() self.cb.sound(index) end)
            content[#content+1]=label((t.output.slot or 0)==0 and 'This keyboard' or p.band[t.output.slot].name,710,y+5,175,11,c.muted)
        end
    end
    content[#content+1]=self:button('+ Melodic part v',20,602,200,function()
        local choices={};for _,r in ipairs{'keys','bass','guitar','pad','strings','brass','reed','pipe','mallet','organ','lead','pluck'} do choices[#choices+1]={id=r,label=r} end
        Dropdown.open(self,choices,nil,function(role) w:addPart(role) end,20,385,390)
    end)
    content[#content+1]=self:button('+ Drum part v',235,602,200,function()
        local choices={};for _,r in ipairs{'kick','snare','hat','openhat','tom','pedalhat','rim','clap','crash','ride','ridebell','cowbell','tambourine','shaker','percussion'} do choices[#choices+1]={id=r,label=r} end
        Dropdown.open(self,choices,nil,function(role) w:addPart(role) end,235,385,390)
    end)
    self:pageSelector(content,'songPage','Parts',470,602,255)
    content[#content+1]=self:button('Route in Band',740,602,150,function() w.page='band';w.revision=w.revision+1 end)
    content[#content+1]=label('Each drum part has its own synth voice. Draw or record its hits in Notes. Save before Finish.',20,656,880,12,c.muted)
end
function S:openTiming()
    self:releaseAll();if self.w.clipEdit and not self.w:leaveClip() then return end
    self.w.page='timing';self.w.revision=self.w.revision+1
end
function S:timing(content)
    local w=self.w;local p=w:timingProject()
    if not p then content[#content+1]=label('Create or import a song first.',20,180,870,16,c.accent);return end
    local beat=w.timingBeat or 0
    local function position(value)
        w.timingBeat=value;w.timingBpm=math.max(40,math.min(240,60000000/Project.tempoAt(p,value)))
        w.timingNumerator,w.timingDenominator=Project.meterAt(p,value);w.revision=w.revision+1
    end
    w.timingBpm=w.timingBpm or math.max(40,math.min(240,60000000/Project.tempoAt(p,beat)))
    if not w.timingNumerator then w.timingNumerator,w.timingDenominator=Project.meterAt(p,beat) end
    content[#content+1]=self:button('< Song',20,163,110,function() w.page='song';w.revision=w.revision+1 end)
    content[#content+1]=label('TEMPO / METER MAP  |  Applying an edit stops the old playback clock.',150,169,740,14,c.accent)
    content[#content+1]=Controls.slider(self,'mapBeat','Quarter note (from 0)',{min=0,max=Project.maxSongBeats,step=.25},function() return w.timingBeat or 0 end,function(value) w.timingBeat=value end,20,211,270)
    content[#content+1]=self:button('Position by bar v',310,220,160,function()
        local choices={};local last=p.composition and p.composition.bars+1 or math.min(4096,Project.barAt(p,p.timeline.beats)+1)
        for bar=1,last do choices[#choices+1]={id=bar,label='Bar '..bar..' / Q '..string.format('%.4g',Project.barStart(p,bar))} end
        Dropdown.open(self,choices,Project.barAt(p,beat),function(bar) position(Project.barStart(p,bar)) end,310,252,500)
    end)
    local function apply(ok) if not ok then ui.showMessage('Choose a supported value or an existing point. The initial map point cannot be removed.') end end
    content[#content+1]=Controls.slider(self,'mapTempo','Tempo (BPM)',{min=40,max=240,step=1},function() return w.timingBpm end,function(value) w.timingBpm=value end,20,278,270)
    content[#content+1]=self:button('Set tempo',310,287,160,function() apply(w:editTempo(w.timingBeat or 0,w.timingBpm)) end)
    content[#content+1]=self:button('Remove tempo',485,287,160,function() apply(w:editTempo(w.timingBeat or 0,nil,true)) end)
    content[#content+1]=self:button('Meter: '..w.timingNumerator..'/'..w.timingDenominator..' v',20,352,270,function()
        Dropdown.open(self,meters(),w.timingNumerator..'/'..w.timingDenominator,function(id)
            local n,d=id:match('(%d+)/(%d+)');w.timingNumerator=tonumber(n);w.timingDenominator=tonumber(d);w.revision=w.revision+1
        end,20,384,450)
    end)
    content[#content+1]=self:button('Set meter',310,352,160,function() apply(w:editMeter(w.timingBeat or 0,w.timingNumerator,w.timingDenominator)) end)
    content[#content+1]=self:button('Remove meter',485,352,160,function() apply(w:editMeter(w.timingBeat or 0,nil,nil,true)) end)
    local tempoChoices,meterChoices={},{}
    for _,t in ipairs(p.timeline.tempos) do tempoChoices[#tempoChoices+1]={id=t.beat,label=string.format('Bar %.3g / Q %.5g / %.5g BPM',Project.barPosition(p,t.beat),t.beat,60000000/t.tempo)} end
    for _,m in ipairs(Project.meterMap(p)) do meterChoices[#meterChoices+1]={id=m.beat,label=string.format('Bar %d / Q %.5g / %d/%d',m.bar,m.beat,m.numerator,m.denominator)} end
    content[#content+1]=self:button('Tempo points: '..#tempoChoices..' v',20,415,410,function()
        Dropdown.open(self,tempoChoices,w.timingBeat,function(value)
            position(value)
        end,20,447,600)
    end)
    content[#content+1]=self:button('Meter points: '..#meterChoices..' v',475,415,410,function()
        Dropdown.open(self,meterChoices,w.timingBeat,function(value)
            position(value)
        end,290,447,600)
    end)
    for i=1,5 do
        content[#content+1]=label(tempoChoices[i] and tempoChoices[i].label or '',20,466+(i-1)*27,420,12)
        content[#content+1]=label(meterChoices[i] and meterChoices[i].label or '',475,466+(i-1)*27,410,12)
    end
    content[#content+1]=label('Pick any event in the scrollable lists to edit/remove it. Set adds or replaces a point at this position.',20,612,870,12,c.muted)
    content[#content+1]=label('Meters start a new bar; notes, clips and automation retain quarter-note positions. Undo restores timing.',20,639,870,12,c.muted)
    content[#content+1]=label('Shortening a song preserves later map points. Imported tempo values are retained; authored changes use 40-240 BPM.',20,666,870,11,c.muted)
end
function S:openArranger()
    self:releaseAll();if not self.w:leaveClip() then return end
    self.w.page='arrange';self.w.revision=self.w.revision+1
end
function S:arrange(content)
    local w,p=self.w,self.w.project;local index=w.selected;local t=p.tracks[index]
    local top=self.arrangeFocus and 55 or 166
    local first,last,looping=w:songLoop()
    local footer=self.height-103
    local function zoom(factor) self:zoomArrange(factor) end
    content[#content+1]=self:button('< time',20,top,65,function() w.arrangeBar=math.max(0,(w.arrangeBar or 0)-(w.arrangeBars or 8));w.revision=w.revision+1 end)
    content[#content+1]=label('From bar '..((w.arrangeBar or 0)+1),98,top+6,140,12,c.accent)
    content[#content+1]=self:button('time >',250,top,65,function() w.arrangeBar=(w.arrangeBar or 0)+(w.arrangeBars or 8);w.revision=w.revision+1 end)
    content[#content+1]=self:button((w.arrangeBars or 8)..' bars in view v',330,top,145,function()
        local choices={};for _,n in ipairs{1,2,4,8,16,32,64} do choices[#choices+1]={id=n,label=n..' bars'} end
        Dropdown.open(self,choices,w.arrangeBars or 8,function(id) w.arrangeBars=id;w.revision=w.revision+1 end,390,top+32,390)
    end)
    self:pageSelector(content,'arrangePage','Tracks',625,top,125)
    content[#content+1]=label(t and t.name or 'Select a track',20,top+46,210,13,c.accent)
    content[#content+1]=self:button('Zoom -',485,top,60,function() zoom(2) end)
    content[#content+1]=self:button('Zoom +',550,top,60,function() zoom(.5) end)
    content[#content+1]=self:button(self.arrangeFocus and 'Back [Esc]' or 'Expand',760,top,130,function() self:setArrangeFocus(not self.arrangeFocus) end)
    content[#content+1]=self:button(looping and 'Ruler loop: On' or 'Ruler loop: Off',20,(self.arrangeFocus and 181 or 292)-29,150,function() w:setSongLoop(first,last,not looping) end,looping)
    local id=w.arrangeClip or 1;local clips=t and t.arrangement and t.arrangement.clips or {};local clip=clips[id]
    content[#content+1]=self:button((clip and clip.name or 'Choose source clip')..' v',240,top+39,240,function()
        local choices={};for n,source in ipairs(clips) do choices[#choices+1]={id=n,label=source.name} end
        Dropdown.open(self,choices,id,function(value) w.arrangeClip=value;w.regionSelection={};w.regionIndex=nil;w.revision=w.revision+1 end,240,top+71,470)
    end)
    content[#content+1]=self:button('Edit source',495,top+39,110,function() if clip then self:releaseAll();w:editClip(index,id) end end)
    content[#content+1]=self:button('Capture pattern',620,top+39,125,function() self:releaseAll();w:capturePattern() end)
    content[#content+1]=self:button('+ Empty clip',760,top+74,130,function() if w:newClip(index) then w.revision=w.revision+1 end end)
    content[#content+1]=self:button('Delete source',760,top+39,130,function() w:deleteClip(index,id) end)
    if clip then
        local draft=clip.name
        local function rename() self.typing=false;if draft~=clip.name then w:setClip(index,id,{name=draft}) end end
        content[#content+1]=self:element{type=ui.TYPE.TextEdit,props={position=v(20,top+75),size=v(190,25),text=clip.name,textSize=12,textColor=c.text},events={
            textChanged=cb(function(text) draft=text:gsub('%c',''):sub(1,32) end),focusGain=cb(function() self.typing=true end),focusLoss=cb(rename),
            keyPress=cb(function(e) if e.code==input.KEY.Escape then self:key(e.code,true) elseif e.code==input.KEY.Enter or e.code==input.KEY.NP_Enter then rename() end end)}}
        content[#content+1]=self:button(string.format('Source: %.2g quarters v',clip.length/4),225,top+74,175,function()
            local choices={};local bar=4
            for n=1,math.floor(Project.maxSteps/bar) do choices[#choices+1]={id=n*bar,label=n..' quarters'} end
            Dropdown.open(self,choices,clip.length,function(length) w:setClip(index,id,{length=length}) end,225,top+106,430)
        end)
    end
    local selected=p.tracks[w.regionTrack or 0];local region=selected and selected.arrangement and selected.arrangement.regions[w.regionIndex or 0]
    content[#content+1]=label(region and string.format('Placement: bar %.2f, %.2f bars, %+d semitones',Project.barPosition(p,region.s/4),Project.barPosition(p,(region.s+region.l)/4)-Project.barPosition(p,region.s/4),region.transpose) or 'Click a MIDI region to open Piano, or empty space to place a clip.',420,top+80,410,11,c.muted)
    self.arranger=Arranger.new(self,content)
    content[#content+1]=self:button('Duplicate placement',20,footer,170,function() w:batchRegions('duplicate') end)
    content[#content+1]=self:button('Remove placement',205,footer,165,function() w:batchRegions('remove') end)
    content[#content+1]=self:button('Pitch -',390,footer,90,function() if region then w:batchRegions('pitch',-1) end end)
    content[#content+1]=self:button('Pitch +',495,footer,90,function() if region then w:batchRegions('pitch',1) end end)
    content[#content+1]=self:button('Mute placement',605,footer,140,function() if region then w:batchRegions('mute',not region.mute) end end,region and region.mute)
    content[#content+1]=self:button('Song settings',760,footer,130,function() w.page='song';w.revision=w.revision+1 end)
    content[#content+1]=self:button('Selection: '..#w:selectedRegions()..' / Tools v',20,footer+43,220,function()
        Dropdown.open(self,{{id='all',label='Select all placements (all tracks)'},{id='clear',label='Clear selection'},
            {id='left',label='Move selection one bar earlier'},{id='right',label='Move selection one bar later'}},nil,function(action)
            if action=='all' then w:selectAllRegions()
            elseif action=='clear' then w.regionSelection={};w.regionIndex=nil;w.revision=w.revision+1
            else w:moveRegions(action=='left' and -1 or 1) end
        end,20,355,540)
    end)
    content[#content+1]=self:button('Make unique',255,footer+43,135,function() w:batchRegions('unique') end)
    content[#content+1]=self:button('Copy source to v',405,footer+43,180,function()
        if not clip then return end
        local choices={};for n,track in ipairs(p.tracks) do if n~=index and track.edited then choices[#choices+1]={id=n,label=n..'  '..track.name} end end
        Dropdown.open(self,choices,nil,function(target) w:copyClip(index,id,target) end,400,355,490)
    end)
    if region then local source=selected.arrangement.clips[region.clip];local offsetTrack,offsetRegion=w.regionTrack,w.regionIndex
        content[#content+1]=Controls.slider(self,'regionOffset','Source offset (quarters)',{min=0,max=math.max(0,source.length/4-1/960),step=.0625},
            function() return (w.project.tracks[offsetTrack].arrangement.regions[offsetRegion].offset or 0)/4 end,function(value) w:changeRegion(offsetTrack,offsetRegion,{offset=value*4}) end,605,footer+36,285)
    end
    content[#content+1]=label('Placement edge repeats/trims the source. Piano > Source length enlarges it. Ctrl-wheel: zoom; Shift-click: select; Ctrl+A/D, Delete.',20,footer+87,self.width-45,10,c.muted)
end
function S:automation(content)
    local w,p=self.w,self.w.project;local t=p.tracks[w.selected]
    if not t then content[#content+1]=label('Add a part on Song or Mixer first.',20,175,880,16,c.accent);return end
    local name=w.automationName or 'cutoff';local spec=Project.automationSpecs[name]
    local names={trackLevel='Track fader',delaySend='Delay send',reverbSend='Reverb send',stringMute='Palm mute',stringDecay='Muted / string decay',stringDamping='Muted / string tone',
        stringLegato='String connect mode',stringSlideTime='Slide time',stringLayout='String voices / tuning',stringSelect='String selection',stringArticulation='String articulation',pickAttack='Pick attack',pickDecay='Pick decay',
        stringResonance='String resonance',pickPitch='Pick pitch',pickVariation='Pick variation',pickDirection='Pick direction',parallelMix='Parallel blend',parallelClean='Clean layer',parallelDirty='Dirty layer',
        parallelNoise='Following noise',parallelDrive='Parallel drive',parallelShape='Parallel shape',parallelComb='Comb amount',
        parallelDelay='Comb delay',parallelFeedback='Comb feedback',parallelRate='Comb rate',parallelDepth='Comb depth',parallelLift='Quiet-signal lift'}
    local title=names[name] or name
    local step=w.automationStep or 0;w.automationDraft=w.automationDraft or w:automationValue(w.selected,name,step)
    content[#content+1]=self:button(t.name..' v',20,163,225,function()
        local choices={};for n,track in ipairs(p.tracks) do choices[#choices+1]={id=n,label=n..'  '..track.name} end
        Dropdown.open(self,choices,w.selected,function(index) w:endAutomationWrite();w.selected=index;w.automationDraft=nil;w.automationPoint=nil;w.revision=w.revision+1 end,20,196,480)
    end)
    content[#content+1]=self:button(title..' v',260,163,225,function()
        local choices={};for _,key in ipairs(Project.automationOrder) do choices[#choices+1]={id=key,label=names[key] or key} end
        Dropdown.open(self,choices,name,function(key) w:endAutomationWrite();w.automationName=key;w.automationDraft=nil;w.automationPoint=nil;w.revision=w.revision+1 end,260,196,480)
    end)
    content[#content+1]=self:button('Import MIDI controls',500,163,185,function() w:importControls(w.selected) end)
    content[#content+1]=self:button('Follow programs',700,163,185,function() w:followPrograms(w.selected,not t.followPrograms) end,t.followPrograms)
    if name=='stringLegato' then content[#content+1]=label('0 Off | 1 Legato | 2 Picked; Voices/tuning sets strings.',500,197,390,10,c.muted)
    elseif name=='stringLayout' then content[#content+1]=label('0 Mono | 1 E | 2 Drop D | 3 Drop C | 4 Seven | 5 Bass | 6 Five',500,197,390,10,c.muted)
    elseif name=='stringSelect' then content[#content+1]=label('0 Auto | 1-7 strings from lowest to highest; applies on attack.',500,197,390,10,c.muted)
    elseif name=='stringArticulation' then content[#content+1]=label('0 Patch | 1 Open | 2 Palm/short | 3 Dead/ghost',500,197,390,10,c.muted)
    elseif name=='parallelShape' then content[#content+1]=label('0 Soft | 1 Hard | 2 Fold | 3 Rectify',500,197,390,10,c.muted)
    elseif name=='pickDirection' then content[#content+1]=label('0 Down | 1 Up | 2 Alternate',500,197,390,10,c.muted) end
    content[#content+1]=Controls.slider(self,'automationValue',title,spec,function() return w.automationDraft end,function(value)
        w.automationDraft=value;if w.automationWriting then
            if name=='trackLevel' then w:setTrack(w.selected,'level',value)
            elseif name=='delaySend' or name=='reverbSend' then w:setMixer(w.selected,name,value)
            else w:recordAutomation(w.selected,name,value) end
        end
    end,20,206,360)
    content[#content+1]=self:button(w.automationLinear==false and 'Step' or 'Linear',400,215,110,function() w.automationLinear=not (w.automationLinear~=false);w.revision=w.revision+1 end)
    content[#content+1]=self:button(w.automationWriting and 'End write' or 'Write while playing',525,215,175,function()
        if w.automationWriting then w:endAutomationWrite() else w:beginAutomationWrite() end;w.revision=w.revision+1
    end,w.automationWriting)
    content[#content+1]=self:button('Add / update point',715,215,170,function()
        w:setAutomation(w.selected,name,w.automationStep or 0,w.automationDraft,w.automationLinear~=false);w.revision=w.revision+1
    end)
    local start=w.automationStart or 0;local steps=w.automationSteps or 64
    content[#content+1]=self:button('< time',20,263,75,function() w.automationStart=math.max(0,start-steps);w.revision=w.revision+1 end)
    content[#content+1]=self:button('time >',105,263,75,function() w.automationStart=math.min(Project.maxSongBeats*4-steps,start+steps);w.revision=w.revision+1 end)
    content[#content+1]=self:button(steps/16 ..' x 4/4 bars v',195,263,155,function()
        local choices={};for _,n in ipairs{16,32,64,128,256} do choices[#choices+1]={id=n,label=n/16 ..' x 4/4 bars'} end
        Dropdown.open(self,choices,steps,function(n) w.automationSteps=n;w.revision=w.revision+1 end,195,296,390)
    end)
    content[#content+1]=label(string.format('Quarter notes %.2f - %.2f | %s',start/4,(start+steps)/4,name),370,270,self.width-400,12,c.accent)
    self.automationRoll=AutomationRoll.new(self,content)
    content[#content+1]=label(string.format('%.4g',spec.max),20,304,52,12,c.muted)
    content[#content+1]=label(string.format('%.4g',spec.min),20,304+self.automationRoll.height-18,52,12,c.muted)
    local footer=self.height-157
    content[#content+1]=Controls.slider(self,'automationTime','Point at quarter note',{min=0,max=Project.maxSongBeats,step=.0625},function() return (w.automationStep or 0)/4 end,function(value) w.automationStep=value*4 end,20,footer,340)
    content[#content+1]=self:button('Delete selected',385,footer+9,160,function()
        if w.automationPoint then w:setAutomation(w.selected,name,w.automationPoint,nil,false,true);w.automationPoint=nil;w.revision=w.revision+1 end
    end)
    content[#content+1]=self:button('Back to Piano',565,footer+9,155,function() w:endAutomationWrite();w.page='piano';w.revision=w.revision+1 end)
    content[#content+1]=label('Click adds; drag a point moves it; right-click deletes. Time snaps to 1/64 notes. Undo restores edits.',20,self.height-91,self.width-50,12,c.muted)
    content[#content+1]=label('Write captures slider changes at the native playhead as one take. End write applies the take at the next bar.',20,self.height-64,self.width-50,12,c.muted)
    content[#content+1]=label('Import MIDI controls replaces performance lanes. Program changes use sound-set families; sample parts keep their sample.',20,self.height-37,self.width-50,11,c.muted)
end
function S:mixer(content)
    local w,p=self.w,self.w.project
    local page=w.mixerPage or 0
    content[#content+1]=self:button('<',20,150,28,function() w:cycleSoundSet(-1) end)
    content[#content+1]=self:button('Sound set: '..w:soundSetName()..' v',55,150,300,function()
        local choices={};for _,s in ipairs(SoundSets.entries) do choices[#choices+1]={id=s.id,label=s.name} end
        Dropdown.open(self,choices,p.soundSet,function(id) w:applySoundSet(id) end,55,181,590)
    end)
    content[#content+1]=self:button('>',362,150,28,function() w:cycleSoundSet(1) end)
    content[#content+1]=self:button(w.automationWriting and 'End Auto write' or 'Write mix to Auto',410,150,190,function()
        if w.automationWriting then w:endAutomationWrite() else w:beginAutomationWrite() end;w.revision=w.revision+1
    end,w.automationWriting)
    content[#content+1]=self:button(w.auditionTrack and 'Full mix (end focus)' or 'Focus selected (local)',610,150,275,function() w:setAudition(w.auditionTrack and 0 or w.selected) end,w.auditionTrack~=nil)
    content[#content+1]=label('PART / TRACK',28,183,240,10,c.muted)
    content[#content+1]=label('SAVED SOUND',295,183,225,10,c.muted)
    content[#content+1]=label('LEVEL',554,183,90,10,c.muted)
    self.meters={}
    for row=1,8 do
        local index=page*8+row;local t=p.tracks[index]
        if t then
            local y=210+(row-1)*43
            content[#content+1]=self:button(index..'  '..t.name:sub(1,30),20,y,265,function() w.selected=index;if w.auditionTrack then w:setAudition(index) end;w.revision=w.revision+1 end,index==w.selected)
            content[#content+1]=self:button('<',294,y,24,function() w:cyclePreset(index,-1) end)
            content[#content+1]=self:button(w:presetName(t)..' v',326,y,173,function()
                local choices={};for _,p in ipairs(w.catalog) do choices[#choices+1]={id=p.id,label=p.name,search=p.name..' '..(p.bank or '')..' '..(p.role or '')} end
                Dropdown.open(self,choices,t.presetId,function(id) w:preset(index,id) end,294,math.min(y+29,290),590)
            end)
            content[#content+1]=self:button('>',505,y,24,function() w:cyclePreset(index,1) end)
            content[#content+1]=self:slider(546,y+5,94,t.level,function(value) w:setTrack(index,'level',value) end,function() return t.level end)
            content[#content+1]=self:button('M',650,y,30,function() w:setTrack(index,'mute',not t.mute) end,t.mute)
            content[#content+1]=self:button('S',686,y,30,function() w:setTrack(index,'solo',not t.solo) end,t.solo)
            content[#content+1]=self:button('Sound',726,y,57,function() self.cb.sound(index) end)
            content[#content+1]=self:button('Mix',790,y,45,function() w.selected=index;w.page='channel';w.revision=w.revision+1 end)
            content[#content+1]=self:button('Del',843,y,42,function() w:remove(index) end)
            local meter=self:element(rect(295,y+31,1,3,c.accent));content[#content+1]=meter;self.meters[index]=meter
            local text=self:element(label('',546,y+29,340,10,c.muted));self.meterLabels[index]=text;content[#content+1]=text
        end
    end
    content[#content+1]=self:button('+ Piano clip',20,578,120,function() if w:add('piano') then w.page='piano' end end)
    content[#content+1]=self:button('+ Drum lane',150,578,120,function() if w:add('drum') then w.page='drums' end end)
    content[#content+1]=label('MASTER',302,582,72,12,c.muted)
    content[#content+1]=self:slider(380,584,190,p.master,function(value) w:setMaster(value) end,function() return p.master end)
    content[#content+1]=self:button('Master Mix',578,578,100,function() w.busSlot=0;w.page='bus';w.revision=w.revision+1 end)
    self:pageSelector(content,'mixerPage','Tracks',690,578,195)
    local t=p.tracks[w.selected]
    content[#content+1]=self:button('Rename track',20,614,155,function() if t then self:renameTrack(w.selected) end end)
    content[#content+1]=label(t and ('Selected: '..t.name) or 'Select a track to edit its name.',195,623,320,14,c.accent)
    content[#content+1]=self:button('Duplicate track',530,614,160,function() if t then w:duplicateTrack(w.selected) end end)
    content[#content+1]=self:button('Delay / Reverb',705,614,180,function() w.page='returns';w.revision=w.revision+1 end)
    self:addMasterMeter(content,650)
end
function S:band(content)
    local w,p=self.w,self.w.project;local page=w.bandPage or 0
    content[#content+1]=label('BAND MEMBERS / INSTRUMENTS & PERFORMERS',20,158,500,13,c.accent)
    content[#content+1]=label('TRACK OUTPUTS',550,158,145,13,c.accent)
    content[#content+1]=self:button('Match GM models',700,174,190,function() self:releaseAll();w:matchStageInstruments() end)
    content[#content+1]=label('Name                 Instrument                     Level        Mute',20,181,510,10,c.muted)
    local function update(slot,key,value)
        local old=p.band[slot];local m={name=old.name,target=old.target,level=old.level,mute=old.mute};m[key]=value
        return w:setMember(slot,m)
    end
    local function instrumentChoices()
        local choices={}
        for id in pairs(Project.instruments) do choices[#choices+1]={id=id,label=Project.instrumentNames[id] or id} end
        table.sort(choices,function(a,b) return a.label<b.label end)
        return choices
    end
    local function chooseInstrument(y,selected,choose)
        Dropdown.open(self,instrumentChoices(),selected,choose,128,math.min(y+29,290),395)
    end
    for row=1,8 do
        local slot=(w.memberPage or 0)*8+row;local m=p.band[slot]
        local y=205+(row-1)*42
        local name=self:element{type=ui.TYPE.TextEdit,props={position=v(20,y),size=v(98,27),text=m.name,textSize=11,textColor=c.text},
            events={textChanged=cb(function(text) update(slot,'name',text:gsub('%c',''):sub(1,48)) end),
                focusGain=cb(function() self.typing=true end),focusLoss=cb(function() self.typing=false end)}}
        content[#content+1]=name
        local target=m.target
        local instrument=target and (Project.instrumentNames[target.instrument] or target.instrument)
        local title=target and (target.kind=='npc' and 'NPC / '..instrument or
            target.kind=='player' and 'Player / '..instrument or 'Keyboard #'..target.mpNum)
        content[#content+1]=self:button((title or 'Bind performer')..' v',128,y,180,function()
            local choices,targets,seen={{id=0,label='Unbound (silent)'}},{},{}
            local selected=target and Project.targetKey(target) or 0
            if target and target.kind=='npc' then
                choices[#choices+1]={id=-2,label='Dismiss this owned NPC'}
                selected=target.instrument
                for _,entry in ipairs(instrumentChoices()) do choices[#choices+1]=entry end
            else
                if not target then choices[#choices+1]={id=-1,label='Hire an NPC and choose its instrument'} end
                for _,member in ipairs(p.band) do
                    if member.target and member.target.kind=='npc' then seen[member.target.refId]=true end
                end
                for _,entry in ipairs(w.cb.instruments and w.cb.instruments() or {}) do
                    local t=entry.target
                    if t.kind~='npc' or not seen[t.refId] then
                        local id=t.kind=='npc' and t.refId or entry.id
                        local name=t.kind=='npc' and 'Owned NPC #'..t.mpNum or entry.label
                        choices[#choices+1]={id=id,label=name};targets[id]=t
                        if t.kind=='npc' then seen[t.refId]=true end
                    end
                end
            end
            Dropdown.open(self,choices,selected,function(id)
                if not w:bandEditable() then return end
                if id==-1 then
                    chooseInstrument(y,nil,function(instrument) w:setupNpcBand(true,nil,false,slot,instrument) end)
                    return
                end
                if id==-2 then if w.cb.dismiss then w.cb.dismiss(slot) end;return end
                local function bind(t,instrument)
                    if update(slot,'target',{kind='npc',mpNum=t.mpNum,refId=t.refId,instrument=instrument}) then
                        w.revision=w.revision+1
                    end
                end
                if target and target.kind=='npc' and Project.instruments[id] then bind(target,id)
                elseif targets[id] and targets[id].kind=='npc' then
                    chooseInstrument(y,nil,function(instrument) bind(targets[id],instrument) end)
                elseif update(slot,'target',targets[id]) then w.revision=w.revision+1 end
            end,128,math.min(y+29,290),575)
        end)
        content[#content+1]=self:slider(320,y+6,110,m.level,function(value) update(slot,'level',value) end)
        content[#content+1]=self:button('M',440,y,32,function() update(slot,'mute',not m.mute);w.revision=w.revision+1 end,m.mute)
        content[#content+1]=self:button('Mix',478,y,47,function() w.busSlot=slot;w.page='bus';w.revision=w.revision+1 end)
        if m.target and m.target.kind=='player' then content[#content+1]=self:button('Invite',445,y+27,70,function() if w.cb.invite then w.cb.invite(slot) end end) end
        local status=w.cb.bandStatus and w.cb.bandStatus(slot) or 'Unbound'
        content[#content+1]=label(status,130,y+27,300,10,status=='Ready' and c.accent or c.muted)
        local index=page*8+row;local track=p.tracks[index]
        if track then
            content[#content+1]=self:button(index..'  '..track.name:sub(1,18),550,y,165,function() w.selected=index;w.revision=w.revision+1 end,w.selected==index)
            local output=track.output.slot or 0
            local title=output==0 and 'This keyboard' or p.band[output].name
            content[#content+1]=self:button(title..' v',725,y,168,function()
                local choices={{id=0,label='This keyboard'}}
                for n,member in ipairs(p.band) do
                    if member.target then
                        local instrument=member.target and (Project.instrumentNames[member.target.instrument] or member.target.instrument)
                        local suffix=instrument and ' / '..instrument or ''
                        choices[#choices+1]={id=n,label=n..'. '..member.name..suffix}
                    end
                end
                for n,member in ipairs(p.band) do
                    if not member.target then choices[#choices+1]={id=n,label=n..'. '..member.name..' / unbound'} end
                end
                Dropdown.open(self,choices,output,function(id) w:setOutput(index,id) end,520,math.min(y+29,290),380)
            end)
        end
    end
    self:pageSelector(content,'memberPage','Members',20,566,265)
    content[#content+1]=self:button('Layout: '..(p.stageLayout=='seated' and 'Seated' or 'Standing')..' v',295,566,235,function()
        Dropdown.open(self,{{id='standing',label='Standing grid'},{id='seated',label='Seated keyboard / cello NPCs'}},p.stageLayout or 'standing',function(layout) w:setStageLayout(layout) end,280,250,400)
    end)
    self:pageSelector(content,'bandPage','Tracks',550,566,305)
    content[#content+1]=self:button('Refresh instruments',20,610,175,function() if w.cb.refreshBand then w.cb.refreshBand() end;w.revision=w.revision+1 end)
    local setup=w:manualBand() and 'Stage current lineup' or ('Auto NPC band ('..#p.tracks..' parts)')
    content[#content+1]=self:button(w.bandSetup and 'Setting up NPCs...' or setup,205,610,270,function() self:releaseAll();w:setupNpcBand(false) end)
    content[#content+1]=self:button('Formation',485,610,155,function() w.page='formation';w.revision=w.revision+1 end)
    local selectedIndex=w.selected;local selected=p.tracks[selectedIndex]
    local instrument=selected and (selected.instrument or Project.instrumentFor(selected.kind=='drum' and 'percussion' or selected.sourceRole))
    content[#content+1]=self:button('Part '..w.selected..': '..(Project.instrumentNames[instrument] or instrument or 'Choose part')..' v',650,610,240,function()
        if not selected then return end
        Dropdown.open(self,instrumentChoices(),instrument,function(name) w:setStageInstrument(selectedIndex,name) end,490,260,400)
    end)
    content[#content+1]=self:button('Auto routing: '..(p.autoBand and 'On' or 'Off'),20,645,175,function() w:setAutoBand(not p.autoBand) end)
    content[#content+1]=self:button('Leader plays: '..(p.leaderPlays~=false and 'On' or 'Off'),205,645,175,function() w:setLeaderPlays(p.leaderPlays==false) end)
    content[#content+1]=self:button('Conduct: '..(p.conductor and 'On' or 'Off'),390,645,130,function() w:setConductor(not p.conductor) end,p.conductor==true)
    content[#content+1]=self:button('Remove owned NPCs',530,645,150,function() self:releaseAll();w:setupNpcBand(false,nil,true) end)
    content[#content+1]=self:button('Listening',690,645,95,function() self:releaseAll();if self.cb.listening then self.cb.listening() end end)
    content[#content+1]=self:button('Pose tuner',795,645,95,function() self:releaseAll();if self.cb.tunePose then
        local name=p.stageLayout=='seated' and (instrument=='keyboard' or instrument=='cello') and instrument..'_seated' or instrument or 'lute'
        self.cb.tunePose(name)
    end end)
    content[#content+1]=label('Manual bindings keep track outputs. Auto routing On rebuilds them. Save stores the lineup and formation with the project.',20,675,880,11,c.muted)
end
local function db(value) return value>0.00001 and string.format('%.1f',20*math.log(value)/math.log(10)) or '-inf' end
function S:addMasterMeter(content,y)
    local text=self:element(label('',20,y,890,12,c.accent));self.meterLabels[0]=text;content[#content+1]=text
end
function S:channel(content)
    local w=self.w;local bus=w.page=='bus';local slot=w.busSlot or 0;local t=w.project.tracks[w.selected]
    if bus then
        content[#content+1]=label(slot==0 and 'SONG MASTER / EQ + COMPRESSOR' or ('MEMBER MIX / '..w.project.band[slot].name),20,174,670,16,c.accent)
        content[#content+1]=self:button(slot==0 and 'Back to mixer' or 'Back to Band',710,169,175,function() w.page=slot==0 and 'mixer' or 'band';w.revision=w.revision+1 end)
    else
        content[#content+1]=self:button('< track',20,169,75,function() self:select(-1) end)
        content[#content+1]=label(t and ('MIX / '..t.name) or 'Select a track in Mixer',110,174,470,16,c.accent)
        content[#content+1]=self:button('track >',610,169,75,function() self:select(1) end)
        content[#content+1]=self:button('Back to mixer',710,169,175,function() w.page='mixer';w.revision=w.revision+1 end)
        if not t then return end
    end
    local function get() return bus and (slot==0 and w.project.masterMixer or w.project.band[slot].mixer) or t.mixer end
    local function set(key,value) if bus then return w:setBusMixer(slot,key,value) else return w:setMixer(w.selected,key,value) end end
    local m=get()
    for n,entry in ipairs{{'EQ','eqEnabled',20},{'Compressor','compEnabled',475}} do
        local title,key,x=entry[1],entry[2],entry[3]
        content[#content+1]=label(title,x,218,260,18,c.accent)
        content[#content+1]=self:button(m[key]==1 and 'On' or 'Bypassed',x+290,212,120,function()
            set(key,1-m[key]);w.revision=w.revision+1
        end,m[key]==1)
    end
    local controls={
        {'highpass','High-pass (Hz)',20,260,'Hz',true,1}, {'bass','Bass shelf / 120 Hz (dB)',20,321,'dB',false,0.1},
        {'mid','Mid bell (dB)',20,382,'dB',false,0.1}, {'midFrequency','Mid frequency (Hz)',20,443,'Hz',true,10},
        {'treble','Treble shelf / 6 kHz (dB)',20,504,'dB',false,0.1},
        {'threshold','Threshold (dB)',475,260,'dB',false,0.1}, {'ratio','Ratio',475,321,'',true,0.1},
        {'attack','Attack (ms)',475,382,'ms',true,0.1}, {'release','Release (ms)',475,443,'ms',true,1},
        {'makeup','Makeup gain (dB)',475,504,'dB',false,0.1}}
    for _,entry in ipairs(controls) do
        local key,title,x,y,unit,log,step=entry[1],entry[2],entry[3],entry[4],entry[5],entry[6],entry[7];local spec=Project.mixerSpecs[key]
        content[#content+1]=Controls.slider(self,'mix:'..key,title,{min=spec[1],max=spec[2],unit=unit,log=log,step=step},
            function() return get()[key] end,function(value) set(key,value) end,x,y,410)
    end
    local text=self:element(label('',20,552,865,14,c.accent));if bus then self.busMeter={element=text,slot=w.busSlot or 0} else self.meterLabels[w.selected]=text end;content[#content+1]=text
    if bus then
        content[#content+1]=Controls.slider(self,'bus:level',slot==0 and 'Master level' or 'Member level',{min=0,max=1,unit='%',step=.01},
            function() return slot==0 and w.project.master or w.project.band[slot].level end,
            function(value) if slot==0 then w:setMaster(value) else local m=w.project.band[slot];w:setMember(slot,{name=m.name,target=m.target,mute=m.mute,level=value,mixer=m.mixer}) end end,20,603,410)
        content[#content+1]=label(slot==0 and 'All band outputs; linked compression preserves their world positions.' or 'All tracks and effect returns routed to this member are processed together.',20,669,880,11,c.muted)
    else
    for n,key in ipairs{'delaySend','reverbSend'} do
        content[#content+1]=Controls.slider(self,'send:'..key,n==1 and 'Delay send' or 'Reverb send',{min=0,max=1,unit='%',step=0.01},
            function() return t.mixer[key] end,function(value) w:setMixer(w.selected,key,value) end,20+(n-1)*455,603,265)
    end
    content[#content+1]=self:button(w.automationWriting and 'End write' or 'Write sends',320,609,125,function()
        if w.automationWriting then w:endAutomationWrite() else w:beginAutomationWrite() end;w.revision=w.revision+1
    end,w.automationWriting)
    content[#content+1]=self:button('Returns',775,609,110,function() w.page='returns';w.revision=w.revision+1 end)
    content[#content+1]=label('Bypass preserves settings. Peak / RMS are dBFS; GR shows compressor reduction in dB.',20,658,890,10,c.muted)
    self:addMasterMeter(content,576)
    end
end

function S:returns(content)
    local w=self.w;local e=w.project.effects
    content[#content+1]=label('SHARED DELAY / REVERB',20,174,570,18,c.accent)
    content[#content+1]=self:button('Back to mixer',710,169,175,function() w.page='mixer';w.revision=w.revision+1 end)
    for n,key in ipairs{'delayEnabled','reverbEnabled'} do
        local x=20+(n-1)*455
        content[#content+1]=label(n==1 and 'DELAY' or 'REVERB',x,220,265,18,c.accent)
        content[#content+1]=self:button(e[key]==1 and 'On' or 'Bypassed',x+290,214,120,function() w:setEffect(key,1-e[key]);w.revision=w.revision+1 end)
    end
    local controls={{'delayTime','Time (ms)',20,270,'ms',true,1},{'delayFeedback','Feedback',20,350,'%',false,0.01},
        {'delayReturn','Return level',20,430,'%',false,0.01},{'reverbDecay','Decay (seconds)',475,270,'s',true,0.05},
        {'reverbDamping','Damping (Hz)',475,350,'Hz',true,10},{'reverbReturn','Return level',475,430,'%',false,0.01}}
    for _,entry in ipairs(controls) do
        local key,title,x,y,unit,log,step=entry[1],entry[2],entry[3],entry[4],entry[5],entry[6],entry[7];local spec=Project.effectsSpecs[key]
        -- The shared numeric control displays seconds as milliseconds.
        if key=='reverbDecay' then title='Decay (ms)' end
        content[#content+1]=Controls.slider(self,'return:'..key,title,{min=spec[1],max=spec[2],unit=unit,log=log,step=step},
            function() return w.project.effects[key] end,function(value) w:setEffect(key,value) end,x,y,410)
    end
    content[#content+1]=label('Set sends with Mix on each track. Each physical output has its own delay and reverb tails.',20,535,890,13,c.muted)
    content[#content+1]=label('Dry tracks + returns > member EQ/comp/level > linked master EQ/comp/level > limiter',20,567,890,13,c.muted)
    content[#content+1]=label('Stop fades and clears effect tails. Delay time changes glide in pitch.',20,600,890,12,c.muted)
    self.returnMeter=self:element(label('',20,626,890,13,c.accent));content[#content+1]=self.returnMeter
    self:addMasterMeter(content,650)
end
function S:setPianoFocus(active)
    self.pianoFocus=active;self.window.expanded=active
    self.window.restoreExpanded=active and function() self:setPianoFocus(false) end or nil
    self.window:bounds();self.window.changed=true;self.w.revision=self.w.revision+1
end
function S:piano(content)
    local w,p=self.w,self.w.project;local t=p.tracks[w.selected]
    local top=self.pianoFocus and 50 or 169;local tools=top+38
    content[#content+1]=self:button('< track',20,top,70,function() self:select(-1) end)
    local source=w:clipSource()
    content[#content+1]=label(source and (t.name..' / '..source.name) or t and t.name or 'No track selected',104,top+5,self.width-600,15,c.accent)
    content[#content+1]=self:button('Rename',self.width-480,top,100,function() if t then self:renameTrack(w.selected) end end)
    content[#content+1]=self:button('track >',self.width-365,top,70,function() self:select(1) end)
    content[#content+1]=self:button('+ Piano',self.width-280,top,86,function() if p.composition then w:addPart('keys') else w:add('piano') end end)
    content[#content+1]=self:button(source and 'Arrange clips' or 'Make clip',self.width-185,top,140,function()
        self:releaseAll();if source then self:openArranger() elseif w:captureClip(w.selected) then self:openArranger() end
    end)
    if not t then return end
    if t.kind=='drum' then content[#content+1]=label('Choose a piano or MIDI track, or use the Drums page for this lane.',20,250,880,15,c.muted);return end
    local snapNames={[0]='Off',[0.25]='1/64',[0.5]='1/32',[1]='1/16',[2]='1/8',[4]='1/4'}
    content[#content+1]=self:button('Snap: '..snapNames[w.snap],20,tools,110,function()
        local values={0.25,0.5,1,2,4,0};local at=1;for n,q in ipairs(values) do if q==w.snap then at=n end end
        w.snap=values[at%#values+1];w.revision=w.revision+1
    end)
    content[#content+1]=self:button('Zoom -',140,tools,78,function() self:zoomRoll(2) end)
    content[#content+1]=self:button('Zoom +',228,tools,78,function() self:zoomRoll(0.5) end)
    if t.kind=='midi' and not source then content[#content+1]=self:button(p.composition and 'Song part' or t.edited and 'Edited MIDI' or 'Edit MIDI',self.width-195,tools,150,function() w:convertPart(w.selected) end,t.edited~=nil) end
    content[#content+1]=self:button(self.pianoFocus and 'Back to Piano [Esc]' or 'Expand editor',self.width-370,tools,165,function() self:setPianoFocus(not self.pianoFocus) end)
    self.roll=PianoRoll.new(self,content)
    local roll=self.roll;local footer=self.height-137
    content[#content+1]=self:button('Guitar / bass tools',320,tools,140,function() self:releaseAll();w:openGuitarTools() end)
    content[#content+1]=self:button('Fit clips',470,tools,90,function() w:fitClipLoop() end)
    for row=0,roll.rows-1 do content[#content+1]=label(pitch(roll.base+roll.rows-1-row),20,roll.y+row*roll.rh+3,52,12,c.muted) end
    self.playhead=self:element(rect(76,roll.y,2,roll.height,c.accent));content[#content+1]=self.playhead
    content[#content+1]=self:button('Oct -',20,footer,62,function() w.base=math.max(0,roll.base-12);w.revision=w.revision+1 end)
    content[#content+1]=self:button('Oct +',90,footer,62,function() w.base=math.min(128-roll.rows,roll.base+12);w.revision=w.revision+1 end)
    content[#content+1]=self:button('< time',175,footer,70,function() self.roll:pan(-roll.steps) end)
    content[#content+1]=self:button('time >',255,footer,70,function() self.roll:pan(roll.steps) end)
    content[#content+1]=self:button('Len -',347,footer,57,function() w.noteLength=math.max(0.25,w.noteLength-(w.snap>0 and w.snap or 0.25));w.revision=w.revision+1 end)
    content[#content+1]=label(string.format('%.2g steps',w.noteLength),412,footer+5,95)
    content[#content+1]=self:button('Len +',510,footer,57,function() w.noteLength=math.min(256,w.noteLength+(w.snap>0 and w.snap or 0.25));w.revision=w.revision+1 end)
    local function velocity()
        local id=w:selectedNotes(w.selected)[1];return id and w:noteData(w.selected)[id].v or w.velocity
    end
    local velocityControl,refreshVelocity=Controls.slider(self,'noteVelocity','Velocity',{min=0.01,max=1,unit='%',step=0.01},velocity,function(value)
        w.velocity=value;if #w:selectedNotes(w.selected)>0 then w:editSelected(w.selected,{velocity=value},'note:velocity:'..w.selected,true) end
    end,self.width-330,footer-8,285)
    self.noteVelocityRefresh=refreshVelocity;content[#content+1]=velocityControl
    for n,entry in ipairs{{'Select all',function() w:selectAllNotes(w.selected);self.roll:draw() end},
        {'Copy',function() w:copyNotes(w.selected) end},{'Paste',function() w:pasteNotes(w.selected,self.roll.start) end},
        {'Duplicate',function() w:duplicateNotes(w.selected) end},{'Delete',function() w:deleteNotes(w.selected) end}} do
        content[#content+1]=self:button(entry[1],20+(n-1)*116,self.height-93,106,entry[2])
    end
    content[#content+1]=self:button(w.recording and 'RECORDING' or 'Record',self.width-330,self.height-93,100,function()
        if w.recording then w:endTake(false) else if self.roll then self.roll:finish(false) end;w:startTake(w.selected) end
    end,w.recording~=nil)
    content[#content+1]=self:button('Keep',self.width-220,self.height-93,80,function() w:endTake(false) end)
    content[#content+1]=self:button('Cancel',self.width-130,self.height-93,85,function() w:endTake(true) end)
    content[#content+1]=self:button('Keyboard / setup',self.width-330,self.height-56,135,function() w.page='record';w.revision=w.revision+1 end)
    if w.recorder then content[#content+1]=self:button(w.recorder.settings.recordClick and 'Record click: On' or 'Record click: Off',self.width-185,self.height-56,140,function() w.recorder:set('recordClick',not w.recorder.settings.recordClick) end,w.recorder.settings.recordClick) end
    if source then
        local index,id=w.clipEdit.track,w.clipEdit.clip
        content[#content+1]=self:button(string.format('Source length: %.3g quarters v',source.length/4),20,self.height-56,225,function()
            local choices={};for n=1,Project.maxSteps/4 do choices[#choices+1]={id=n*4,label=n..' quarter notes'} end
            Dropdown.open(self,choices,source.length,function(length) w:setClip(index,id,{length=length}) end,20,math.max(50,self.height-400),420)
        end)
        content[#content+1]=self:button('Use placement length',255,self.height-56,200,function() w:fitClipToPlacement(index,id) end)
    else content[#content+1]=label(t.kind=='midi' and not t.edited and 'Read only: use Edit MIDI first.' or 'Right-click deletes. Drag moves; edge resizes.',195,self.height-51,self.width-575,11,c.muted) end
    if source then content[#content+1]=self:button('Play source',self.width-195,tools,150,function() w:playClip() end) end
    content[#content+1]=self:button('Note expression v',source and 470 or 20,self.height-56,source and 130 or 160,function()
        local choices={{id='clear',label='Use track sound / clear note overrides'}}
        for _,item in ipairs{{'stringArticulation',{'Patch','Open','Palm / short','Dead / ghost'}},{'stringSelect',{'Auto','String 1 / lowest','String 2','String 3','String 4','String 5','String 6','String 7'}},{'pickDirection',{'Down pick','Up pick','Alternate pick'}}} do
            for n,title in ipairs(item[2]) do choices[#choices+1]={id=item[1]..':'..(n-1),label=(item[1]=='stringArticulation' and 'Attack: ' or '')..title} end
        end
        Dropdown.open(self,choices,nil,function(id)
            local name,value=id:match('^(%a+):(%d+)$');w:editNoteExpression(w.selected,name,tonumber(value));if self.roll then self.roll:draw() end
        end,source and 470 or 20,math.max(70,self.height-425),440)
    end)
    content[#content+1]=label(source and 'Source length limits notes and changes all linked repeats. Wheel: pitch; Shift-wheel: time; Ctrl-wheel: zoom.' or 'Ctrl+A/C/V/D, Delete, arrow keys. Wheel: pitch; Shift-wheel: time; Ctrl-wheel: zoom.',20,self.height-25,self.width-45,12,c.muted)
end
function S:recordKey(note,on,velocity)
    self.recordHeld=self.recordHeld or {}
    if on then
        if self.recordHeld[note] or not self.w:recordOn(note,velocity) then return end
        self.recordHeld[note]=true
    else self.w:recordOff(note);self.recordHeld[note]=nil end
end
function S:record(content)
    local w=self.w;local t=w.project.tracks[w.selected];local base=w.recordBase or 60
    local source=w:clipSource()
    content[#content+1]=self:button('< track',20,169,70,function() self:select(-1) end)
    content[#content+1]=label(source and (t.name..' / '..source.name) or t and t.name or 'Add a piano track first',104,174,450,15,c.accent)
    content[#content+1]=self:button('track >',575,169,70,function() self:select(1) end)
    content[#content+1]=self:button('+ Piano',660,169,86,function() self:releaseAll();if w.project.composition then w:addPart('keys') else w:add('piano') end end)
    content[#content+1]=self:button('Piano roll',755,169,140,function() w.page='piano';w.revision=w.revision+1 end)
    content[#content+1]=label('QUANTIZED KEYBOARD RECORDING',20,222,850,18,c.accent)
    content[#content+1]=self:button('Start take',20,265,150,function() w:startTake(w.selected) end)
    content[#content+1]=self:button('Keep take',185,265,150,function() w:endTake(false) end)
    content[#content+1]=self:button('Cancel take',350,265,150,function() w:endTake(true) end)
    content[#content+1]=self:button('Recording setup >',515,265,220,function() self:releaseRecordKeys();w.page='recordsetup';w.revision=w.revision+1 end)
    if w.failedTake then content[#content+1]=self:button('Retry take',750,265,145,function() w:recoverTake() end) end
    self.recordText=self:element(label(w:recordStatus(),20,320,875,17,c.accent));content[#content+1]=self.recordText
    if w.recorder then content[#content+1]=self:button(w.recorder.settings.recordClick and 'Record click: On' or 'Record click: Off',20,360,190,function() w.recorder:set('recordClick',not w.recorder.settings.recordClick) end,w.recorder.settings.recordClick)
    content[#content+1]=self:button(w.recorder.settings.untilStop and 'Record until Keep: On' or 'Record until Keep: Off',225,360,250,function() w.recorder:set('untilStop',not w.recorder.settings.untilStop) end,w.recorder.settings.untilStop) end
    content[#content+1]=label(source and 'Shared source has a fixed length. Record on a song part for a longer take.' or 'Stopped song takes can grow the song until Keep. Overdubs retain the playback range/loop limit.',20,402,880,11,c.muted)
    content[#content+1]=self:button('Oct -',20,430,80,function() w.recordBase=math.max(0,base-12);w.revision=w.revision+1 end)
    content[#content+1]=self:button('Oct +',110,430,80,function() w.recordBase=math.min(103,base+12);w.revision=w.revision+1 end)
    content[#content+1]=label('Grid: '..(w.snap>0 and (w.snap..' sixteenth steps') or 'Off')..'  |  Notes use the selected track sound and band destination.',210,436,680,12,c.muted)
    self.recordKeyboard={}
    for n=0,24 do
        local note=base+n;local black=names[note%12+1]:find('#')~=nil
        local key=rect(20+n*35,480,33,black and 85 or 120,black and c.track or c.text)
        key.content=ui.content{label(pitch(note),2,black and 59 or 94,32,10,black and c.text or c.bg)}
        key.events={mousePress=cb(function(e) if e.button==1 then self.mouseRecord=note;self:recordKey(note,true,math.max(0.2,math.min(1,e.offset.y/(120*self.window.scale)))) end end),
            mouseRelease=cb(function() self:recordKey(note,false);self.mouseRecord=nil end)}
        local element=self:element(key);self.recordKeyboard[note]={element=element,color=black and c.track or c.text};content[#content+1]=element
    end
    content[#content+1]=label('Play after count-in: Z S X D C V G B H N J M ,  |  mouse keys span two octaves.',20,628,880,12,c.muted)
    content[#content+1]=label('Keep commits one undo action. Cancel discards the take. Stop/Hide keep notes; Save before Finish.',20,660,880,12,c.muted)
end
function S:recordSetup(content)
    local w=self.w;local r=w.recorder
    content[#content+1]=self:button('< Recording',20,163,165,function() if r and not w.recording then r:stopClock() end;w.page='record';w.revision=w.revision+1 end)
    content[#content+1]=label('RECORDING SETUP / local player preferences',210,171,680,16,c.accent)
    if not r then content[#content+1]=label('Recording setup requires native synth API 15.',20,218,870,16);return end
    local o=r.settings
    content[#content+1]=self:button('Count-in: '..o.countIn..' bars v',20,217,240,function()
        Dropdown.open(self,{{id=0,label='No count-in'},{id=1,label='1 bar'},{id=2,label='2 bars'},{id=4,label='4 bars'}},o.countIn,function(n) r:set('countIn',n) end,20,249,470)
    end)
    content[#content+1]=self:button(o.metronome and 'Playback click: On' or 'Playback click: Off',280,217,240,function() r:set('metronome',not o.metronome) end,o.metronome)
    content[#content+1]=Controls.slider(self,'clickVolume','Click volume',{min=0,max=1,unit='%',step=.01},function() return r.settings.clickVolume end,function(value) r:set('clickVolume',value) end,545,210,345)
    content[#content+1]=self:button(r.clockKind=='test' and 'Stop test click' or 'Test click',20,253,240,function() r:testClick() end)
    content[#content+1]=self:button(o.recordClick and 'Record click: On' or 'Record click: Off',280,253,240,function() r:set('recordClick',not o.recordClick) end,o.recordClick)
    content[#content+1]=self:button(o.countClick and 'Count-in click: On' or 'Count-in click: Off',545,253,345,function() r:set('countClick',not o.countClick) end,o.countClick)
    content[#content+1]=Controls.slider(self,'recordLatency','Input compensation (ms)',{min=-250,max=250,unit='ms',step=1},function() return r.settings.latency end,function(value) r:set('latency',value) end,20,294,400)
    content[#content+1]=label('Positive shifts captured notes earlier; negative later. Monitoring remains immediate.',445,307,445,12,c.muted)
    content[#content+1]=self:button((r.deviceName or 'Choose MIDI input')..' v',20,347,385,function()
        local choices={};for _,d in ipairs(r:devices()) do choices[#choices+1]={id=d.id,label=d.name} end
        if #choices==0 then ui.showMessage('No MIDI inputs detected. Connect a Windows MIDI device, then refresh.');return end
        Dropdown.open(self,choices,r.deviceId,function(id)
            for _,d in ipairs(r:devices()) do if d.id==id then r.deviceId=id;r.deviceName=d.name;w.revision=w.revision+1;return end end
        end,20,379,660)
    end)
    content[#content+1]=self:button('Connect',420,347,120,function() if r.deviceId~=nil then r:connect(r.deviceId) else ui.showMessage('Choose a MIDI input first.') end end)
    content[#content+1]=self:button('Disconnect',555,347,145,function() r:disconnect();w.revision=w.revision+1 end)
    content[#content+1]=self:button('Refresh devices',715,347,175,function() r:devices();w.revision=w.revision+1 end)
    content[#content+1]=self:button(o.channel==0 and 'MIDI: All channels v' or ('MIDI channel '..o.channel..' v'),20,395,260,function()
        local choices={{id=0,label='All channels'}};for n=1,16 do choices[#choices+1]={id=n,label='Channel '..n} end
        Dropdown.open(self,choices,o.channel,function(value) r:set('channel',value) end,20,350,450)
    end)
    content[#content+1]=self:button('MIDI mappings >',295,395,235,function() w.page='midimapping';w.revision=w.revision+1 end)
    content[#content+1]=label('Input: '..r.inputStatus..' | Notes/velocity + sustain. Works across Studio tabs; Hide disconnects.',20,438,870,12,c.accent)
    content[#content+1]=self:button('Start tap calibration',20,464,245,function() r:beginCalibration() end)
    content[#content+1]=self:button('Tap / Space',280,464,180,function() r:tap() end,r.calibrating)
    content[#content+1]=self:button('Apply timing',475,464,180,function() r:applyCalibration() end)
    content[#content+1]=self:button(w.recording and 'Mute record click' or 'Stop click',675,464,180,function()
        if w.recording then r:set('recordClick',false) else r:stopClock();w.revision=w.revision+1 end
    end)
    local value,jitter=r.calculation(r.taps)
    content[#content+1]=label('Taps: '..#r.taps..(value and string.format(' | median %+.0f ms | spread %.0f ms',value,jitter) or ' | 8 steady taps required'),20,521,870,15,c.accent)
    content[#content+1]=self:button(o.untilStop and 'Record until Keep: On' or 'Record until Keep: Off',545,395,345,function() r:set('untilStop',not o.untilStop) end,o.untilStop)
    content[#content+1]=label('Calibration stops song playback. Listen for 2 beats, then tap with the 120 BPM click (or MIDI keys).',20,563,870,12,c.muted)
    content[#content+1]=label('This measures your tap/input timing bias, not automatic hardware round-trip latency. Apply only a steady result.',20,593,870,12,c.muted)
    content[#content+1]=label('Count-in uses the local meter/tempo. Metronome is local, follows the song map and is never exported or relayed.',20,633,870,12,c.muted)
    content[#content+1]=label('Settings stay on this player profile. Click toggles/volume can change during a take; timing/input changes need Keep/Cancel.',20,665,870,11,c.muted)
end
function S:midiMappings(content)
    local w=self.w;local r=w.recorder
    content[#content+1]=self:button('< Recording setup',20,163,200,function() w.page='recordsetup';w.revision=w.revision+1 end)
    content[#content+1]=label('MIDI CONTROLLERS / local bindings',240,171,650,16,c.accent)
    if not r then return end
    local m=r.mapping
    content[#content+1]=self:button('Knobs / faders >',610,163,280,function() w.page='controllers';w.revision=w.revision+1 end)
    content[#content+1]=self:button(m.enabled and 'Mappings: On' or 'Mappings: Off',20,211,270,function() r:setMapping('enabled',not m.enabled) end,m.enabled)
    content[#content+1]=self:button(w.automationWriting and 'End Auto write' or 'Write mappings to Auto',310,211,280,function() r:writeMappings() end,w.automationWriting)
    content[#content+1]=self:button('Reset live expression',610,211,280,function() r:releaseInput();w.revision=w.revision+1 end)
    for n,item in ipairs{{'articulationCC','Articulation CC'},{'stringCC','String selection CC'},{'pickCC','Pick direction CC'}} do
        local key,title=item[1],item[2];local y=257+(n-1)*64
        content[#content+1]=Controls.slider(self,'mapping:'..key,title,{min=-1,max=119,step=1,discrete=true},
            function() return r.mapping[key] end,function(value) r:setMapping(key,value) end,20,y,500)
        content[#content+1]=self:button(r.learn==key and 'Listening... / cancel' or 'Learn CC',545,y+8,190,function() r:learnMapping(key) end,r.learn==key)
        content[#content+1]=self:button('Off',755,y+8,135,function() r:setMapping(key,-1) end)
    end
    content[#content+1]=self:button(m.switches and 'Keyswitches: On' or 'Keyswitches: Off',20,461,280,function() r:setMapping('switches',not m.switches) end,m.switches)
    content[#content+1]=Controls.slider(self,'mapping:base',function() return 'First keyswitch: '..pitch(r.mapping.switchBase)..' / MIDI '..r.mapping.switchBase end,
        {min=0,max=124,step=1,discrete=true},function() return r.mapping.switchBase end,function(value) r:setMapping('switchBase',value) end,330,453,560)
    content[#content+1]=label(r.learn and 'Move the controller to learn its CC. Sustain/channel-mode messages are reserved.' or r.mappingStatus or 'No live override. A mapped gesture affects subsequent picked attacks.',20,514,870,12,c.accent)
    content[#content+1]=label('-1 = off. CC values split evenly into Patch/Open/Palm/Dead, Auto/strings 1–7, or Down/Up/Alternate.',20,550,870,12,c.muted)
    content[#content+1]=label('Four keys from '..pitch(m.switchBase)..': Patch, Open, Palm, Dead. Enabled keyswitches are consumed, including key-off.',20,581,870,12,c.muted)
    content[#content+1]=label('Bindings save locally; live expression does not overwrite sounds. Hide, target changes and disconnect reset it.',20,612,870,12,c.muted)
    content[#content+1]=label('Keyboard takes save each attack choice with its note, including clips. Auto write saves track-level curves.',20,643,870,12,c.muted)
    content[#content+1]=label('Piano > Note expression edits/clears saved note overrides. Native synth API 28 is required.',20,674,870,11,c.muted)
end
function S:setArrangeFocus(active)
    self.arrangeFocus=active;self.window.expanded=active
    self.window.restoreExpanded=active and function() self:setArrangeFocus(false) end or nil
    self.window:bounds();self.window.changed=true;self.w.revision=self.w.revision+1
end
function S:zoomArrange(factor)
    local old=self.w.arrangeBars or 8;local bars=math.max(1,math.min(64,old*factor))
    self.w.arrangeBar=math.max(0,math.floor((self.w.arrangeBar or 0)+old/2-bars/2+.5))
    self.w.arrangeBars=bars;self.w.revision=self.w.revision+1
end
function S:zoomRoll(factor)
    local source=self.w:clipSource();local minimum=source and math.min(8,source.length) or 8
    self.w.rollSteps=math.max(minimum,math.min(64,self.w.rollSteps*factor));self.w.revision=self.w.revision+1
end
function S:wheel(delta)
    if self.waveEditor then self.waveEditor:wheel(delta);return end
    if self.arranger and self.w.page=='arrange' then
        if input.isCtrlPressed and input.isCtrlPressed() then self:zoomArrange(delta>0 and .5 or 2);return end
        self.w.arrangeBar=math.max(0,math.min(self.arranger.maximum,(self.w.arrangeBar or 0)-math.floor(delta)));self.w.revision=self.w.revision+1;return
    end
    if not self.roll or self.w.page~='piano' then return end
    if input.isCtrlPressed and input.isCtrlPressed() then self:zoomRoll(delta>0 and 0.5 or 2)
    elseif input.isShiftPressed and input.isShiftPressed() then self.roll:pan(-delta*self.roll.steps/4)
    else self.w.base=math.max(0,math.min(128-self.roll.rows,self.roll.base+math.floor(delta*3)));self.w.revision=self.w.revision+1 end
end
function S:drums(content)
    local w,p=self.w,self.w.project
    local drums={};for n,t in ipairs(p.tracks) do if t.kind=='drum' then drums[#drums+1]={index=n,track=t} end end
    local page=w.drumPage or 0
    self:barControls(content,169,p.length/16)
    content[#content+1]=self:button('Duplicate to next bar',505,169,190,function() w:duplicateDrumBar() end)
    content[#content+1]=self:button('Clear bar',710,169,80,function() w:clearDrumBar() end)
    content[#content+1]=self:button('Delete bar',800,169,90,function() w:deletePatternBar() end)
    content[#content+1]=label('Shared clip loop: piano + drums. Edits support Undo.',20,204,280,11,c.muted)
    local gx,gy,cw=304,225,(self.width-334)/16
    for step=0,15 do content[#content+1]=label(tostring(step+1),gx+step*cw+6,204,cw,11,c.muted) end
    for row=1,8 do
        local entry=drums[page*8+row]
        if entry then
            local index,t=entry.index,entry.track;local y=gy+(row-1)*41
            content[#content+1]=self:button(t.name:sub(1,18),20,y,160,function() w.selected=index;w:audition(index);w.revision=w.revision+1 end,index==w.selected)
            content[#content+1]=self:button('-',190,y,25,function() w:setTrack(index,'note',math.max(0,t.note-1)) end)
            content[#content+1]=label(pitch(t.note),220,y+5,47)
            content[#content+1]=self:button('+',269,y,25,function() w:setTrack(index,'note',math.min(127,t.note+1)) end)
            for column=0,15 do
                local step=w.bar*16+column;local digit=t.steps:sub(step+1,step+1)
                local r=rect(gx+column*cw,y,cw-3,27,digit~='0' and c.accent or (column%4==0 and c.track or c.panel))
                r.content=ui.content{label(digit~='0' and digit or '',8,5,cw-8,12,c.bg)}
                r.events={mouseClick=cb(function() w:toggleStep(index,step) end)};content[#content+1]=r
            end
        end
    end
    self.playhead=self:element(rect(gx,gy-5,3,4,c.accent));self.grid={x=gx,y=gy-5,cw=cw};content[#content+1]=self.playhead
    local function add(preset,name,note)
        w:add('drum',preset,name,note)
    end
    content[#content+1]=self:button('+ Kick',20,578,90,function() add('b:kick','Kick',36) end)
    content[#content+1]=self:button('+ Snare',120,578,90,function() add('b:snare','Snare',38) end)
    content[#content+1]=self:button('+ Hat',220,578,90,function() add('b:hat','Hat',42) end)
    content[#content+1]=self:button('+ Open hat',320,578,110,function() add('b:openhat','Open hat',46) end)
    content[#content+1]=self:button('+ Kit',440,578,80,function() w:addKit(w.kitBank) end)
    content[#content+1]=self:button('Sound',530,578,110,function() if p.tracks[w.selected] then self.cb.sound(w.selected) end end)
    self:pageSelector(content,'drumPage','Lanes',650,578,220)
    content[#content+1]=self:button('Kit: '..schema.kits[w.kitBank or 1].name,20,610,220,function()
        local choices={};for n,kit in ipairs(schema.kits) do choices[#choices+1]={id=n,label=kit.name..' / '..(kit.lanes and #kit.lanes or 4)..' lanes'} end
        Dropdown.open(self,choices,w.kitBank or 1,function(n) w.kitBank=n;w.revision=w.revision+1 end,20,250,400)
    end)
    content[#content+1]=self:button('Duplicate lane',255,610,135,function() local t=p.tracks[w.selected];if t and t.kind=='drum' then w:duplicateTrack(w.selected) end end)
    content[#content+1]=self:button('Delete lane',400,610,125,function() local t=p.tracks[w.selected];if t and t.kind=='drum' then w:remove(w.selected) end end)
    content[#content+1]=self:button('Capture lane',535,610,155,function() self:releaseAll();if w:captureClip(w.selected) then self:openArranger() end end)
    content[#content+1]=self:button('Arrange pattern',705,610,185,function() self:releaseAll();if w:capturePattern() then self:openArranger() end end)
    content[#content+1]=label('Arrange pattern captures all piano/drum lanes together. Song length is independent of pattern bars.',20,657,880,12,c.muted)
    content[#content+1]=label('Clear bar clears drums only. Delete bar removes time across piano/drum pattern lanes; Undo restores it.',20,680,880,11,c.muted)
end
function S:refreshSampleWave()
    if not self.sampleWaveform or not self.samples then return end
    local browser=self.samples;local wave=browser:wave();if not wave then return end
    local key=wave.hash..'|'..tostring(browser.reverse)..'|'..(browser.loop and table.concat({browser.loop.start,browser.loop.finish,browser.loop.crossfade},',') or '')
    if self.sampleWaveKey==key then return end
    self.sampleWaveKey=key;local data={rect(0,0,870,64,c.panel)}
    local points=browser.loop
    if points then
        local first,last=870*points.start/wave.duration,870*points.finish/wave.duration
        data[#data+1]=rect(first,0,last-first,64,c.track)
        if points.crossfade>0 then data[#data+1]=rect(last-870*points.crossfade/wave.duration,0,870*points.crossfade/wave.duration,64,c.bg) end
    end
    data[#data+1]=rect(0,32,870,1,c.muted)
    for n=1,#wave.minimum do
        local index=browser.reverse and #wave.minimum+1-n or n
        local low,high=wave.minimum[index],wave.maximum[index]
        data[#data+1]=rect((n-1)*870/#wave.minimum,32-high*30,math.max(1,870/#wave.minimum),math.max(1,(high-low)*30),c.accent)
    end
    if points then for _,point in ipairs{points.start,points.finish} do data[#data+1]=rect(math.min(868,870*point/wave.duration),0,2,64,c.note) end end
    self.sampleWaveform.layout.content=ui.content(data);self.window:update(self.sampleWaveform)
end
function S:sampleBrowser()
    local w=self.w;if not w.cb.samples then return nil end
    if not self.samples then
        self.samples=w.cb.samples();self.samples:start()
        local t=w.project.tracks[w.selected];local ref=t and t.params.sample
        if ref and not schema.isBank(ref) then self.samples:loadReference(ref) end
    end
    if w.sampleLibrary then w.sampleLibrary.browser=self.samples end
    return self.samples
end
function S:openSampleLibrary(kind)
    local browser=self:sampleBrowser();local library=self.w.sampleLibrary;if not browser or not library then return end
    self.libraryReturnFocus=self.sampleFocus==true;self:setSampleFocus(false);browser:stop()
    if library.name=='' and browser.path then library.name=(browser.path:match('([^/]+)$') or 'Sample'):gsub('%.[^.]+$',''):sub(1,55)..(kind=='kit' and ' kit' or '') end
    self.w.page='samplelibrary';self.w.revision=self.w.revision+1
    if not library.ready and not library.pending then library:list() end
end
function S:samplePage(content)
    local w=self.w
    if not self:sampleBrowser() then content[#content+1]=label('Sample browser unavailable',20,180,870);return end
    local browser=self.samples;local t=w.project.tracks[w.selected]
    local function refresh() w.revision=w.revision+1 end
    content[#content+1]=label('INSTALLED GAME SAMPLES',20,166,870,18,c.accent)
    if w.sampleLibrary then content[#content+1]=self:button('Sample library',420,166,210,function() self:openSampleLibrary() end) end
    content[#content+1]=self:button('Edit waveform',650,166,240,function() self:setSampleFocus(true) end)
    content[#content+1]=self:button(t and ('Part '..w.selected..': '..t.name..' v') or 'Choose a part v',20,207,390,function()
        local entries={};for n,track in ipairs(w.project.tracks) do entries[#entries+1]={id=n,label=n..': '..track.name} end
        Dropdown.open(self,entries,w.selected,function(n) w.selected=n;refresh() end,20,242,600)
    end)
    content[#content+1]=self:button(browser.category..' v',430,207,200,function()
        local entries={};for _,name in ipairs{'All','Voices','Effects','Music'} do entries[#entries+1]={id=name,label=name} end
        Dropdown.open(self,entries,browser.category,function(name) browser.category=name;refresh() end,430,242,400)
    end)
    content[#content+1]=self:button('Browse sounds v',650,207,240,function()
        Dropdown.open(self,browser:entries(),browser.path,function(path) browser:select(path);refresh() end,20,245,870)
    end)
    content[#content+1]=label((browser.path or 'Choose a sound. Search finds filenames, spoken text, race, collection and voice type.'):sub(1,125),20,256,880,12)
    local transcript=label(browser:description():gsub('#','##'),20,276,880,11,c.muted)
    transcript.props.size=v(880,32);transcript.props.multiline=true;transcript.props.wordWrap=true
    content[#content+1]=transcript
    self.sampleStatus=self:element(label('',20,310,880,11,c.accent));content[#content+1]=self.sampleStatus
    self.sampleWaveform=self:element{type=ui.TYPE.Widget,props={position=v(20,334),size=v(870,64)},content=ui.content{rect(0,0,870,64,c.panel)}}
    content[#content+1]=self.sampleWaveform;self.sampleWaveKey=nil;self:refreshSampleWave()
    content[#content+1]=label('Start (seconds)',20,405,180,12,c.muted)
    content[#content+1]=label('End (seconds)',240,405,180,12,c.muted)
    local startText,endText=tostring(browser.offset),tostring(browser.offset+browser.duration)
    local function field(x,y,value,change)
        return self:element{type=ui.TYPE.TextEdit,template={content=ui.content{{type=ui.TYPE.Image,props={relativeSize=v(1,1),resource=white,color=c.track}}}},
            props={position=v(x,y),size=v(180,28),text=value,textSize=14,textColor=c.text},events={
            textChanged=cb(change),focusGain=cb(function() self.typing=true end),focusLoss=cb(function() self.typing=false end)}}
    end
    content[#content+1]=field(20,427,startText,function(text) startText=text:sub(1,20) end)
    content[#content+1]=field(240,427,endText,function(text) endText=text:sub(1,20) end)
    content[#content+1]=self:button('Apply trim',460,427,150,function()
        local first,last=tonumber(startText),tonumber(endText)
        if not browser:trim(first,last) then
            w.cb.message('Start must be 0-600 seconds; the excerpt must be 0.01-30 seconds long.');return
        end
        refresh()
    end)
    content[#content+1]=self:button('Edit part sample',630,427,160,function()
        if t and schema.isBank(t.params.sample) then w.cb.message('This instrument selects recordings per note and velocity. Use Sound for its envelope and amplifier.')
        elseif t and t.params.sample then browser:loadReference(t.params.sample);refresh()
        else w.cb.message('This part uses a synthesizer. Browse sounds to choose a sample first.') end
    end)
    content[#content+1]=self:button('Chop v',800,427,90,function()
        local choices={};for _,n in ipairs{2,4,8,16} do choices[#choices+1]={id=n,label='Create '..n..' equal slices / drum lanes'} end
        Dropdown.open(self,choices,nil,function(count)
            local refs,err=browser:chops(count)
            if not refs then w.cb.message(err or 'Choose a Ready excerpt with at least 10ms per slice.');return end
            browser:stop();w:addSampleSlices(refs,(browser.path:match('([^/]+)$') or 'Sample'):gsub('%.[^.]+$',''))
        end,430,300,460)
    end)
    content[#content+1]=self:button('Root: '..pitch(browser.root)..' v',20,471,180,function()
        local entries={};for n=0,127 do entries[#entries+1]={id=n,label=pitch(n)..' / MIDI '..n} end
        Dropdown.open(self,entries,browser.root,function(n) browser:stop();browser.root=n;refresh() end,20,280,390)
    end)
    content[#content+1]=self:button(browser.oneShot and 'One-shot' or 'Gated',210,471,150,function()
        browser:stop();browser.oneShot=not browser.oneShot;if browser.oneShot then browser.loop=nil end;refresh()
    end,browser.oneShot)
    content[#content+1]=self:button(browser.reverse and 'Reverse: On' or 'Reverse: Off',370,471,180,function() browser:stop();browser.reverse=not browser.reverse;refresh() end,browser.reverse)
    content[#content+1]=self:button(browser.loop and 'Loop: On' or 'Loop: Off',565,471,160,function()
        if browser:toggleLoop() then refresh() else w.cb.message('Wait until Ready; looping needs at least 0.02 seconds of audio.') end
    end,browser.loop~=nil)
    content[#content+1]=self:button('Use synth keys',740,471,150,function() w:preset(w.selected,'b:studio-keys') end)
    local points=browser.loop or {start=0,finish=0,crossfade=.02}
    local inText,outText,fadeText=tostring(points.start),tostring(points.finish),tostring(points.crossfade*1000)
    for _,item in ipairs{{20,'Loop in (excerpt s)'},{240,'Loop out (excerpt s)'},{460,'Crossfade (ms)'}} do content[#content+1]=label(item[2],item[1],513,190,12,c.muted) end
    content[#content+1]=field(20,535,inText,function(text) inText=text:sub(1,20) end)
    content[#content+1]=field(240,535,outText,function(text) outText=text:sub(1,20) end)
    content[#content+1]=field(460,535,fadeText,function(text) fadeText=text:sub(1,20) end)
    content[#content+1]=self:button('Apply loop',670,535,220,function()
        local fade=tonumber(fadeText)
        if browser:setLoop(tonumber(inText),tonumber(outText),fade and fade/1000) then refresh()
        else w.cb.message('Loop must fit the decoded excerpt and last at least 0.01s. Crossfade: 0-250ms, at most half the loop.') end
    end)
    content[#content+1]=self:button('Audition',20,583,130,function()
        if not browser:audition() then w.cb.message('Wait until the preview is Ready, or choose another trim.');end
    end)
    content[#content+1]=self:button('Release preview',165,583,150,function() browser:release() end)
    content[#content+1]=self:button('Stop preview',330,583,130,function() browser:stop() end)
    content[#content+1]=self:button('Use sample on part',475,583,200,function()
        local ref=browser:reference();if ref then browser:stop();w:setSample(w.selected,ref)
        else w.cb.message('Choose a sound and wait until Ready before assigning it.');end
    end)
    content[#content+1]=self:button('Sound / save preset',690,583,200,function() if t then self.cb.sound(w.selected) end end)
    content[#content+1]=label('Loop points follow the waveform, starting at 0 inside the trim; Reverse flips this playback view.',20,625,880,11,c.muted)
    content[#content+1]=label(t and t.params.sample and ('Assigned: '..t.params.sample.path):sub(1,t.kind=='drum' and 90 or 125) or 'Assigned: synthesized sound',20,647,t and t.kind=='drum' and 700 or 880,12,c.accent)
    if t and t.kind=='drum' then content[#content+1]=self:button('Match root',740,644,150,function() w:setTrack(w.selected,'note',browser.root) end) end
    content[#content+1]=label('Gated loops sustain through release. Use Sound for the envelope. Assign, then Save to keep edits.',20,674,880,11,c.muted)
end
function S:renameTrack(index)
    local t=self.w.project.tracks[index];if not t then return end
    self:releaseAll();self.renameReturn=self.w.page;self.renameIndex=index;self.renameDraft=t.name
    self.w.page='rename';self.w.revision=self.w.revision+1
end
function S:renamePage(content)
    content[#content+1]=label('RENAME TRACK',20,183,870,20,c.accent)
    content[#content+1]=label('Name this part. Notes, sounds and band assignments stay attached to it.',20,235,870,14)
    local function cancel() self.w.page=self.renameReturn or 'mixer';self.w.revision=self.w.revision+1 end
    self.cancelRename=cancel
    local function apply()
        if self.w:renameTrack(self.renameIndex,self.renameDraft) then cancel()
        else self.w.cb.message('Enter a track name of 1-48 bytes without control characters.');end
    end
    content[#content+1]=self:element{type=ui.TYPE.TextEdit,
        template={content=ui.content{{type=ui.TYPE.Image,props={relativeSize=v(1,1),resource=white,color=c.track}}}},
        props={position=v(20,285),size=v(660,32),text=self.renameDraft or '',textSize=16,textColor=c.text},events={
            textChanged=cb(function(text) self.renameDraft=text end),focusGain=cb(function() self.typing=true end),focusLoss=cb(function() self.typing=false end),
            keyPress=cb(function(e) if e.code==input.KEY.Escape then self:key(e.code,true) elseif e.code==input.KEY.Enter or e.code==input.KEY.NP_Enter then apply() end end)}}
    content[#content+1]=self:button('Apply name',20,350,180,apply)
    content[#content+1]=self:button('Cancel',220,350,140,cancel)
end
function S:projects(content)
    local l=self.w.library
    content[#content+1]=label('PROJECT LIBRARY / RECOVERY',20,177,880,20,c.accent)
    if not l then return end
    content[#content+1]=label(l.status,20,213,880,12,c.muted)
    if l.action then
        content[#content+1]=label('Keep your unsaved changes before you '..l.actionCaption..'.',20,260,880,15)
        content[#content+1]=self:button('Save and continue',20,311,210,function() l:save(false) end)
        content[#content+1]=self:button('Keep recovery and continue',245,311,280,function() l:snapshot(true) end)
        content[#content+1]=self:button('Cancel',545,311,130,function() l:cancel() end)
        content[#content+1]=label('Recovery preserves a draft without replacing the named save. Up to three recent drafts are retained.',20,365,880,12,c.muted)
        return
    end
    if self.libraryMode=='saveAs' then
        content[#content+1]=label('Name the new project copy:',20,263,880,15)
        content[#content+1]=self:element{type=ui.TYPE.TextEdit,
            template={content=ui.content{{type=ui.TYPE.Image,props={relativeSize=v(1,1),resource=white,color=c.track}}}},
            props={position=v(20,306),size=v(680,32),text=self.saveAsDraft,textSize=15,textColor=c.text},events={
                textChanged=cb(function(text) self.saveAsDraft=text end),focusGain=cb(function() self.typing=true end),focusLoss=cb(function() self.typing=false end)}}
        content[#content+1]=self:button('Create project copy',20,365,240,function() if l:save(true,self.saveAsDraft) then self.libraryMode=nil;self.w.revision=self.w.revision+1 end end)
        content[#content+1]=self:button('Cancel copy',280,365,180,function() self.libraryMode=nil;self.w.revision=self.w.revision+1 end)
        return
    end
    content[#content+1]=self:button('Save current',20,250,155,function() l:save(false) end)
    content[#content+1]=self:button('Save As new',190,250,155,function() self.libraryMode='saveAs';self.saveAsDraft=self.w.project.name;self.w.revision=self.w.revision+1 end)
    content[#content+1]=self:button('Refresh',360,250,110,function() l:list() end)
    content[#content+1]=self:button('Back to Song',485,250,155,function() self.w.page='song';self.w.revision=self.w.revision+1 end)
    local selected
    for _,e in ipairs(l.entries) do if e.id==(self.librarySelected or l.active) then selected=e end end
    content[#content+1]=self:button(selected and selected.name..'  v' or 'Choose a saved project  v',20,292,680,function()
        local entries={};for _,e in ipairs(l.entries) do entries[#entries+1]={id=e.id,label=e.name..' / ID '..e.id} end
        Dropdown.open(self,entries,selected and selected.id,function(id)
            self.librarySelected=id;for _,e in ipairs(l.entries) do if e.id==id then self.libraryDraft=e.name end end
            self.deleteProject=nil;self.w.revision=self.w.revision+1
        end,20,250,700)
    end)
    content[#content+1]=self:element{type=ui.TYPE.TextEdit,
        template={content=ui.content{{type=ui.TYPE.Image,props={relativeSize=v(1,1),resource=white,color=c.track}}}},
        props={position=v(20,333),size=v(680,30),text=self.libraryDraft or selected and selected.name or '',textSize=14,textColor=c.text},events={
            textChanged=cb(function(text) self.libraryDraft=text end),focusGain=cb(function() self.typing=true end),focusLoss=cb(function() self.typing=false end)}}
    content[#content+1]=self:button('Open',20,378,120,function() if selected then l:open(selected.id,false) end end)
    content[#content+1]=self:button('Rename project',155,378,175,function() if selected then l:rename(selected,self.libraryDraft or selected.name) end end)
    content[#content+1]=self:button('Delete project',345,378,175,function() if selected then self.deleteProject=selected;self.w.revision=self.w.revision+1 end end)
    if self.deleteProject then
        local entry=self.deleteProject
        content[#content+1]=self:button('Confirm delete',535,378,165,function() self.deleteProject=nil;l:delete(entry) end)
        content[#content+1]=self:button('Cancel delete',715,378,160,function() self.deleteProject=nil;self.w.revision=self.w.revision+1 end)
    end
    content[#content+1]=label('RECOVERY SNAPSHOTS / newest first / restored as unsaved copies',20,434,880,14,c.accent)
    for n,e in ipairs(l.recoveries) do
        content[#content+1]=label(e.name..' / draft '..e.id,20,468+(n-1)*39,575,13)
        content[#content+1]=self:button('Restore draft',610,463+(n-1)*39,180,function() l:open(e.id,true) end)
    end
    content[#content+1]=label('Named saves: '..#l.entries..'/16. Autosave: every 30 seconds while dirty, including when Studio is hidden.',20,610,880,12,c.muted)
    content[#content+1]=label('Projects and recovery drafts belong to this character in the server database. MIDI exports stay local.',20,644,880,12,c.muted)
end
function S:setSampleFocus(active)
    self.sampleFocus=active;self.window.expanded=active
    self.window.restoreExpanded=active and function() self:setSampleFocus(false) end or nil
    self.window:bounds();self.window.changed=true;self.w.revision=self.w.revision+1
end
function S:render()
    self.numericRefresh={};self.simpleRefresh={};self.controllerStatus=nil
    if self.arrangeFocus and self.w.page~='arrange' then self.arrangeFocus=false;self.window.expanded=false;self.window.restoreExpanded=nil end
    if self.pianoFocus and self.w.page~='piano' then self.pianoFocus=false;self.window.expanded=false;self.window.restoreExpanded=nil end
    if self.sampleFocus and self.w.page~='samples' then self.sampleFocus=false;self.window.expanded=false;self.window.restoreExpanded=nil end
    self.window:bounds();self.width,self.height=self.window.canvasWidth,self.window.canvasHeight
    if self.samples and self.w.page~='samples' and self.w.page~='samplelibrary' then
        self.samples:stop();if self.w.sampleLibrary and self.w.sampleLibrary.browser==self.samples then self.w.sampleLibrary.browser=nil end
    end
    self.librarySampleStatus=nil;self.formationView=nil
    self.sampleStatus=nil;self.sampleWaveform=nil;self.sampleWaveKey=nil
    if self.lastPage=='recordsetup' and self.w.page~='recordsetup' and self.w.recorder and self.w.recorder.calibrating then self.w.recorder:stopClock() end
    if self.lastPage=='record' and self.w.page~='record' then self:releaseRecordKeys() end;self.lastPage=self.w.page
    self.recordText=nil;self.recordKeyboard=nil
    self.controlEpoch=(self.controlEpoch or 0)+1;self.noteVelocityRefresh=nil
    if self.roll then self.roll:finish(true);self.roll=nil end
    if self.automationRoll then self.automationRoll:finish(true);self.automationRoll=nil end
    if self.arranger then self.arranger:finish(true);self.arranger=nil end
    if self.waveEditor then self.waveEditor:finish(true);self.waveEditor=nil end
    Dropdown.close(self)
    self.controlEpoch=(self.controlEpoch or 0)+1
    self.typing=false
    if self.root then self.root:destroy() end
    for _,e in ipairs(self.children) do e:destroy() end
    self.children={};self.meters={};self.meterLabels={};self.busMeter=nil;self.returnMeter=nil;self.playhead=nil;self.grid=nil
    local w,p=self.w,self.w.project;local content={label('FETCHER STUDIO',20,15,175,18)}
    if self.pianoFocus or self.arrangeFocus or self.sampleFocus then
        content={label(self.sampleFocus and 'SAMPLE EDITOR' or self.arrangeFocus and 'ARRANGE' or 'PIANO EDITOR',20,13,200,21,c.accent)}
        content[#content+1]=self:button('Play song',230,12,96,self.cb.playSong)
        content[#content+1]=self:button(w:clipSource() and 'Play source' or 'Play clips',335,12,96,self.cb.playClips)
        content[#content+1]=self:button('Stop',440,12,58,self.cb.stop)
        self.transport=self:element(label('',515,18,self.width-755,12,c.accent));content[#content+1]=self.transport
        content[#content+1]=self:button('Undo',self.width-226,12,80,function() self:history(false) end,#w.undoStack>0)
        content[#content+1]=self:button('Redo',self.width-133,12,80,function() self:history(true) end,#w.redoStack>0)
        self.bodyOffset=0;if self.sampleFocus then self.waveEditor=require('scripts.multiplayer.fetcher.procedural-synth.client.sample-editor').new(self,content)
        elseif self.arrangeFocus then self:arrange(content) else self:piano(content) end
        self.root=self.window:root(content);self.revision=w.revision;return
    end
    Window.tabs(self,content,w.page=='samplelibrary' and 'samples' or w.page=='formation' and 'band' or w.page,function(page)
        self:releaseAll();w:endAutomationWrite()
        if page=='synth' then self.cb.synth() elseif page=='arrange' then self:openArranger()
        else w.page=page;if page=='band' and w.cb.refreshTargets then w.cb.refreshTargets() end;w.revision=w.revision+1 end
    end)
    content[#content+1]=self:button('Hide [F8]',self.width-198,12,104,self.cb.hide)
    content[#content+1]=self:button('Finish',self.width-84,12,64,self.cb.close)
    self.transport=self:element(label('',20,43,self.width-280,12,c.accent));content[#content+1]=self.transport
    content[#content+1]=self:button('Undo',self.width-226,41,80,function() self:history(false) end,#w.undoStack>0)
    content[#content+1]=self:button('Redo',self.width-133,41,80,function() self:history(true) end,#w.redoStack>0)
    content[#content+1]=self:button('Play song',20,70,88,function() self.cb.playSong() end)
    content[#content+1]=self:button(w:clipSource() and 'Play source' or 'Play clips',116,70,88,function() self.cb.playClips() end)
    content[#content+1]=self:button('Stop',212,70,54,self.cb.stop)
    local tempo=Controls.slider(self,'bpm','BPM',{min=40,max=240,step=1},function() return w.project.bpm end,function(value) w:setTempo(value) end,274,64,156)
    content[#content+1]=tempo
    local swing=Controls.slider(self,'swing','Swing',{min=0,max=0.6,unit='%',step=0.01},function() return w.project.swing end,function(value) w.project.swing=value;w:touch('swing',true) end,436,64,118)
    content[#content+1]=swing
    content[#content+1]=self:button('Pattern bars: '..p.length/16 ..' v',self.width-382,70,114,function()
        local choices={{id='fit',label='Fit clips: recorded/placed material'}}
        for n=1,Project.maxSteps/16 do choices[#choices+1]={id=n*16,label=n..' shared clip bars (piano + drums)'} end
        Dropdown.open(self,choices,p.length,function(value) if value=='fit' then w:fitClipLoop() else w:length(value) end end,self.width-410,102,390)
    end)
    content[#content+1]=self:button('Pattern loop',self.width-258,70,88,function() p.loop=not p.loop;w:touch() end,p.loop)
    content[#content+1]=self:button('Save',self.width-160,70,54,function() w:save() end)
    content[#content+1]=self:button('Projects',self.width-96,70,75,self.cb.load)
    local name=self:element{type=ui.TYPE.TextEdit,props={position=v(20,112),size=v(170,28),text=p.name,textSize=14,textColor=c.text},
        events={textChanged=cb(function(text) p.name=text:gsub('%c',''):sub(1,64);w:touch('name',true) end),focusGain=cb(function() self.typing=true end),focusLoss=cb(function() self.typing=false end)}}
    content[#content+1]=name
    content[#content+1]=self:button('New Song',200,112,88,function() self:releaseAll();w.page='newsong';w.revision=w.revision+1 end)
    content[#content+1]=self:button('< MIDI',299,112,65,function() self.cb.cycleMidi(-1);w.revision=w.revision+1 end)
    content[#content+1]=self:button(self.cb.midiLabel()..'  v',374,112,self.width-685,function()
        if self.cb.midiChoices then Dropdown.open(self,self.cb.midiChoices(),self.cb.midiSelected(),self.cb.midiSelect,30,145,850) end
    end)
    content[#content+1]=self:button('MIDI >',self.width-306,112,65,function() self.cb.cycleMidi(1);w.revision=w.revision+1 end)
    content[#content+1]=self:button('Import',self.width-229,112,92,self.cb.import)
    content[#content+1]=self:button('Export MIDI',self.width-125,112,100,function() w:exportMidi() end)
    local body={};self.bodyOffset=(w.page=='piano' or w.page=='drums' or w.page=='auto' or w.page=='arrange') and 0 or math.max(0,(self.width-940)/2)
    if w.page=='guitar' then require('scripts.multiplayer.fetcher.procedural-synth.client.guitar-page')(self,body) elseif w.page=='timing' then self:timing(body) elseif w.page=='auto' then self:automation(body) elseif w.page=='projects' then self:projects(body) elseif w.page=='rename' then self:renamePage(body) elseif w.page=='samples' then self:samplePage(body) elseif w.page=='samplelibrary' then require('scripts.multiplayer.fetcher.procedural-synth.client.sample-library-page')(self,body) elseif w.page=='arrange' then self:arrange(body) elseif w.page=='newsong' then self:newSong(body) elseif w.page=='song' then self:song(body) elseif w.page=='controllers' then require('scripts.multiplayer.fetcher.procedural-synth.client.controller-page')(self,body) elseif w.page=='midimapping' then self:midiMappings(body) elseif w.page=='recordsetup' then self:recordSetup(body) elseif w.page=='record' then self:record(body) elseif w.page=='piano' then self:piano(body) elseif w.page=='drums' then self:drums(body) elseif w.page=='channel' or w.page=='bus' then self:channel(body) elseif w.page=='returns' then self:returns(body) elseif w.page=='formation' then require('scripts.multiplayer.fetcher.procedural-synth.client.formation-page')(self,body) elseif w.page=='band' then self:band(body) else self:mixer(body) end
    -- Keep the header above centered page containers in native hit testing.
    if self.bodyOffset>0.1 then table.insert(content,1,{type=ui.TYPE.Widget,props={position=v(self.bodyOffset,0),size=v(940,self.height)},content=ui.content(body)})
    else for _,item in ipairs(body) do content[#content+1]=item end end
    self.root=self.window:root(content);self.revision=w.revision
end
function S:resize() self:render() end
function S.new(workstation,callbacks)
    local self=setmetatable({kind='studio',w=workstation,cb=callbacks,window=Window.new(),children={},width=940,lastFrame=-1},S)
    TransportKeys.prime(self)
    self.window.keyPress=cb(function(e) self:key(e.code,true) end)
    self.window.keyRelease=cb(function(e) self:key(e.code,false) end)
    self.window.pickup=callbacks.pickup;self:render();I.UI.addMode('Interface',{windows={}})
    if I.Controls and I.Controls.overrideUiControls then I.Controls.overrideUiControls(true) end
    return self
end
function S:releaseAll()
    self.w:endAutomationWrite()
    if self.roll then self.roll:finish(true) end
    if self.automationRoll then self.automationRoll:finish(true) end
    if self.arranger then self.arranger:finish(true) end
    if self.waveEditor then self.waveEditor:finish(true) end
    self:releaseRecordKeys();self.w:endTake(false)
end
function S:releaseRecordKeys()
    for note in pairs(self.recordHeld or {}) do self.w:recordOff(note) end
    self.recordHeld={};self.recordKeys={};self.mouseRecord=nil
end
function S:history(redo)
    if self.sampleFocus and self.samples then
        if self.waveEditor then self.waveEditor:finish() end
        self.samples:undoEdit(redo);if self.waveEditor then self.waveEditor:draw() end
    elseif redo then self.w:redo() else self.w:undo() end
end
function S:key(code,on)
    if not on then TransportKeys.handle(self,code,false) end
    -- Focused native Lua widgets can consume key presses before onKeyPress.
    -- Root key events and engine events share one press/release latch.
    if code==input.KEY.Escape then
        if not on then self.escapeHeld=false;return end
        if self.escapeHeld then return end;self.escapeHeld=true
    end
    self.recordKeys=self.recordKeys or {}
    if not on and self.recordKeys[code] then self:recordKey(self.recordKeys[code],false);self.recordKeys[code]=nil;return end
    if self.dropdown then if on and code==input.KEY.Escape then Dropdown.close(self);self.restoreInterfaceFrames=2 end;return end
    if on and code==input.KEY.Escape and self.sampleFocus then self:setSampleFocus(false);self.restoreInterfaceFrames=2;return end
    if on and code==input.KEY.Escape and self.arrangeFocus then self:setArrangeFocus(false);self.restoreInterfaceFrames=2;return end
    if on and code==input.KEY.Escape and self.pianoFocus then self:setPianoFocus(false);self.restoreInterfaceFrames=2;return end
    if on and code==input.KEY.Escape then if self.w.page=='guitar' then self.w.page='piano';self.w.revision=self.w.revision+1;self.restoreInterfaceFrames=2 elseif self.w.page=='rename' and self.cancelRename then self.cancelRename();self.restoreInterfaceFrames=2 else self.cb.hide() end;return end
    if not on or self.typing then return end
    local ctrl=input.isCtrlPressed and input.isCtrlPressed()
    if self.w.page=='recordsetup' and not ctrl and code==input.KEY.Space then if self.w.recorder then self.w.recorder:tap() end;return end
    if (self.w.page=='record' or self.w.page=='piano' and self.w.recording) and not ctrl then
        for n,key in ipairs{input.KEY.Z,input.KEY.S,input.KEY.X,input.KEY.D,input.KEY.C,input.KEY.V,input.KEY.G,input.KEY.B,input.KEY.H,input.KEY.N,input.KEY.J,input.KEY.M,input.KEY.Comma} do
            if key==code and not self.recordKeys[code] then local note=(self.w.recordBase or 60)+n-1;self:recordKey(note,true);self.recordKeys[code]=note end
        end
        return
    end
    if not self.w.recording and TransportKeys.handle(self,code,on,self.cb.transport) then return end
    if ctrl then
        if self.roll then self.roll:finish(true) end
        if self.automationRoll then self.automationRoll:finish(true) end
        if self.arranger then self.arranger:finish(true) end
        if code==input.KEY.Z then if input.isShiftPressed and input.isShiftPressed() then self:history(true) else self:history(false) end
        elseif code==input.KEY.Y then self:history(true)
        elseif self.arranger then
            if code==input.KEY.A then self.w:selectAllRegions()
            elseif code==input.KEY.D then self.w:batchRegions('duplicate') end
        elseif self.roll then
            local w=self.w;local n=w.selected
            if code==input.KEY.A then w:selectAllNotes(n);self.roll:draw()
            elseif code==input.KEY.C then w:copyNotes(n)
            elseif code==input.KEY.V then w:pasteNotes(n,self.roll.start)
            elseif code==input.KEY.D then w:duplicateNotes(n) end
        end
    elseif self.arranger then
        self.arranger:finish(true)
        if code==input.KEY.Delete then self.w:batchRegions('remove')
        elseif code==input.KEY.LeftArrow then self.w:moveRegions(-1)
        elseif code==input.KEY.RightArrow then self.w:moveRegions(1)
        elseif code==input.KEY.UpArrow then self.w:batchRegions('pitch',1)
        elseif code==input.KEY.DownArrow then self.w:batchRegions('pitch',-1) end
    elseif self.roll then
        local w=self.w
        if code==input.KEY.Delete then w:deleteNotes(w.selected)
        elseif code==input.KEY.LeftArrow then w:editSelected(w.selected,{step=-(w.snap>0 and w.snap or 0.25)})
        elseif code==input.KEY.RightArrow then w:editSelected(w.selected,{step=w.snap>0 and w.snap or 0.25})
        elseif code==input.KEY.UpArrow then w:editSelected(w.selected,{pitch=1})
        elseif code==input.KEY.DownArrow then w:editSelected(w.selected,{pitch=-1}) end
    end
end
function S:updatePlayheads()
    local w=self.w
    if self.arranger then self.arranger:updatePlayhead() end
    if self.playhead and self.roll then
        local roll=self.roll;local source=w:clipSource();local take=w.recording
        local recording=take and take.index==roll.index
        local step=recording and w:recordClock() or nil
        local active
        if recording then
            active=step~=nil;step=step and step-take.origin or 0
        else
            step=w.mode=='song' and w.beat*4 or w.beat*4%(source and source.length or w.project.length)
            active=w.playing and not w.awaiting and not (source and w.mode=='song')
            if active and self.pianoPlaySerial~=w.playSerial then
                self.pianoPlaySerial=w.playSerial
                if step<roll.start or step>=roll.start+roll.steps then roll:pan(step-roll.start) end
            end
        end
        self.playhead.layout.props.visible=active and step>=roll.start and step<roll.start+roll.steps
        self.playhead.layout.props.position=v(roll.x+(step-roll.start)*roll.cw,roll.y)
        self.window:update(self.playhead)
    elseif self.playhead then
        self.playhead.layout.props.visible=w.playing and not w.awaiting
        self.playhead.layout.props.position=v(self.grid.x+math.max(0,w.step%16)*self.grid.cw,self.grid.y)
        self.window:update(self.playhead)
    end
end
function S:frame(now)
    self.window:frame(self)
    Dropdown.frame(self)
    if input.isKeyPressed then
        if input.isKeyPressed(input.KEY.Escape) then self:key(input.KEY.Escape,true) else self.escapeHeld=false end
    end
    -- Native Escape can pop Interface before Lua receives the key. Consuming
    -- it to leave the expanded editor must retain Studio's mouse/input mode.
    if self.restoreInterfaceFrames then
        local frames=self.restoreInterfaceFrames
        self.restoreInterfaceFrames=frames>1 and frames-1 or nil
        if I.UI.getMode()==nil then I.UI.addMode('Interface',{windows={}});return end
    end
    if I.UI.getMode()~='Interface' then self.cb.hide();return end
    TransportKeys.frame(self,not self.w.recording and self.w.page~='recordsetup' and self.cb.transport or nil)
    if self.roll then self.roll:frame() end
    if self.automationRoll then self.automationRoll:frame() end
    if self.arranger then self.arranger:frame() end
    if self.waveEditor then self.waveEditor:frame() end
    if self.samples then self.samples:frame() end
    if self.sampleFocus and self.sampleEditorWaiting and self.samples:info().status~='Loading' then
        self.sampleEditorWaiting=nil;self.w.revision=self.w.revision+1
    end
    if self.mouseRecord and not input.isMouseButtonPressed(1) then self:recordKey(self.mouseRecord,false);self.mouseRecord=nil end
    -- Autosave/roster/status replies may revise the background while a chooser
    -- owns focus. Apply the pending redraw after selection or dismissal.
    if self.revision~=self.w.revision and not self.dropdown and not input.isMouseButtonPressed(1) then self:render() end
    if self.formationView then self.formationView:frame() end
    self:updatePlayheads()
    if now-self.lastFrame<0.1 then return end;self.lastFrame=now
    for _,refresh in ipairs(self.numericRefresh or {}) do refresh() end
    for _,refresh in ipairs(self.simpleRefresh or {}) do refresh() end
    if self.controllerStatus then
        self.controllerStatus.layout.props.text=self.w.recorder.controllers.status or 'Move a mapped knob or fader.';self.window:update(self.controllerStatus)
    end
    local focused=self.pianoFocus or self.arrangeFocus or self.sampleFocus
    self.transport.layout.props.text=string.format('%s | %.1fs | Beat %.1f',self.w.awaiting and 'BUFFER' or self.w.paused and 'PAUSE' or (self.w.playing and 'PLAY' or 'STOP'),self.w.time,self.w.beat+1)
    if not focused then self.transport.layout.props.text=self.transport.layout.props.text..' | '..self.w.project.name..(self.w.dirty and ' *' or '') end
    if not focused and self.w.mode=='song' and (self.w.project.timeline or self.w.song) then
        local view={timeline=self.w.project.timeline or self.w.song,composition=self.w.project.composition}
        local n,d=Project.meterAt(view,self.w.beat)
        self.transport.layout.props.text=self.transport.layout.props.text..string.format('  |  Bar %.2f  %d/%d  %.3g BPM',Project.barPosition(view,self.w.beat),n,d,60000000/Project.tempoAt(view,self.w.beat))
    end
    local limit=math.floor(self.transport.layout.props.size.x/7)
    if #self.transport.layout.props.text>limit then self.transport.layout.props.text=self.transport.layout.props.text:sub(1,math.max(0,limit-3))..'...' end
    self.window:update(self.transport)
    if self.sampleStatus then
        local info=self.samples:info();local t=self.w.project.tracks[self.w.selected]
        local assigned=t and self.w.cb.sampleStatus(t.params.sample) or {status='No part selected'}
        self.sampleStatus.layout.props.text=self.samples:scanStatus()..'  |  Preview: '..info.status
            ..(info.duration and string.format(' / %.3fs',info.duration) or '')..'  |  Part: '..assigned.status
            ..((info.error and info.error~='') and (' / '..info.error) or '')
        self.window:update(self.sampleStatus)
        self:refreshSampleWave()
    end
    if self.librarySampleStatus then
        local info=self.samples:info();local text='Draft: '..info.status..' | '..#self.w.sampleLibrary.entries..'/64 saved entries. '..(info.error or '')
        if self.librarySampleStatus.layout.props.text~=text then self.librarySampleStatus.layout.props.text=text;self.window:update(self.librarySampleStatus) end
    end
    if self.recordText then self.recordText.layout.props.text=self.w:recordStatus();self.window:update(self.recordText) end
    for note,key in pairs(self.recordKeyboard or {}) do key.element.layout.props.color=self.recordHeld and self.recordHeld[note] and c.accent or key.color;self.window:update(key.element) end
    for lane,meter in pairs(self.meters) do meter.layout.props.size=v(math.max(1,220*math.max(0,math.min(1,(20*math.log(math.max(0.001,self.w.cb.meter(lane)))/math.log(10)+60)/60))),3);self.window:update(meter) end
    for n,text in pairs(self.meterLabels) do
        local peak,rms,reduction=0,0,0
        if self.w.cb.meters then peak,rms,reduction=self.w.cb.meters(n) end
        local value=n==0 and string.format('OUTPUT MAX  pre-limiter peak %s dBFS  |  RMS %s dBFS%s',db(peak),db(rms),peak>1 and '  |  LIMITING - lower levels' or '')
            or string.format('Peak %s / RMS %s dBFS  |  GR %.1f dB',db(peak),db(rms),reduction)
        if text.layout.props.text~=value then text.layout.props.text=value;self.window:update(text) end
    end
    if self.busMeter and self.w.cb.busMeters then
        local peak,rms,gr=self.w.cb.busMeters(self.busMeter.slot)
        local text=self.busMeter.element;local value=string.format(self.busMeter.slot==0 and 'OUTPUT MAX peak %s / RMS %s dBFS  |  Linked GR %.1f dB' or 'Member peak %s / RMS %s dBFS  |  GR %.1f dB',db(peak),db(rms),gr)
        if text.layout.props.text~=value then text.layout.props.text=value;self.window:update(text) end
    end
    if self.returnMeter and self.w.cb.returnMeters then
        local delay,reverb=self.w.cb.returnMeters()
        self.returnMeter.layout.props.text='Delay return '..db(delay)..' dBFS  |  Reverb return '..db(reverb)..' dBFS'
        self.window:update(self.returnMeter)
    end
end
function S:destroy()
    if self.w.sampleLibrary and self.w.sampleLibrary.browser==self.samples then self.w.sampleLibrary.browser=nil end
    if self.samples then self.samples:stop() end
    self:releaseAll()
    Dropdown.close(self)
    self.uiClosed=true
    if I.Controls and I.Controls.overrideUiControls then I.Controls.overrideUiControls(false) end
    self.root:destroy();self.window:clearChrome();for _,e in ipairs(self.children) do e:destroy() end
    if I.UI.getMode()=='Interface' then I.UI.removeMode('Interface') end
end
return S
