-- lua scripts/test_mudcrab_voice.lua "<VoiceoftheMudcrab mod directory>"
-- Runs the installed script with controlled death and timer ordering.
local path = assert(arg[1], 'Pass the installed mod directory') .. '/scripts/VoiceoftheMudcrab/actor.lua'
local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message)
end
local function harness(initiallyDead)
    local state = {dead = initiallyDead, played = {}, stopped = {}, timers = {}, sounds = {['death-scream.wav'] = true}}
    local self = {recordId = 'mudcrab'}
    self.object = self
    local modules = {
        ['openmw.self'] = self,
        ['openmw.types'] = {NPC = {}, Actor = {isDead = function() return state.dead end}},
        ['openmw.nearby'] = {players = {}}, ['openmw.storage'] = {},
        ['openmw_aux.util'] = {shallowCopy = function(value) return value end},
        ['scripts.VoiceoftheMudcrab.voice_data'] = {voices = {mudcrab = {
            idle = {{file = 'idle.mp3'}}, attack = {{file = 'attack.mp3'}},
        }}},
        ['openmw.async'] = {newUnsavableSimulationTimer = function(_, _, callback)
            state.timers[#state.timers + 1] = callback
        end},
        ['openmw.core'] = {sound = {
            isSoundFilePlaying = function(file) return state.sounds[file] end,
            playSoundFile3d = function(file)
                state.played[#state.played + 1] = file; state.sounds[file] = true
            end,
            stopSoundFile3d = function(file)
                state.stopped[#state.stopped + 1] = file; state.sounds[file] = nil
            end,
        }},
    }
    local env = setmetatable({require = function(name) return assert(modules[name], name) end}, {__index = _G})
    local fn = assert(loadfile(path)); setfenv(fn, env)
    state.script = fn()
    function state.tick() table.remove(state.timers, 1)() end
    return state
end

local s = harness(false)
s.script.engineHandlers.onActive()
check(s.played[1] == 'idle.mp3', 'living mudcrab speaks')
s.dead = true
s.script.engineHandlers.onUpdate(0.01)
check(s.stopped[1] == 'idle.mp3', 'death promptly stops the current mod voice')
check(s.sounds['death-scream.wav'], 'death scream is untouched')
for i = 1, 20 do s.tick(); s.script.engineHandlers.onUpdate(0.01) end
check(#s.played == 1, 'corpse timers cannot start new voices')
check(#s.stopped == 1, 'cleanup runs once for the voice')
s.dead = false; s.tick()
check(#s.played == 2, 'resurrection resumes automatic speech')
s.sounds['idle.mp3'] = nil
s.script.eventHandlers.votm_Combat({status = true}); s.tick()
check(s.played[3] == 'attack.mp3', 'living combat speech remains enabled')
s.dead = true; s.tick()
check(#s.played == 3 and s.stopped[2] == 'attack.mp3', 'timer before onUpdate also stops stale combat voice')
check(s.sounds['death-scream.wav'], 'combat cleanup preserves death scream')
s = harness(true); s.script.engineHandlers.onActive(); s.tick()
check(#s.played == 0, 'loading a corpse never starts speech')
print(checks .. ' mudcrab voice checks passed')
