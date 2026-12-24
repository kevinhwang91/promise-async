---@diagnostic disable: unused-local, missing-return

---@alias PromiseExecutor fun(resolve: fun(value: any), reject: fun(reason?: any))

---@class Promise
---@field loop PromiseAsyncEventLoop
---@overload fun(executor: PromiseExecutor): Promise
local Promise = {}

---Creates a new Promise.
---@param executor PromiseExecutor A callback used to initialize the promise. This callback is passed two arguments:
---a resolve callback used to resolve the promise with a value or the result of another promise,
---and a reject callback used to reject the promise with a provided reason or error.
---@return Promise promise A new Promise.
function Promise:new(executor) end

---Attaches callbacks for the resolution and/or rejection of the Promise.
---@param onFulfilled? fun(value: any): any The callback to execute when the Promise is resolved.
---@param onRejected? fun(reason: any): any The callback to execute when the Promise is rejected.
---@return Promise promise A Promise for the completion of which ever callback is executed.
function Promise:thenCall(onFulfilled, onRejected) end

---Attaches a callback for only the rejection of the Promise.
---@param onRejected? fun(reason: any): any The callback to execute when the Promise is rejected.
---@return Promise promise A Promise for the completion of the callback.
function Promise:catch(onRejected) end

---Attaches a callback that is invoked when the Promise is settled (fulfilled or rejected).
---Waits for cleanup and preserves the original outcome unless cleanup throws or rejects.
---@param onFinally? fun(): any The callback may return a Promise or thenable.
---@return Promise promise A new Promise.
function Promise:finally(onFinally) end

---Creates a pending Promise and returns its settlement functions.
---@return Promise promise
---@return fun(value?: any) resolve
---@return fun(reason?: any) reject
function Promise.withResolvers() end

---Calls fn immediately and resolves its first result or rejects on error.
---@param fn function|table A function or callable table.
---@param ... any Arguments passed to fn.
---@return Promise promise
function Promise.try(fn, ...) end

---Creates a new resolved promise for the provided value.
---@param value? any A value, or the promise passed as value
---@return Promise promise A resolved promise.
function Promise.resolve(value) end

---Creates a new rejected promise for the provided reason.
---@param reason? any The reason the Promise was rejected.
---@return Promise promise A new rejected Promise.
function Promise.reject(reason) end

---Creates a Promise that is resolved with a table of results when all of the provided
---Promises resolve, or rejected when any Promise is rejected.
---@param values table<any, Promise> A table of Promises.
---@return Promise promise A new Promise.
function Promise.all(values) end

---Creates a Promise that is resolved with a table of results when all of the provided
---Promises resolve or reject.
---@param values table<any, Promise> A table of Promises.
---@return Promise promise A new Promise.
function Promise.allSettled(values) end

---@class AggregateError
---@field name 'AggregateError'
---@field message string
---@field errors table<any, any> Rejection reasons indexed by the original input keys.
---@field keys any[] All input keys in pairs order, including those with nil reasons.

---Fulfills with the first successful value. Rejects with an AggregateError
---when every input rejects or the input is empty.
---@param values table<any, any>
---@return Promise promise
function Promise.any(values) end

---Creates a Promise that is resolved or rejected when any of the provided Promises are resolved
---or rejected.
---@param values table<any, Promise> A table of Promises.
---@return Promise promise A new Promise.
function Promise.race(values) end

return Promise
