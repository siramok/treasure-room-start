-- The unmodified bundle, public MCM controls and native game-start callbacks.
-- cspell:ignore teammeatex luaminioutlined teammeatfont
return function(ctx)
    local test, g, log = ctx.test, ctx.game, ctx.log
    local menu = assert(ModConfigMenu, "Missing MCM")
    local options, roomCount, curseCount = {}, 0, 0
    local add = menu.AddSetting
    menu.AddSetting = function(cat,page,opt)
        if cat == "TR Start" and type(opt.Display) == "function" then
            local text = opt.Display()
            local key = text:match("^(.-):") or text
            if not options[key] then
                if page == "Rooms" then roomCount = roomCount+1 end
                if page == "Curses" then curseCount = curseCount+1 end
            end
            options[key] = opt
        end
        return add(cat,page,opt)
    end
    local phase, ticks, levels, pending, prior = nil,0,0,false,nil
    local previous, repeats, original, retries = nil, 0, {}, 0
    local function exit(command)
        pending,phase = true,nil
        log(command)
    end
    test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL,ctx.guard(function()
        ticks, levels = 0,levels+1
        local seed = g:GetLevel():GetDungeonPlacementSeed()
        if TRS_EDITION == "abp" then
            original = {}
            ctx.each(function(d)
                original[d.SafeGridIndex] = d.Data.Type
            end)
        end
        if previous == seed then repeats = repeats+1 end
        previous = seed
    end))
    test:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT,ctx.guard(function(_,save)
        if pending then
            assert(save)
            pending,levels,previous,repeats = false,0,nil,0
            log("SAVED")
        end
    end))
    test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED,ctx.guard(function(_,continued)
        log("START edition continued="..tostring(continued))
        assert(continued == (TRS_PHASE == "relaunch" or prior ~= nil))
        ticks = 0
        phase = continued and "resume" or (phase == nil and "fresh" or phase)
    end))
    require("candidate")
    local function toggle(label,value)
        local o = assert(options[label], "Missing option "..label)
        if o.CurrentSetting() ~= value then o.OnChange(value) end
        assert(o.CurrentSetting() == value, "Cannot toggle "..label)
    end
    local configured = false
    local function capabilities()
        local l = g:GetLevel()
        local d = l:GetRoomByIdx(l:GetStartingRoomIndex())
        local function field(name,fn)
            local ok,value = pcall(fn)
            return name.."="..(ok and type(value) or "absent")
        end
        local info = {
            field("mask",function() return d.Data.Doors end),
            field("flags",function() return d.Flags end),
            field("surprise",function() return d.SurpriseMiniboss end),
            field("curses",function() return ModCallbacks.MC_POST_CURSE_EVAL end),
            field("setVariant",function()
                local change
                ctx.doors(function(door) change = door.SetVariant end)
                return change
            end)
        }
        log("DLC "..table.concat(info," "))
    end
    local function checkFonts()
        for _, name in ipairs({"teammeatfont10","teammeatfont12","teammeatex/teammeatex10","luaminioutlined"}) do
            local font = Font()
            font:Load("font/"..name..".fnt")
            local widths = {}
            if font:IsLoaded() and font.GetStringWidthUTF8 then
                for _,glyph in ipairs({"A","ñ","ü","Я","あ","한","中","é"}) do
                    widths[#widths+1] = font:GetStringWidthUTF8(glyph)
                end
            end
            log("DLC font "..name.." widths="..table.concat(widths,","))
        end
    end
    test:AddCallback(ModCallbacks.MC_POST_UPDATE,ctx.guard(function()
        if not phase then return end
        ticks = ticks+1
        if ticks < 32 or Isaac.GetPlayer(0).ControlsCooldown > 1 then return end
        local level = g:GetLevel()
        local isAB = TRS_EDITION == "abp"
        if phase == "fresh" and not configured then
            assert(not options["Keep Searching"],"Obsolete time limit toggle")
            capabilities()
            checkFonts()
            log("DLC rooms="..roomCount.." curses="..curseCount.." languageSelector="..tostring(options.Language ~= nil))
            assert(roomCount == (isAB and 9 or 10) and (options.Planetariums ~= nil) == (not isAB))
            assert(curseCount == 7)
            toggle("Enable TRS",false)
            toggle("Enable TRS",true)
            assert(not options["Allow Room Swaps"].CurrentSetting(),"Swaps must start off")
            local treasure=assert(options["Treasure Rooms"])
            local classic=options["Use Original Treasure Odds"]
            assert(not treasure.NoCursorHere and treasure.CurrentSetting())
            if TRS_EDITION=="plus" then
                assert(treasure.Type==menu.OptionType.BOOLEAN and treasure.Info)
                assert(classic and not classic.CurrentSetting() and classic.NoCursorHere)
                local entrance=false
                ctx.doors(function(d)
                    if d.TargetRoomType==4 and not d:IsLocked() and not d:IsBusted() then entrance=true end
                end)
                assert(entrance,"Default start is missing a usable Treasure Room door")
            else
                assert(not classic)
            end
            toggle("Treasure Rooms",false)
            -- Exercise opt-in and persistence across Continue and a full relaunch.
            toggle("Allow Room Swaps",true)
            toggle("Shops",true)
            toggle("Disable Starting Curses",true)
            configured = true
            return exit("RETRY")
        end
        assert(options["Allow Room Swaps"].CurrentSetting(),"Lost saved opt-in")
        assert(options.Shops.CurrentSetting() and not options["Treasure Rooms"].CurrentSetting())
        assert(options["Disable Starting Curses"].CurrentSetting())
        local shop
        ctx.doors(function(d) if d.TargetRoomType == 2 then shop = d end end)
        log(("DLC levels=%d repeated=%d shop=%s curses=%d"):format(levels,repeats,
            tostring(shop ~= nil),level:GetCurses()))
        assert(shop and level:GetCurses() == 0,"Shop or curse filter missed")
        if isAB then
            assert(shop:IsLocked() and shop:GetVariant() == 1, "Expected a one-key Shop")
            if phase == "fresh" then
                local source = original[shop.TargetRoomIndex]
                if source == 2 then
                    retries = retries+1
                    assert(retries <= 5, "Only natural matches in six starts")
                    return exit("RETRY")
                end
                assert(source == 4 or source == 1, "Invalid source room")
                log("DLC replaced type "..source.." at "..shop.TargetRoomIndex.." with locked Shop")
            end
        end
        local state = ("%u/%u/%d/%u/%s"):format(g:GetSeeds():GetStartSeed(),
            level:GetDungeonPlacementSeed(),shop.TargetRoomIndex,level:GetRoomByIdx(shop.TargetRoomIndex).SpawnSeed,
            tostring(shop:IsOpen()))
        log("SNAP "..state)
        if phase == "fresh" then
            prior = state
            return exit("CONTINUE")
        end
        assert(levels == 0 and (not prior or prior == state))
        log("RESUMED")
        if TRS_PHASE == "start" then return exit("SAVE") end
        ctx.finish()
    end))
end
