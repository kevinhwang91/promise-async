describe('Pure Lua event loop example', function()
    it('drains nested ticks before idle and advances time one timer at a time', function()
        local loop = dofile('examples/pure_lua_loop.lua')
        local events = {}
        local function record(name)
            events[#events + 1] = {loop.now(), name}
        end

        loop.setTimeout(function() record('last') end, 30)
        loop.setTimeout(function()
            record('first')
            loop.nextTick(function() record('after first') end)
            loop.setTimeout(function() record('nested') end, 5)
        end, 10)
        loop.setTimeout(function() record('second') end, 10)
        loop.nextIdle(function() record('idle') end)
        loop.nextTick(function()
            record('tick')
            loop.nextTick(function() record('nested tick') end)
        end)

        assert.same({}, events)
        loop.run()
        assert.same({
            {0, 'tick'}, {0, 'nested tick'}, {0, 'idle'},
            {10, 'first'}, {10, 'after first'}, {10, 'second'},
            {15, 'nested'}, {30, 'last'}
        }, events)
    end)

    it('reports unhandled rejections after giving tick handlers a chance to attach', function()
        local loop = dofile('examples/pure_lua_loop.lua')
        local promise = require('promise')
        local original = promise.loop
        promise.loop = loop
        local handled = false
        local ok, err = pcall(function()
            local p, _, reject = promise.withResolvers()
            reject('handled')
            loop.nextTick(function()
                p:catch(function() handled = true end)
            end)
            promise(function(_, fail) fail('unhandled') end)
            loop.run()
        end)
        promise.loop = original
        assert.True(handled)
        assert.False(ok)
        assert.truthy(tostring(err):find('unhandled', 1, true))
    end)
end)
