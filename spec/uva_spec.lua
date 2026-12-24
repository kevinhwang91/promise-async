local uva = dofile('examples/uva.lua')

describe('Directory operations in the luv example', function()
    for _, size in ipairs({1, 2}) do
        it('reads a batch of ' .. size .. ' entries', function()
            local entries
            if size > 1 then
                entries = size
            end
            uva.opendir('spec', entries):thenCall(function(dir)
                return uva.readdir(dir):finally(function()
                    return uva.closedir(dir)
                end)
            end):thenCall(function(batch)
                assert.equal(size, #batch)
                done()
            end)
            assert.True(wait())
        end)
    end

    it('rejects a missing directory', function()
        uva.opendir('spec/uva_spec.lua/missing'):catch(function(reason)
            assert.truthy(reason)
            done()
        end)
        assert.True(wait())
    end)
end)
