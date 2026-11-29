local ui=require('openmw.ui');local util=require('openmw.util');local async=require('openmw.async');local input=require('openmw.input')
local Format=require('scripts.multiplayer.fetcher.procedural-synth.shared.project')(require('scripts.multiplayer.fetcher.procedural-synth.shared.schema'))
local R={};R.__index=R;local v=util.vector2;local white=ui.texture{path='white'}
local c={bg=util.color.rgb(0.075,0.09,0.12),line=util.color.rgb(0.14,0.17,0.21),clip=util.color.rgb(0.35,0.65,0.95),selected=util.color.rgb(0.2,0.85,0.72),text=util.color.rgb(0.035,0.045,0.063)}
c.midi=util.color.rgb(.22,.33,.49);c.midiText=util.color.rgb(.86,.92,1)
local function rect(x,y,w,h,color) return {type=ui.TYPE.Image,props={position=v(x,y),size=v(w,h),resource=white,color=color}} end
local function cb(fn) return async:callback(function(e) fn(e);return false end) end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
function R.new(owner,content)
    local w=owner.w
    local self=setmetatable({owner=owner,w=w,x=190,y=owner.arrangeFocus and 181 or 292,width=owner.width-240,height=math.max(264,(owner.height or 695)-(owner.arrangeFocus and 320 or 431)),pool={},labels={},grids={},page=w.arrangePage or 0},R)
    self.midiRegions={}
    self.map=w.project.timeline and w.project or {timeline=w.song,composition=w.project.composition}
    self.rh=self.height/8
    self.bars=w.arrangeBars or 8
    local finish=self.map.timeline and self.map.timeline.beats*4 or Format.barStart(self.map,self.bars+1)*4
    for _,t in ipairs(w.project.tracks) do for _,r in ipairs(t.arrangement and t.arrangement.regions or {}) do finish=math.max(finish,r.s+r.l) end end
    self.contentBars=Format.barAt(self.map,math.max(0,finish/4-1e-8))
    self.workspaceBars=w.project.composition and 256 or math.min(4096,math.max(256,self.contentBars+self.bars))
    self.maximum=math.max(0,self.workspaceBars-self.bars)
    w.arrangeBar=clamp(w.arrangeBar or 0,0,self.maximum);self:view()
    for row=1,8 do
        local index=self.page*8+row;local t=w.project.tracks[index]
        if t then
            content[#content+1]=owner:button(index..' '..t.name:sub(1,17),20,self.y+(row-1)*self.rh,160,function()
                if not w:leaveClip() then return end;w.selected=index;w.arrangeClip=1;w.regionIndex=nil;w.regionSelection={};w.revision=w.revision+1
            end,w.selected==index)
            local grid=rect(self.x,self.y+(row-1)*self.rh,self.width,self.rh-3,c.bg);local cells={}
            self.grids[#self.grids+1]=owner:element(grid);grid=self.grids[#self.grids].layout
            grid.content=ui.content(cells);grid.events={mousePress=cb(function(e)
                if e.button~=1 then return end
                local point=self:point(e);local step=Format.barStart(w.project,Format.barAt(w.project,(self.start+point.x/self.cw)/4))*4
                w:placeClip(index,w.selected==index and (w.arrangeClip or 1) or 1,math.max(0,step))
                w.selected=index
            end)};content[#content+1]=self.grids[#self.grids]
            local span=w:arrangeMidiSpan(index)
            if span then
                local layout=rect(0,0,1,1,c.midi)
                local text=owner:element{type=ui.TYPE.Text,props={position=v(5,4),size=v(1,22),text='MIDI | '..t.name,textSize=10,textColor=c.midiText}}
                layout.content=ui.content{text}
                layout.events={mousePress=cb(function(e)
                    if e.button==1 then self:openMidiPart(index,span) end
                end)}
                local element=owner:element(layout);content[#content+1]=element
                self.midiRegions[#self.midiRegions+1]={element=element,text=text,row=row,span=span}
            end
            for id,r in ipairs(t.arrangement and t.arrangement.regions or {}) do
                local slot=#self.pool+1;local layout=rect(0,0,1,1,c.clip)
                local text=owner:element{type=ui.TYPE.Text,props={position=v(5,5),size=v(1,22),text='',textSize=10,textColor=c.text}}
                layout.content=ui.content{text};layout.events={mousePress=cb(function(e) self:press(slot,e) end),mouseMove=cb(function(e) self:move(e) end)}
                local element=owner:element(layout);content[#content+1]=element
                self.pool[slot]={element=element,text=text,index=index,id=id,track=t,row=row}
            end
        end
    end
    self.thumb=owner:element(rect(0,0,20,12,c.selected))
    local function scroll(e)
        local point=self:point(e);local width=self.width-self.thumbWidth
        local start=width>0 and clamp((point.x-self.thumbWidth/2)/width,0,1)*self.maximum or 0
        w.arrangeBar=math.floor(start+0.5);self:draw()
    end
    local events={mousePress=cb(function(e) if e.button==1 then self.scrolling=true;scroll(e) end end),mouseMove=cb(function(e) if self.scrolling then scroll(e) end end)}
    local barLayout=rect(self.x,self.y+self.height+9,self.width,12,c.line);barLayout.content=ui.content{self.thumb};barLayout.events=events
    self.thumb.layout.events=events;content[#content+1]=barLayout
    self.playhead=owner:element(rect(self.x,self.y,2,self.height,c.selected));content[#content+1]=self.playhead
    self.ruler=owner:element(rect(self.x,self.y-23,self.width,23,c.bg))
    self.ruler.layout.events={mousePress=cb(function(e) self:rulerPress('seek',e) end),mouseMove=cb(function(e) self:rulerMove(e) end)}
    content[#content+1]=self.ruler
    for _,kind in ipairs{'first','last','seek'} do
        local handle=owner:element(rect(0,0,10,kind=='seek' and 10 or 8,kind=='seek' and c.selected or c.clip))
        handle.layout.events={mousePress=cb(function(e) self:rulerPress(kind,e) end),mouseMove=cb(function(e) self:rulerMove(e) end)}
        self[kind..'Handle']=handle;content[#content+1]=handle
    end
    self:draw();return self
end
function R:openMidiPart(index,span)
    local w=self.w
    if w.recording or not w:leaveClip() then return end
    w.selected=index;w.regionIndex=nil;w.regionSelection={};w:selectNote(index)
    w.bar=math.floor(span.start/16);w.rollStart=w.bar*16
    w.base=clamp(math.floor(span.pitch/12)*12,0,116)
    w.page='piano';w.revision=w.revision+1
    if self.owner.arrangeFocus then self.owner:setArrangeFocus(false) end
end
function R:rulerPress(kind,e)
    if e.button~=1 or self.w.recording then return end
    local first,last,enabled=self.w:songLoop()
    self.rulerDrag={kind=kind,first=first,last=last,enabled=enabled}
    self:rulerMove(e)
    if kind=='seek' then self.rulerDrag.initial=self.rulerDrag.beat;self.w:seek(self.rulerDrag.beat) end
end
function R:rulerMove(e)
    local drag=self.rulerDrag;if not drag then return end
    local beat=math.max(0,(self.start+clamp(self:point(e).x,0,self.width)/self.cw)/4)
    if drag.kind=='seek' then
        drag.beat=math.floor(beat*4+.5)/4
    else
        local bar=clamp(math.floor(Format.barPosition(self.map,beat)+.5),1,self.workspaceBars+1)
        if drag.kind=='first' then drag.first=math.min(bar,drag.last-1) else drag.last=math.max(bar,drag.first+1) end
    end
    self:updateRuler();self:updatePlayhead()
end
function R:updateRuler()
    local first,last,enabled=self.w:songLoop()
    if self.rulerDrag and self.rulerDrag.kind~='seek' then first,last=self.rulerDrag.first,self.rulerDrag.last;enabled=true end
    local a=(Format.barStart(self.map,first)*4-self.start)*self.cw
    local b=(Format.barStart(self.map,last)*4-self.start)*self.cw
    local cells={}
    if enabled and b>0 and a<self.width then cells[#cells+1]=rect(clamp(a,0,self.width),0,clamp(b,0,self.width)-clamp(a,0,self.width),4,c.clip) end
    local stride=1;while self.width/self.bars*stride<30 do stride=stride*2 end
    for n=1,self.bars,stride do
        local at=(Format.barStart(self.map,self.w.arrangeBar+n)*4-self.start)*self.cw
        cells[#cells+1]={type=ui.TYPE.Text,props={position=v(at+3,7),size=v(45,15),text=tostring(self.w.arrangeBar+n),textSize=10,textColor=c.selected}}
    end
    self.ruler.layout.content=ui.content(cells);self.owner.window:update(self.ruler)
    for _,entry in ipairs{{self.firstHandle,a},{self.lastHandle,b}} do
        local handle,x=entry[1],entry[2];handle.layout.props.visible=x>=0 and x<=self.width
        handle.layout.props.position=v(self.x+clamp(x-5,0,self.width-10),self.y-23);self.owner.window:update(handle)
    end
end
function R:point(e)
    local p=self.owner.root and self.owner.root.layout.props.position or v(0,0);local scale=self.owner.window.scale
    if e.position then return v((e.position.x-p.x)/scale-self.x-(self.owner.bodyOffset or 0),(e.position.y-p.y)/scale-38-self.y) end
    return v(e.offset.x/scale,e.offset.y/scale)
end
function R:press(slot,e)
    if e.button~=1 then return end
    local entry=self.pool[slot];local r=entry.track.arrangement.regions[entry.id]
    local w=self.w;local selected=false
    for _,e in ipairs(w:selectedRegions()) do if e.track==entry.index and e.id==entry.id then selected=true end end
    if input.isShiftPressed and input.isShiftPressed() then
        w:selectRegion(entry.index,entry.id,true);w.revision=w.revision+1;self:draw();return
    end
    if not selected then w:selectRegion(entry.index,entry.id,false) end
    w.regionTrack=entry.index;w.regionIndex=entry.id;w.selected=entry.index;w.arrangeClip=r.clip
    local width=entry.element.layout.props.size.x
    self.drag={entry=entry,x=self:point(e).x,source=r,s=r.s,l=r.l,delta=0,selected=w:selectedRegions(),resize=e.offset and e.offset.x>=width-math.min(width*0.3,8*self.owner.window.scale) and r.s+r.l<=self.start+self.steps}
    self:draw()
end
function R:move(e)
    local d=self.drag;if not d then return end
    local p=self.w.project
    local current=Format.barPosition(p,(self.start+self:point(e).x/self.cw)/4)
    local origin=Format.barPosition(p,(self.start+d.x/self.cw)/4)
    local delta=math.floor(current-origin+0.5)
    if delta==0 then d.delta=0;d.s,d.l=d.source.s,d.source.l;self:draw();return end
    if d.resize then
        local startBar=Format.barAt(p,d.source.s/4);local endBar=Format.barAt(p,(d.source.s+d.source.l)/4)
        d.l=math.max((Format.barStart(p,startBar+1)-Format.barStart(p,startBar))*4,Format.barStart(p,math.max(startBar+1,endBar+delta))*4-d.source.s)
    else
        local bar=Format.barAt(p,d.source.s/4);local first=d.source.s
        for _,e in ipairs(d.selected) do first=math.min(first,e.region.s) end
        d.delta=math.max(-first,(Format.barStart(p,math.max(1,bar+delta))-Format.barStart(p,bar))*4)
        d.s=d.source.s+d.delta
    end
    self:draw()
end
function R:finish(cancel)
    local ruler=self.rulerDrag;self.rulerDrag=nil
    if ruler and cancel then self:updateRuler();self:updatePlayhead() end
    if ruler and not cancel then
        if ruler.kind=='seek' then if ruler.beat~=ruler.initial then self.w:seek(ruler.beat) end
        else self.w:setSongLoop(ruler.first,ruler.last,true) end
    end
    local d=self.drag;self.drag=nil
    if self.scrolling then self.scrolling=nil;if not cancel then self.w.revision=self.w.revision+1 end end
    if d and not cancel and self.w.project.tracks[d.entry.index]==d.entry.track then
        if d.resize and d.l~=d.source.l then self.w:changeRegion(d.entry.index,d.entry.id,{l=d.l})
        elseif not d.resize and d.delta~=0 then self.w:batchRegions('move',d.delta)
        else self.w.revision=self.w.revision+1 end
    end
end
function R:frame()
    if not input.isMouseButtonPressed(1) then self:finish(false) end
end
function R:updatePlayhead()
    local step=(self.w.playing and self.w.beat or self.w.cursorBeat or 0)*4
    if self.rulerDrag and self.rulerDrag.kind=='seek' then step=self.rulerDrag.beat*4 end
    if self.w.mode=='clips' then step=step%self.w.project.length end
    local active=self.w.playing and not self.w.awaiting and (self.w.mode=='song' or self.w.mode=='clips')
    if active and self.owner.arrangePlaySerial~=self.w.playSerial then
        self.owner.arrangePlaySerial=self.w.playSerial
        if step<self.start or step>=self.start+self.steps then
            self.w.arrangeBar=clamp(Format.barAt(self.map,step/4)-1,0,self.maximum);self:draw()
        end
    end
    local visible=step>=self.start and step<self.start+self.steps
    self.playhead.layout.props.visible=visible
    self.playhead.layout.props.position=v(self.x+(step-self.start)*self.cw,self.y);self.owner.window:update(self.playhead)
    if self.seekHandle then
        self.seekHandle.layout.props.visible=visible
        self.seekHandle.layout.props.position=v(self.x+clamp((step-self.start)*self.cw-5,0,self.width-10),self.y-11)
        self.owner.window:update(self.seekHandle)
    end
end
function R:view()
    self.start=Format.barStart(self.map,self.w.arrangeBar+1)*4
    self.bar=Format.barBeats(self.map,self.start/4)*4
    self.steps=Format.barStart(self.map,self.w.arrangeBar+self.bars+1)*4-self.start;self.cw=self.width/self.steps
end
function R:draw()
    self:view();local cells={}
    for index=1,self.bars do
        local bar=self.w.arrangeBar+index;local at=(Format.barStart(self.map,bar)*4-self.start)*self.cw
        cells[#cells+1]=rect(at,0,1,self.rh-3,c.line)
    end
    for _,grid in ipairs(self.grids) do grid.layout.content=ui.content(cells);self.owner.window:update(grid) end
    for _,entry in ipairs(self.midiRegions) do
        local left=math.max(entry.span.start,self.start);local right=math.min(entry.span.finish,self.start+self.steps)
        local props=entry.element.layout.props
        props.visible=right>left;props.position=v(self.x+(left-self.start)*self.cw,self.y+(entry.row-1)*self.rh)
        props.size=v(math.max(1,(right-left)*self.cw-1),self.rh-10)
        entry.text.layout.props.size=v(math.max(1,props.size.x-8),22)
        self.owner.window:update(entry.text);self.owner.window:update(entry.element)
    end
    local selected={};for _,e in ipairs(self.w:selectedRegions()) do selected[e.track..':'..e.id]=true end
    for _,entry in ipairs(self.pool) do
        local r=entry.track.arrangement.regions[entry.id];local s,l=r.s,r.l
        if self.drag then
            if self.drag.resize and self.drag.entry==entry then l=self.drag.l
            elseif not self.drag.resize and selected[entry.index..':'..entry.id] then s=s+self.drag.delta end
        end
        local left,right=math.max(s,self.start),math.min(s+l,self.start+self.steps);local props=entry.element.layout.props
        props.visible=right>left;props.position=v(self.x+(left-self.start)*self.cw,self.y+(entry.row-1)*self.rh)
        props.size=v(math.max(3,(right-left)*self.cw-2),self.rh-4)
        props.color=selected[entry.index..':'..entry.id] and c.selected or r.mute and c.line or c.clip
        local clip=entry.track.arrangement.clips[r.clip]
        entry.text.layout.props.text=clip.name..((r.offset or 0)>0 and string.format(' @%.3gQ',r.offset/4) or '')..(r.transpose~=0 and string.format(' %+d',r.transpose) or '')..(r.mute and ' [M]' or '')
        entry.text.layout.props.size=v(math.max(1,props.size.x-8),22)
        self.owner.window:update(entry.text);self.owner.window:update(entry.element)
    end
    self.thumbWidth=math.max(18,self.width*self.bars/(self.maximum+self.bars))
    self.thumb.layout.props.position=v(self.maximum>0 and (self.width-self.thumbWidth)*self.w.arrangeBar/self.maximum or 0,0)
    self.thumb.layout.props.size=v(self.thumbWidth,12);self.owner.window:update(self.thumb)
    self:updateRuler();self:updatePlayhead()
end
return R
