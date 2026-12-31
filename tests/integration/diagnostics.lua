-- Independent, read-only explanation of the Repentance relocation guards.
-- Count each failing check once per pair, including failures in both directions.
return function(ctx)
    local counts = {}
    local function inspect(level, from, to, door, total, adjacent)
        if adjacent then
            counts.natural=(counts.natural or 0)+1
            return
        end
        counts.distant=(counts.distant or 0)+1
        local start = level:GetStartingRoomIndex()
        local reasons, details = {}, {}
        local function reject(reason) reasons[reason] = true end
        if to.Data.Type==7 or to.Data.Type==10 then
            ctx.each(function(d)
                local i,j=from.SafeGridIndex,d.SafeGridIndex
                if d.Data.Type==29 and math.abs(i%13-j%13)+math.abs(i//13-j//13)==2 then
                    reject("ultra-secret-approach")
                end
            end)
        end
        if total ~= (TRS_XL and 2 or 1) then reject("treasure-count") end
        if ctx.game:GetRoom():GetRoomShape() ~= 1 then reject("start-shape") end
        ctx.doors(function(d)
            table.insert(details, ("slot%d=%d/%d/%s/%s"):format(d.Slot,d.TargetRoomIndex,
                d.TargetRoomType,tostring(d:IsLocked()),tostring(d:IsBusted())))
        end)
        if not door then reject("missing-door")
        elseif door:IsLocked() then reject("locked")
        elseif door:IsBusted() then reject("busted") end
        if from.ShopItemIdx ~= to.ShopItemIdx or from.ShopItemDiscountIdx ~= to.ShopItemDiscountIdx then
            reject("shop")
        end
        local function position(room, incoming, label, near)
            local idx, exits = room.SafeGridIndex, 0
            table.insert(details, ("%s=%d type/shape/mask/flags/visits/sacrifice/shop=%d/%d/%d/%d/%d/%s/%d/%d"):format(
                label,idx,room.Data.Type,room.Data.Shape,room.Data.Doors,room.Flags,room.VisitedCount,
                tostring(room.SacrificeDone),room.ShopItemIdx,room.ShopItemDiscountIdx))
            if room.VisitedCount ~= 0 then reject(label.."-visited") end
            if room.Flags & (16|1024|2048) ~= 0 then reject(label.."-flags") end
            if room.SacrificeDone then reject(label.."-sacrifice") end
            if room.Data.Shape ~= 1 then reject(label.."-shape") end
            for i,delta in ipairs({-1,-13,1,13}) do
                local n = idx+delta
                if n>=0 and n<169 and math.abs(n%13-idx%13)<=1 then
                    local data = level:GetRoomByIdx(n).Data
                    if data then
                        table.insert(details, ("s%d=%d/%d/%d/%d"):format(i-1,n,data.Type,data.Shape,data.Doors))
                        if incoming.Data.Doors & (1<<(i-1)) == 0 then reject(label.."-mask") end
                        if data.Type==7 or data.Type==8 or data.Type==29 then
                            if data.Type~=7 or to.Data.Type==7 then reject(label.."-hidden") end
                        else
                            exits = exits+1
                            if (n==start)~=near then reject(label.."-position") end
                            if data.Type~=1 then reject(label.."-special") end
                            if data.Shape~=1 then reject(label.."-neighbor-shape") end
                        end
                    end
                end
            end
            if exits~=1 then reject(label.."-exits") end
        end
        position(from,to,"near",true)
        position(to,from,"far",false)
        if not next(reasons) then reject("eligible") end
        local names, example = {}, false
        for reason in pairs(reasons) do
            counts[reason] = (counts[reason] or 0)+1
            if counts[reason]<=2 then example=true end
            table.insert(names,reason)
        end
        if example then
            ctx.log("PAIR "..table.concat(names,",").." seed="..ctx.game:GetSeeds():GetStartSeed()
                .."/"..level:GetDungeonPlacementSeed().." start="..start.." "..table.concat(details," "))
        end
    end
    local function report()
        local rows = {}
        for name,count in pairs(counts) do table.insert(rows,name.."="..count) end
        table.sort(rows)
        ctx.log("COUNTS "..table.concat(rows," "))
    end
    return {inspect=inspect,report=report}
end
