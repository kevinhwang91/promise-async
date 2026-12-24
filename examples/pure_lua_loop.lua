-- Standalone Lua event loop with virtual time in milliseconds.
local loop = {}
local ticks, idle, timers = {}, {}, {}
local now = 0

function loop.now()
    return now
end

function loop.callWrapper(fn)
    fn()
end

function loop.nextTick(fn)
    ticks[#ticks + 1] = fn
end

function loop.nextIdle(fn)
    idle[#idle + 1] = fn
end

function loop.setTimeout(fn, ms)
    local timer = {due = now + math.max(0, ms), callback = fn}
    -- Pop from the end. Older timers with the same deadline run first.
    local i = #timers + 1
    while i > 1 and timers[i - 1].due <= timer.due do
        timers[i] = timers[i - 1]
        i = i - 1
    end
    timers[i] = timer
    return timer
end

local function dispatch(batch)
    for _, fn in ipairs(batch) do
        loop.callWrapper(fn)
    end
end

function loop.run()
    while true do
        if #ticks > 0 then
            local batch = ticks
            ticks = {}
            dispatch(batch)
        elseif #idle > 0 then
            local batch = idle
            idle = {}
            dispatch(batch)
        elseif #timers > 0 then
            local timer = table.remove(timers)
            now = timer.due
            loop.callWrapper(timer.callback)
        else
            return
        end
    end
end

return loop
