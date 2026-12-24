-- Run from the repository root. Count scheduling work independently of libuv timing.
package.path = './lua/?.lua;' .. package.path
local Promise = require('promise')
local count = tonumber(arg[1]) or 10000
assert(count > 0 and count % 1 == 0, 'expected a positive integer')

local jobs, checks = {}, 0
Promise.loop = {
    nextTick = function(fn) jobs[#jobs + 1] = fn end,
    nextIdle = function() checks = checks + 1 end
}

local function measure(name, run)
    jobs, checks = {}, 0
    collectgarbage('collect')
    local start = os.clock()
    local result = run()
    local i = 1
    while jobs[i] do
        jobs[i]()
        i = i + 1
    end
    assert(result.state == 2)
    print(('%s: %d callbacks, %d idle checks, %.4f CPU seconds'):format(
        name, #jobs, checks, os.clock() - start))
end

local function identity(value) return value end

measure('chain', function()
    local p = Promise.resolve(1)
    for _ = 1, count do
        p = p:thenCall(identity)
    end
    return p
end)

jobs = {}
collectgarbage('collect')
local before = collectgarbage('count')
local values = {}
for i = 1, count do
    values[i] = Promise.resolve(i)
end
collectgarbage('collect')
print(('%d retained promises including array: %.1f KiB'):format(
    count, collectgarbage('count') - before))

for _, name in ipairs({'allSettled', 'any'}) do
    measure(name, function() return Promise[name](values) end)
end

measure('handled rejections', function()
    local result
    for _ = 1, count do
        local fail
        result = Promise(function(_, reject) fail = reject end):catch(identity)
        fail(1)
    end
    return result
end)
