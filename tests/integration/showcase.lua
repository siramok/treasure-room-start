-- Capture a real planetarium search and its result on the same unseeded run.
-- Never override floor generation, timings or MCM result values.
return function(ctx)
    local menu = ModConfigMenu
    local render = Isaac.RenderText
    local hintAt, searchShot, matchedAt
    Isaac.RenderText = function(text, ...)
        if text:find("Move or shoot", 1, true) and not searchShot then
            hintAt = hintAt or Isaac.GetTime()
            if Isaac.GetTime() - hintAt >= 220 then
                searchShot = true
                ctx.log("CAPTURE en-search")
            end
        end
        return render(text, ...)
    end
    local pages = {{"rooms", "Rooms", 2}, {"curses", "Curses"},
                   {"settings", "Settings", 2}, {"result", "Result"}, {"about", "About"},
                   {"alternatives", "Rooms", 3}, {"preferences", "Curses", 4},
                   {"saved", "Curses"}, {"master", "Settings"}}
    local index, start, captured, priorLevels
    local function selectPage()
        local page = pages[index]
        -- A second set of real choices for the next run, after the original
        -- search, floor and menu pages have all been recorded.
        if page[1] == "alternatives" then
            ctx.toggle("Planetariums",false)
            ctx.toggle("Shops",true)
            ctx.toggle("Libraries",true)
        elseif page[1] == "preferences" then
            ctx.toggle("Disable Starting Curses",false)
            ctx.toggle("Curse of Darkness",true)
            ctx.toggle("Curse of the Labyrinth",true)
        elseif page[1] == "saved" then
            ctx.toggle("Disable Starting Curses",true)
        end
        menu.TRSSelectPage(page[2],page[3])
    end
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(function()
        local active, continued, levels, starts = ctx.started()
        if not active or index then return end
        assert(not continued, "Expected New Run")
        assert(ctx.options.Planetariums.CurrentSetting(), "Planetarium filter not enabled")
        -- A fast match legitimately has no overlay. Wait for the level to settle
        -- before reading Result, which survives a return to the main menu.
        if priorLevels ~= levels then
            priorLevels, matchedAt = levels, nil
            return
        end
        local status = ctx.results[1]()
        if status == "No searches yet" then return end
        assert(status == "Matched" and ctx.results[2]() == "Room: Planetarium", ctx.result())
        assert(ctx.results[5]() == "Rerolls: " .. (levels-1), "Reroll count mismatch")
        local now = Isaac.GetTime()
        matchedAt = matchedAt or now
        if not searchShot and starts < 5 and now - matchedAt >= 1000 then
            ctx.log("SHOW quick match, retrying for a visible search")
            hintAt, priorLevels, matchedAt = nil, nil, nil
            return ctx.leave("RETRY")
        end
        if not captured and now - matchedAt >= 8500 then
            local doorFound = false
            ctx.doors(function(door)
                if door.TargetRoomType == RoomType.ROOM_PLANETARIUM then doorFound = true end
            end)
            assert(doorFound, "No planetarium door next to the spawn")
            ctx.log("SHOW " .. ctx.result())
            ctx.log("CAPTURE en-floor")
            captured = true
        elseif captured and now - matchedAt >= 9800 then
            menu.OpenConfigMenu()
            index, start, captured = 1, now, false
            selectPage()
        end
    end))
    ctx.test:AddCallback(ModCallbacks.MC_POST_RENDER, ctx.guard(function()
        if not index then return end
        local page = pages[index]
        assert(menu.IsVisible and menu.CurrentSubcategory.Name == page[2], "Unexpected page")
        local elapsed = Isaac.GetTime() - start
        if elapsed >= 1000 and not captured then
            ctx.log("CAPTURE en-" .. page[1])
            captured = true
        elseif elapsed >= 2000 and captured then
            index, start, captured = index+1, Isaac.GetTime(), false
            if not pages[index] then
                menu.CloseConfigMenu()
                assert(searchShot, "Matched before visible search. Capture a new run.")
                return ctx.finish()
            end
            selectPage()
        end
    end))
end
