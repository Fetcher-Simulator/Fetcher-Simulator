local world = require('openmw.world')

return {
    eventHandlers = {
        SurfLeaderboard_Message = function(data)
            for _, player in ipairs(world.players) do
                player:sendEvent('SurfLeaderboard_Message', data)
            end
        end,
    },
}
