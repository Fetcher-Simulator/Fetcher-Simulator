local mp = require('openmw.mp')
local ui = require('openmw.ui')
local util = require('openmw.util')
local async = require('openmw.async')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local Style = require('scripts.multiplayer.fetcher.character-appearance.client.style')
local Dropdown = require('scripts.multiplayer.fetcher.character-appearance.client.dropdown')

local v = util.vector2
local W, H = 520, 454
local MIN_W, MIN_H = 390, 385
local ROW_Y, ROW_HEIGHT = 113, 25
local PREFETCH = 10
local BAR_WIDTH, MIN_THUMB = 14, 22
local BORDER = 5
local RESIZE_EDGES = {
    {-1, -1, 'dresize'},  {0, -1, 'vresize'},  {1, -1, 'dresize2'},
    {-1,  0, 'hresize'},                     {1,  0, 'hresize'},
    {-1,  1, 'dresize2'}, {0,  1, 'vresize'},  {1,  1, 'dresize'},
}
local downArrow = ui.texture{path = 'textures/omw_menu_scroll_down.dds'}
local stripe = util.color.rgb(0.105, 0.085, 0.059)
local track = util.color.rgb(0.14, 0.115, 0.078)
local Panel = {}
Panel.__index = Panel
local panel, serial, clock, nextSend = nil, 0, 0, 0

local function callback(fn)
    return async:callback(function(...) fn(...); return false end)
end

local function windowSize()
    local index = ui.layers and ui.layers.indexOf('Windows')
    return index and ui.layers[index].size or ui.screenSize()
end

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(value, maximum))
end

local function button(caption, x, y, width, fn)
    local layout = Style.button(caption, x, y, width, 30)
    layout.events = {mouseClick = callback(function()
        Style.playClick()
        fn()
    end)}
    return layout
end

function Panel:scaleLayout(layout)
    local props = layout.props
    if props then
        if props.position then props.position = props.position * self.scale end
        if props.size then props.size = props.size * self.scale end
        if props.textSize then props.textSize = math.max(11, math.floor(props.textSize * self.scale + 0.5)) end
    end
    for _, child in ipairs(layout.content or {}) do
        if not child.layout then self:scaleLayout(child) end
    end
end

function Panel:create(layout)
    self:scaleLayout(layout)
    return ui.create(layout)
end

-- The shared map dropdown also works with windows that track pointer hover.
function Panel:area() end
function Panel:dragEnd() self.gesture = nil end

function Panel:capacity()
    return clamp(math.floor((self.height - ROW_Y - 91) / ROW_HEIGHT), 1, 180)
end

function Panel:maxOffset()
    return math.max(0, (self.count or 0) - self:capacity())
end

function Panel:fetch(force)
    local first = self.offset
    local last = first + self:capacity()
    if self.count then last = math.min(last, self.count) end

    if not force then
        local cached = self.cacheOffset
        if cached and cached <= first and cached + #self.rows >= last then
            self.wanted, self.sentAt = nil, nil
            return
        end
        local wanted = self.wanted
        if wanted and wanted.offset <= first and wanted.offset + wanted.limit >= last then return end
    end

    serial = serial + 1
    self.wanted = {map = self.map, offset = math.max(0, first - PREFETCH),
        limit = self:capacity() + 2 * PREFETCH, request = serial}
    self.sentAt, self.error = nil, nil
end

function Panel:thumb()
    local bodyHeight = self:capacity() * ROW_HEIGHT
    local thumbHeight = math.max(MIN_THUMB, bodyHeight * self:capacity() / self.count)
    local thumbTop = (bodyHeight - thumbHeight) * self.offset / self:maxOffset()
    return thumbTop, thumbHeight, bodyHeight
end

function Panel:scroll(offset)
    local nextOffset = clamp(math.floor(offset + 0.5), 0, self:maxOffset())
    if nextOffset == self.offset then return end
    self.offset = nextOffset
    self:fetch(false)
    self:draw()
end

function Panel:scrollToPointer(position)
    if self:maxOffset() == 0 then return end
    local _, thumbHeight, bodyHeight = self:thumb()
    local y = (position.y - self.y) / self.scale - ROW_Y
    self:scroll((y - self.gesture.grab) * self:maxOffset() / (bodyHeight - thumbHeight))
end

function Panel:fit(width, height)
    local screen = windowSize()
    local s = self.scale
    local maxW, maxH = math.floor(screen.x / s), math.floor(screen.y / s)
    self.width, self.height = clamp(width, math.min(MIN_W, maxW), maxW), clamp(height, math.min(MIN_H, maxH), maxH)
    self.x = clamp(self.x, 0, math.max(0, screen.x - self.width * s))
    self.y = clamp(self.y, 0, math.max(0, screen.y - self.height * s))
end

local function resizeAxis(position, size, oldPosition, oldSize, minimum, available)
    if size == math.floor(oldSize) then
        return clamp(position, 0, math.max(0, available - oldSize)), oldSize
    end
    if position ~= math.floor(oldPosition) then
        -- Dragging the left or top edge keeps the opposite edge in place.
        local farEdge = clamp(position + size, minimum, available)
        local boundedSize = clamp(size, minimum, farEdge)
        return farEdge - boundedSize, boundedSize
    end
    local space = available - oldPosition
    return oldPosition, clamp(size, math.min(minimum, space), space)
end

function Panel:finishWindowDrag()
    local rect, screen, s = self.windowDrag, self.screen, self.scale
    local width, height
    self.x, width = resizeAxis(rect.position.x, rect.size.x, self.x, self.width * s,
        math.min(MIN_W * s, screen.x), screen.x)
    self.y, height = resizeAxis(rect.position.y, rect.size.y, self.y, self.height * s,
        math.min(MIN_H * s, screen.y), screen.y)
    self.width, self.height = width / s, height / s
    self.windowDrag = nil
    self.offset = math.min(self.offset, self:maxOffset())
    self:fetch(false)
    self:draw()
end

function Panel:windowTemplate()
    local frame = Style.frame(0, 0, 0, 0, true)
    local title = Style.title('Surf Leaderboard', 4, 4, -8, 20, 18)
    self:scaleLayout(frame)
    self:scaleLayout(title)
    frame.props.relativeSize = v(1, 1)
    for _, child in ipairs(frame.content) do child.props.relativeSize = v(1, 1) end
    title.props.relativeSize = v(1, 0)
    local contents = {frame, title,
        {type = ui.TYPE.Widget, external = {slot = true}, props = {relativeSize = v(1, 1)}},
        {type = ui.TYPE.Widget, external = {action = true}, props = {
            position = v(BORDER, BORDER) * self.scale,
            size = v(-2 * BORDER, 19) * self.scale, relativeSize = v(1, 0)}},
    }
    for _, edge in ipairs(RESIZE_EDGES) do
        local x, y, pointer = edge[1], edge[2], edge[3]
        contents[#contents + 1] = {type = ui.TYPE.Widget,
            external = {action = true, move = v(math.max(-x, 0), math.max(-y, 0)), resize = v(x, y)},
            props = {pointer = pointer,
                position = v(x == 0 and BORDER or -math.max(x, 0) * BORDER,
                    y == 0 and BORDER or -math.max(y, 0) * BORDER) * self.scale,
                size = v(x == 0 and -2 * BORDER or BORDER, y == 0 and -2 * BORDER or BORDER) * self.scale,
                relativePosition = v(math.max(x, 0), math.max(y, 0)),
                relativeSize = v(x == 0 and 1 or 0, y == 0 and 1 or 0)}}
    end
    return {content = ui.content(contents)}
end

local function close()
    if not panel then return end
    local old = panel
    panel = nil
    Dropdown.close(old)
    old.root:destroy()
    ui.setFocus(nil)
    if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
end

function Panel:draw()
    -- Updating the root during a native drag resets the captured window geometry.
    if self.windowDrag then return end
    local w, h = self.width, self.height
    local mapsWidth = w - 32
    local maps = button(self.labels[self.map], 16, 40, mapsWidth, function()
        if self.dropdown then Dropdown.close(self); return end
        Dropdown.open(self, self.maps, self.map, function(id)
            if id == self.map then return end
            self.map, self.offset, self.count, self.personal, self.cacheOffset = id, 0, nil, nil, nil
            self.rows = {}
            self:fetch(true)
            self:draw()
        end, 75)
    end)
    local mapText = maps.content[1].props
    mapText.size, mapText.textAlignH = v(mapsWidth - 38, mapText.size.y), ui.ALIGNMENT.Start
    maps.content[#maps.content + 1] = {type = ui.TYPE.Image,
        props = {position = v(mapsWidth - 24, 9), size = v(12, 12), resource = downArrow}}

    local scrollable = self:maxOffset() > 0
    local rowWidth = w - 32 - (scrollable and BAR_WIDTH + 6 or 0)
    local timeX = 16 + rowWidth - 115
    local contents = {maps,
        Style.label('Rank', 21, 87, 65, 15, true),
        Style.label('Character', 88, 87, timeX - 94, 15, true),
        Style.label('Best time', timeX, 87, 110, 15, true)}

    local rowCount = self.count and math.min(self:capacity(), self.count - self.offset) or 0
    for i = 1, rowCount do
        local y = ROW_Y + (i - 1) * ROW_HEIGHT
        local index = self.offset + i
        local row = self.cacheOffset and self.rows[index - self.cacheOffset]
        if row then
            if index % 2 == 1 then contents[#contents + 1] = Style.image(16, y, rowWidth, 24, stripe) end
            local rank = Style.label(tostring(row.rank), 21, y + 2, 63, 15)
            local name = Style.label(row.name, 88, y + 2, timeX - 94, 15)
            local time = Style.label(row.time, timeX, y + 2, 110, 15)
            local color = row.own and Style.header or Style.normal
            rank.props.textColor, name.props.textColor, time.props.textColor = color, color, color
            contents[#contents + 1] = rank
            contents[#contents + 1] = name
            contents[#contents + 1] = time
        end
    end

    if scrollable then
        local thumbTop, thumbHeight, bodyHeight = self:thumb()
        local x = w - 16 - BAR_WIDTH
        local press = callback(function(event)
            if event.button ~= 1 then return end
            Dropdown.close(self)
            local y = (event.position.y - self.y) / self.scale - ROW_Y
            local grab = (y >= thumbTop and y <= thumbTop + thumbHeight) and y - thumbTop or thumbHeight / 2
            self.gesture = {grab = grab}
            self:scrollToPointer(event.position)
        end)
        local bar = Style.image(x, ROW_Y, BAR_WIDTH, bodyHeight, track)
        local thumb = Style.filled(x, ROW_Y + thumbTop, BAR_WIDTH, thumbHeight)
        bar.events, thumb.events = {mousePress = press}, {mousePress = press}
        contents[#contents + 1] = bar
        contents[#contents + 1] = thumb
    end

    local status = self.error or (self.wanted and 'Loading standings…')
        or (self.personal and ('Your best  ' .. self.personal.time .. '   Rank ' .. self.personal.rank))
        or (self.count == 0 and 'No recorded runs yet.' or 'No personal best yet.')
    contents[#contents + 1] = Style.label(status, 21, h - 87, w - 42, 15)
    if scrollable then
        contents[#contents + 1] = Style.label(string.format('%d–%d of %d', self.offset + 1,
            self.offset + rowCount, self.count), 21, h - 41, w - 240, 15)
    end
    contents[#contents + 1] = button('Refresh', w - 212, h - 47, 87, function()
        self:fetch(true)
        self:draw()
    end)
    contents[#contents + 1] = button('Close', w - 113, h - 47, 88, close)

    for _, layout in ipairs(contents) do self:scaleLayout(layout) end
    local position, size = v(self.x, self.y), v(w * self.scale, h * self.scale)
    if self.root then
        self.root.layout.props.position, self.root.layout.props.size = position, size
        self.root.layout.content = ui.content(contents)
        self.root:update()
    else
        self.root = ui.create{type = ui.TYPE.Window, layer = 'Windows', props = {position = position, size = size},
            template = self:windowTemplate(), content = ui.content(contents),
            events = {windowDrag = callback(function(event)
                Dropdown.close(self)
                self:dragEnd()
                self.windowDrag = event
            end)}}
    end
end

local function open(data)
    if panel then close(); return end
    if not mp.isConnected() or I.UI.getMode() ~= nil then return end
    local labels = {}
    for _, map in ipairs(data.maps) do labels[map.id] = map.label end
    if not labels[data.map] then return end
    local screen = windowSize()
    local scale = math.min(1.25, math.max(0.72, screen.y / 800), (screen.x - 20) / W, (screen.y - 20) / H)
    local self = setmetatable({width = W, height = H, scale = scale, x = (screen.x - W * scale) / 2,
        y = (screen.y - H * scale) / 2, screen = screen, labels = labels, maps = data.maps,
        map = data.map, offset = 0, rows = {}}, Panel)
    self:fetch(true)
    self:draw()
    I.UI.addMode('Interface', {windows = {}})
    panel = self
end

local function updatePage(data)
    local self = panel
    if not self or not self.wanted or data.request ~= self.wanted.request then return end
    self.wanted, self.sentAt = nil, nil
    if data.error then
        self.error = data.error
    else
        self.count, self.cacheOffset, self.rows, self.personal = data.count, data.offset, data.rows, data.personal
        self.offset = math.min(self.offset, self:maxOffset())
        self:fetch(false)
    end
    self:draw()
end

return {
    eventHandlers = {SurfLeaderboard_Message = function(data)
        if data.op == 'open' then open(data) else updatePage(data) end
    end},
    engineHandlers = {
        onKeyPress = function(event) if event.code == input.KEY.Escape then close() end end,
        onMouseWheel = function(delta)
            if not panel then return end
            if panel.dropdown then panel.dropdown:wheel(delta); return end
            local p = (ui.getMousePosition() - v(panel.x, panel.y)) / panel.scale
            if p.x >= 16 and p.x <= panel.width - 16 and p.y >= ROW_Y
                and p.y <= ROW_Y + panel:capacity() * ROW_HEIGHT then
                panel:scroll(panel.offset - delta * 3)
            end
        end,
        onFrame = function(dt)
            clock = clock + dt
            if not panel then return end
            if not mp.isConnected() or I.UI.getMode() ~= 'Interface' then close(); return end
            local screen = windowSize()
            if screen.x ~= panel.screen.x or screen.y ~= panel.screen.y then
                Dropdown.close(panel)
                panel.gesture = nil
                panel.windowDrag = nil
                panel.screen = screen
                panel:fit(panel.width, panel.height)
                panel.offset = math.min(panel.offset, panel:maxOffset())
                panel:fetch(false)
                panel:draw()
            end
            if panel.windowDrag and not input.isMouseButtonPressed(1) then panel:finishWindowDrag() end
            if panel.gesture then
                panel:scrollToPointer(ui.getMousePosition())
                if not input.isMouseButtonPressed(1) then panel:dragEnd() end
            end
            if panel.wanted and not panel.sentAt and clock >= nextSend then
                panel.sentAt, nextSend = clock, clock + 0.25
                mp.sendToServer('SurfLeaderboard_Request', panel.wanted)
            elseif panel.sentAt and clock - panel.sentAt > 5 then
                updatePage({request = panel.wanted.request, error = 'The server did not return standings.'})
            end
        end,
        onInactive = close,
        onLoad = close,
    },
}
