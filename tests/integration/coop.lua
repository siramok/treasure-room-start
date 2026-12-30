-- Both players use an assigned device. The during-search case substitutes
-- gamepad ID zero for P2 in TRS's input check and simulates a shot on slot 1.
-- cspell:ignore addplayer SHOOTRIGHT
return function(ctx)
    local game = ctx.game
    local during = TRS_PHASE == "during"
    local joined, seed, floor, outcome, controller, levelCount
    local ticks, renders, presses, idle = 0, 0, 0, 0
    local press, shown = false, false
    local render = Isaac.RenderText
    Isaac.RenderText = function(text, ...)
        if text:find("Move or shoot", 1, true) then shown = true end
        return render(text, ...)
    end
    local get = Input.GetActionValue
    Input.GetActionValue = function(action, device)
        if press and device == 1 and action == ButtonAction.ACTION_SHOOTRIGHT then
            presses = presses + 1
            return 1
        end
        return get(action, device)
    end
    ctx.test:AddCallback(ModCallbacks.MC_POST_RENDER, ctx.guard(function()
        if shown and not press and during and joined and idle == 0 then
            renders = renders + 1
            if renders == 2 then ctx.log("CAPTURE co-search") end
            if renders >= 24 then press = true end
        end
    end))
    local function join(levels)
        assert(game:GetNumPlayers() == 1)
        seed = game:GetSeeds():GetStartSeed()
        floor = game:GetLevel():GetDungeonPlacementSeed()
        levelCount, outcome = levels, ctx.result()
        local device = Isaac.GetPlayer(0).ControllerIndex
        if device > 0x7fffffff then device = device - 0x100000000 end
        ctx.log("COOP assigned device=" .. device .. " device API=" .. type(Input.GetKeyboardDeviceId))
        local reply = Isaac.ExecuteCommand("addplayer 1 " .. device)
        assert(game:GetNumPlayers() == 2, "Player 2 did not join " .. tostring(reply))
        local p, second = Isaac.GetPlayer(0), Isaac.GetPlayer(1)
        controller = second.ControllerIndex
        ctx.log(("COOP %s controller=%d/%d types=%d/%d levels=%d"):format(
            TRS_PHASE, p.ControllerIndex, controller, p:GetPlayerType(), second:GetPlayerType(), levels))
        assert(second:GetPlayerType() == PlayerType.PLAYER_MAGDALENE, "Unexpected second character")
        joined = true
    end
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(function()
        local active, continued, levels, starts = ctx.started()
        if not active then return end
        ticks = ticks + 1
        assert(not continued and starts <= 5, "Unexpected run during co-op test")
        if not joined then
            if during then
                if ticks < 2 then return end
            else
                if ticks < 45 then return end
                assert(ctx.results[1]() == "Matched" and ctx.results[2]() == "Room: Shop", ctx.result())
            end
            join(levels)
            return
        end
        assert(game:GetNumPlayers() == 2 and Isaac.GetPlayer(1).ControllerIndex == controller,
               "Player 2 was lost")
        assert(game:GetSeeds():GetStartSeed() == seed, "Run changed on join")
        if during and idle == 0 and (not press or presses == 0) then
            if not shown and ctx.results[1]() == "Matched" and levels == levelCount and ticks > 20 then
                joined, ticks = nil, 0
                return ctx.leave("RETRY")
            end
            if not shown and ctx.results[1]() == "Matched" then levelCount = levels end
            assert(ticks < 500, "No cancel prompt")
            return
        end
        if idle == 0 and during then
            assert(presses > 0 and ctx.results[1]() == "Stopped by player", ctx.result())
            assert(levels > levelCount, "No actual rerolls with two players")
            ctx.log("COOP rerolls with two players=" .. (levels-levelCount) .. " " .. ctx.result())
            floor, levelCount, outcome = game:GetLevel():GetDungeonPlacementSeed(), levels, ctx.result()
            press = false
        end
        idle = idle + 1
        assert(floor == game:GetLevel():GetDungeonPlacementSeed() and levels == levelCount
               and ctx.result() == outcome, "Unexpected search after join or cancellation")
        if idle == 60 then
            for i=0,1 do
                local p = Isaac.GetPlayer(i)
                assert(p.ControlsEnabled and p.ControlsCooldown <= 0, "Player controls still locked")
            end
            if not during then
                local shop = false
                ctx.doors(function(door)
                    if door.TargetRoomType == RoomType.ROOM_SHOP then shop = true end
                end)
                assert(shop, "Missing shop door after join")
            end
            ctx.log("CAPTURE co-" .. TRS_PHASE)
            ctx.log("COOP both controls released, stable floor " .. floor)
        end
        if idle == 95 then ctx.finish() end
    end))
end
