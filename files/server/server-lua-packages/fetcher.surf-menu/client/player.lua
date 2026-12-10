local mp = require('openmw.mp')
local ui = require('openmw.ui')
local util = require('openmw.util')
local async = require('openmw.async')
local ambient = require('openmw.ambient')
local input = require('openmw.input')
local vfs = require('openmw.vfs')
local I = require('openmw.interfaces')
local Style = require('scripts.multiplayer.fetcher.character-appearance.client.style')

local v = util.vector2
local WIDTH, HEIGHT = 760, 568
local CARD_WIDTH, PHOTO_HEIGHT, CARD_HEIGHT = 354, 199, 234
local CLOSE_WIDTH, CLOSE_HEIGHT = 112, 34
local IMAGE_ROOT = 'textures/fetcher/surf_menu/'
local portraits = {giza = 'giza.dds', kitsune = 'kitsune.dds', mesa = 'mesa.dds', utopia = 'utopia.dds'}
local root

local function callback(fn)
    return async:callback(function(...) fn(...); return false end)
end

local function viewport()
    local windows = ui.layers.indexOf('Windows')
    return windows and ui.layers[windows].size or ui.screenSize()
end

local function close()
    if not root then return end
    root:destroy()
    root = nil
    if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
end

local function scaleLayout(layout, scale)
    local props = layout.props
    if props then
        if props.position then props.position = props.position * scale end
        if props.size then props.size = props.size * scale end
        if props.textSize then props.textSize = math.max(11, math.floor(props.textSize * scale + 0.5)) end
    end
    for _, child in ipairs(layout.content or {}) do scaleLayout(child, scale) end
end

local function card(map, index)
    local x = 18 + ((index - 1) % 2) * (CARD_WIDTH + 16)
    local y = 36 + math.floor((index - 1) / 2) * (CARD_HEIGHT + 8)
    local border = Style.frame(x, y, CARD_WIDTH, CARD_HEIGHT, false)
    local path = IMAGE_ROOT .. portraits[map.id]
    if vfs.fileExists(path) then
        border.content[#border.content + 1] = {type = ui.TYPE.Image, props = {
            position = v(4, 4), size = v(CARD_WIDTH - 8, PHOTO_HEIGHT - 4), resource = ui.texture{path = path},
        }}
    end
    local caption = Style.title(map.label, 4, PHOTO_HEIGHT + 4, CARD_WIDTH - 8, 24, 17)
    border.content[#border.content + 1] = caption
    border.events = {mouseClick = callback(function()
        if not root or not mp.isConnected() then return end
        ambient.playSound('menu click', {scale = false})
        mp.sendToServer('SurfMenu_Travel', {map = map.id})
        close()
    end)}
    return border
end

local function open(data)
    if root then close(); return end
    if not mp.isConnected() or I.UI.getMode() ~= nil then return end

    local contents = {Style.frame(0, 0, WIDTH, HEIGHT, true), Style.title('Surf Maps', 4, 4, WIDTH - 8, 20, 18)}
    local index = 1
    for _, map in ipairs(data.maps or {}) do
        if portraits[map.id] and index <= 4 then
            contents[#contents + 1] = card(map, index)
            index = index + 1
        end
    end
    local button = Style.button('Close', (WIDTH - CLOSE_WIDTH) / 2, HEIGHT - CLOSE_HEIGHT - 12,
        CLOSE_WIDTH, CLOSE_HEIGHT)
    local label = button.content[1].props
    label.position = v(4, 4)
    label.size = v(CLOSE_WIDTH - 8, CLOSE_HEIGHT - 8)
    label.autoSize = false
    label.textAlignV = ui.ALIGNMENT.Center
    button.events = {mouseClick = callback(function()
        ambient.playSound('menu click', {scale = false})
        close()
    end)}
    contents[#contents + 1] = button

    local screen = viewport()
    local scale = math.min(1.25, math.max(0.72, screen.y / 800), (screen.x - 16) / WIDTH, (screen.y - 16) / HEIGHT)
    for _, item in ipairs(contents) do scaleLayout(item, scale) end
    local size = v(WIDTH, HEIGHT) * scale
    root = ui.create{type = ui.TYPE.Widget, layer = 'Windows',
        props = {position = (screen - size) * 0.5, size = size}, content = ui.content(contents)}
    I.UI.addMode('Interface', {windows = {}})
end

return {
    eventHandlers = {SurfMenu_Message = open},
    engineHandlers = {
        onKeyPress = function(event) if event.code == input.KEY.Escape then close() end end,
        onFrame = function()
            if root and (not mp.isConnected() or I.UI.getMode() ~= 'Interface') then close() end
        end,
        onInactive = close,
        onLoad = close,
    },
}
