-- Test-only setup. On AB+ the rare rooms usually start next to Isaac, so a
-- natural match prevents a trade. Exchange that room with a distant treasure
-- or Shop from this same floor, then let the production floor check run.
-- Never use this for the unmodified edition test or natural frequency counts.
local function prepare(ctx,t)
    local l = ctx.game:GetLevel()
    local start = l:GetStartingRoomIndex()
    local near, treasure, shop, door
    ctx.each(function(d)
        if d.Data.Shape~=1 or d.VisitedCount~=0 or d.SurpriseMiniboss then return end
        local dist = math.abs(d.SafeGridIndex-start)
        if dist==1 or dist==13 then
            if d.Data.Type==t then near=d end
        elseif d.Data.Type==4 then treasure=d
        elseif d.Data.Type==2 then shop=d end
    end)
    local far = treasure or shop
    if not near or not far then return false end
    ctx.doors(function(d) if d.TargetRoomIndex==near.SafeGridIndex then door=d end end)
    if not door then return false end
    local from = far.Data.Type
    near.Data, far.Data = far.Data, near.Data
    near.SpawnSeed, far.SpawnSeed = far.SpawnSeed, near.SpawnSeed
    near.DecorationSeed, far.DecorationSeed = far.DecorationSeed, near.DecorationSeed
    near.AwardSeed, far.AwardSeed = far.AwardSeed, near.AwardSeed
    door:SetVariant(8)
    door:SetRoomTypes(1,from)
    door:SetLocked(from==2)
    if from==2 then door:Close(true) else door:Open() end
    near.DisplayFlags=from==2 and 3 or 5
    return true
end

-- Exercise rare native templates without waiting for a separate game launch
-- for every type. Report any templates that the game never generated.
local function run(ctx)
    local api = require("candidate")
    local active, n, found = false, 0, {}
    local targets = {10,12,13,6,21,18,19}
    local variants = {[10]=8,[12]=1,[13]=8,[6]=8,[21]=2,[18]=3,[19]=3}
    ctx.test:AddCallback(ModCallbacks.MC_POST_GAME_STARTED,ctx.guard(function(_,continued)
        assert(not continued)
        active=true
        ctx.log("START controlled")
    end))
    ctx.test:AddCallback(ModCallbacks.MC_POST_UPDATE,ctx.guard(function()
        if not active then return end
        local l = ctx.game:GetLevel()
        for i=1,8 do
            Isaac.ExecuteCommand("reseed")
            n=n+1
            if l:GetCurses()==0 then
                local candidates={}
                ctx.doors(function(d)
                    if variants[d.TargetRoomType] and not found[d.TargetRoomType] then
                        candidates[d.TargetRoomType]=true
                    end
                end)
                for _,t in ipairs(targets) do
                    if candidates[t] and prepare(ctx,t) then
                        local choices = api.set()
                        choices:add(t)
                        if api.move(nil,choices) then
                            ctx.doors(function(d)
                                if d.TargetRoomType ~= t then return end
                                local dest = l:GetRoomByIdx(d.TargetRoomIndex)
                                assert(dest.Data.Type==t and d:GetVariant()==variants[t],"Bad door for "..t)
                                assert(d:IsLocked()==(variants[t]~=8),"Bad lock for "..t)
                                assert(dest.DisplayFlags==(t==10 and 5 or 3),"Bad map for "..t)
                                found[t]=true
                                ctx.log(("CHECK controlled type=%d variant=%d map=%d floor=%d"):format(
                                    t,d:GetVariant(),dest.DisplayFlags,n))
                            end)
                            assert(found[t] and api.result.moved and api.result.attempts==0)
                        end
                        break
                    end
                end
            end
        end
        local missing = {}
        for _,t in ipairs(targets) do
            if not found[t] then missing[#missing+1]=t end
        end
        if n%400==0 then ctx.log("CHECK sampled "..n.." missing="..table.concat(missing,",")) end
        if #missing==0 or n>=3200 then
            ctx.log("CHECK unverified="..table.concat(missing,","))
            assert(found[10] and found[13] and found[12],"Missing common templates")
            return ctx.finish()
        end
    end))
end

return {prepare=prepare,run=run}
