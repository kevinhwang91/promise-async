# Examples

Make sure that modules can be found under the `package.path` and `package.cpath`.

If can't find modules, please run `export LUA_PATH="$(dirname $PWD)/lua/?.lua;;"` under CWD in shell
or install the modules except for this project.

## Custom event loop in pure Lua

From the repository root, run `lua examples/custom_loop.lua`. The demo configures
`Promise.loop` before scheduling work. It runs with standalone Lua or LuaJIT without
Neovim, LuaRocks or `luv`.

```text
  0 ms  start
  0 ms  handled rejection
 20 ms  fast
100 ms  slow
100 ms  done
```

[The loop](./pure_lua_loop.lua) processes tick batches, then idle batches. When both
queues are empty, it advances `loop.now()` to the next timer deadline and runs one
timer. Timers with equal deadlines run in registration order. Every callback passes
through `loop.callWrapper`. Uncaught errors propagate to the caller of `loop.run()`.

Time is virtual. This is useful for deterministic tests and examples. The loop
does not sleep or poll files and sockets. Use the default loop for real I/O.
