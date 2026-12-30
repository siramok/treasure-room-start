-- Native quick restart probe. Do not load TRS or call any restart command.
-- A player-specific result is meaningful only when the game polls that player.
-- cspell:ignore addplayer
return function(ctx)
    local test, game = ctx.test, ctx.game
    local counts, active, age, probe, phase = {}, false, 0, 0, 0
    local targets = {"P2", "P1", "global", "keyboard"}
    local original
    local function summary(message)
        local list = {}
        for key,n in pairs(counts) do list[#list+1] = key .. "=" .. n end
        table.sort(list)
        local observed = #list == 0 and "no action callbacks" or table.concat(list," ")
        ctx.log("RESTART " .. targets[phase] .. " " .. message .. " " .. observed)
        counts = {}
    end
    local function advance()
        phase, age, probe = phase+1, 45, 0
        if not targets[phase] then
            active = false
            return ctx.finish()
        end
        if game:GetNumPlayers() == 1 then
            local device = Isaac.GetPlayer(0).ControllerIndex
            if device > 0x7fffffff then device = device - 0x100000000 end
            Isaac.ExecuteCommand("addplayer 1 " .. device)
        end
        assert(game:GetNumPlayers() == 2, "Expected two local players")
        original = game:GetSeeds():GetStartSeed()
        ctx.log("RESTART testing " .. targets[phase] .. " with two players")
    end
    test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, ctx.guard(function(_, continued)
        assert(not continued)
        ctx.log("START new local game")
        if phase > 0 and probe > 0 then
            assert(game:GetSeeds():GetStartSeed() ~= original, "Expected a new seed")
            summary("new seed")
        end
        active, age, probe = true, 0, 0
    end))
    test:AddCallback(ModCallbacks.MC_INPUT_ACTION, function(_, entity, hook, action)
        if action ~= ButtonAction.ACTION_RESTART or probe == 0 then return end
        local id = "global"
        if entity then
            id = "unknown"
            for i=0,game:GetNumPlayers()-1 do
                if GetPtrHash(entity) == GetPtrHash(Isaac.GetPlayer(i)) then id = "P" .. (i+1) end
            end
        end
        local key = id .. "." .. hook
        counts[key] = (counts[key] or 0) + 1
        if targets[phase] == "keyboard" or probe > 95 then return end
        local target = targets[phase] == id
        if hook == InputHook.GET_ACTION_VALUE then return target and 1 or 0 end
        if hook == InputHook.IS_ACTION_TRIGGERED then return target and probe == 1 end
        if hook == InputHook.IS_ACTION_PRESSED then return target end
    end)
    test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(function()
        if not active then return end
        age = age+1
        if age == 45 then return advance() end
        if age < 65 then return end
        probe = probe+1
        if probe == 1 and targets[phase] == "keyboard" then ctx.log("HOLD RESTART") end
        if probe == 135 then
            summary("no reset")
            advance()
        end
    end))
end
