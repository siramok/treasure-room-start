-- Walk through real doors. Only the copied player receives test health.
return function(ctx, index, inside, costs, finished)
    local g, log = ctx.game, ctx.log
    local phase, ticks = inside and "enter" or "start", 0
    local dir, spikes, before
    local hits = inside and 3 or 0
    local bombs, last = 0, hits
    local function advance(nextPhase)
        phase, ticks = nextPhase, 0
    end

    ctx.test:AddCallback(ModCallbacks.MC_ENTITY_TAKE_DMG, ctx.guard(function()
        if g:GetRoom():GetType() == RoomType.ROOM_SACRIFICE then
            hits = hits + 1
        end
    end), EntityType.ENTITY_PLAYER)
    ctx.test:AddCallback(ModCallbacks.MC_POST_BOMB_INIT, ctx.guard(function(_, b)
        if hits >= 8 and b.Variant == BombVariant.BOMB_TROLL then bombs = bombs + 1 end
    end))

    local function walk(to, state, player, room)
        dir = nil
        ctx.doors(function(door)
            if door.TargetRoomIndex == to then
                assert(door:IsOpen() and not door:IsLocked(), "Door unavailable")
                dir = (door.Position - room:GetCenterPos()):Normalized()
                player.Position = door.Position - dir * 40
                player.Velocity = dir * 8
                before = player:GetHearts()
            end
        end)
        assert(dir, "Missing linked door")
        advance(state)
    end

    return function()
        local p = Isaac.GetPlayer(0)
        local r, l = g:GetRoom(), g:GetLevel()
        local here, start = l:GetCurrentRoomIndex(), l:GetStartingRoomIndex()
        ticks = ticks + 1
        assert(ticks < 180, "Timed out in " .. phase)
        if phase == "start" then
            walk(index, "enter", p, r)
        elseif phase == "enter" or phase == "exit" then
            if here ~= (phase == "enter" and index or start) then
                if ticks < 28 then p.Velocity = dir * 8 end
                return
            end
            p.Velocity = Vector.Zero
            if TRS_CASE == "curse" or costs then
                local expected = costs and costs[phase == "enter" and 1 or 2] or 1
                assert(before - p:GetHearts() == expected, "Unexpected damage on " .. phase)
                log("Half-hearts lost on " .. phase .. ": " .. expected)
                if phase == "exit" then return (finished or ctx.finish)() end
                assert(r:GetType() == RoomType.ROOM_CURSE)
                advance("clear")
            else
                assert(inside or p:GetHearts() == before, "Sacrifice door charged damage")
                assert(r:GetType() == RoomType.ROOM_SACRIFICE)
                p.Position = r:GetCenterPos() + Vector(0,82)
                for i = 0, r:GetGridSize()-1 do
                    local grid = r:GetGridEntity(i)
                    if grid and grid:GetType() == GridEntityType.GRID_SPIKES then
                        spikes = grid.Position
                    end
                end
                assert(spikes, "No sacrifice spikes")
                if not inside then p:AddMaxHearts(24, false) end
                advance("wait")
            end
        elseif phase == "clear" then
            for _,e in ipairs(Isaac.GetRoomEntities()) do
                if e:IsActiveEnemy(false) then e:Kill() end
            end
            if ticks >= 42 and p:GetDamageCooldown() == 0 and r:IsClear() then
                walk(start, "exit", p, r)
            end
        elseif phase == "wait" then
            if ticks > 40 and here ~= index then
                -- The sixth sacrifice can teleport Isaac to a reward room.
                l.LeaveDoor = -1
                g:StartRoomTransition(index, -1, 3, p)
                advance("wait")
            elseif ticks > 44 and p:GetDamageCooldown() == 0 then
                p:AddHearts(24)
                before, last = p:GetHearts(), hits
                p.Position, p.Velocity = spikes, Vector.Zero
                advance("spike")
            end
        elseif phase == "spike" and hits > last then
            p.Position, p.Velocity = r:GetCenterPos() + Vector(0,82), Vector.Zero
            advance("reward")
        elseif phase == "reward" and ticks >= 7 then
            assert(hits == last+1 and before-p:GetHearts() == 2, "Incorrect spike damage")
            if hits == 3 then
                log(("INSIDE %u %u %d %d"):format(g:GetSeeds():GetStartSeed(),
                    l:GetDungeonPlacementSeed(), index, p:GetHearts()))
                ctx.leave("SAVE")
            elseif hits == 8 then
                if bombs < 6 and ticks < 50 then return end
                assert(bombs == 6, "Missing eighth reward after Continue")
                log("Six troll bombs after five further hits")
                ctx.finish()
            else
                advance("wait")
            end
        end
    end
end
