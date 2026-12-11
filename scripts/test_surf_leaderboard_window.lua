local repo = arg[1] or '.'
local base = repo .. '/files/server/server-lua-packages/'
local function load(path) return assert(loadfile(base .. path))() end

local Vec = {}
local function vec(x, y) return setmetatable({x = x, y = y}, Vec) end
Vec.__mul = function(a, b) return vec(a.x * b, a.y * b) end
Vec.__sub = function(a, b) return vec(a.x - b.x, a.y - b.y) end
Vec.__div = function(a, b) return vec(a.x / b, a.y / b) end

local cursor, held, mode = vec(0, 0), false, nil
local root, requests, updates = nil, {}, 0
local viewport = vec(1300, 800)
local ui = {
    TYPE = {Widget = 'Widget', Window = 'Window', Image = 'Image', Flex = 'Flex'},
    ALIGNMENT = {Start = 'Start', Center = 'Center'},
    layers = {{size = viewport}, indexOf = function() return 1 end},
    content = function(items) return items end,
    texture = function(args) return args end,
    getMousePosition = function() return cursor end,
    setFocus = function() end,
    create = function(layout)
        root = {layout = layout, update = function() updates = updates + 1 end,
            destroy = function() root = nil end}
        return root
    end,
}
package.loaded['openmw.ui'] = ui
local clicks = 0
package.loaded['openmw.ambient'] = {playSound = function(id, options)
    assert(id == 'menu click' and options.scale == false)
    clicks = clicks + 1
end}
package.loaded['openmw.util'] = {vector2 = vec, color = {rgb = function(...) return {...} end}}
package.loaded['openmw.input'] = {KEY = {Escape = 1}, isMouseButtonPressed = function() return held end}
package.loaded['openmw.async'] = {callback = function(_, fn) return fn end}
package.loaded['openmw.mp'] = {
    isConnected = function() return true end,
    sendToServer = function(_, data) requests[#requests + 1] = data end,
}
local text = {props = {textColor = {}}}
package.loaded['openmw.interfaces'] = {MWUI = {templates = {textNormal = text, textHeader = text}}, UI = {
    addMode = function(value) mode = value end,
    getMode = function() return mode end,
    removeMode = function(value) if mode == value then mode = nil end end,
}}
local stylePath = 'scripts.multiplayer.fetcher.character-appearance.client.style'
package.loaded[stylePath] = load('fetcher.character-appearance/client/style.lua')
package.loaded['scripts.multiplayer.fetcher.character-appearance.client.dropdown'] =
    load('fetcher.character-appearance/client/dropdown.lua')

local leaderboard = load('fetcher.surf-leaderboard/client/player.lua')
local send = leaderboard.eventHandlers.SurfLeaderboard_Message
local frame = leaderboard.engineHandlers.onFrame
send({op = 'open', map = 'mesa', maps = {{id = 'mesa', label = 'Surf Mesa'}}})
assert(root.layout.type == ui.TYPE.Window, 'leaderboard uses native window drags')
local directions = {}
for _, child in ipairs(root.layout.template.content) do
    local ext = child.external
    if ext and ext.resize then
        local x, y = ext.resize.x, ext.resize.y
        directions[x .. ',' .. y] = true
        assert(ext.move.x == math.max(0, -x) and ext.move.y == math.max(0, -y))
        assert(child.props.pointer:find('resize', 1, true), 'border advertises resizing')
    end
end
for x = -1, 1 do
    for y = -1, 1 do
        if x ~= 0 or y ~= 0 then assert(directions[x .. ',' .. y], 'all eight borders are resizable') end
    end
end

frame(0.3)
local rows = {}
for i = 1, 40 do rows[i] = {rank = i, name = 'Racer ' .. i, time = '0:12.345'} end
local drag = root.layout.events.windowDrag
held = true
drag({position = vec(390, 173), size = vec(740, 625)})
local previousUpdates = updates
send({request = requests[1].request, count = #rows, offset = 0, rows = rows})
frame(0.3)
assert(updates == previousUpdates, 'standings arriving mid-drag preserve the native window capture')
held = false
frame(0.3)
assert(root.layout.props.size.x == 740 and root.layout.props.size.y == 625)
local function hasText(text)
    for _, child in ipairs(root.layout.content) do
        if child.props.text == text then return true end
    end
    return false
end
assert(hasText('1–16 of 40'), 'larger window shows more standings')
cursor = vec(root.layout.props.position.x + 50, root.layout.props.position.y + 130)
leaderboard.engineHandlers.onMouseWheel(-1)
assert(hasText('4–19 of 40'), 'standings remain scrollable after resizing')

local old = root.layout.props
assert(old.minSize.x == 390 and old.minSize.y == 385, 'native drag receives the minimum window size')
local function assertFitsWidth(children, width)
    for _, child in ipairs(children) do
        local props = child.props
        local left = (props.position and props.position.x or 0)
            + (props.relativePosition and props.relativePosition.x * width or 0)
        local extent = (props.size and props.size.x or 0)
            + (props.relativeSize and props.relativeSize.x * width or 0)
        assert(left >= 0 and extent >= 0 and left + extent <= width + 0.001,
            'layout must fit the current width during a native drag')
        if child.content then assertFitsWidth(child.content, extent) end
    end
end
-- These are the layouts from the wider window, before the release redraw runs.
assertFitsWidth(root.layout.content, old.minSize.x)
local mapControl = root.layout.content[1]
for i = 1, 2 do
    local frame = mapControl.content[i].props
    assert(frame.size.x == 0 and frame.relativeSize.x == 1, 'map frame spans the dropdown arrow')
end

local right, bottom = old.position.x + old.size.x, old.position.y + old.size.y
drag({position = vec(right - 50, bottom - 60), size = vec(50, 60)})
frame(0.3)
local resized = root.layout.props
assert(resized.size.x == 390 and resized.size.y == 385, 'minimum size is enforced')
assert(resized.position.x + resized.size.x == right and resized.position.y + resized.size.y == bottom,
    'shrinking from the upper left anchors the opposite edges')
assert(hasText('4–10 of 40'), 'shrinking recomputes visible rows and the scroll range')
assert(clicks == 0, 'opening, scrolling and resizing are silent')
local footer = {}
for _, child in ipairs(root.layout.content) do
    local label = child.events and child.content and child.content[1].props
    if label and (label.text == 'Refresh' or label.text == 'Close') then
        assert(label.autoSize == false, 'footer text uses the button area')
        assert(label.textAlignH == ui.ALIGNMENT.Center and label.textAlignV == ui.ALIGNMENT.Center)
        assert(label.position.x * 2 + label.size.x == child.props.size.x)
        assert(label.position.y * 2 + label.size.y == child.props.size.y)
        footer[label.text] = child
    end
end
assert(footer.Refresh and footer.Close, 'both footer buttons are present')
local previousRequests = #requests
footer.Refresh.events.mouseClick()
assert(clicks == 1, 'refresh plays one menu click')
frame(0.5)
assert(#requests == previousRequests + 1, 'refresh requests updated standings')
footer.Close.events.mouseClick()
assert(clicks == 2 and not root and not mode, 'close plays one menu click and dismisses the window')
print('Surf leaderboard window passed resize, input capture, scrolling and footer button checks')
