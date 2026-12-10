local world = require('openmw.world')

return {
    eventHandlers = {
        SurfMenu_Message = function(data)
            for _, player in ipairs(world.players) do
                player:sendEvent('SurfMenu_Message', data)
            end
        end,
    },
}
