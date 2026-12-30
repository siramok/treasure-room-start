-- New games with the unmodified release bundle. Only "filters" uses a test
-- callback, to emulate an earlier mod vetoing XL on a save that generates curses.
return function(ctx)
    local game, prior, ticks = ctx.game, 0, 0
    local seed, held, vetoes, blockXL = nil, false, 0, false
    local progress = TRS_CASE=="restart-progress"
    local restarting = TRS_CASE=="restart-trs" or progress
    local cancelSent = false
    if restarting then
        local seenBlack, revealed = false, false
        ctx.test:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT,function(_,save)
            ctx.log("CHECK exit save="..tostring(save).." R="..tostring(Input.IsButtonPressed(82,0)))
        end)
        ctx.test:AddPriorityCallback(ModCallbacks.MC_POST_RENDER,1000,ctx.guard(function()
            local active,_,_,starts = ctx.started()
            if not active or starts~=2 or revealed then return end
            if not game:GetHUD():IsVisible() then
                seenBlack=true
            elseif seenBlack then
                revealed=true
                ctx.log("CHECK RESTART REVEAL")
            end
        end))
    end
    local effects = {Darkness=1,Lost=4,Unknown=8,Maze=32}
    if TRS_CASE=="filters" then
        -- The first update changes 'prior' before TRS has finished reseeding.
        -- Hold the override from the menu retry through the entire third search.
        ctx.test:AddPriorityCallback(ModCallbacks.MC_POST_CURSE_EVAL,CallbackPriority.EARLY,function()
            if blockXL then
                vetoes=vetoes+1
                return 0
            end
        end)
    end

    local function filters(starts, level)
        local planet = ctx.options["Planetariums"]
        local locked = planet.NoCursorHere
        assert(planet.CurrentSetting())
        ctx.log("CHECK filters "..starts.." locked="..tostring(locked).." vetoes="..vetoes.." "..ctx.result())
        if starts==1 then
            if locked then
                assert(ctx.original(level:GetStartingRoomIndex())==1)
                local _,_,levels = ctx.started()
                assert(levels==1,"Locked Planetarium alone rerolled")
            end
            ctx.toggle("Treasure Rooms",true)
            ctx.toggle("Curse of the Labyrinth",true)
            ctx.toggle("Curse of the Blind",true)
        elseif starts==2 then
            assert(ctx.results[1]()=="Matched" and (level:GetCurses() & 66)~=0)
            ctx.toggle("Curse of the Blind",false)
            blockXL=true
        elseif starts==3 then
            blockXL=false
            if vetoes>0 then
                assert(vetoes>=2,"Override did not cover the reseed")
                assert(ctx.results[1]()=="Curse blocked" and level:GetCurses()==0)
            else
                assert(locked and ctx.results[3]()=="Curse: XL unavailable")
            end
            ctx.toggle("Disable Starting Curses",true)
        else
            assert(ctx.results[1]()=="Matched" and level:GetCurses()==0)
            local xl = ctx.options["Curse of the Labyrinth"]
            assert(xl.CurrentSetting() and xl.NoCursorHere and xl.Color)
            return ctx.finish()
        end
        ctx.leave("RETRY")
    end

    local function dice(level)
        local result = ctx.results[1]()
        local attempts = tonumber(ctx.results[5]():match("%d+"))
        assert(attempts<=1000)
        ctx.log("CHECK dice-xl "..ctx.result())
        if result=="Matched" then
            local found, treasures = nil, 0
            ctx.doors(function(d)
                if d.TargetRoomType==21 then found=d.TargetRoomIndex end
            end)
            assert(found and level:GetRoomByIdx(found).Data.Type==21)
            local original = assert(ctx.original(found))
            assert((original==4 and ctx.results[4]()=="Room relocated: Yes") or
                   (original==21 and ctx.results[4]()=="Room relocated: No"))
            ctx.each(function(d) if d.Data.Type==4 then treasures=treasures+1 end end)
            assert((level:GetCurses()==2 and treasures==2) or
                   (level:GetCurses()==0 and ctx.results[3]()=="Curse: XL unavailable"))
            ctx.log("CHECK original="..original.." target="..found.." treasures="..treasures)
        else
            assert(result=="Reroll limit reached" and attempts==1000)
        end
        ctx.finish()
    end

    local function restart(starts)
        local current = game:GetSeeds():GetStartSeed()
        if starts==1 then
            if ticks==60 then
                seed=current
                ctx.log("TAP RESTART")
            elseif ticks==105 then
                assert(seed==current)
                ctx.log("CHECK tap preserved seed "..seed)
                ctx.log("CAPTURE en-tap")
                assert(not ctx.options["Show Search Text"].CurrentSetting())
                if progress then ctx.toggle("Show Search Text",true) end
                ctx.toggle("Treasure Rooms",false)
                ctx.toggle("Dice Rooms",true)
                ctx.toggle("Disable Starting Curses",false)
                ctx.toggle("Curse of the Labyrinth",true)
            elseif ticks==130 then
                held=true
                ctx.log("CHECK RESTART HOLD")
            end
            assert(ticks<300,"Held restart did not start a run")
        else
            assert(held and starts==2 and current~=seed)
            if progress then
                assert(cancelSent and ctx.results[1]()=="Stopped by player",ctx.result())
            else
                assert(ctx.results[1]()=="Matched" or ctx.results[1]()=="Reroll limit reached",ctx.result())
            end
            if ticks<120 then return end
            if ticks==120 then ctx.log("CAPTURE en-final") end
            if ticks<140 then return end
            ctx.log("CHECK hold changed seed "..current.." "..ctx.result())
            ctx.finish()
        end
    end

    -- Compare actual arrival with the requested unvisited normal room. A curse
    -- flag alone cannot establish that Maze redirects transitions.
    local requested, origin, redirects, delay = nil, nil, 0, 0
    local function maze(level)
        local current = level:GetCurrentRoomIndex()
        for _,e in ipairs(Isaac.GetRoomEntities()) do
            if e:IsActiveEnemy(false) then e:Kill() end
        end
        if requested then
            if current==origin then return false end
            if current~=requested then
                ctx.log("CHECK Maze redirected "..requested.." to "..current)
                requested = nil
                redirects = redirects+1
                return true
            end
            requested = nil
            delay = 12
        end
        if delay>0 then delay=delay-1 return false end
        ctx.each(function(d)
            if not requested and d.VisitedCount==0 and d.Data.Type==1 and d.Data.Shape==1 then
                requested=d.SafeGridIndex
            end
        end)
        if not requested then
            ctx.log("CHECK Maze no more targets, redirects="..redirects)
            return true
        end
        origin=current
        level.LeaveDoor=-1
        game:StartRoomTransition(requested,-1,3,Isaac.GetPlayer(0))
        return false
    end

    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE,ctx.guard(function()
        local active, continued, levels, starts = ctx.started()
        if not active then return end
        if prior~=starts then prior,ticks=starts,0 end
        ticks=ticks+1
        if ticks<45 then return end
        if not game:GetHUD():IsVisible() then
            if progress and starts==2 and not cancelSent then
                ctx.log("CANCEL RESTART")
                cancelSent=true
            end
            ticks=44
            return
        end
        local level = game:GetLevel()
        if TRS_CASE=="dice-xl" then return dice(level) end
        if TRS_CASE=="filters" then return filters(starts,level) end
        if restarting then return restart(starts) end
        assert(level:GetCurses()==effects[TRS_CASE] and ctx.results[1]()=="Matched",ctx.result())
        assert(ctx.results[2]()=="Room: Treasure" and ctx.results[3]()=="Curse: "..TRS_CASE)
        if continued then assert(levels==0,"Continue rerolled") end
        if ticks==60 then
            ctx.log("CHECK generated curses="..ctx.generatedCurses().." continued="..tostring(continued))
            local phase = TRS_PHASE=="relaunch" and "relaunch" or continued and "resume" or "start"
            ctx.log("CAPTURE en-"..phase)
        end
        if ticks<90 then return end
        if TRS_CASE=="Maze" and not maze(level) then return end
        ctx.log("STATE "..game:GetSeeds():GetStartSeed().." "..level:GetDungeonPlacementSeed().." "..ctx.result())
        if TRS_PHASE=="relaunch" then
            assert(continued)
            return ctx.finish()
        end
        ctx.leave(continued and "SAVE" or "CONTINUE")
    end))
end
