local mp = require('mp')

local maps = {
    {id = 'surf_kitsune_mw', label = 'Surf Kitsune', search = 'Surf Kitsune surf_kitsune_mw'},
    {id = 'surf_giza', label = 'Surf Giza', search = 'Surf Giza surf_giza'},
    {id = 'surf_mesa_mw', label = 'Surf Mesa', search = 'Surf Mesa surf_mesa_mw'},
    {id = 'surf_utopia_mw', label = 'Surf Utopia', search = 'Surf Utopia surf_utopia_mw'},
}
local labels = {}
for _, map in ipairs(maps) do labels[map.id] = map.label end

local STORAGE = 'SurfLeaderboard'
local PAGE_SIZE = 10
local MAX_RANGE_SIZE = 200
local MAX_OFFSET = 10000000
local MAX_RUN_MS = 24 * 60 * 60 * 1000
local boards, kitsune, lastRequest = {}, {}, {}
local lastTick = 0

local function validTime(ms)
    return type(ms) == 'number' and ms > 0 and ms <= MAX_RUN_MS and ms % 1 == 0
end

local function timeText(ms)
    return string.format('%d:%06.3f', math.floor(ms / 60000), (ms % 60000) / 1000)
end

local function boardFor(map)
    local board = boards[map]
    if board then return board end

    -- Use the server's existing SQLite character storage so a forced fixture restart
    -- cannot lose a completed run. Only read the character directory once per map.
    board = {entries = {}}
    local offset = 0
    while true do
        local page = mp.browseDatabaseTable('characters', offset, 100)
        if not page then return end
        for _, row in ipairs(page.rows) do
            local id = tonumber(row.id)
            if id and id > 0 then
                local ms = mp.getCharacterStorageForCharacter(id, STORAGE, map)
                if validTime(ms) then board.entries[id] = {id = id, name = row.name, ms = ms} end
            end
        end
        offset = offset + page.limit
        if offset >= page.totalRows then break end
    end
    boards[map] = board
    return board
end

local function ordered(board)
    if board.ranked then return board.ranked end
    local rows = {}
    for _, entry in pairs(board.entries) do rows[#rows + 1] = entry end
    table.sort(rows, function(a, b)
        if a.ms ~= b.ms then return a.ms < b.ms end
        return a.id < b.id
    end)
    for i, row in ipairs(rows) do
        row.rank = i > 1 and row.ms == rows[i - 1].ms and rows[i - 1].rank or i
    end
    board.ranked = rows
    return rows
end

local function recordFinish(guid, map, elapsed)
    local player = mp.getPlayer(guid)
    if not player or player.cell ~= map or not labels[map] or type(elapsed) ~= 'number' then return end
    local ms = math.floor(elapsed * 1000 + 0.5)
    if not validTime(ms) then return end

    local id = player.characterId or 0
    local previous = id > 0 and mp.getCharacterStorageForCharacter(id, STORAGE, map)
    if id > 0 and (not validTime(previous) or ms < previous) then
        if mp.setCharacterStorageForCharacter(id, STORAGE, map, ms) then
            local board = boards[map]
            if board then
                board.entries[id] = {id = id, name = player.name, ms = ms}
                board.ranked = nil
            end
            player:sendMessage('Personal best for ' .. labels[map] .. '  ' .. timeText(ms))
        else
            mp.log('[SurfLeaderboard] Could not save personal best for ' .. tostring(id))
        end
    end
    mp.broadcast(string.format('%s finished %s in %s.', player.name, labels[map], timeText(ms)))
end

local function sendStandings(player, map, request, page, offset, limit)
    local ok, board = pcall(boardFor, map)
    if not ok or not board then
        mp.log('[SurfLeaderboard] Could not load standings for ' .. map)
        mp.send(player.guid, 'SurfLeaderboard_Message', {request = request, error = 'Standings are unavailable.'})
        return
    end
    local ranked = ordered(board)
    local pageCount = math.max(1, math.ceil(#ranked / PAGE_SIZE))
    if page then
        page = math.min(page, pageCount)
        offset, limit = (page - 1) * PAGE_SIZE, PAGE_SIZE
    else
        offset = math.min(offset, math.max(0, #ranked - limit))
    end
    local rows = {}
    for i = offset + 1, math.min(offset + limit, #ranked) do
        local row = ranked[i]
        rows[#rows + 1] = {rank = row.rank, name = row.name, time = timeText(row.ms), own = row.id == player.characterId}
    end
    local own = board.entries[player.characterId]
    mp.send(player.guid, 'SurfLeaderboard_Message', {request = request, map = map, page = page,
        pageCount = pageCount, count = #ranked, offset = offset, rows = rows,
        personal = own and {rank = own.rank, time = timeText(own.ms)}})
end

local function wholeNumber(value, low, high)
    return type(value) == 'number' and value >= low and value <= high and value % 1 == 0
end

local function requestStandings(data)
    if type(data) ~= 'table' or type(data.pid) ~= 'number' or type(data.map) ~= 'string' or not labels[data.map]
        or not wholeNumber(data.request, 1, 9007199254740991) then
        return
    end
    local page, offset, limit
    if data.offset ~= nil or data.limit ~= nil then
        if not wholeNumber(data.offset, 0, MAX_OFFSET) or not wholeNumber(data.limit, 1, MAX_RANGE_SIZE) then return end
        offset, limit = data.offset, data.limit
    else
        if not wholeNumber(data.page, 1, 1000000) then return end
        page = data.page
    end
    local player = mp.getPlayer(data.pid)
    if not player then return end
    local now = mp.getUptime()
    if lastRequest[player.guid] and now - lastRequest[player.guid] < 0.2 then return end
    lastRequest[player.guid] = now
    sendStandings(player, data.map, data.request, page, offset, limit)
end

local function handleChat(guid, message, prefix)
    local text = (message or ''):match('^%s*(.-)%s*$')
    if text ~= prefix .. 'leaderboard' and text:match('^(%S+)%s+leaderboard$') ~= prefix .. 'surf' then return end
    local player = mp.getPlayer(guid)
    if player then
        lastRequest[guid] = nil
        mp.send(guid, 'SurfLeaderboard_Message', {op = 'open', maps = maps, map = labels[player.cell] and player.cell or maps[1].id})
    end
    return false
end

-- World-space timer brushes exported for Kitsune. Match the original sloped
-- top plane on the start gate rather than treating it as a flat box.
local start = {-32254.498047, -29507.865234, -49.027157, -29162.744141, -29437.277344, 3042.727783}
local finish = {-31139.740234, 15834.8125, -29010.03125, -31075.738281, 24069.337891, -20775.505859}
local axes = {'x', 'y', 'z'}

local function gateEntry(a, b, bounds)
    local enter, leave = 0, 1
    for i, axis in ipairs(axes) do
        local min, max = bounds[i], bounds[i + 3]
        local delta = b[axis] - a[axis]
        if delta == 0 then
            if a[axis] < min or a[axis] > max then return end
        else
            local lo, hi = (min - a[axis]) / delta, (max - a[axis]) / delta
            if lo > hi then lo, hi = hi, lo end
            enter, leave = math.max(enter, lo), math.min(leave, hi)
            if enter > leave then return end
        end
    end
    if bounds == start then
        local top0, top1 = a.z - 0.000003 * a.y - 3042.829597, b.z - 0.000003 * b.y - 3042.829597
        if top0 > 0 and top1 > 0 then return end
        if top0 > 0 then enter = math.max(enter, top0 / (top0 - top1)) end
        if top1 > 0 then leave = math.min(leave, top0 / (top0 - top1)) end
    end
    if enter > 0 and enter <= leave then return enter end
end

local KITSUNE = maps[1].id
-- Kitsune uses same-cell teleports between stages. These are its existing
-- destination coordinates in OpenMW units, excluding spawn and red restart.
local stageDestinations = {
    {-26624, -30432, -910}, {-26624, -30432, -672},
    {-22528, -30432, -3470}, {-22528, -30432, -3072},
    {-16384, -30432, -5870}, {-16384, -30432, -5744},
    {-10240, -30432, -10798}, {-10240, -30432, -10640},
    {-4096, -30432, -15790}, {1024, -29856, -24238},
    {16384, -736, 13120}, {-30208, 30144, 21586}, {19440, 9040, -7417.04},
}

local function nearStage(position)
    for _, dest in ipairs(stageDestinations) do
        if math.abs(position.x - dest[1]) <= 384 and math.abs(position.y - dest[2]) <= 384
            and math.abs(position.z - dest[3]) <= 384 then return true end
    end
    return false
end

local function tick()
    local now = mp.getUptime()
    if now - lastTick < 1 / 30 then return end
    lastTick = now
    for _, player in ipairs(mp.getPlayers()) do
        local guid = player.guid
        if player.cell ~= KITSUNE or player.health <= 0 then
            kitsune[guid] = nil
        else
            local pos = player.position
            local old = kitsune[guid]
            local run = {pos = pos, time = now, character = player.characterId}
            kitsune[guid] = run
            if old and old.character == run.character then
                local dx, dy, dz = pos.x - old.pos.x, pos.y - old.pos.y, pos.z - old.pos.z
                local dt = now - old.time
                -- Reject discontinuities from recalls and skip/restart teleports.
                local movementLimit = 512 + 20000 * math.min(dt, 0.15)
                if dx * dx + dy * dy + dz * dz <= movementLimit * movementLimit then
                    run.started = old.started
                    local fromStart = gateEntry(old.pos, pos, start)
                    if fromStart then run.started = old.time + dt * fromStart end
                    local finished = run.started and gateEntry(old.pos, pos, finish)
                    if finished then
                        recordFinish(guid, KITSUNE, old.time + dt * finished - run.started)
                        run.started = nil
                    end
                elseif old.started and nearStage(pos) then
                    run.started = old.started
                end
            end
        end
    end
end

return {
    interfaceName = 'SurfLeaderboard',
    interface = {recordFinish = recordFinish, handlesMap = function(map) return labels[map] ~= nil end, handleChat = handleChat},
    eventHandlers = {
        SurfLeaderboard_Request = requestStandings,
        OnServerInit = function() mp.log('[SurfLeaderboard] Kitsune, Giza, Mesa and Utopia standings ready.') end,
        OnServerTick = tick,
        OnPlayerCellChange = function(data) if data.oldCell ~= data.newCell then kitsune[data.guid] = nil end end,
        OnPlayerDisconnect = function(data) kitsune[data.guid] = nil; lastRequest[data.guid] = nil end,
    },
}
