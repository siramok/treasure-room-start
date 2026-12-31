-- Only the disposable copy of Isaac loads this file. Register before the candidate so
-- the level observer sees Isaac's room descriptors before TRS can exchange them.
local test = RegisterMod("TRS integration", 1)
local game = Game()
local function log(text)
    Isaac.DebugString("[TRS-IT] " .. text)
end

local done = false
local function guard(fn)
    return function(...)
        if done then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            done = true
            log("FAIL " .. tostring(err))
        end
    end
end

local function finish()
    done = true
    log("PASS")
end

local function each(fn)
    local level = game:GetLevel()
    local list = level:GetRooms()
    for i = 0, list.Size - 1 do
        local room = list:Get(i)
        if room.Data and room.SafeGridIndex >= 0 then
            fn(level:GetRoomByIdx(room.SafeGridIndex))
        end
    end
end

local function doors(fn)
    for i = 0, 3 do
        local door = game:GetRoom():GetDoor(i)
        if door then fn(door) end
    end
end

local context = {test=test, game=game, log=log, guard=guard, finish=finish, each=each, doors=doors}
local sprite = getmetatable(Sprite)
local class = sprite and sprite.__class
local rep = class and type(class.GetAnimation) == "function"
local room = getmetatable(game:GetRoom())
local plus = room and type(room.DamageGridWithSource) == "function"
local edition = plus and "plus" or rep and "rep" or "abp"
log("EDITION "..edition.." expected="..TRS_EDITION.." language="..tostring(Options and Options.Language))
if edition ~= TRS_EDITION then return log("FAIL Unexpected API edition") end
if TRS_TRACE then
    local last, held = nil, ""
    test:AddCallback(ModCallbacks.MC_POST_RENDER, guard(function()
        local state = game:IsPaused()
        local pressed = ""
        for _, k in ipairs({256,257,264,265}) do
            if Input.IsButtonPressed(k,0) then pressed = pressed.." "..k end
        end
        if state ~= last or held ~= pressed then
            log("TRACE paused="..tostring(state).." keys="..pressed)
            last, held = state, pressed
        end
    end))
end
if TRS_PHASE == "timing" then return require("timing")(context) end
if TRS_CASE == "mechanics" then return require("mechanics")(context) end
if TRS_CASE == "languages" then return require("languages")(context) end
if TRS_CASE == "restart" then return require("restart")(context) end
if TRS_CASE == "latency" or TRS_CASE == "classic" then return require(TRS_CASE)(context) end
if TRS_CASE == "entrances" then
    return require(edition == "abp" and "abp-entrances" or "entrances")(context)
end
if TRS_ROOM then return require("relocation")(context) end
if TRS_CASE == "edition" then return require("edition")(context) end
if TRS_CASE == "abp-search" then return require("abp-search")(context) end
if TRS_CASE == "abp-fixtures" then return require("abp-fixtures").run(context) end

local menu = assert(ModConfigMenu, "MCM must load before the test mod")
local add = menu.AddSetting
local options, results = {}, {}
menu.AddSetting = function(category, tab, opt)
    if category == "TR Start" and type(opt.Display) == "function" then
        if tab == "Result" then
            results[#results+1] = opt.Display
        else
            local label = opt.Display()
            local key = label:match("^(.-):") or label
            options[key] = opt
        end
    end
    return add(category, tab, opt)
end

local function result()
    local rows = {}
    for i, read in ipairs(results) do rows[i] = read() end
    return table.concat(rows, " | ")
end
local function enabled(key) return options[key].CurrentSetting() end
local function toggle(key, value)
    options[key].OnChange(value)
    assert(enabled(key) == value, "MCM toggle failed: " .. key)
end

local seed, levels, original, generatedCurses = 0, 0, {}, 0
local active, continued, pending = false, false, false
local starts, ticks = 0, 0
test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, guard(function()
    levels, ticks, original = levels + 1, 0, {}
    generatedCurses = game:GetLevel():GetCurses()
    each(function(d) original[d.SafeGridIndex] = d.Data.Type end)
end))
test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, guard(function(_, resume)
    active, continued = true, resume
    ticks, starts = 0, starts + 1
    seed = game:GetSeeds():GetStartSeed()
    log(("START seed=%u continued=%s"):format(seed, tostring(resume)))
end))
test:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT, guard(function(_, save)
    active, levels, original = false, 0, {}
    if pending then
        assert(save, "Exit did not save")
        pending = false
        log("SAVED")
    end
end))
local function leave(command)
    active, pending = false, true
    log(command)
end

local function snapshot()
    local level, player = game:GetLevel(), Isaac.GetPlayer(0)
    local rooms, exits = {}, {}
    each(function(d)
        local data = d.Data
        if data.Type == RoomType.ROOM_TREASURE or data.Type == RoomType.ROOM_CURSE
            or data.Type == RoomType.ROOM_SACRIFICE then
            rooms[#rooms+1] = ("%d=%d.%d.%d/%u/%u/%u"):format(
                d.SafeGridIndex, data.Type, data.Variant, data.Subtype or 0,
                d.SpawnSeed, d.AwardSeed, d.DecorationSeed)
        end
    end)
    table.sort(rooms)
    doors(function(d)
        exits[#exits+1] = ("%d>%d.%d.%s"):format(d.Slot, d.TargetRoomIndex,
            d.TargetRoomType, tostring(d:IsLocked()))
    end)
    return ("seed=%u floor=%u curse=%d here=%d hp=%d keys=%d doors=%s rooms=%s"):format(
        seed, level:GetDungeonPlacementSeed(), level:GetCurses(), level:GetCurrentRoomIndex(),
        player:GetHearts(), player:GetNumKeys(), table.concat(exits, ","), table.concat(rooms, ","))
end

local function repeatRun()
    assert(starts < 16, "Could not find a qualifying floor in 16 starts")
    leave("RETRY")
end

local cancelRequested = false
if TRS_CASE == "smoke" then
    -- Only request a new press after the actual cancellation hint was rendered.
    local render = Isaac.RenderText
    Isaac.RenderText = function(text, ...)
        if not cancelRequested and active and not continued and enabled("Bedrooms")
            and text:find("Move or shoot", 1, true) then
            cancelRequested = true
            log("CANCEL")
        end
        return render(text, ...)
    end
end

local prior
local function smoke()
    assert(#results == 6, "Missing Last Search rows")
    local rows = result()
    log("MCM levels=" .. levels .. " " .. rows)
    if TRS_PHASE == "start" then
        assert(not enabled("Show Search Text"), "Old saves should default to quiet searches")
        assert(not enabled("Allow Room Swaps"), "Old saves must opt in to swaps")
        assert(results[4]() == "Room relocated: No", "Moved a room before opt-in")
        assert(not continued and enabled("Enable TRS") and enabled("Shops")
            and enabled("Disable Starting Curses"), "Older preferences did not migrate")
        assert(results[1]() == "Matched" and results[2]() == "Room: Shop", "Wrong room")
        assert(results[3]() == "Curse: None", "Wrong curse")
        assert(results[5]() == "Rerolls: " .. (levels-1), "Unexpected level count")
        log("RESULT " .. rows)
        toggle("Show Search Text", true)
        toggle("Allow Room Swaps", true)
        if TRS_EDITION=="plus" then
            assert(not enabled("Use Original Treasure Odds"),"old saves must opt in")
            toggle("Use Original Treasure Odds",true)
        end
        toggle("Allow Room Swaps", false)
        toggle("Enable TRS", false)
        assert(enabled("Shops") and enabled("Disable Starting Curses") and rows == result())
        leave("SAVE")
    elseif starts == 1 then
        assert(continued and levels == 0 and not enabled("Enable TRS"))
        assert(enabled("Show Search Text"), "Lost progress preference across relaunch")
        assert(not enabled("Allow Room Swaps"), "Lost reroll-only preference across relaunch")
        if TRS_EDITION=="plus" then
            assert(options["Use Original Treasure Odds"].NoCursorHere and not enabled("Use Original Treasure Odds"))
            toggle("Allow Room Swaps",true)
            assert(enabled("Use Original Treasure Odds"),"lost saved placement preference")
            toggle("Use Original Treasure Odds",false)
        end
        prior = rows
        log("RESULT " .. rows)
        leave("RETRY")
    elseif starts == 2 then
        assert(not continued and levels == 1 and not enabled("Enable TRS") and rows == prior)
        toggle("Enable TRS", true)
        assert(enabled("Shops") and enabled("Disable Starting Curses"))
        toggle("Shops", false)
        toggle("Bedrooms", true)
        toggle("Disable Starting Curses", false)
        leave("RETRY")
    elseif not continued then
        if results[1]() == "Matched" then
            cancelRequested = false
            return repeatRun()
        end
        assert(cancelRequested and results[1]() == "Stopped by player")
        assert(results[5]() == "Rerolls: " .. (levels-1))
        prior = rows
        leave("CONTINUE")
    else
        assert(levels == 0 and rows == prior, "Continue repeated a canceled search")
        local reset = options["Restore Defaults"]
        toggle("Enable TRS", false)
        reset.OnSelect()
        assert(not enabled("Enable TRS") and enabled("Bedrooms"))
        reset.OnSelect()
        assert(enabled("Enable TRS") and not enabled("Bedrooms"))
        if TRS_EDITION=="plus" then
            assert(not options["Treasure Rooms"].NoCursorHere and not enabled("Use Original Treasure Odds"))
        else
            assert(enabled("Treasure Rooms") and not options["Use Original Treasure Odds"])
        end
        assert(not enabled("Show Search Text"), "Restore Defaults left progress enabled")
        assert(not enabled("Allow Room Swaps"), "Restore Defaults left swaps enabled")
        assert(result() == prior)
        finish()
    end
end

local testRoom
local function relocation()
    local target = TRS_CASE == "curse" and RoomType.ROOM_CURSE or RoomType.ROOM_SACRIFICE
    local level = game:GetLevel()
    if TRS_PHASE == "inside" then
        assert(continued and levels == 0 and game:GetRoom():GetType() == target)
        assert(level:GetCurrentRoomIndex() == TRS_INSIDE.index and seed == TRS_INSIDE.seed)
        assert(level:GetDungeonPlacementSeed() == TRS_INSIDE.floor and
            Isaac.GetPlayer(0):GetHearts() == TRS_INSIDE.hp, "Inside state changed")
        testRoom = require("visit")(context, TRS_INSIDE.index, true)
        return
    end

    local index
    doors(function(d)
        if d.TargetRoomType == target then
            assert(d:IsOpen() and not d:IsLocked(), "Blocked door")
            index = d.TargetRoomIndex
        end
    end)
    if not continued then
        assert(TRS_PHASE == "start" and not prior, "Expected Continue, got New Run")
        if not index or original[index] ~= RoomType.ROOM_TREASURE then
            return repeatRun() -- A natural start cannot prove that a swap survives.
        end
        local found = false
        each(function(d)
            if d.Data.Type == RoomType.ROOM_TREASURE and original[d.SafeGridIndex] == target then
                found = true
            end
        end)
        assert(found and results[4]() == "Room relocated: Yes", "Missing reverse swap")
        prior = snapshot()
        log("SNAP " .. prior)
        leave("CONTINUE")
        return
    end
    assert(index and levels == 0, "Continue regenerated the floor or changed the door")
    log("RESUMED")
    log("SNAP " .. snapshot())
    if TRS_PHASE == "start" then
        assert(prior == snapshot(), "Same-session snapshot changed")
        leave("SAVE")
    else
        testRoom = require("visit")(context, index, false)
    end
end

context.leave = leave
if TRS_PROBE or TRS_CASE == "coop" or TRS_CASE == "showcase" or TRS_CASE == "availability" then
    context.result, context.results = result, results
    context.options, context.toggle = options, toggle
    context.started = function() return active, continued, levels, starts end
    context.original = function(index) return original[index] end
    context.generatedCurses = function() return generatedCurses end
    local run = require(TRS_PROBE and "probes" or TRS_CASE)
    require("candidate")
    menu.AddSetting = add
    return run(context)
end
require("candidate")
menu.AddSetting = add
test:AddCallback(ModCallbacks.MC_POST_UPDATE, guard(function()
    if not active then return end
    ticks = ticks + 1
    if testRoom then return testRoom() end
    if ticks ~= 24 then return end
    if TRS_CASE == "smoke" then smoke() else relocation() end
end))
