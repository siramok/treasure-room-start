-- Compare native and relocated doors on the same sample of unmodified first floors.
return function(ctx)
    require("legacy_check")
    local g = ctx.game
    local api = require("candidate")
    local expected = {[6]=8,[7]=7,[18]=3,[19]=3,[21]=2}
    local ticks, samples, distinct = 0, 0, 0
    local seen, native, moved = {}, {}, {}
    local fast, total, worst, levels = 0, 0, 0, 0
    ctx.test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, function()
        if TRS_SAMPLE then levels = levels+1 end
    end)
    local function defaultStart(seed)
        local s = api.result
        s.outcome = ""
        api.config.enableLevelCurses = true
        TRS_SAMPLE = true
        local start = Isaac.GetTime()
        TRS_TEST_RUN:postGameStarted(false)
        local elapsed = Isaac.GetTime()-start
        TRS_SAMPLE = false
        assert(levels == 0 and s.attempts == 0 and s.outcome == "Matched" and s.room == "Treasure")
        assert(not s.moved and not TRS_TEST_RUN.showedProgress and not TRS_TEST_RUN.search)
        assert(g:GetLevel():GetDungeonPlacementSeed() == seed)
        fast, total, worst = fast+1, total+elapsed, math.max(worst,elapsed)
    end
    local function baseSearch()
        local c = api.config
        c.enableTreasureRoomType, c.enableShopRoomType = false, true
        TRS_SAMPLE, TRS_BASE, api.result.outcome = true, true, ""
        TRS_TEST_RUN:postGameStarted(false)
    end
    local function check(t, d, idx, counts)
        local dest = g:GetLevel():GetRoomByIdx(idx)
        assert(d and d.TargetRoomType == t, "Missing entrance")
        assert(d:GetVariant() == expected[t] and d:IsOpen() == (t == 6),
            "Unexpected door state for type "..t)
        counts[t] = (counts[t] or 0) + 1
        if counts[t] > 1 then return end
        local fields = {counts == native and "native" or "moved",t,idx,d:GetVariant(),d.State,
            d:IsLocked() and "locked" or "-",d:IsOpen() and "open" or "-",
            d:GetSprite():GetAnimation(),d:GetSprite():GetFilename(),
            d.ExtraSprite:GetAnimation(),d.ExtraVisible and "extra" or "-",
            dest.DisplayFlags,dest.Flags,dest.Data.Doors}
        ctx.log("DOOR "..table.concat(fields," "))
    end
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(function()
        ticks = ticks + 1
        if ticks < 10 then return end
        if TRS_BASE then
            if TRS_TEST_RUN.search then return end
            local s = api.result
            assert(s.outcome == "Matched" and s.room == "Shop", "Base search failed")
            assert((s.moved or s.attempts > 0) and levels == s.attempts, "Expected a Shop search")
            ctx.log("DOOR simulated Repentance Shop rerolls="..levels.." moved="..tostring(s.moved))
            return ctx.finish()
        end
        for i=1,8 do
            samples = samples + 1
            Isaac.ExecuteCommand("reseed")
            local l = g:GetLevel()
            local seed = l:GetDungeonPlacementSeed()
            if l:GetCurses() == 0 and not seen[seed] then
                distinct, seen[seed] = distinct+1, true
                local start = l:GetStartingRoomIndex()
                local r = g:GetRoom()
                local nearby, treasure = {}, nil
                for slot, offset in ipairs({-1,-13,1,13}) do
                    local idx = start + offset
                    local data = l:GetRoomByIdx(idx).Data
                    local t = data and data.Type
                    local d = r:GetDoor(slot-1)
                    if t == 4 then treasure = d end
                    if expected[t] and not nearby[t] then
                        check(t,d,idx,native)
                        nearby[t] = true
                    end
                end
                -- Count at most one additional room per layout. Skip natural
                -- matches and keep the same placement roll as the real search.
                if treasure then defaultStart(seed) end
                if treasure and (seed // 256) % (g.Difficulty==1 and 6 or 3) ~= 0 then
                    local types = api.set()
                    for t in pairs(expected) do
                        if not nearby[t] then types:add(t) end
                    end
                    if api.move(nil,types) then
                        local t = treasure.TargetRoomType
                        assert(expected[t] and not nearby[t], "Invalid match")
                        check(t,treasure,treasure.TargetRoomIndex,moved)
                    end
                end
                if distinct == 2000 then
                    ctx.log("DOOR floors "..distinct)
                    for t in pairs(expected) do
                        ctx.log(("DOOR count %d native=%d additional=%d"):format(
                            t,native[t] or 0,moved[t] or 0))
                    end
                    assert(fast > 0)
                    ctx.log(("DOOR default starts=%d total_ms=%d worst_ms=%d rerolls=0 swaps=0"):format(
                        fast,total,worst))
                    -- Start the simulated base-game case on a fresh floor without a nearby Shop.
                    for j=1,25 do
                        Isaac.ExecuteCommand("reseed")
                        local shop = false
                        ctx.doors(function(d) if d.TargetRoomType == 2 then shop = true end end)
                        if not shop then return baseSearch() end
                    end
                    error("No starting layout without a Shop")
                end
            end
            assert(samples < 5500, "Insufficient distinct first floors")
        end
    end))
end
