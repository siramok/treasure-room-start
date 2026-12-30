-- A real start on either a new or a progressed save. No injected mod hooks.
return function(ctx)
    local prior, ticks = 0, 0
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(function()
        local active, continued, levels, starts = ctx.started()
        if not active then return end
        if prior ~= starts then prior, ticks = starts, 0 end
        ticks = ticks+1
        if ticks<35 or not ctx.game:GetHUD():IsVisible() then return end
        local level = ctx.game:GetLevel()
        local lens = Isaac.GetItemConfig():GetTrinket(TrinketType.TRINKET_TELESCOPE_LENS)
        local planet = ctx.options["Planetariums"]
        local locked = lens.AchievementID == 406 and not lens:IsAvailable()
        assert(planet.NoCursorHere == locked and (planet.Color ~= nil) == locked, planet.Display())
        if locked then
            assert(planet.CurrentSetting() and planet.Display():find("Locked"))
            planet.OnChange(false)
            assert(planet.CurrentSetting(), "Lost saved preference for locked Planetariums")
        end
        ctx.log("CHECK locked="..tostring(locked).." "..ctx.result())
        assert(ctx.results[1]() == "Matched",ctx.result())
        if starts==1 and not continued then
            local room = ctx.results[2]()
            assert(room=="Room: Shop" or (not locked and room=="Room: Planetarium"),room)
            local count = 0
            ctx.each(function(d) if d.Data.Type==4 then count=count+1 end end)
            if level:GetCurses()==2 then
                assert(count==2 and ctx.results[3]()=="Curse: Labyrinth")
            else
                assert(count==1 and level:GetCurses()==0 and ctx.results[3]()=="Curse: XL unavailable")
            end
            if not locked then ctx.toggle("Planetariums",false) end
            ctx.toggle("Shops",false)
            ctx.toggle("Treasure Rooms",true)
            ctx.toggle("Curse of the Labyrinth",false)
            ctx.toggle("Curse of the Blind",true)
            return ctx.leave("RETRY")
        end
        assert(level:GetCurses()==64 and ctx.results[3]()=="Curse: Blind")
        assert(ctx.results[2]()=="Room: Treasure")
        if continued then assert(levels==0,"Continue regenerated the floor") end
        ctx.log("STATE "..ctx.game:GetSeeds():GetStartSeed().." "..level:GetDungeonPlacementSeed().." "..ctx.result())
        if TRS_PHASE=="relaunch" then
            assert(continued)
            return ctx.finish()
        end
        ctx.leave(continued and "SAVE" or "CONTINUE")
    end))
end
