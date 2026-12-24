local compat = require('promise-async.compat')
local utils = require('promise-async.utils')
local promiseId = {'promise-async'}
local errFactory = require('promise-async.error')
local shortSrc = debug.getinfo(1, 'S').short_src

---@alias PromiseState
---| 1 #PENDING
---| 2 #FULFILLED
---| 3 #REJECTED
local PENDING = 1
local FULFILLED = 2
local REJECTED = 3

--
---@class Promise
---@field state PromiseState
---@field result any
---@field queue? table
---@field needHandleRejection? boolean
---@field err? PromiseAsyncError
local Promise = setmetatable({_id = promiseId}, {
    __call = function(self, executor)
        return self:new(executor)
    end
})
Promise.__index = Promise

local function loadEventLoop()
    local success, res = pcall(require, 'promise-async.loop')
    assert(success, 'Promise need an EventLoop, ' ..
        'luv module or a customized EventLoop module is expected.')
    return res
end

if vim then
    -- `require` in Neovim is hacked by its get_runtime API, may throw an error while calling
    -- `require` in libuv, require at once as a workaround.
    Promise.loop = require('promise-async.loop')
else
    Promise.loop = setmetatable({}, {
        __index = function(_, key)
            local loop = loadEventLoop()
            rawset(Promise, 'loop', loop)
            return loop[key]
        end,
        __newindex = function(_, key, value)
            local loop = loadEventLoop()
            rawset(Promise, 'loop', loop)
            Promise.loop[key] = value
        end
    })
end


function Promise:__tostring()
    local state = self.state
    if state == PENDING then
        return 'Promise { <pending> }'
    elseif state == REJECTED then
        return ('Promise { <rejected> %s }'):format(tostring(self.result))
    else
        return ('Promise { <fulfilled> %s }'):format(tostring(self.result))
    end
end

local function noop() end

-- Lua 5.5 replaces nil error objects after the xpcall handler returns.
local nilError = {}
local function preserveError(reason)
    if reason == nil then
        return nilError
    end
    return reason
end

---@param o any
---@param typ? string
---@return boolean
function Promise.isInstance(o, typ)
    return (typ or type(o)) == 'table' and o._id == promiseId
end

-- Both lookups can invoke __index. Read thenCall only once.
local function inspectValue(value, destination)
    if Promise.isInstance(value) and not destination then
        return nil, true
    end
    local thenCall = value.thenCall
    if type(thenCall) == 'function' then
        return thenCall
    end
end

local resolvePromise, rejectPromise

---@param promise Promise
local function handleQueue(promise)
    local queue = promise.queue
    if not queue then
        return
    end
    if promise.needHandleRejection then
        promise.needHandleRejection = nil
    end
    promise.queue = nil

    Promise.loop.nextTick(function()
        local state, result = promise.state, promise.result
        for _, q in ipairs(queue) do
            local newPromise, onFulfilled, onRejected = q[1], q[2], q[3]
            local func
            if state == FULFILLED then
                if utils.getCallable(onFulfilled) then
                    func = onFulfilled
                else
                    resolvePromise(newPromise, result)
                end
            elseif state == REJECTED then
                if utils.getCallable(onRejected) then
                    func = onRejected
                else
                    rejectPromise(newPromise, result)
                end
            end
            if func then
                local ok, res = xpcall(function()
                    return func(result)
                end, function(errmsg)
                    if type(errmsg) == 'string' then
                        -- pop xpcall stack
                        newPromise.err = errFactory:new(errmsg)
                            :buildStack(3, shortSrc, true)
                        return tostring(newPromise.err)
                    end
                    return preserveError(errmsg)
                end)
                if ok then
                    resolvePromise(newPromise, res)
                else
                    rejectPromise(newPromise, res)
                end
            end
        end
    end)
end

---@param promise Promise
---@param result any
---@param state PromiseState
local function transition(promise, result, state)
    if promise.state ~= PENDING then
        return
    end
    promise.result = result
    promise.state = state
    handleQueue(promise)
end

---@param promise Promise
---@param executor PromiseExecutor
---@param self? table
local function wrapExecutor(promise, executor, self)
    local called = false
    local resolve = function(value)
        if called then
            return
        end
        called = true
        resolvePromise(promise, value)
    end
    local reject = function(reason)
        if called then
            return
        end
        called = true
        rejectPromise(promise, reason)
    end

    local ok, res = xpcall(function()
        if self then
            ---@diagnostic disable-next-line: redundant-parameter, param-type-mismatch
            return executor(self, resolve, reject)
        else
            return executor(resolve, reject)
        end
    end, function(errmsg)
        if type(errmsg) == 'string' then
            -- pop xpcall stack
            promise.err = errFactory:new(errmsg)
                :buildStack(3, shortSrc, true)
            return tostring(promise.err)
        end
        return preserveError(errmsg)
    end)
    if not ok and not called then
        reject(res)
    end
end

---@param promise Promise
local function handleRejection(promise)
    promise.needHandleRejection = true

    Promise.loop.nextIdle(function()
        if promise.needHandleRejection then
            promise.needHandleRejection = nil
            local err = promise.err
            if not err then
                err = errFactory:new(promise.result)
            end
            err:unshift('UnhandledPromiseRejection with the reason:')
            error(err)
        end
    end)
end

---@param promise Promise
---@param reason any
rejectPromise = function(promise, reason)
    if rawequal(reason, nilError) then
        reason = nil
    end
    if not promise.queue then
        handleRejection(promise)
    end
    transition(promise, reason, REJECTED)
end

---@param promise Promise? Existing destination, or nil for Promise.resolve.
---@param value any
---@return Promise
resolvePromise = function(promise, value)
    if promise and rawequal(promise, value) then
        local reason = debug.traceback('TypeError: Chaining cycle detected for promise')
        rejectPromise(promise, reason)
        return promise
    end

    local ok, thenCall, instance = true, nil, false
    if type(value) == 'table' then
        if _VERSION == 'Lua 5.5' then
            ok, thenCall, instance = xpcall(inspectValue, preserveError, value, promise)
        else
            ok, thenCall, instance = pcall(inspectValue, value, promise)
        end
        if instance then
            return value
        end
    end

    promise = promise or Promise:new(noop)
    if not ok then
        rejectPromise(promise, thenCall)
    elseif thenCall then
        wrapExecutor(promise, thenCall, value)
    else
        transition(promise, value, FULFILLED)
    end
    return promise
end

function Promise:new(executor)
    utils.assertType(executor, 'function')
    local o = self == Promise and setmetatable({}, self) or self
    o.state = PENDING
    o.result = nil
    o.queue = nil
    o.needHandleRejection = nil

    if executor ~= noop then
        wrapExecutor(o, executor)
    end
    return o
end

function Promise:thenCall(onFulfilled, onRejected)
    local o = self.new(Promise, noop)
    self.queue = self.queue or {}
    table.insert(self.queue, {o, onFulfilled, onRejected})
    if self.state ~= PENDING then
        handleQueue(self)
    end
    return o
end

function Promise:catch(onRejected)
    return self:thenCall(nil, onRejected)
end

function Promise:finally(onFinally)
    if not utils.getCallable(onFinally) then
        return self:thenCall()
    end

    return self:thenCall(function(value)
        local cleanup = onFinally()
        if type(cleanup) ~= 'table' then
            return value
        end
        return Promise.resolve(cleanup):thenCall(function()
            return value
        end)
    end, function(reason)
        local cleanup = onFinally()
        if type(cleanup) ~= 'table' then
            return Promise.reject(reason)
        end
        return Promise.resolve(cleanup):thenCall(function()
            return Promise.reject(reason)
        end)
    end)
end

function Promise.withResolvers()
    local resolve, reject
    local p = Promise:new(function(onResolve, onReject)
        resolve, reject = onResolve, onReject
    end)
    return p, resolve, reject
end

function Promise.try(fn, ...)
    local args = compat.pack(...)
    return Promise:new(function(resolve)
        local result = fn(compat.unpack(args, 1, args.n))
        resolve(result)
    end)
end

function Promise.resolve(value)
    return resolvePromise(nil, value)
end

function Promise.reject(reason)
    local o = Promise:new(noop)
    o.state = REJECTED
    o.result = reason
    handleRejection(o)
    return o
end

function Promise.all(values)
    utils.assertType(values, 'table')
    return Promise:new(function(resolve, reject)
        local res = {}
        local cnt = 0
        for k, v in pairs(values) do
            cnt = cnt + 1
            Promise.resolve(v):thenCall(function(value)
                res[k] = value
                cnt = cnt - 1
                if cnt == 0 then
                    resolve(res)
                end
            end, function(reason)
                reject(reason)
            end)
        end
        if cnt == 0 then
            resolve(res)
        end
    end)
end

function Promise.allSettled(values)
    utils.assertType(values, 'table')
    return Promise:new(function(resolve)
        local res = {}
        local remaining = 0
        local function store(key, result)
            res[key] = result
            remaining = remaining - 1
            if remaining == 0 then
                resolve(res)
            end
        end

        for k, v in pairs(values) do
            remaining = remaining + 1
            Promise.resolve(v):thenCall(function(value)
                store(k, {status = 'fulfilled', value = value})
            end, function(reason)
                store(k, {status = 'rejected', reason = reason})
            end)
        end
        if remaining == 0 then
            resolve(res)
        end
    end)
end

local AggregateError = {}

function AggregateError:__tostring()
    return self.name .. ': ' .. self.message
end

function Promise.any(values)
    utils.assertType(values, 'table')
    return Promise:new(function(resolve, reject)
        local errors, keys = {}, {}
        local remaining = 0

        local function rejectAll()
            reject(setmetatable({
                name = 'AggregateError',
                message = 'All promises were rejected',
                errors = errors,
                keys = keys
            }, AggregateError))
        end

        local function onFulfilled(value)
            -- Pending inputs may keep their handlers alive after a winner.
            errors, keys = nil, nil
            resolve(value)
        end

        for key, p in pairs(values) do
            remaining = remaining + 1
            keys[remaining] = key
            Promise.resolve(p):thenCall(onFulfilled, function(reason)
                if not errors then
                    return
                end
                errors[key] = reason
                remaining = remaining - 1
                if remaining == 0 then
                    rejectAll()
                end
            end)
        end
        if remaining == 0 then
            rejectAll()
        end
    end)
end

function Promise.race(values)
    utils.assertType(values, 'table')
    return Promise:new(function(resolve, reject)
        for _, p in pairs(values) do
            Promise.resolve(p):thenCall(function(value)
                resolve(value)
            end, function(reason)
                reject(reason)
            end)
        end
    end)
end

return Promise
