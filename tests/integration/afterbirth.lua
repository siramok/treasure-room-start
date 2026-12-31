-- Concatenated with a disposable build. Shadow native globals only in this
-- chunk, never start a real run or read/write the user's settings.
-- cspell:disable
local report, json = Isaac.DebugString, require("json")
local opts, menu, callbacks, storage = {}, {}, {}, nil
local function Vector(x,y) return {X=x,Y=y} end
local function Color(r,g,b,a,ro,go,bo)
    assert(r==0 and g==0 and b==0 and a==1 and ro==0 and go==0 and bo==0)
    return {}
end
local Sprite = setmetatable({}, {__class={}, __call=function()
    return {Load=function(_,path) assert(path=="gfx/ui/loading.anm2") end,
        IsLoaded=function() return true end, GetDefaultAnimation=function() return "Loading" end,
        SetFrame=function(_,name,frame) assert(name=="Loading" and frame==0) end,
        Render=function(_,pos,top,bottom)
            assert(pos and top and bottom)
            opts.covered=true
        end}
end})
local Options = nil
local _G = {
    RoomType = {ROOM_DEFAULT=1, ROOM_SHOP=2, ROOM_TREASURE=4, ROOM_MINIBOSS=6,
        ROOM_SECRET=7, ROOM_CURSE=10, ROOM_LIBRARY=12, ROOM_SACRIFICE=13,
        ROOM_ISAACS=18, ROOM_BARREN=19, ROOM_DICE=21},
    LevelCurse = {CURSE_OF_DARKNESS=1, CURSE_OF_LABYRINTH=2, CURSE_OF_THE_LOST=4,
        CURSE_OF_THE_UNKNOWN=8, CURSE_OF_MAZE=32, CURSE_OF_BLIND=64},
    ModCallbacks = {MC_POST_CURSE_EVAL=12}
}
local mod = {
    HasData=function() return storage ~= nil end,
    LoadData=function() return assert(storage) end,
    SaveData=function(_,data) storage=data end
}
local function call(id, ...)
    local result
    for _, cb in ipairs(assert(callbacks[id], "Missing legacy callback "..id)) do
        result = cb(mod, ...)
    end
    return result
end
local roomHeading
local ModConfigMenu = {
    IsVisible=false,
    AddSetting=function(_,tab,row)
        menu[tab] = menu[tab] or {}
        table.insert(menu[tab],row)
    end,
    RemoveCategory=function() menu={} end,
    AddText=function(_,tab,text)
        if tab=="Rooms" then roomHeading=text end
    end
}
local function setting(tab,label)
    for _,row in ipairs(menu[tab] or {}) do
        if row.Display and row.Display():find(label..":",1,true) == 1 then return row end
    end
end

local player = {
    ControllerIndex=0, ControlsCooldown=0,
    GetPlayerType=function() return opts.player or 0 end
}
local level = {
    GetStage=function() return opts.stage or 1 end,
    GetCurrentRoomIndex=function() return opts.room or 84 end,
    GetStartingRoomIndex=function() return 84 end,
    GetDungeonPlacementSeed=function() return opts.same and 0 or opts.count end,
    GetCurses=function() return opts.curses or 0 end,
    GetRoomByIdx=function(_,i)
        if opts.layout then return opts.layout[i] or {} end
        local found = i==71 and opts.after and opts.count>=opts.after
        return {Data={Type=found and (opts.kind or 4) or 1}}
    end,
    GetRooms=function()
        local list={}
        for index in pairs(opts.layout) do list[#list+1]=index end
        table.sort(list)
        return {Size=#list,Get=function(_,i) return opts.layout[list[i+1]] end}
    end,
    UpdateVisibility=function() opts.updated=true end
}
local room = {
    GetDoor=function(_,slot) if slot==0 then return opts.door end end,
    GetRoomShape=function() return 1 end,
    GetCenterPos=function() return {X=320,Y=180} end,
    WorldToScreenPosition=function(_,pos) return pos end
}
local function Game()
    return {
        Fadein=function(_,speed)
            assert(speed>0 and speed<1 and not opts.faded)
            opts.faded=true
        end,
        Difficulty=opts.diff or 0, IsGreedMode=function() return opts.greed or false end,
        GetVictoryLap=function() return opts.lap or 0 end,
        GetSeeds=function() return {
            IsCustomRun=function() return opts.custom or false end,
            GetStartSeed=function() return 42 end
        } end,
        GetNumPlayers=function() return opts.num or 1 end,
        GetLevel=function() return level end,
        GetRoom=function() return room end
    }
end
local Isaac = {
    DebugString=function(msg)
        if not msg:find("Swapped ",1,true) then error("Legacy callback error: "..msg) end
    end,
    GetTime=function() return opts.count*(opts.ms or 1) end,
    GetChallenge=function() return opts.challenge or 0 end,
    GetPlayer=function(i) assert(i==0); return player end,
    ExecuteCommand=function(cmd)
        assert(cmd=="reseed" and opts.count < 1000)
        opts.count=opts.count+1
        local natural = opts.natural or 0
        opts.curses=call(12,natural) or natural
        if opts.regenerated then call(18) end
    end,
    GetTextWidth=function(text) return #text*5 end,
    RenderText=function() opts.drawn=true end
}
local Input = {
    GetActionValue=function(_,device)
        opts.readInput=true
        assert(device==player.ControllerIndex)
        return opts.held and 1 or 0
    end,
    IsActionPressed=function() return false end
}
local function KColor() return {} end
local function Font()
    return {
        Load=function() end, IsLoaded=function() return true end,
        GetStringWidthUTF8=function(_,text) return #text*5 end,
        DrawStringScaledUTF8=function() opts.drawn=true end
    }
end

local function tests()
    local n=0
    local function check(label,fn)
        local ok,err=pcall(fn)
        assert(ok,"Legacy "..label..": "..tostring(err))
        n=n+1
    end
    local function start(params,config)
        opts=params
        opts.count=0
        player.ControllerIndex=opts.controller or 0
        player.ControlsCooldown=0
        if not opts.reuse then
            storage=config and json.encode({sentinel=37,trsLegacy={config=config}}) or nil
        end
        call(15,opts.continued or false)
    end
    local function result(expected,count)
        assert(opts.count==count,"unexpected floor count "..opts.count)
        local saved=json.decode(assert(storage)).trsLegacy
        local r=saved.lastSearch
        assert(r.outcome==expected and r.attempts==count and not r.moved,
            "unexpected saved result "..tostring(r.outcome))
        assert(call(12,64)==nil,"curse override leaked")
        return r
    end
    check("default",function()
        start({after=0})
        assert(result("Matched",0).room=="Treasure")
        assert(#menu.Rooms==9 and not setting("Rooms","Planetariums"))
        assert(roomHeading=="You can start next to any room you select.")
        assert(setting("Rooms","Shops").Info[1]=="The Shop door takes one key.")
        assert(#setting("Rooms","Curse Rooms").Info==0)
        assert(setting("Rooms","Treasure Rooms").CurrentSetting())
        assert(not setting("Settings","Use Original Treasure Odds"))
        assert(not setting("Settings","Show Search Text").CurrentSetting())
        assert(not setting("Settings","Allow Room Swaps").CurrentSetting())
    end)
    check("continue",function()
        local prior=storage
        start({continued=true,reuse=true})
        call(1)
        assert(opts.count==0 and storage==prior)
    end)
    check("run guards",function()
        for _,params in ipairs({{player=9},{num=2},{diff=2},{greed=true},{lap=1},
            {custom=true},{stage=2},{room=42}}) do
            start(params)
            assert(opts.count==0 and storage==nil)
        end
    end)
    check("challenges",function()
        for _,id in ipairs({2,31,36}) do
            start({challenge=id})
            assert(opts.count==0 and storage==nil)
        end
        start({challenge=1,custom=true,after=1})
        result("Matched",1)
    end)
    check("preferences",function()
        start({},{enabled=false})
        assert(opts.count==0)
        start({player=18},{enableModdedCharacters=false})
        assert(opts.count==0)
        start({},{enableTreasureRoomType=false})
        assert(opts.count==0)
    end)
    check("hard",function()
        start({diff=1,after=2})
        result("Matched",2)
    end)
    check("room and curse",function()
        start({kind=2,after=3},{enableShopRoomType=true,enableLevelCurseDarkness=true})
        local r=result("Matched",3)
        assert(r.room=="Shop" and r.curse=="Darkness")
    end)
    check("no curse",function()
        start({after=0,curses=1,natural=1},{enableLevelCurses=false})
        assert(result("Matched",1).curse=="None")
    end)
    check("unchanged",function()
        start({same=true})
        result("Floor unchanged",1)
        -- An actual new-level callback takes precedence over the reused placement seed.
        start({same=true,regenerated=true,after=3})
        result("Matched",3)
    end)
    check("obsolete quick-only preference",function()
        start({ms=50,after=5},{extendedSearch=false})
        assert(opts.count==3)
        for i=1,3 do call(1) end
        result("Matched",5)
    end)
    check("extended limit",function()
        start({})
        assert(opts.count==150)
        for i=1,220 do call(1) end
        result("Reroll limit reached",1000)
    end)
    check("hidden search",function()
        start({ms=50,after=26})
        for i=1,18 do call(1); call(2) end
        assert(opts.covered and not opts.drawn and not opts.readInput)
        ModConfigMenu.IsVisible=true
        call(2); call(1)
        assert(opts.count==21)
        ModConfigMenu.IsVisible=false
        for i=1,5 do opts.held=i%2==0; call(1); call(2) end
        assert(not opts.drawn and not opts.readInput)
        result("Matched",26)
    end)
    check("restart and old progress preference",function()
        call(17,false)
        start({ms=50,after=5},{showSearchProgress=true})
        assert(not setting("Settings","Show Search Text").CurrentSetting())
        call(2)
        assert(opts.covered and not opts.faded)
        call(1); call(1); call(2)
        result("Matched",5)
        assert(opts.faded)
        call(17,false)
        start({after=0})
        call(2)
        assert(not opts.covered and not opts.faded)
        call(17,true)
        start({ms=50,after=4})
        call(2); call(1)
        assert(opts.covered and opts.faded)
    end)
    check("cancellation",function()
        for device=0,1 do
            start({controller=device,ms=50,held=true},{showSearchText=true})
            assert(opts.count==3 and player.ControlsCooldown==2)
            for i=1,16 do call(1); call(2) end
            assert(not opts.drawn and opts.count==19)
            call(1); call(2)
            assert(opts.drawn)
            call(1)
            opts.held=false
            call(1)
            opts.held=true
            call(1)
            result("Stopped by player",22)
        end
    end)
    check("preservation",function()
        start({after=0},{futureFlag=true})
        setting("Rooms","Shops").OnChange(true)
        local saved=json.decode(storage)
        assert(saved.sentinel==37 and saved.trsLegacy.config.futureFlag)
        start({reuse=true,kind=2,after=0})
        assert(result("Matched",0).room=="Shop")
    end)
    check("manual language",function()
        local row=assert(setting("Settings","Language"))
        for i,tab in ipairs({"部屋","방"}) do
            row.OnChange(i)
            start({reuse=true,continued=true})
            assert(menu[tab] and #menu[tab]==9)
        end
    end)
    check("language fallback",function()
        storage=json.encode({trsLegacy={language=99}})
        start({continued=true,reuse=true})
        assert(setting("Settings","Language").CurrentSetting()==0)
        assert(menu.Rooms)
    end)
    local function fixture(t)
        local function descriptor(i,kind)
            return {SafeGridIndex=i,Data={Type=kind,Shape=1,Doors=15},VisitedCount=0,
                SurpriseMiniboss=false,SacrificeDone=false,DisplayFlags=i==83 and 7 or 0,
                ShopItemIdx=0,ShopItemDiscountIdx=0,SpawnSeed=i,AwardSeed=i+100,DecorationSeed=i+200}
        end
        local door = {TargetRoomType=4,TargetRoomIndex=83,Slot=0,
            IsLocked=function(self) return self.locked or false end,
            IsBusted=function() return false end,
            SetLocked=function(self,locked) self.locked=locked end,
            SetRoomTypes=function(self,from,to) assert(from==1); self.TargetRoomType=to end,
            Close=function(self) self.closed=true end,
            SetVariant=function(self,v) self.variant=v end}
        return {same=true,door=door,layout={
            [83]=descriptor(83,4),[84]=descriptor(84,1),[85]=descriptor(85,1),[86]=descriptor(86,t)}}
    end
    local shop={enableTreasureRoomType=false,enableShopRoomType=true,enableRoomSwaps=true}
    check("AB+ relocation and Continue",function()
        for t,key in pairs({[2]="Shop",[6]="Miniboss",[7]="Secret",[10]="Curse",[12]="Library",
                            [13]="Sacrifice",[18]="Bedroom",[19]="Bedroom",[21]="Dice"}) do
            local f=fixture(t)
            start(f,{enableRoomSwaps=true,enableTreasureRoomType=false,["enable"..key.."RoomType"]=true})
            local r=json.decode(storage).trsLegacy.lastSearch
            assert(f.updated and r.moved and r.outcome=="Matched" and r.attempts==0)
            local near,far=f.layout[83],f.layout[86]
            assert(near.Data.Type==t and near.SpawnSeed==86 and far.Data.Type==4 and far.SpawnSeed==83)
            assert(near.AwardSeed==186 and far.AwardSeed==183 and near.DecorationSeed==286 and far.DecorationSeed==283)
            assert(near.Flags==nil and far.Flags==nil and f.door.TargetRoomType==t)
            if t==2 or t==12 then assert(f.door.locked and f.door.closed) end
            if t==7 then assert(f.door.variant==7 and f.door.closed and near.DisplayFlags==0) end
            if t==18 or t==19 then assert(f.door.variant==3 and f.door.closed) end
            if t==21 then assert(f.door.variant==2 and f.door.closed) end
            local saved=storage
            f.reuse,f.continued,f.updated=true,true,false
            start(f)
            assert(not f.updated and f.count==0 and storage==saved)
        end
    end)
    check("AB+ relocation guards",function()
        for _,t in ipairs({7,10}) do
            local protected=fixture(t)
            protected.layout[57]={SafeGridIndex=57,Data={Type=29}}
            start(protected,{enableRoomSwaps=true,enableTreasureRoomType=false,enableSecretRoomType=true,enableCurseRoomType=true})
            assert(not protected.updated and protected.layout[83].Data.Type==4)
        end
        local noSwap=fixture(2)
        -- An earlier test build saved its implicit default with this obsolete key.
        start(noSwap,{enableTreasureRoomType=false,enableShopRoomType=true,allowRoomSwaps=true})
        assert(not noSwap.updated and noSwap.count>0 and noSwap.layout[83].Data.Type==4)
        assert(not setting("Settings","Allow Room Swaps").CurrentSetting())
        for _,change in ipairs({
            function(f) f.layout[86].SurpriseMiniboss=true end,
            function(f) f.layout[83].SurpriseMiniboss=nil end,
            function(f) f.layout[83].VisitedCount=1 end,
            function(f) f.layout[86].ShopItemIdx=1 end,
            function(f) f.layout[86].Data.Doors=0 end,
            function(f) f.layout[86].Data.Shape=2 end,
            function(f) f.layout[86].SacrificeDone=true end,
            function(f) f.door.locked=true end,
            function(f) f.layout[87]=f.layout[85] end,
            function(f) f.layout[87]={SafeGridIndex=87,Data={Type=8}} end,
            function(f) f.layout[82]={SafeGridIndex=82,Data={Type=8}} end,
            function(f) f.curses=2 end,
            function(f) f.challenge=1 end,
        }) do
            local f=fixture(2)
            change(f)
            start(f,shop)
            assert(not f.updated and f.layout[83].Data.Type==4 and f.layout[86].Data.Type==2)
        end
        local f=fixture(2)
        f.layout[85].Data.Type=10
        start(f,{enableRoomSwaps=true,enableTreasureRoomType=false,enableShopRoomType=true,enableCurseRoomType=true})
        assert(result("Matched",0).room=="Curse Room" and not f.updated)
        f=fixture(2)
        f.curses=1
        start(f,{enableRoomSwaps=true,enableTreasureRoomType=false,enableShopRoomType=true,enableLevelCurses=false})
        assert(not f.updated and f.count==1)
    end)
    check("AB+ ordinary dead ends",function()
        for _,block in ipairs({"none","route","visited","miniboss","missing","mask"}) do
            local f=fixture(4)
            f.layout[83].Data.Type=1
            f.door.TargetRoomType=1
            if block=="route" then f.layout[82]=f.layout[85]
            elseif block=="visited" then f.layout[83].VisitedCount=1
            elseif block=="miniboss" then f.layout[83].SurpriseMiniboss=true
            elseif block=="missing" then f.layout[83].SurpriseMiniboss=nil
            elseif block=="mask" then f.layout[86].Data.Doors=0 end
            start(f,{enableRoomSwaps=true})
            if block=="none" then
                assert(f.updated and f.layout[83].Data.Type==4 and f.layout[86].Data.Type==1)
                assert(f.door.TargetRoomType==4 and not f.door.locked and f.count==0)
            else
                assert(not f.updated and f.layout[83].Data.Type==1 and f.layout[86].Data.Type==4)
                result("Floor unchanged",1)
            end
        end
    end)
    check("read-only pages can receive focus",function()
        start({after=0})
        for _,page in ipairs({"Result","About"}) do
            local rows=assert(menu[page])
            assert(#rows>1)
            for i,row in ipairs(rows) do
                assert(row.NoCursorHere==(i~=1) and row.OnChange==nil)
                if i>1 then
                    assert(row.Color[1]==0 and row.Color[2]==0 and row.Color[3]==0)
                end
            end
        end
    end)
    assert(n==21)
    report("[TRS-IT] DOOR Afterbirth+ simulated checks="..n)
end

function mod:AddCallback(id,cb)
    callbacks[id]=callbacks[id] or {}
    table.insert(callbacks[id],cb)
    if id==17 then tests() end
end
local function RegisterMod() return mod end
