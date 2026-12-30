-- Measure real matching and the actual cancellation prompt. No forced stopping
-- point and no changes to the room matcher. The stage harness alone is seeded.
return function(ctx)
    local api = require("candidate")
    local trials = require("trials")
    local filters = {
        {"Shop"}, {"Planetarium", "Shop"}, {"Planetarium"}, {"Dice"}, {"Bedroom"}
    }
    local trial, delay, levels, index = 1, 0, 0, 1
    local current
    ctx.test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, function()
        if TRS_SAMPLE then levels = levels+1 end
    end)
    local function update()
        if current then
            if TRS_TEST_RUN.search then return end
            local s = api.result
            assert(s.outcome == "Matched" or s.outcome == "Reroll limit reached", s.outcome)
            assert(s.attempts == levels, "Unexpected floor count")
            ctx.log(("SAMPLE %s trial=%d ms=%d rerolls=%d visible=%s outcome=%s"):format(
                table.concat(current, "+"), trial, s.elapsed, s.attempts,
                tostring(TRS_TEST_RUN.showedProgress), s.outcome))
            TRS_SAMPLE, current, delay = nil, nil, 0
            index = index+1
            if index > #filters then
                index, trial = 1, trial+1
                if trial > trials then ctx.finish() end
            end
            return
        end
        delay = delay+1
        if delay < 12 then return end
        local config = api.config
        for k in pairs(config) do
            if k:match("RoomType$") or k:match("^enableLevelCurse") then config[k] = false end
        end
        config.enableLevelCurses, config.extendedSearch = false, true
        config.showSearchProgress = true
        current = filters[index]
        for _, room in ipairs(current) do config["enable" .. room .. "RoomType"] = true end
        Isaac.ExecuteCommand("reseed")
        levels, TRS_SAMPLE = 0, true
        api.result.outcome = ""
        TRS_TEST_RUN:postGameStarted(false)
    end
    ctx.test:AddPriorityCallback(ModCallbacks.MC_POST_UPDATE, 1000, ctx.guard(update))
end
