local promise = require('promise')
local utils = require('promise-async.utils')
local compat = require('promise-async.compat')

local asyncId = {'promise-async'}

---@class Async
local Async = setmetatable({_id = asyncId}, {
    __call = function(self, executor)
        return self.sync(executor)
    end
})

-- Keep the count private so thenCall receives only the returned values.
local packedCounts = setmetatable({}, {__mode = 'k'})

local injected = {}

local function injectENV(fn)
    local env = compat.getfenv(fn)
    if rawget(env, injected) then
        return
    end
    compat.setfenv(fn, setmetatable({
        [injected] = true,
        await = Async.wait,
        pcall = compat.pcall,
        xpcall = compat.xpcall
    }, {
        __index = env
    }))
end

function Async.sync(executor)
    local typ = type(executor)
    local isCallable, fn = utils.getCallable(executor, typ)
    assert(isCallable, 'a callable table or function expected, got ' .. typ)
    injectENV(fn)
    return promise:new(function(resolve, reject)
        local co = coroutine.create(typ == 'function' and executor or function()
            return executor()
        end)

        local function afterResume(status, ...)
            if not status then
                local reason = select(1, ...)
                reject(debug.traceback(co, reason))
                return
            elseif coroutine.status(co) == 'dead' then
                local value
                local n = select('#', ...)
                if n == 1 then
                    value = select(1, ...)
                elseif n > 1 then
                    value = {...}
                    packedCounts[value] = n
                end
                resolve(value)
                return
            end
            local p = select(1, ...)
            return p
        end

        local function next(err, res)
            local p = afterResume(coroutine.resume(co, err, res))
            if p then
                p:thenCall(function(value)
                    next(false, value)
                end, function(reason)
                    next(true, reason)
                end)
            end
        end

        next()
    end)
end

---Export wait function to someone needs, wait function actually have injected as `await` into
---the executor of async function
---@param p Promise|any
---@return ...
function Async.wait(p)
    p = promise.resolve(p)
    local err, res = coroutine.yield(p)
    if err then
        error(res, 0)
    end
    local n = packedCounts[res]
    if n then
        return compat.unpack(res, 1, n)
    end
    return res
end

return Async
