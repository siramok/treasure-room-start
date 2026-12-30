-- Run the compiled Repentance+ search on real first floors. Only the seeded
-- stage guard is bypassed. Read the placement decision BEFORE any retries.
return function(ctx)
    local api = require("candidate")
    local g, c = ctx.game, api.config
    local n, moves, retries, shops, levels = 0,0,0,0,0
    local delay, current, seen = 10, nil, {}
    local totals, moved = {0,0,0}, {0,0,0}
    local function near(t)
        local found = false
        ctx.doors(function(d)
            if d.TargetRoomType==t then
                if t==4 then assert(not d:IsLocked() and not d:IsBusted()) end
                found=true
            end
        end)
        return found
    end
    local function treasures()
        local ids={}
        ctx.each(function(d)
            if d.Data.Type==4 then
                ids[#ids+1]=d.SafeGridIndex.."/"..d.SpawnSeed.."/"..d.Data.Variant
            end
        end)
        table.sort(ids)
        return table.concat(ids,","),#ids
    end
    ctx.test:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL,function()
        if TRS_SAMPLE then
            levels=levels+1
            if TRS_XL then current.original=treasures() end
        end
    end)
    local function verify()
        local l, s = g:GetLevel(), api.result
        assert(s.outcome=="Matched" and s.attempts==levels, s.outcome.." attempts="..s.attempts)
        assert(l:GetCurses()==current.curse, "Curse changed during placement")
        if TRS_XL then
            local ids,count=treasures()
            assert(count==2 and ids==current.original and not s.moved,"XL treasure moved")
            assert(near(4)~=current.move,"Wrong XL proximity at "..current.seed)
            if current.move then moves=moves+1 end
            if levels>1 then retries=retries+1 end
            n=n+1
            if n%20==0 then
                ctx.log(("SAMPLE XL starts=%d near=%d far=%d retried=%d"):format(n,n-moves,moves,retries))
            end
        elseif current.shop then
            assert(near(2) and levels==0,"Lost a natural Shop")
            shops=shops+1
        else
            assert(s.moved==current.move and near(4)~=current.move,
                "Placement mismatch at "..current.seed.." after "..levels)
            local group=n%3+1
            totals[group]=totals[group]+1
            if s.moved then moved[group]=moved[group]+1 end
            if current.move then moves=moves+1 else assert(levels==0) end
            if levels>0 then retries=retries+1 end
            n=n+1
            if n%20==0 then
                ctx.log(("SAMPLE starts=%d moved=%d retried=%d naturalShops=%d"):format(n,moves,retries,shops))
            end
        end
        TRS_SAMPLE, current = nil,nil
    end
    local function update()
        if delay>0 then delay=delay-1 return end
        if current then
            if TRS_TEST_RUN.search then return end
            verify()
            if TRS_XL and n==100 then
                assert(moves>0 and moves<n and retries>0)
                return ctx.finish()
            end
            if n==80 and shops>=3 then
                assert(moves>0 and moves<n and retries>0)
                for group,name in ipairs({"unrestricted","disabled","Blind"}) do
                    ctx.log(("SAMPLE %s moved=%d/%d"):format(name,moved[group],totals[group]))
                end
                ctx.log(("SAMPLE final starts=%d moved=%d retried=%d naturalShops=%d"):format(n,moves,retries,shops))
                return ctx.finish()
            end
        end
        Isaac.ExecuteCommand("reseed")
        local l = g:GetLevel()
        local seed, curse=l:GetDungeonPlacementSeed(), l:GetCurses()
        if seen[seed] or (not TRS_XL and (not near(4) or curse & 2 ~= 0)) then return end
        local move=(seed//256)%4~=0
        local shop=shops<3 and move and near(2)
        if not TRS_XL and ((not shop and n==80) or (n%3~=0 and curse~=0)) then return end
        seen[seed]=true
        for k in pairs(c) do
            if k:match("RoomType$") or k:match("^enableLevelCurse") then c[k]=false end
        end
        c.enableShopRoomType=shop
        c.extendedSearch,c.showSearchText=true,false
        c.enableLevelCurses=n%3~=1
        c.enableLevelCurseBlind=n%3==2
        current={seed=seed,move=move,shop=shop,curse=n%3==2 and 64 or curse}
        if TRS_XL then
            c.enableShopRoomType,c.enableLevelCurseBlind=false,false
            c.enableLevelCurses,c.enableLevelCurseLabyrinth=true,true
            current.curse,current.original=2,treasures()
        end
        levels,TRS_SAMPLE=0,true
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
    end
    ctx.test:AddPriorityCallback(ModCallbacks.MC_POST_UPDATE,1000,ctx.guard(update))
end
