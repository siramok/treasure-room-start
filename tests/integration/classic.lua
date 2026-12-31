-- Run the compiled Repentance+ search on real first floors. Only the seeded
-- stage guard is bypassed. Read the placement decision BEFORE any retries.
return function(ctx)
    local api = require("candidate")
    local g, c = ctx.game, api.config
    local n, moves, retries, shops, levels = 0,0,0,0,0
    local delay, current, seen = 10, nil, {}
    local byTreasure, byShop, stagedShop, retriedTreasure = 0,0,0,0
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
    -- Check both filters on the same ordinary floors with the odds option on.
    -- First require treasure, then allow either treasure or a Shop.
    local pairsChecked, movedToShop, keptTreasure, moveRolls=0,0,0,0
    local function compareChoices(seed,move)
        local ids=treasures()
        c.enableTreasureRoomType,c.enableShopRoomType=true,false
        c.enableLevelCurses=true
        levels,TRS_SAMPLE=0,true
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
        assert(not TRS_TEST_RUN.search and levels==0 and api.result.outcome=="Matched")
        assert(not api.result.moved and near(4) and ids==treasures(),"Moved the only requested room")
        c.enableShopRoomType=true
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
        assert(not TRS_TEST_RUN.search and levels==0 and api.result.outcome=="Matched")
        assert(g:GetLevel():GetDungeonPlacementSeed()==seed)
        assert(near(4) or near(2),"Mixed selection lost both matches")
        if move then moveRolls=moveRolls+1 end
        if api.result.moved then
            assert(move and near(2) and not near(4))
            movedToShop=movedToShop+1
        else
            assert(near(4) and ids==treasures())
            if move then keptTreasure=keptTreasure+1 end
        end
        TRS_SAMPLE=nil
        pairsChecked=pairsChecked+1
        if pairsChecked==80 then
            ctx.log(("SAMPLE paired=%d treasureMoved=0 mixedRolls=%d mixedMoved=%d mixedKept=%d"):format(
                pairsChecked,moveRolls,movedToShop,keptTreasure))
            assert(movedToShop>0 and keptTreasure>0 and moveRolls<pairsChecked)
        end
    end
    local function rerollOnly()
        c.enableRoomSwaps=false
        c.enableShopRoomType=false
        c.enableLevelCurses=true
        c.enableLevelCurseBlind=false
        c.enableLevelCurseLabyrinth=false
        -- All room toggles off and no curse filter must leave the floor alone.
        c.enableTreasureRoomType=false
        local initial=g:GetLevel():GetDungeonPlacementSeed()
        levels,TRS_SAMPLE=0,true
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
        assert(not TRS_TEST_RUN.search and api.result.outcome=="" and levels==0)
        assert(initial==g:GetLevel():GetDungeonPlacementSeed())
        TRS_SAMPLE=nil
        -- Treasure is now a normal choice, even with the old odds saved.
        c.enableTreasureRoomType=true
        for i=1,100 do
            if near(4) then break end
            Isaac.ExecuteCommand("reseed")
        end
        assert(near(4))
        local seed=g:GetLevel():GetDungeonPlacementSeed()
        local ids=treasures()
        levels,TRS_SAMPLE=0,true
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
        assert(not TRS_TEST_RUN.search and api.result.outcome=="Matched" and levels==0 and not api.result.moved)
        assert(seed==g:GetLevel():GetDungeonPlacementSeed() and ids==treasures())
        c.enableShopRoomType=true
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
        assert(not TRS_TEST_RUN.search and api.result.outcome=="Matched" and levels==0)
        c.enableTreasureRoomType=false
        current={rerollOnly=true}
        TRS_TEST_RUN:postGameStarted(false)
    end
    -- Reuse the just-verified XL layout. Accept either door first, then require
    -- a reachable Treasure Room on this very same floor with Shops turned off.
    local function testXLChoices()
        local treasure, shop=near(4),near(2)
        local seed=g:GetLevel():GetDungeonPlacementSeed()
        current={choices=true,original=treasures(),hadDoor=treasure}
        levels,TRS_SAMPLE=0,true
        c.enableTreasureRoomType=true
        c.enableRoomSwaps=n%2==0
        assert(c.classicTreasureOdds and c.enableLevelCurseLabyrinth)
        if treasure or shop then
            c.enableShopRoomType=true
            api.result.outcome=""
            TRS_TEST_RUN:postGameStarted(false)
            assert(not TRS_TEST_RUN.search and api.result.outcome=="Matched" and levels==0)
            assert(seed==g:GetLevel():GetDungeonPlacementSeed() and not api.result.moved)
            if treasure and not shop then byTreasure=byTreasure+1 end
            if shop and not treasure then byShop=byShop+1 end
        end
        c.enableShopRoomType=false
        api.result.outcome=""
        TRS_TEST_RUN:postGameStarted(false)
    end
    local function verifyXLChoices()
        local ids,count=treasures()
        assert(api.result.outcome=="Matched" and api.result.attempts==levels)
        assert((g:GetLevel():GetCurses() & 2)~=0 and count==2 and near(4))
        assert(ids==current.original and not api.result.moved)
        assert((levels==0)==current.hadDoor,"Wrong treasure-only decision")
        if levels>0 then retriedTreasure=retriedTreasure+1 end
        -- Only after verifying both unmodified XL treasures, prepare a separate
        -- Shop-only doorway fixture if the game did not supply one naturally.
        if byShop==0 and stagedShop<5 and not near(2) then
            local wanted=api.set()
            wanted:add(2)
            if api.move(nil,wanted) and near(2) and not near(4) then
                local seed=g:GetLevel():GetDungeonPlacementSeed()
                c.enableRoomSwaps=false
                c.enableShopRoomType=true
                levels=0
                api.result.outcome=""
                TRS_TEST_RUN:postGameStarted(false)
                assert(not TRS_TEST_RUN.search and levels==0 and not api.result.moved)
                assert(seed==g:GetLevel():GetDungeonPlacementSeed())
                assert(api.result.outcome=="Matched" and api.result.room=="Shop")
                stagedShop=stagedShop+1
            end
        end
        TRS_SAMPLE,current=nil,nil
    end
    local function update()
        if delay>0 then delay=delay-1 return end
        if current then
            if TRS_TEST_RUN.search then return end
            if current.rerollOnly then
                local s=api.result
                assert(not s.moved and s.outcome=="Matched" and near(2) and s.attempts==levels)
                TRS_SAMPLE=nil
                return ctx.finish()
            end
            if current.choices then
                verifyXLChoices()
                if n==100 then
                    assert(moves>0 and moves<n and retries>0)
                    assert(retriedTreasure==moves)
                    ctx.log("SAMPLE XL staged Shop-only matches="..stagedShop)
                    assert(byTreasure>0 and byShop+stagedShop>0,"Missing mixed room coverage")
                    ctx.log(("SAMPLE treasure-only XL=%d retried=%d OR treasure-only=%d shop-only=%d"):format(
                        n,retriedTreasure,byTreasure,byShop))
                    return ctx.finish()
                end
            else
                verify()
                if TRS_XL then return testXLChoices() end
            end
            if n==80 and shops>=3 then
                assert(moves>0 and moves<n and retries>0)
                for group,name in ipairs({"unrestricted","disabled","Blind"}) do
                    ctx.log(("SAMPLE %s moved=%d/%d"):format(name,moved[group],totals[group]))
                end
                ctx.log(("SAMPLE final starts=%d moved=%d retried=%d naturalShops=%d"):format(n,moves,retries,shops))
                return rerollOnly()
            end
        end
        Isaac.ExecuteCommand("reseed")
        local l = g:GetLevel()
        local seed, curse=l:GetDungeonPlacementSeed(), l:GetCurses()
        if seen[seed] or (not TRS_XL and (not near(4) or curse & 2 ~= 0)) then return end
        local move=(seed//256)%(g.Difficulty==1 and 6 or 3)~=0
        local shop=shops<3 and move and near(2)
        if not TRS_XL and ((not shop and n==80) or (n%3~=0 and curse~=0)) then return end
        seen[seed]=true
        for k in pairs(c) do
            if k:match("RoomType$") or k:match("^enableLevelCurse") then c[k]=false end
        end
        c.enableShopRoomType=shop
        c.enableRoomSwaps=true
        c.classicTreasureOdds=true
        c.showSearchText=false
        if not TRS_XL and pairsChecked<80 then return compareChoices(seed,move) end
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
