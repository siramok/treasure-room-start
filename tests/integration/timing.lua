-- Keep the engine, callbacks and time budgets in the loop. Only the final
-- acceptance condition is controlled, so a lucky layout cannot shorten a trial.
return function(ctx)
    local test = ctx.test
    local api = require("candidate")
    local trials = require("trials")
    local trial, delay, levels, started, before = 0, 0, 0, 0, 0
    local work, renders, previous = {}, {}, nil
    local commandMS, rollCount = 0, 0
    local execute = Isaac.ExecuteCommand
    Isaac.ExecuteCommand = function(cmd)
        if not TRS_BENCH or cmd ~= "reseed" then return execute(cmd) end
        local begin = Isaac.GetTime()
        local result = execute(cmd)
        commandMS = commandMS + Isaac.GetTime() - begin
        rollCount = rollCount + 1
        return result
    end

    local function p95(t)
        assert(#t > 0, "Missing timing samples")
        table.sort(t)
        return t[math.ceil(#t * 0.95)]
    end

    -- Compare a single hot predicate. This intentionally excludes table setup,
    -- floor generation and UI. Both implementations get identical inputs.
    local function compareMatchers()
        local set = api.set()
        set:add(2)
        set:add(4)
        local lookup = {[2]=true, [4]=true}
        local function direct(_, rooms, adjacent, movingAway)
            if next(rooms) == nil then return true end
            for i=1,#adjacent do
                local kind = adjacent[i]
                if kind ~= movingAway and rooms[kind] then return true end
            end
            return false
        end
        local inputs = {{1,4,8,2}, {1,7}, {4,1,12}, {2,4}}
        local function time(match, choices)
            local hits, start = 0, Isaac.GetTime()
            for i=1,50000 do
                if match(nil, choices, inputs[(i%4)+1], 4) then hits = hits + 1 end
            end
            assert(hits == 25000, "Different predicate results")
            return Isaac.GetTime() - start
        end
        local compiled, written = 0, 0
        for i=1,4 do
            if i%2 == 1 then written = written + time(direct, lookup) end
            compiled = compiled + time(api.matches, set)
            if i%2 == 0 then written = written + time(direct, lookup) end
        end
        ctx.log(("MATCHER calls=200000 generated_ms=%d manual_ms=%d"):format(compiled, written))
    end

    test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, function()
        if TRS_BENCH then levels = levels + 1 end
    end)
    test:AddCallback(ModCallbacks.MC_POST_RENDER, function()
        if not TRS_BENCH or #work == 0 then return end
        local now = Isaac.GetTime()
        if previous then renders[#renders+1] = now - previous end
        previous = now
    end)
    test:AddPriorityCallback(ModCallbacks.MC_POST_UPDATE, -1000, function()
        before = Isaac.GetTime()
    end)
    local function update()
        if TRS_BENCH then
            local now = Isaac.GetTime()
            work[#work+1] = now - before
            if TRS_TEST_RUN.search then return end
            assert(levels == rollCount and levels == TRS_BENCH.n, "Attempt count mismatch")
            if trial > trials then
                assert(levels == 1000 and api.result.attempts == 1000
                    and api.result.outcome == "Reroll limit reached"
                    and api.result.curse == "Darkness", "Limit or forced curse failed")
                ctx.log("LIMIT " .. levels)
                TRS_BENCH = nil
                return ctx.finish()
            end
            assert(levels == 120, "Unexpected early stop")
            local active = 0
            for _,ms in ipairs(work) do active = active + ms end
            active = active + TRS_BENCH.quick
            ctx.log(("BENCH trial=%d attempts=%d levels=%d ms=%d ticks=%d " ..
                "p95work=%d p95render=%d command=%d active=%d"):format(
                trial, rollCount, levels, now-started, #work, p95(work), p95(renders),
                commandMS, active))
            TRS_BENCH, delay = nil, 0
            if trial == trials and TRS_CASE == "baseline" then ctx.finish() end
            return
        end
        delay = delay + 1
        if delay < 18 then return end
        assert(TRS_TEST_RUN, "StartNewRun not initialized")
        if trial == 0 then compareMatchers() end
        local c = api.config
        for k in pairs(c) do
            if k:match("RoomType$") or k:match("^enableLevelCurse") then c[k] = false end
        end
        c.enableLevelCurses, c.enableDiceRoomType, c.extendedSearch = true, true, true
        trial = trial + 1
        if trial > trials then c.enableLevelCurseDarkness = true end
        levels, commandMS, rollCount = 0, 0, 0
        work, renders, previous = {}, {}, nil
        TRS_BENCH = {cap=trial > trials and 1001 or 120, n=0}
        started = Isaac.GetTime()
        TRS_TEST_RUN:postGameStarted(false)
        TRS_BENCH.quick = Isaac.GetTime() - started
        assert(TRS_TEST_RUN.search, "Expected extended search")
    end
    test:AddPriorityCallback(ModCallbacks.MC_POST_UPDATE, 1000, ctx.guard(update))
end
