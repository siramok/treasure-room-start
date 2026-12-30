-- Drive only the private window. The real search, user controls and settings
-- run in the unmodified candidate. A quick match cannot prove cancellation.
return function(ctx)
    local test, g, log = ctx.test, ctx.game, ctx.log
    local prior, started, sent, pending
    local runs, levels, repeated, after, stable = 0, 0, 0, 0, 0
    test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL,ctx.guard(function()
        local now = g:GetLevel():GetDungeonPlacementSeed()
        if now == prior then repeated = repeated+1 end
        prior, stable, levels = now,0,levels+1
    end))
    test:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT,ctx.guard(function(_,save)
        if pending then
            assert(save)
            prior,started,sent,pending = nil,nil,nil,nil
            levels,repeated,after,stable = 0,0,0,0
            log("SAVED")
        end
    end))
    test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED,ctx.guard(function(_,continued)
        assert(not continued and runs < 5, "No long Bedroom search")
        runs = runs+1
        log("START Afterbirth+ extended search "..runs)
    end))
    require("candidate")
    test:AddCallback(ModCallbacks.MC_POST_UPDATE,ctx.guard(function()
        if pending or runs == 0 then return end
        started = started or Isaac.GetTime()
        local elapsed = Isaac.GetTime()-started
        stable = stable+1
        if sent then
            after = after+1
            if stable > 16 and after > 24 then
                assert(Isaac.GetPlayer(0).ControlsCooldown == 0, "Controls still locked")
                assert(g:GetLevel():GetCurses() & 1 == 1, "Missing Darkness")
                log(("DLC stopped levels=%d repeated=%d controls=free"):format(levels,repeated))
                return ctx.finish()
            end
            assert(Isaac.GetTime()-sent < 6500, "Private movement did not stop search")
        elseif stable >= 25 then
            log("DLC ended before cancellation after "..levels.." levels")
            pending = true
            log("RETRY")
        elseif elapsed > 1750 and levels >= 8 then
            log(("DLC cancelling levels=%d repeated=%d curses=%d"):format(
                levels,repeated,g:GetLevel():GetCurses()))
            sent = Isaac.GetTime()
            log("CANCEL")
        end
    end))
end
