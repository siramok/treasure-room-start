-- Use the real HUD and MCM renderers. Hold each state through multiple presents
-- so the host can read the completed frame from the private window.
return function(ctx, translate, run, choices)
    local menu = ModConfigMenu
    local pages = {
        {"search"}, {"rooms", "Rooms"}, {"curses", "Curses"},
        {"settings", "Settings"}, {"result", "Result"}, {"about", "About"}
    }
    local index, requested = 1, false
    local start = Isaac.GetTime()
    local search = {rooms=choices, attempts=12, curses=1, start=start-1500}
    ctx.log(("VIEW %dx%d"):format(Isaac.GetScreenWidth(), Isaac.GetScreenHeight()))
    run.loading = Sprite()
    run.loading:Load("gfx/ui/loading.anm2", true)
    assert(run.loading:IsLoaded(), "Cannot load the real loading sprite")
    run.loading:Play(run.loading:GetDefaultAnimation(), true)
    return function()
        local elapsed = Isaac.GetTime() - start
        local page = pages[index]
        if index == 1 then
            run.search = search
            run:postRender()
            run.search = nil
        else
            assert(menu.IsVisible and menu.CurrentSubcategory.Name == translate(page[2]),
                   "Unexpected MCM page " .. page[1])
        end
        if elapsed >= 900 and not requested then
            ctx.log("CAPTURE " .. TRS_PHASE .. "-" .. page[1])
            requested = true
        elseif elapsed >= 1650 and requested then
            index, requested, start = index+1, false, Isaac.GetTime()
            if not pages[index] then
                menu.CloseConfigMenu()
                return ctx.finish()
            end
            if not menu.IsVisible then menu.OpenConfigMenu() end
            menu.TRSSelectPage(translate(pages[index][2]))
        end
    end
end
