-- Stage tests exercise the swap itself on many actual first-floor layouts.
-- The menu cases separately test the unmodified bundle and persistence.
return function(ctx)
    local g, test = ctx.game, ctx.test
    local api = require("candidate")
    local priority = {18,19,6,21,24,12,13,10,7,2}
    local samples, ties, pair, delay = 0, 0, 0, 15
    local visit, expected

    -- Controlled XL regression. The left treasure's horizontal template
    -- cannot move to 62 (exit down to 75). The upper treasure can.
    local function checkSecondDoor()
        local rooms, grid, doors = {}, {}, {}
        for _,row in ipairs({{84,1,15},{83,4,5},{71,4,15},{62,2,15},{75,1,15}}) do
            local idx,kind,mask=table.unpack(row)
            local room={SafeGridIndex=idx,Data={Type=kind,Shape=1,Doors=mask},
                Flags=0,VisitedCount=0,SpawnSeed=idx}
            grid[idx]=room
            table.insert(rooms,room)
        end
        for i,idx in ipairs({83,71}) do
            doors[i]={Slot=i-1,TargetRoomIndex=idx,TargetRoomType=4,
                IsLocked=function() return false end,IsBusted=function() return false end,
                SetRoomTypes=function(self,_,kind) self.TargetRoomType=kind end}
        end
        TRS_LAYOUT={
            GetRoom=function(self) return self end,GetRoomShape=function() return 1 end,
            GetLevel=function(self) return self end,GetStartingRoomIndex=function() return 84 end,
            GetRoomByIdx=function(_,idx) return grid[idx] or {} end,GetCurses=function() return 2 end,
            UpdateVisibility=function() end,doors=function() return doors end,rooms=function() return rooms end
        }
        local choices=api.set()
        choices:add(2)
        local moved=api.move(nil,choices)
        TRS_LAYOUT=nil
        assert(moved and doors[1].TargetRoomType==4 and doors[2].TargetRoomType==2)
        assert(grid[83].SpawnSeed==83 and grid[71].SpawnSeed==62 and grid[62].SpawnSeed==71)
        ctx.log("Priority controlled XL second door passed")
    end

    -- Rare pairs may never co-occur in a small set of real floors. Exercise the
    -- compiled selector and its actual priority list with reversed room order.
    local function checkPairs()
        checkSecondDoor()
        assert(#TRS_TEST_PRIORITY == #priority, "Unexpected number of swappable types")
        local checked = 0
        for i, t in ipairs(priority) do
            local a = {Data={Type=t}}
            for j=i+1,#priority do
                local b = {Data={Type=priority[j]}}
                local pairRooms = {b,a}
                local function both() return true end
                local function skipFirst(_, room) return room ~= a end
                assert(api.prefer(nil,pairRooms,TRS_TEST_PRIORITY,both) == a, "Wrong tie winner")
                assert(api.prefer(nil,pairRooms,TRS_TEST_PRIORITY,skipFirst) == b, "No safe fallback")
                checked = checked+1
            end
        end
        assert(checked == 45)
        ctx.log("Priority checked "..checked.." pairs with safe and rejected first choices")
    end

    local function signature(d)
        return ("%d/%d/%d/%d/%u/%u/%u"):format(d.Data.Type, d.Data.Variant,
            d.Data.Subtype, d.Data.Shape, d.SpawnSeed, d.AwardSeed, d.DecorationSeed)
    end

    -- Independent check of the dead-end and door-mask requirements for a swap.
    local function fits(i, mask, start, source, secret)
        local exits = 0
        for slot,offset in ipairs({-1,-13,1,13}) do
            local j = i+offset
            if j >= 0 and j <= 168 and math.abs(i%13-j%13) < 2 then
                local data = g:GetLevel():GetRoomByIdx(j).Data
                if data then
                    if mask & (1 << (slot-1)) == 0 then return false end
                    if data.Type == 8 or data.Type == 29 then return false end
                    if data.Type == 7 then
                        if secret then return false end
                    else
                        if (j == start) ~= source or data.Type ~= 1 or data.Shape ~= 1 then
                            return false
                        end
                        exits = exits + 1
                    end
                end
            end
        end
        return exits == 1
    end

    local function inspect()
        local l = g:GetLevel()
        local start = l:GetStartingRoomIndex()
        local near, eligible, treasure, count, ultra = {}, {}, nil, 0, nil
        ctx.each(function(d)
            if d.Data.Type == 4 then count = count + 1 end
            if d.Data.Type == 29 then ultra=d.SafeGridIndex end
            local delta = math.abs(d.SafeGridIndex - start)
            if delta == 1 or delta == 13 then
                near[d.Data.Type] = d.SafeGridIndex
                if d.Data.Type == 4 then treasure = d end
            end
        end)
        if count ~= 1 or not treasure or treasure.Data.Shape ~= 1 then return near end
        local i=treasure.SafeGridIndex
        local close=ultra and math.abs(i%13-ultra%13)+math.abs(i//13-ultra//13)==2
        ctx.each(function(d)
            if close and (d.Data.Type==7 or d.Data.Type==10) then return end
            if d.Data.Shape == 1 and d.VisitedCount == 0 and d.Flags & 3088 == 0
                and not d.SacrificeDone and d.ShopItemIdx == treasure.ShopItemIdx
                and d.ShopItemDiscountIdx == treasure.ShopItemDiscountIdx
                and fits(d.SafeGridIndex, treasure.Data.Doors, start, false, d.Data.Type == 7)
                and fits(treasure.SafeGridIndex, d.Data.Doors, start, true, d.Data.Type == 7) then
                eligible[d.Data.Type] = eligible[d.Data.Type] or d
            end
        end)
        return near, eligible, treasure
    end

    local function swap(types)
        local near, eligible, treasure = inspect()
        if not eligible then return end
        local choices, to, count = api.set(), nil, 0
        for _,k in ipairs(types) do
            if near[k] then return end
            choices:add(k)
            if eligible[k] then
                count = count + 1
                to = to or eligible[k]
            end
        end
        if not to or (#types > 1 and count < 2) then return end
        local a,b = signature(treasure),signature(to)
        assert(api.move(nil,choices), "Compatible rooms did not move")
        assert(signature(to) == a and signature(treasure) == b, "Priority or metadata mismatch")
        return treasure.SafeGridIndex
    end

    local function update()
        if TRS_PHASE == "priority" and delay == 15 then checkPairs() end
        if delay > 0 then delay = delay - 1; return end
        if visit then return visit() end
        local p = Isaac.GetPlayer(0)
        if TRS_PHASE == "doors" and pair == 2 and not p.CanFly then
            p:AddCollectible(82,0,true) -- flight
        elseif TRS_PHASE == "doors" and pair == 4 and not p:HasTrinket(151) then
            p:RemoveCollectible(82)
            p:AddTrinket(151,false) -- Flat File
        end
        for i=1,4 do
            samples = samples + 1
            assert(samples <= 1500, "Insufficient usable layouts")
            Isaac.ExecuteCommand("reseed")
            if g:GetLevel():GetCurses() & 34 == 0 then
                if TRS_PHASE == "priority" then
                    if swap(priority) then ties = ties + 1 end
                    if ties >= 12 then
                        ctx.log("Priority checks passed on 12 ties")
                        return ctx.finish()
                    end
                else
                    local index
                    if pair%2 == 0 then
                        local near = inspect()
                        index = near[10]
                    else
                        index = swap({10})
                    end
                    if index then
                        p:AddHearts(24)
                        p.Position, p.Velocity = g:GetRoom():GetCenterPos(), Vector.Zero
                        delay = 24
                        expected = pair < 2 and {1,1} or pair < 4 and {0,1} or {0,0}
                        visit = require("visit")(ctx,index,false,expected,function()
                            ctx.log("Door case " .. (pair+1) .. " passed")
                            pair, visit, delay = pair+1, nil, 30
                            if pair == 6 then ctx.finish() end
                        end)
                        return
                    end
                end
            end
        end
    end
    test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(update))
end
