-- Record the older engine's native door variants before testing relocation.
return function(ctx)
    local api = require("candidate")
    local n, types, visible, active = 0, {}, {}, false
    local targets = {2,10,13,12,21,18,19,6,7,4}
    local counts = {}
    for _,t in ipairs(targets) do counts[t] = {exists=0, adjacent=0, paired=0, traded=0,
        ordinary=0, special=0, both=0} end
    local function deadEnd(l,d)
        if d.Data.Shape ~= 1 or d.SurpriseMiniboss or d.VisitedCount ~= 0 then return false end
        local count = 0
        for _,delta in ipairs({-1,1,-13,13}) do
            local idx = d.SafeGridIndex + delta
            if idx >= 0 and idx < 169 and (math.abs(delta)==13 or idx//13==d.SafeGridIndex//13) then
                local other = l:GetRoomByIdx(idx).Data
                if other and other.Type ~= 7 and other.Type ~= 8 then
                    if other.Type ~= 1 or other.Shape ~= 1 then return false end
                    count = count+1
                end
            end
        end
        return count == 1
    end
    ctx.test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, ctx.guard(function(_,continued)
        assert(not continued)
        ctx.log("START entrances")
        active = true
    end))
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE, ctx.guard(function()
        if not active then return end
        local l = ctx.game:GetLevel()
        for i=1,8 do
            Isaac.ExecuteCommand("reseed")
            n = n+1
            local start, near, all, far = l:GetStartingRoomIndex(), {}, {}, {}
            local ordinary, special = false, false
            ctx.each(function(d)
                local t = d.Data.Type
                all[t] = true
                local delta = math.abs(d.SafeGridIndex-start)
                if delta == 1 or delta == 13 then
                    near[t] = true
                    if deadEnd(l,d) then
                        if t==1 then ordinary=true end
                        if t==10 or t==13 then special=true end
                    end
                elseif counts[t] and deadEnd(l,d) then far[t]=true end
            end)
            if l:GetCurses() == 0 then
                for _,t in ipairs(targets) do
                    local c = counts[t]
                    if near[4] and near[t] then c.both=c.both+1 end
                    if far[t] and not near[t] and not near[4] then
                        if ordinary then c.ordinary=c.ordinary+1 end
                        if special then c.special=c.special+1 end
                    end
                end
            end
            l:UpdateVisibility()
            ctx.doors(function(d)
                local t = d.TargetRoomType
                if not types[t] then
                    types[t] = d:GetVariant()
                    ctx.log(("DOOR native type=%d variant=%d locked=%s map=%d"):format(
                        t, types[t], tostring(d:IsLocked()), l:GetRoomByIdx(d.TargetRoomIndex).DisplayFlags))
                end
            end)
            if (near[4] or ordinary) and l:GetCurses() == 0 then
                local options = api.set()
                for _,t in ipairs(targets) do
                    if all[t] and not near[t] then
                        if near[4] then counts[t].paired = counts[t].paired+1 end
                        options:add(t)
                    end
                end
                if options.size > 0 and api.move(nil,options) then
                    ctx.doors(function(d)
                        local t = d.TargetRoomType
                        if options:has(t) then
                            counts[t].traded = counts[t].traded+1
                            if not visible[t] then
                                visible[t] = d:GetVariant()
                                ctx.log(("DOOR moved type=%d variant=%d locked=%s map=%d"):format(
                                    t, visible[t], tostring(d:IsLocked()), l:GetRoomByIdx(d.TargetRoomIndex).DisplayFlags))
                            end
                        end
                    end)
                end
            end
            for _,t in ipairs(targets) do
                if all[t] then counts[t].exists = counts[t].exists+1 end
                if near[t] then counts[t].adjacent = counts[t].adjacent+1 end
            end
        end
        if n >= 1200 then
            for _,t in ipairs(targets) do
                local c = counts[t]
                ctx.log(("DOOR type=%d on=%d nearby=%d paired=%d moved=%d total=%d ordinary=%d special=%d both=%d"):format(
                    t,c.exists,c.adjacent,c.paired,c.traded,n,c.ordinary,c.special,c.both))
                if visible[t] and types[t] then
                    assert(types[t]==visible[t],"Door variant mismatch for "..t)
                end
            end
            assert(counts[2].traded > 0 and types[2] == 1, "Expected native and moved locked shops")
            return ctx.finish()
        end
    end))
end
