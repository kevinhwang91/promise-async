-- Run from the repository root with: lua examples/custom_loop.lua
package.path = './lua/?.lua;./examples/?.lua;' .. package.path

local Promise = require('promise')
local loop = require('pure_lua_loop')
Promise.loop = loop
local async = require('async')

local function delay(ms, value)
    local p, resolve = Promise.withResolvers()
    loop.setTimeout(function()
        resolve(value)
    end, ms)
    return p
end

local function log(message)
    print(('%3d ms  %s'):format(loop.now(), message))
end

async(function()
    log('start')
    local slow = delay(100, 'slow')
    local fast = delay(20, 'fast')
    log(await(fast))
    log(await(slow))
end):thenCall(function()
    log('done')
end)

Promise.reject('handled rejection'):catch(log)
loop.run()
