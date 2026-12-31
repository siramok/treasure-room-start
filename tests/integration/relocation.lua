-- A real New Run and two menu Continues. Only fixture discovery calls the
-- compiled swap directly so a natural match can never pass for a relocation.
-- cspell:ignore killall
return function(ctx)
    local g, t, test = ctx.game, TRS_ROOM, ctx.test
    local abp = TRS_EDITION == "abp"
    local prepare = TRS_CONTROLLED and require("abp-fixtures").prepare
    if TRS_XL_FIXTURE then prepare = require("xl-fixture") end
    local bedroom, dice, secret = t == 18 or t == 19, t == 21, t == 7
    local single = t == 12 or t == 24 or (abp and t == 2)
    local partial = dice or bedroom
    local variant = dice and 2 or bedroom and 3 or secret and 7 or single and 1 or 8
    local here, far, source = TRS_NEAR, TRS_FAR, TRS_SOURCE
    local before, stage, pending, resumed, vector, api, choices, hp
    local ticks, samples, levels = 0, 0, 0
    local diagnostics = TRS_DIAGNOSTICS and require("diagnostics")(ctx)
    local offsets = {-1,-13,1,13}
    local function advance(s)
        stage, ticks = s, 0
    end
    local function leave(msg)
        pending, stage = true, nil
        ctx.log(msg)
    end
    test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, ctx.guard(function()
        levels = levels + 1
    end))
    test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, ctx.guard(function(_, continued)
        ctx.log("START "..TRS_CASE.." continued="..tostring(continued))
        assert(continued == (before ~= nil or TRS_PHASE == "relaunch"), "Wrong menu selection")
        resumed = continued
        advance("ready")
    end))
    test:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT, ctx.guard(function(_, save)
        if pending then
            assert(save)
            pending, levels = false, 0
            ctx.log("SAVED")
        end
    end))
    api = require("candidate")
    if TRS_XL then
        test:AddCallback(ModCallbacks.MC_POST_CURSE_EVAL,function()
            if stage=="find" then return LevelCurse.CURSE_OF_LABYRINTH end
        end)
    end
    choices = api.set()
    choices:add(t)

    local function doorAt(idx)
        local found
        ctx.doors(function(d) if d.TargetRoomIndex == idx then found = d end end)
        return assert(found, "Missing door to "..idx)
    end
    local function sig(d)
        return ("%d.%d.%d.%d/%u/%u/%u"):format(d.Data.Type,d.Data.Variant,
            d.Data.Subtype,d.Data.Shape,d.SpawnSeed,d.AwardSeed,d.DecorationSeed)..(abp and "" or "/"..d.Flags)
    end
    local function status(d)
        return ("%d.%d.%d.%s.%s.%s"):format(d.TargetRoomType,d:GetVariant(),d.State,
            tostring(d:IsLocked()),tostring(d:IsOpen()),tostring(d.ExtraVisible))
    end
    local function snapshot()
        local l, p = g:GetLevel(), Isaac.GetPlayer(0)
        local a, b = l:GetRoomByIdx(here), l:GetRoomByIdx(far)
        local d = doorAt(here)
        assert(l:GetCurrentRoomIndex() == l:GetStartingRoomIndex())
        assert(a.Data.Type == t and b.Data.Type == source and d.TargetRoomType == t)
        local other = ""
        if TRS_XL then
            assert(l:GetCurses()==LevelCurse.CURSE_OF_LABYRINTH)
            ctx.each(function(room)
                if room.Data.Type==4 and room.SafeGridIndex~=far then
                    assert(other=="")
                    other=" other="..room.SafeGridIndex.."="..sig(room)
                end
            end)
            assert(source==4 and other~="","Missing second XL treasure")
        end
        return ("%u/%u/%d %d=%s %d=%s door=%s map=%d,%d hp=%d keys=%d bombs=%d"):format(
            g:GetSeeds():GetStartSeed(), l:GetDungeonPlacementSeed(), l:GetCurses(),
            here,sig(a),far,sig(b),status(d),a.DisplayFlags,b.DisplayFlags,
            p:GetHearts(),p:GetNumKeys(),p:GetNumBombs())..other
    end
    local function sample()
        local l = g:GetLevel()
        -- Two keys improve the odds of a real Dice Room replacing a Sacrifice
        -- Room. Only the isolated fixture uses this boost, never the mod.
        if TRS_XL and dice and samples==0 then
            Isaac.GetPlayer(0):AddKeys(2)
            ctx.log("CHECK XL fixture given two keys during discovery")
        end
        for i=1,12 do
            samples = samples+1
            if diagnostics and samples%500==0 then diagnostics.report() end
            if samples % 500 == 0 then ctx.log("Looking for "..TRS_CASE.." "..samples) end
            assert(samples < 12500,"No compatible layout")
            Isaac.ExecuteCommand("reseed")
            if TRS_XL and samples==10 then assert(l:GetCurses()==2,"XL unavailable on this save") end
            if (TRS_XL and l:GetCurses()==2) or
                (not TRS_XL and l:GetCurses()==0 and (TRS_EDITION~="plus" or
                    (l:GetDungeonPlacementSeed() // 256) % (g.Difficulty==1 and 6 or 3) ~= 0)) then
                local controlled = prepare and prepare(ctx,t)
                local sources, targets, treasures, doors = {}, {}, {}, {}
                local start, total, adjacent = l:GetStartingRoomIndex(), 0, false
                ctx.doors(function(d)
                    if start+offsets[d.Slot+1]==d.TargetRoomIndex then doors[d.TargetRoomIndex]=d end
                end)
                ctx.each(function(d)
                    local idx, kind = d.SafeGridIndex, d.Data.Type
                    local delta = math.abs(idx-start)
                    local near = delta==13 or (delta==1 and idx//13==start//13)
                    if kind==4 then
                        total = total+1
                        treasures[idx] = sig(d)
                    end
                    if near and (kind==4 or (abp and kind==1)) then
                        local door = doors[idx]
                        if door and door.TargetRoomType==kind and not door:IsLocked() and not door:IsBusted() then
                            sources[idx] = {signature=sig(d),kind=kind}
                        end
                    end
                    if kind==t then
                        if near then adjacent=true end
                        targets[idx] = sig(d)
                    end
                end)
                if diagnostics then
                    for idx in pairs(treasures) do
                        local delta = math.abs(idx-start)
                        if delta==13 or (delta==1 and idx//13==start//13) then
                            for target in pairs(targets) do
                                local door = doors[idx]
                                diagnostics.inspect(l,l:GetRoomByIdx(idx),l:GetRoomByIdx(target),
                                    door and door.TargetRoomType==4 and door,total,adjacent)
                            end
                        end
                    end
                end
                if (not TRS_XL_FIXTURE or controlled) and next(sources) and next(targets) and (not adjacent or t == 1) then
                    local moved
                    if t == 1 then moved = api.move(nil) else moved = api.move(nil,choices) end
                    if moved then
                        for near, original in pairs(sources) do
                            for idx, expected in pairs(targets) do
                                if sig(l:GetRoomByIdx(idx)) == original.signature and
                                    sig(l:GetRoomByIdx(near)) == expected then
                                    assert(not far and near ~= idx)
                                    here, far, source = near, idx, original.kind
                                end
                            end
                        end
                        assert(far, "Missing reverse swap")
                        if diagnostics then diagnostics.report() end
                        if TRS_XL then
                            assert(total==2)
                            for idx,original in pairs(treasures) do
                                if idx~=here then assert(sig(l:GetRoomByIdx(idx))==original,"Second treasure changed") end
                            end
                        end
                        if TRS_XL and dice then Isaac.GetPlayer(0):AddKeys(-2) end
                        if controlled then ctx.log("CHECK controlled setup from a nearby room") end
                        ctx.log("CHECK swapped after "..samples.." floors "..snapshot())
                        return advance("entrance")
                    end
                end
            end
        end
    end
    local function bomb(d,p)
        local center = g:GetRoom():GetCenterPos()
        p.Position = center + (center - d.Position):Normalized()*72
        local b = Isaac.Spawn(4,0,0,d.Position,Vector(0,0),p):ToBomb()
        b:SetExplosionCountdown(2)
    end
    local function key(d,p)
        p:AddKeys(1-p:GetNumKeys())
        if abp then d:TryUnlock(false) else d:TryUnlock(p,false) end
        assert(p:GetNumKeys() == 0, "Expected a key to be spent "..status(d))
    end
    local function savedState()
        local d = doorAt(here)
        if partial then
            assert(d.State == (dice and 3 or 4) and not d:IsOpen(),"Expected partial door "..status(d))
            local expected = dice and "OneChain" or "Damaged"
            ctx.log("CHECK partial "..status(d))
            if resumed then
                if abp then
                    assert(d.ExtraSprite:IsPlaying(expected) or d.ExtraSprite:IsFinished(expected),
                        "Missing partial entrance")
                else
                    assert(d.ExtraSprite:GetAnimation() == expected, "Missing partial entrance")
                end
            end
        end
        if secret then
            assert(d:GetVariant() == 7 and not d:IsOpen() and
                g:GetLevel():GetRoomByIdx(here).DisplayFlags == 0, "Secret was visible "..snapshot())
        end
        local now = snapshot()
        ctx.log("SNAP "..now)
        if not resumed then
            before = now
            return leave("CONTINUE")
        end
        assert(levels == 0, "Continue regenerated the floor")
        ctx.log("RESUMED")
        if TRS_PHASE == "start" then
            assert(before == now, "Same-session state changed")
            return leave("SAVE")
        end
        local p = Isaac.GetPlayer(0)
        if dice or single then key(d,p) elseif bedroom or secret then bomb(d,p) end
        advance("open")
    end
    local function walk(d, p)
        assert(d:IsOpen() and not d:IsLocked(),"Blocked "..status(d))
        vector = (d.Position-g:GetRoom():GetCenterPos()):Normalized()
        p.Position, p.Velocity = d.Position - vector*40, vector*8
    end
    local function clear()
        for _, e in ipairs(Isaac.GetRoomEntities()) do
            if e:IsActiveEnemy(false) then e:Kill() end
        end
    end
    local function update()
        if not stage then return end
        ticks = ticks+1
        local l,r,p = g:GetLevel(),g:GetRoom(),Isaac.GetPlayer(0)
        local idx = l:GetCurrentRoomIndex()
        assert(ticks < 190 or stage == "find","Timed out in "..stage.." at "..idx)
        if stage == "ready" and ticks >= 25 then
            if not resumed then return advance("find") end
            return savedState()
        elseif stage == "find" then
            return sample()
        elseif stage == "entrance" and ticks >= 25 then
            local d = doorAt(here)
            ctx.log("CHECK settled "..snapshot())
            assert(d:GetVariant() == variant and d:IsOpen() == (variant == 8),
                "Unexpected entrance "..status(d))
            if not partial then return savedState() end
            if dice then key(d,p) else bomb(d,p) end
            advance("partial")
        elseif stage == "partial" and ticks >= 32 then
            return savedState()
        elseif stage == "open" and ticks >= 30 then
            local d = doorAt(here)
            hp = p:GetHearts()
            ctx.log("CHECK unlocked "..status(d))
            walk(d,p)
            advance("enter")
        elseif stage == "enter" or stage == "reverse" or stage == "back" then
            local dest = stage == "enter" and here or stage == "back" and l:GetStartingRoomIndex() or far
            if idx ~= dest then
                if ticks < 28 then p.Velocity = vector*8 end
                return
            end
            p.Velocity = Vector(0,0)
            if stage == "reverse" then
                assert(r:GetType() == source, "Original room missing")
                ctx.log(source==4 and "CHECK entered relocated treasure" or "CHECK entered relocated ordinary room")
                return ctx.finish()
            elseif stage == "back" then
                if t == 10 then assert(p:GetHearts()==hp-2,"Wrong curse exit damage") end
                ctx.log("CHECK returned through entrance")
                return advance("neighbor")
            end
            assert(r:GetType() == t, "Unexpected room on entry")
            if t == 10 then assert(p:GetHearts()==hp-1,"Wrong curse entry damage") end
            if t == 13 then
                assert(p:GetHearts()==hp,"Sacrifice door charged damage")
                local spikes = false
                for i=0,r:GetGridSize()-1 do
                    local grid = r:GetGridEntity(i)
                    if grid and grid:GetType() == GridEntityType.GRID_SPIKES then spikes=true end
                end
                assert(spikes,"No sacrifice spikes")
                ctx.log("CHECK sacrifice spikes and no door damage")
            end
            p.Position = r:GetCenterPos()+Vector(0,88)
            ctx.log("CHECK entered "..t.." enemies="..r:GetAliveEnemiesCount())
            advance("inside")
        elseif stage == "inside" and ticks >= 12 then
            if ticks == 12 then
                if t == 6 then assert(not r:IsClear(), "Missing miniboss fight") end
                if dice then assert(#Isaac.FindByType(1000,76,-1,false,false) > 0, "Missing dice floor") end
                if bedroom then assert(#Isaac.FindByType(5,380,-1,false,false) > 0, "Missing bed") end
                if single or t == 2 or t == 4 then assert(#Isaac.FindByType(5,-1,-1,false,false) > 0, "No pickups") end
            end
            clear()
            if ticks >= 52 and r:IsClear() then
                walk(doorAt(l:GetStartingRoomIndex()),p)
                advance("back")
            end
        elseif stage == "neighbor" and ticks >= 20 then
            assert(doorAt(here):IsOpen(),"Room relocked after entry")
            for _, offset in ipairs(offsets) do
                local d = l:GetRoomByIdx(far+offset)
                if d.Data and d.Data.Type == 1 then
                    l.LeaveDoor = -1
                    if abp then g:StartRoomTransition(d.SafeGridIndex,-1,3)
                    else g:StartRoomTransition(d.SafeGridIndex,-1,3,p) end
                    return advance("other")
                end
            end
            error("No neighbor for relocated treasure")
        elseif stage == "other" then
            clear()
            if abp and ticks == 90 and not r:IsClear() then
                -- Only clear the unrelated combat encounter in the ordinary neighbor.
                -- The destination and its door still have to work without intervention.
                assert(r:GetType()==1 and idx~=far and idx~=here)
                ctx.log("CHECK clearing remaining ordinary encounter")
                Isaac.ExecuteCommand("killall")
            end
            if ticks >= 45 and r:IsClear() then
                local d = doorAt(far)
                assert(d.TargetRoomType == source, "Wrong reverse door")
                walk(d,p)
                advance("reverse")
            end
        end
    end
    test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(update))
end
