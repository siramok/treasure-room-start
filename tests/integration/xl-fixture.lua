-- Controlled XL only. Leave the real distant Dice Room in its generated
-- position. Put a distant Treasure Room at the native open Shop entrance.
-- Require ordinary single exits and compatible templates in both directions.
return function(ctx)
    local level = ctx.game:GetLevel()
    local start = level:GetStartingRoomIndex()
    local function exit(room)
        if room.Data.Shape~=1 or room.VisitedCount~=0 or room.SacrificeDone or room.Flags~=0 then return end
        local idx, mask = room.SafeGridIndex, nil
        for i,offset in ipairs({-1,-13,1,13}) do
            local j=idx+offset
            if j>=0 and j<169 and math.abs(j%13-idx%13)<=1 then
                local data=level:GetRoomByIdx(j).Data
                if data then
                    if mask or data.Type~=1 or data.Shape~=1 then return end
                    mask=1<<(i-1)
                end
            end
        end
        return mask
    end
    local door
    ctx.doors(function(d)
        if d.TargetRoomType==2 and d:IsOpen() and not d:IsBusted() and not d:IsLocked() then door=d end
    end)
    if not door then return false end
    local shop=level:GetRoomByIdx(door.TargetRoomIndex)
    local nearMask=exit(shop)
    if not nearMask or shop.Data.Type~=2 then return false end
    local treasure, dice
    ctx.each(function(d)
        local delta=math.abs(d.SafeGridIndex-start)
        if delta==1 or delta==13 then return end
        if d.Data.Type==21 then dice=d end
        if d.Data.Type==4 and shop.ShopItemIdx==d.ShopItemIdx and
            shop.ShopItemDiscountIdx==d.ShopItemDiscountIdx then
            local farMask=exit(d)
            if farMask and (d.Data.Doors & nearMask)~=0 and (shop.Data.Doors & farMask)~=0 then treasure=d end
        end
    end)
    if not dice or not treasure then return false end
    ctx.log("CHECK controlled XL shop="..shop.SafeGridIndex.." treasure="..treasure.SafeGridIndex..
        " distant dice unmoved="..dice.SafeGridIndex)
    shop.Data,treasure.Data=treasure.Data,shop.Data
    shop.SpawnSeed,treasure.SpawnSeed=treasure.SpawnSeed,shop.SpawnSeed
    shop.DecorationSeed,treasure.DecorationSeed=treasure.DecorationSeed,shop.DecorationSeed
    shop.AwardSeed,treasure.AwardSeed=treasure.AwardSeed,shop.AwardSeed
    door:SetRoomTypes(1,4)
    level:UpdateVisibility()
    return true
end
