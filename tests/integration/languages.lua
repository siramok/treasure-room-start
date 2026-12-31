-- Exercise a supplied locale code in the real MCM and render one hidden HUD frame.
-- cspell:ignore teammeatex Salas Räume Salles Комнаты
return function(ctx)
    local menu = ModConfigMenu
    local add = menu.AddSetting
    local pages = {}
    menu.AddSetting = function(cat, page, opt)
        if cat == "TR Start" then
            pages[page] = pages[page] or {}
            if type(opt.Display) == "function" then table.insert(pages[page], opt) end
        end
        return add(cat, page, opt)
    end
    local api = require("candidate")
    menu.AddSetting = add
    local t = function(key) return api.locale.translate(nil, key) end
    local ready, capture = false, nil
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE, function() ready = true end)
    ctx.test:AddCallback(ModCallbacks.MC_POST_RENDER, ctx.guard(function()
        if not ready then return end
        if capture then return capture() end
        local lang = TRS_PHASE
        local samples = {en="A", es="ñ", de="ü", ru="Я", jp="あ", kr="한", zh="中", fr="é"}
        local glyph = assert(samples[lang], "Unexpected locale " .. tostring(lang))
        local widths, fonts = {}, {}
        local prefix = TRS_EDITION == "plus" and "teammeatex/teammeatex" or "teammeatfont"
        for _,file in ipairs({prefix.."10", prefix.."12"}) do
            local font = Font()
            font:Load("font/" .. file .. ".fnt")
            fonts[#fonts+1] = font
            widths[#widths+1] = font:GetStringWidthUTF8(glyph)
        end
        ctx.log("LANG " .. lang .. " native=" .. Options.Language .. " glyph_widths=" .. table.concat(widths,","))
        assert(widths[1] > 0 and widths[2] > 0, "Missing font metrics for " .. lang)
        local labels = {en="Rooms", es="Salas", de="Räume", ru="Комнаты", jp="部屋",
                        kr="방", zh="房间", fr="Salles"}
        assert(t("Rooms") == labels[lang], "Wrong translation for " .. lang)
        assert(api.locale.gameLanguage(nil) == lang)
        assert(api.locale.translate(nil, "Rooms", "unsupported") == "Rooms")
        assert(t("An unknown message") == "An unknown message")
        local function checkHelp(opt,name,i)
            if opt.Info then
                local lines = menu.ConvertDisplayToTextTable(opt.Info, 260, fonts[1])
                if #lines > 3 then ctx.log("OVERFLOW " .. name .. " " .. i .. " help") end
                for _,line in ipairs(lines) do
                    local pixels = fonts[1]:GetStringWidthUTF8(line)
                    if pixels > 340 then ctx.log("OVERFLOW " .. name .. " " .. i .. " width " .. pixels) end
                end
            end
        end
        local previous, minGap = 0, 76
        for _,name in ipairs({"Rooms", "Curses", "Settings", "Result", "About"}) do
            local page = assert(pages[t(name)], "Missing menu page " .. name)
            local width = fonts[2]:GetStringWidthUTF8(t(name))
            minGap = math.min(minGap, 76 - (previous + width)/2)
            previous = width
            for i, opt in ipairs(page) do
                checkHelp(opt,name,i)
            end
        end
        ctx.log("TAB GAP " .. minGap)
        assert(minGap >= 14, "Tab overlaps the selection arrow")
        local rooms = pages[t("Rooms")]
        assert(#rooms == 10 and rooms[1].Display():find(t("Treasure Rooms"),1,true))
        local category=menu.GetCategoryIDByName("TR Start")
        local tab=menu.MenuData[category].Subcategories[menu.GetSubcategoryIDByName(category,t("Rooms"))]
        local rule=t("You can start next to any room you select.")
        assert(tab.Info==rule,"Missing rule on Rooms tab")
        checkHelp(tab,"Rooms tab",0)
        for i,row in ipairs(rooms) do
            local help=table.concat(row.Info or {}," ")
            assert(not help:find(rule,1,true),"Repeated rule on room row "..i)
            assert((help=="")==(i==4 or i==5 or i==10),"Unexpected help on row "..i)
        end
        assert(rooms[3].Info[1]==t("First-floor Shops are usually unlocked."))
        assert(rooms[6].Info[1]==t("The entrance stays hidden."))
        local rows = pages[t("Result")]
        local s = api.result
        s.outcome, s.room, s.curse = "Matched", "Shop", "Darkness"
        assert(rows[1].Display() == t("Matched"))
        assert(rows[2].Display():find(t("Shop"),1,true))
        assert(rows[3].Display():find(t("Darkness"),1,true))
        assert(s.room == "Shop" and s.curse == "Darkness")
        s.curse = "XL unavailable"
        assert(rows[3].Display():find(t(s.curse),1,true))
        if lang~="en" then assert(t(s.curse)~=s.curse and t("Locked")~="Locked") end
        s.curse = "Darkness"
        local curses = pages[t("Curses")]
        local disabled, saved = curses[1].CurrentSetting(), curses[2].CurrentSetting()
        curses[1].OnChange(true)
        assert(curses[2].NoCursorHere and curses[2].Color)
        curses[2].OnChange(not saved)
        assert(curses[2].CurrentSetting()==saved)
        curses[1].OnChange(false)
        assert(not curses[2].NoCursorHere and not curses[2].Color)
        curses[1].OnChange(disabled)
        local run = TRS_TEST_RUN
        local progress = pages[t("Settings")][2]
        assert(progress.Display():find(t("Show Search Text"),1,true))
        assert(not progress.CurrentSetting())
        local swaps=pages[t("Settings")][3]
        assert(swaps.Display():find(t("Allow Room Swaps"),1,true) and not swaps.CurrentSetting())
        if TRS_EDITION=="plus" then
            local classic=pages[t("Settings")][4]
            local treasure=rooms[1]
            assert(not treasure.NoCursorHere and treasure.Type==menu.OptionType.BOOLEAN)
            assert(treasure.CurrentSetting() and treasure.Display()==t("Treasure Rooms")..": "..t("ON"))
            assert(table.concat(treasure.Info," "):find(t("On XL, one treasure door is enough."),1,true))
            assert(classic.Display():find(t("Use Original Treasure Odds"),1,true) and not classic.CurrentSetting())
            assert(classic.NoCursorHere and classic.Color)
            swaps.OnChange(true)
            assert(not classic.NoCursorHere and not classic.CurrentSetting())
            classic.OnChange(true)
            assert(classic.CurrentSetting() and treasure.CurrentSetting())
            rooms[3].OnChange(true)
            assert(rooms[3].CurrentSetting() and treasure.CurrentSetting() and classic.CurrentSetting())
            treasure.OnChange(false)
            assert(rooms[3].CurrentSetting() and treasure.Display()==t("Treasure Rooms")..": "..t("OFF"))
            assert(not classic.NoCursorHere and classic.CurrentSetting())
            treasure.OnChange(true)
            assert(classic.CurrentSetting() and not classic.NoCursorHere)
            rooms[3].OnChange(false)
            swaps.OnChange(false)
            assert(classic.NoCursorHere and classic.Color and not classic.CurrentSetting())
            swaps.OnChange(true)
            assert(classic.CurrentSetting() and not classic.NoCursorHere)
            classic.OnChange(false)
        end
        local choices = api.set()
        choices:add(2)
        choices:add(24)
        run.search = {rooms=choices, attempts=12, curses=1, start=Isaac.GetTime()-1200,
                      showProgress=progress.CurrentSetting()}
        run.ready, run.goalWidth = true, 0
        run.loading:start()
        assert(run.loading.sprite:IsLoaded(), "Cannot load the search backdrop")
        local hud = Game():GetHUD()
        local visible = hud:IsVisible()
        run:postRender()
        assert(not hud:IsVisible(), "Minimap visible during a hidden search")
        run:showNotice(run.search, "Hidden progress test")
        assert(not run.notice and run.loading.covered and run.loading.sprite:GetFrame()==0,
               "Expected a static backdrop")
        assert(not run.showedProgress and not run.cancelArmed and run.goalWidth==0)
        local paused = run.search
        menu.IsVisible = true
        run:postRender()
        run:postUpdate()
        assert(hud:IsVisible() == visible, "Opening MCM did not restore HUD state")
        menu.IsVisible = false
        assert(run.search == paused and not run.showedProgress, "MCM canceled a hidden search")
        for _,initial in ipairs({false, true}) do
            hud:SetVisible(initial)
            run.search = paused
            run:postRender()
            assert(not hud:IsVisible())
            run.search = nil
            run:postRender()
            assert(hud:IsVisible() == initial, "Search changed another mod's HUD state")
        end
        hud:SetVisible(visible)
        run.search = paused
        progress.OnChange(true)
        assert(progress.CurrentSetting())
        run.search.showProgress = progress.CurrentSetting()
        run:postRender()
        assert(run.showedProgress and table.concat(run.goals, " "):find(t("Shop"),1,true))
        run.search = nil
        if menu.TRSSelectPage then
            s.attempts, s.elapsed, s.moved = 12, 1250, true
            capture = require("screenshots")(ctx, t, run, choices)
            return
        end
        ctx.finish()
    end))
end
