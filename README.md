# promise-async

![GitHub Test](https://github.com/kevinhwang91/promise-async/workflows/Test/badge.svg)
![GitHub Lint](https://github.com/kevinhwang91/promise-async/workflows/Lint/badge.svg)

The goal of promise-async is to port [Promise][promise] & [Async][async] from JavaScript to Lua.

> A value returned by async function in JavaScript is actually a Promise Object. It's incomplete and
> inflexible for using an async function wrapped by bare coroutine without Promise in almost Lua
> implementation.

- [Features](#features)
- [Demonstration](#demonstration)
  - [Script](#script)
    - [demo.lua](#demo.lua)
    - [demo.js](#demo.js)
- [Quickstart](#quickstart)
  - [Requirements](#requirements)
  - [Installation](#installation)
    - [As a plugin for Neovim platform](#as-a-plugin-for-neovim-platform)
    - [As a library from Luarocks](#as-a-library-from-luarocks)
- [Documentation](#documentation)
  - [Summary](#summary)
  - [async](#async)
- [Development](#development)
  - [Neovim tips](#neovim-tips)
  - [Run tests](#run-tests)
  - [Improve completion experience](#improve-completion-experience)
  - [Customize EventLoop](#customize-eventloop)
- [Credit](#credit)
- [Feedback](#feedback)
- [License](#license)

## Features

- API is similar to JavaScript's
- Customize EventLoop in any platforms
- Support Lua 5.1-5.5 and LuaJIT with an EventLoop module
- Support Neovim platform

## Demonstration

<https://user-images.githubusercontent.com/17562139/169118448-9468909b-dbde-4dde-9308-ffe71abb24cd.mp4>

### Script

#### demo.lua

<https://github.com/kevinhwang91/promise-async/blob/3f6dcb2f0f546e8be7e170785f07f71ef6afab34/examples/demo.lua#L17-L82>

#### demo.js

<https://github.com/kevinhwang91/promise-async/blob/3f6dcb2f0f546e8be7e170785f07f71ef6afab34/examples/demo.js#L1-L58>

## Quickstart

### Requirements

- Lua 5.1 or latter
- [Luv](https://github.com/luvit/luv)

> Luv is a default EventLoop for promise-async. It doesn't mean promise-async must require it. In
> fact, promise-async require a general EventLoop module which Luv like.

### Installation

#### As a plugin for Neovim platform

Install with [Packer.nvim](https://github.com/wbthomason/packer.nvim):

- As a normal plugin

```lua
use {'kevinhwang91/promise-async'}
```

or

- As a Luarocks plugin

```lua
use_rocks {'promise-async'}
```

#### As a library from Luarocks

1. `luarocks install promise-async`
2. `luarocks install luv` or implement an EventLoop
   [interface](https://github.com/kevinhwang91/promise-async/blob/main/typings/loop.lua) to adapt
   your platform

## Documentation

promise-async's API is based on [MDN-Promise][promise]. [typings/promise.lua](typings/promise.lua)
is the typings with documentation of Promise class.

### Summary

Summary up the API different from JavaScript.

<!-- markdownlint-disable MD013 -->

| JavaScript                                          | Lua                                             |
| --------------------------------------------------- | ----------------------------------------------- |
| `new Promise`                                       | `Promise:new`/`Promise`                         |
| `Promise.then`                                      | `Promise:thenCall`, `then` is language keyword  |
| `Promise.catch`                                     | `Promise:catch`                                 |
| `Promise.finally`                                   | `Promise:finally`                               |
| `Promise.withResolvers`                             | `Promise.withResolvers` returns three values     |
| `Promise.try`                                       | `Promise.try`                                   |
| `Promise.resolve`                                   | `Promise.resolve`                               |
| `Promise.reject`                                    | `Promise.reject`                                |
| `Promise.all`: `Symbol.iterator` as iterator        | `Promise.all`: `pairs` as iterator              |
| `Promise.allSettled`: `Symbol.iterator` as iterator | `Promise.allSettled`: `pairs` as iterator       |
| `Promise.any`: `Symbol.iterator` as iterator        | `Promise.any`: `pairs` as iterator              |
| `Promise.race`: `Symbol.iterator` as iterator       | `Promise.race`: `pairs` as iterator             |
| `async`: as keyword at the start of a function      | `Async`/`Async.sync`: as a surrounding function |
| `await`: as keyword                                 | `await`/`Async.wait` as a function              |

<!-- markdownlint-enable MD013 -->

### Promise.withResolvers

`Promise.withResolvers()` returns a pending Promise, its resolve function and its reject
function. Only the first call to either function takes effect.

```lua
local Promise = require('promise')
local p, resolve, reject = Promise.withResolvers()
p:thenCall(print, print)
resolve('ready')
```

### Promise.try

`Promise.try(fn, ...)` calls `fn` immediately with all arguments and returns a new Promise.
It resolves with the first return value, adopts a returned Promise or thenable, and rejects
if the call throws. Pass the function itself so the call happens inside `Promise.try`.

```lua
local Promise = require('promise')
Promise.try(math.max, 1, 2, 3):thenCall(print) -- prints 3
Promise.try(function() error('failed') end):catch(print)
```

### Promise.any

If every input rejects, `Promise.any` rejects with an `AggregateError` table.
An empty input rejects immediately with empty `errors` and `keys` tables.

```lua
local Promise = require('promise')
Promise.any({
    primary = Promise.reject('timeout'),
    backup = Promise.reject(nil)
}):catch(function(err)
    print(err.name, err.message)
    for _, key in ipairs(err.keys) do
        print(key, err.errors[key])
    end
end)
```

`err.errors` uses the original array indices or dictionary keys, regardless of rejection
order. `err.keys` lists every key in `pairs` traversal order, including keys whose reasons
are `nil`. For a dense input array, use `for i = 1, #err.keys do` to read
`err.errors[i]` in index order.

Earlier versions rejected with a string. Check `err.name == 'AggregateError'` or use
`tostring(err)` to get the previous text, `AggregateError: All promises were rejected`.

### async

The environment in `Async.sync` function have been injected some new functions for compatibility or
enhancement:

1. `await`: A reference of `Async.wait` function;
2. `pcall`: Be compatible with LuaJIT;
3. `xpcall`: Be compatible with LuaJIT;

`async` in JavaScript return Promise object only with single result, but may carry multiple results
in Lua. The resolved result of Promise object return by `async` function will be packed into a table
via `{...}`. `await` unpacks the original number of values, including trailing `nil` values.

```lua
local async = require('async')

local function f()
    return 1, 2, 3
end

-- multiple results are packed into resolved result in Promise
async(f):thenCall(function(v)
    print(v[1], v[2], v[3]) -- output: 1 2 3
end)

-- results returned by `await`
async(function()
    local v1, v2, v3 = await(async(f))
    print(v1, v2, v3) -- output: 1 2 3
end)

uv.run()
```

## Development

### Neovim tips

- `Promise.resolve():thenCall(cb)` is almost equivalent to `vim.schedule(cb)`.

### Run tests

`make test`
Use `make test_lua LUA_VERSION="lua 5.5"` to test Lua 5.5 separately.
Run `luajit benchmarks/promise.lua 10000` from the repository root to measure long chains,
batch scheduling and retained memory. The benchmark uses an in-memory callback queue.

### Improve completion experience

Following [typings/README.md](./typings/README.md)

### Customize EventLoop

Set `Promise.loop` once, before creating any promises. In standalone Lua, assigning a
replacement before reading any loop fields avoids loading `luv`. Neovim loads the default
loop immediately and uses `vim.schedule` to run callbacks outside libuv's fast events.

The Promise core calls two functions with dot syntax. `nextTick(fn)` must defer callbacks
and preserve registration order. `nextIdle(fn)` must run after pending ticks so rejection
handlers have time to attach. This example drives both queues manually for tests:

```lua
local Promise = require('promise')
local ticks, idle = {}, {}
Promise.loop = {
    nextTick = function(fn) ticks[#ticks + 1] = fn end,
    nextIdle = function(fn) idle[#idle + 1] = fn end
}

Promise.resolve(42):thenCall(print)
Promise.reject('handled'):catch(print)

while #ticks > 0 or #idle > 0 do
    local batch
    if #ticks > 0 then
        batch, ticks = ticks, {}
    else
        batch, idle = idle, {}
    end
    for _, fn in ipairs(batch) do
        fn()
    end
end
```

For an application, connect both functions to the host scheduler. Provide
`setTimeout(fn, ms)` if callers use timers. To keep the [default loop](./lua/promise-async/loop.lua)
and customize callback dispatch only, override `Promise.loop.callWrapper`. Save the original
function first and delegate to it to preserve Neovim scheduling.

## Credit

- [Promise][promise]
- [Async][async]
- [promises-tests](https://github.com/promises-aplus/promises-tests)
- [then/promise](https://github.com/then/promise)
- [promisejs.org](https://www.promisejs.org)
- [event-loop-timers-and-nexttick](https://nodejs.org/en/docs/guides/event-loop-timers-and-nexttick)

[promise]: https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Promise
[async]: https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Statements/async_function

## Feedback

- If you get an issue or come up with an awesome idea, don't hesitate to open an issue in github.
- If you think this plugin is useful or cool, consider rewarding it a star.

## License

The project is licensed under a BSD-3-clause license. See [LICENSE](./LICENSE) file for details.
