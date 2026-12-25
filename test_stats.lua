-- Test the menu without opening the game or accessing the Steam profile.
package.path = "menu/?.lua;"..package.path
local Stats = require("stats")
local function valid() return true end
local function noop() end
local body = {
    Energy=40, Hangry=50, ["Max Energy"]=100, ["Max Hangry"]=105,
    EnergyMinus=0.007, HungryMinus=0.03
}
local level = {Current_Leval=9, Current_XP=117, Max_XP=3110}
local perk = {Spin=2,Reroll=1}
local move = {IsValid=valid, MaxWalkSpeed=300, JumpZVelocity=420}
local gm = {IsValid=valid,Reputation=36,MusorAi=2,CE_UpdateProcent=noop}
local sky = {IsValid=valid,["Animate Time of Day"]=true,["Day Length"]=16,["Night Length"]=12}
local game = {rate=1}
function game:SetGlobalTimeDilation(_,v) self.rate=v end
function game:GetGlobalTimeDilation(_) return self.rate end
function gm:CE_SetAIReputation(up,v) self.Reputation=self.Reputation+(up and v or -v) end
function level:CE_Add_Xp(n)
    assert(n+self.Current_XP==self.Max_XP)
    self.Current_XP=0
    self.Current_Leval=self.Current_Leval+1
    perk.Spin=perk.Spin+1
end
local hero = {
    Money=274, Scrap=46, Candy=10, StatHumen=body, Statleval=level, ManagerPerk=perk,
    CharacterMovement=move, ["As GM Hero"]=gm, DistanceInterect=200, DistanceDrop=250,
    Inv_Drel=1,Inv_Cut=1,Inv_Spanner=1,Inv_FetLook=1, RemDrel=30,RemCut=20,RemSpanner=30,RemFetLook=100,
    CE_UPdateXP=noop, MyHUD={CE_Many=noop,CE_Scrap=noop,CE_Candy=noop,CE_VisualSpin=noop,
    CE_UpdateInventTool=noop,CE_UpdateTool=noop}
}
local station, scanner
local actors={}
function FindFirstOf(name)
    if actors[name] then return actors[name] end
    if name=="TableCraft_C" then return station end
    if name=="Craf_Bp_C" then return scanner end
    if name=="Ultra_Dynamic_Sky_C" then return sky end
    return {IsValid=valid,TimeD=16,TimeN=12}
end
function StaticFindObject() return game end
local s = Stats.new(hero)
local function apply(page,index,v) Stats.apply(s.pages[page].rows[index],v) end
assert(#s.pages==11)
for _,p in ipairs(s.pages) do
    assert(#p.rows<=9)
    for _,r in ipairs(p.rows) do
        if r.step then
            local lo,hi=Stats.bounds(r)
            assert(r.get()>=lo and r.get()<=hi, r.label)
        end
    end
end
apply(1,5)
assert(hero.Money==999999 and hero.Candy==999 and hero.Scrap==9999)
apply(1,1,500)
hero.Money=250
Stats.update(s)
assert(hero.Money==500)
hero.Money=600
Stats.update(s)
hero.Money=200
Stats.update(s)
assert(hero.Money==600)
apply(1,4,false)
hero.Money=400
Stats.update(s)
assert(hero.Money==400)
apply(2,2,110)
apply(2,3,true)
apply(2,6,true)
assert(body.Energy==110 and body.EnergyMinus==0 and body.Hangry==105)
apply(2,1,70)
apply(2,6,false)
Stats.update(s)
assert(body.Energy==70 and body.EnergyMinus==0.007 and body.HungryMinus==0.03)
apply(3,2,99999)
assert(level.Current_XP==3110-1)
apply(3,1)
assert(level.Current_Leval==10 and perk.Spin==3)
apply(4,1,5)
apply(4,9,true)
assert(hero.Inv_Drel==5 and hero.RemDrel==100)
apply(5,1,450)
assert(move.MaxWalkSpeed==450)
move.MaxWalkSpeed=600
apply(5,2,800)
Stats.update(s)
assert(move.MaxWalkSpeed==800)
apply(5,6)
assert(move.MaxWalkSpeed==600)
do
    local flightRows=s.pages[5].rows
    local pos={X=3,Y=5,Z=98}
    local collision,blocked,stepUp=true,false,false
    local control={IsValid=valid}
    local commands={}
    hero.IsValid=valid
    hero.Controller=control
    hero.CapsuleComponent={IsValid=valid,
        GetScaledCapsuleRadius=function() return 30 end,
        GetScaledCapsuleHalfHeight=function() return 96 end}
    function hero:GetActorEnableCollision() return collision end
    function hero:SetActorEnableCollision(value) collision=value end
    function hero:IsMoveInputIgnored() return false end
    function hero:K2_GetActorLocation() return pos end
    function hero:K2_SetActorLocation(value) pos=value return true end
    function hero:AddMovementInput(axis,direction)
        assert(axis.Z==1)
        table.insert(commands,direction)
    end
    function control:IsInputKeyDown(key) return self[key.KeyName] end
    function game:IsGamePaused() return self.paused end
    function FName(name) return name end
    game.IsValid=valid
    function game:CapsuleTraceSingleByProfile(_,a,b,radius,half,profile,_,_,_,hit)
        assert(a.Z>b.Z and radius==30 and half==96 and profile=="Pawn")
        hit.ImpactNormal,hit.Location={Z=1},{Z=150}
        hit.Distance,hit.PenetrationDepth=blocked and 0 or 40,blocked and 16 or 0
        if stepUp and a.Z<150 then hit.Distance,hit.PenetrationDepth=0,150-a.Z end
        return true
    end
    move.MaxFlySpeed,move.BrakingDecelerationFlying=175,935
    move.MovementMode,move.WalkableFloorZ=3,0.72
    move.MaxStepHeight=45
    move.StopMovementImmediately=noop
    function move:SetMovementMode(mode) self.MovementMode=mode end
    apply(5,7,true)
    assert(collision and not s.flight and move.MovementMode==3)
    move.MovementMode=1
    apply(5,7,true)
    assert(not collision and flightRows[7].get() and move.MovementMode==5 and move.MaxFlySpeed==450)
    apply(5,8,900)
    assert(move.MaxFlySpeed==900 and move.MaxWalkSpeed==600)
    control.SpaceBar=true
    Stats.fly(s,game)
    control.SpaceBar,control.C=false,true
    Stats.fly(s,game)
    game.paused=true
    Stats.fly(s,game)
    game.paused=false
    assert(#commands==2 and commands[1]==1 and commands[2]==-1)
    pos={X=12,Y=25,Z=192}
    apply(5,7,false)
    assert(pos.X==12 and pos.Z==152 and not s.flight and collision and move.MovementMode==1)
    assert(move.MaxFlySpeed==175 and move.BrakingDecelerationFlying==935)
    apply(5,7,true)
    pos={X=78,Y=29,Z=-60}
    blocked=true
    apply(5,7,false)
    assert(not s.flight and collision and pos.X==12 and pos.Z==152)
    blocked=false
    apply(5,7,true)
    pos={X=60,Y=55,Z=650}
    apply(5,9)
    assert(pos.X==12 and pos.Z==152 and not s.flight and collision)
    stepUp=true
    apply(5,7,true)
    pos={X=420,Y=80,Z=128}
    apply(5,6)
    assert(pos.X==420 and pos.Z==152 and not s.flight and collision)
    assert(move.MaxFlySpeed==175 and flightRows[8].get()==450)
end
apply(6,1,70)
apply(6,5,true)
apply(6,6,150)
assert(gm.Reputation==70 and not sky["Animate Time of Day"] and game.rate==1.5)
apply(6,7)
assert(sky["Animate Time of Day"] and game.rate==1)

do
    local page=s.pages[8]
    local function pickup(field,id)
        local m={IsValid=valid,visible=true,bRenderCustomDepth=false}
        function m:GetAddress() return id end
        function m:IsVisible() return self.visible end
        function m:GetCollisionEnabled() return 3 end
        function m:K2_GetComponentLocation() return {X=400,Y=20,Z=25} end
        function m:SetRenderCustomDepth(on) self.bRenderCustomDepth=on end
        local o={IsValid=valid,[field]=m,GetActorEnableCollision=valid}
        function o:GetAttachParentActor() return self.parent end
        return o,m
    end
    local toy,m1=pickup("StaticMesh",1)
    local display,m2=pickup("StaticMesh",2)
    local tape,m3=pickup("cassette_cassette_B",3)
    local hidden,m4=pickup("cassette_cassette_B",4)
    display.parent={IsValid=valid}
    m4.visible=false
    local list={BaseClocetionsItem_C={toy,display},Caseta_C={tape,hidden}}
    function FindAllOf(name) return list[name] end
    page.onOpen()
    assert(page.title=="Glow" and not page.rows[1].get())
    assert(s.glow.count[1]==1 and s.glow.count[2]==1)
    apply(8,1,true)
    assert(m1.bRenderCustomDepth and m3.bRenderCustomDepth)
    assert(not m2.bRenderCustomDepth and not m4.bRenderCustomDepth)
    apply(8,2,false)
    assert(not page.rows[1].get() and not m1.bRenderCustomDepth and m3.bRenderCustomDepth)
    m3.bRenderCustomDepth=false
    Stats.update(s)
    assert(m3.bRenderCustomDepth)
    apply(8,4,false)
    assert(m3.bRenderCustomDepth and not page.rows[4].get())
    m3.visible=false
    Stats.update(s)
    assert(not m3.bRenderCustomDepth and not s.glow.tracked[3])
    m4.visible=true
    for _=1,10 do Stats.update(s) end
    assert(m4.bRenderCustomDepth)
    m1.bRenderCustomDepth=true
    apply(8,1,true)
    apply(8,1,false)
    assert(m1.bRenderCustomDepth and not m4.bRenderCustomDepth and not next(s.glow.tracked))
end

local inventory=s.pages[10].rows
local blueprints=s.pages[11].rows
local all=blueprints[1]
assert(#blueprints==9 and all.label=="Unlock All Blueprints")
assert(Stats.apply(all):find("unavailable"))
local codes={"C","P","B","R","A","D","N","G"}
local sizes={20,20,23,22,16,27,25,10}
local calls=0
station={IsValid=valid}
for index,k in ipairs(codes) do
    station[k.."_item_A"]={{IsValid=valid,id=1}}
    local locked={}
    for id=2,sizes[index] do locked[id-1]={IsValid=valid,id=id} end
    station[k.."_item_L"]=locked
end
local addAll=inventory[1]
assert(#inventory==9 and addAll.label=="Add All Parts")
assert(Stats.apply(addAll):find("unavailable"))
local box={IsValid=valid,AllItem={}}
hero.BoxInventory=box
local function address(obj) return obj end
for _,k in ipairs(codes) do
    box[k.."_item"]={}
    for _,suffix in ipairs({"A","L"}) do
        for _,item in ipairs(station[k.."_item_"..suffix]) do
            item.code,item.GetAddress=k,address
        end
    end
end
function box:AddPart(item)
    if self.capacity and #self.AllItem>=self.capacity then return end
    table.insert(self.AllItem,item)
    table.insert(self[item.code.."_item"],item)
end
box:AddPart(station.C_item_A[1])
local desc,button=addAll.detail()
assert(desc:find("1 in Box") and button=="Add 163")
station.G_item_L[1].IsValid=function() return false end
assert(Stats.apply(addAll):find("not ready") and #box.AllItem==1)
station.G_item_L[1].IsValid=valid
assert(Stats.apply(addAll):find("^163 parts") and #box.AllItem==164)
assert(all.detail():find("8 / 163"))
local seen={}
for i=2,164 do
    local item=box.AllItem[i]
    assert(not seen[item])
    seen[item]=true
end
assert(Stats.apply(inventory[4]):find("^23 parts"))
assert(#box.B_item==46 and #box.C_item==21 and #box.AllItem==187)
box.capacity=190
assert(Stats.apply(addAll):find("3 of 163") and #box.AllItem==190)
box.capacity=nil
table.insert(station.P_item_L,station.P_item_A[1])
assert(Stats.apply(addAll):find("^163 parts") and #box.AllItem==353)
table.remove(station.P_item_L)
function station:MoveItemInArey(item,enum)
    local k=codes[enum+1]
    assert(item==table.remove(self[k.."_item_L"],1))
    table.insert(self[k.."_item_A"],item)
    calls=calls+1
end
assert(all.detail():find("8 / 163"))
scanner={IsValid=valid,IsCraft=true}
assert(Stats.apply(all):find("research") and calls==0)
scanner.IsCraft=false
assert(Stats.apply(blueprints[3]):find("^19 blueprint") and calls==19)
assert(#station.P_item_A==20 and #station.C_item_A==1)
assert(Stats.apply(blueprints[3]):find("already unlocked") and calls==19)
assert(Stats.apply(all):find("^136 blueprint") and calls==155)
local title,caption=all.detail()
assert(title:find("163 / 163") and caption=="Complete")
assert(Stats.apply(all):find("already unlocked") and calls==155)
assert(Stats.apply(addAll):find("^163 parts") and #box.AllItem==516)
for index,k in ipairs(codes) do
    assert(#station[k.."_item_L"]==0 and #station[k.."_item_A"]==sizes[index])
    for i,item in ipairs(station[k.."_item_A"]) do assert(item.id==i) end
end
station.IsValid=function() return false end
assert(Stats.apply(all):find("unavailable"))
local master=s.pages[7].rows[1]
local timer={IsValid=valid,FloatProperty_652=0.5}
function FindAllOf(name) if name=="BaseGrowBuild_C" then return {timer} end end
local track={IsValid=valid,rate=1.5,IsLooping=function() return false end}
function track:GetPlayRate() return self.rate end
function track:SetPlayRate(v) self.rate=v end
for _,name in ipairs({"TableCraft_C","StanokAmmo_C","Craf_Bp_C","Drobilka_C"}) do
    actors[name]={IsValid=valid,BoolProperty_652=false}
end
actors.TableCraft_C.T_Cap=track
actors.Spanner_C={IsValid=valid,Scree=21}
actors.Shitka_C={IsValid=valid,Clear=15}
local trip={IsValid=valid,CurentDay=2,CurentTime=23,RevardDay=3,RevardTime=14,CurentMove=true,IsRevard=false}
actors.Manager_Map_C=trip
local rewards=0
trip["ChecAdd Reward"]=function(m)
    assert(m.RevardDay==2 and m.RevardTime==23)
    rewards=rewards+1
    m.IsRevard=true
    m.CurentMove=false
end
assert(not master.get())
apply(7,1,true)
assert(master.get() and timer.FloatProperty_652==0.025 and track.rate==100)
assert(actors.StanokAmmo_C.BoolProperty_652 and actors.Shitka_C.Clear==100)
apply(7,2,false)
assert(not master.get() and track.rate==1.5 and not actors.TableCraft_C.BoolProperty_652)
apply(7,1,true)
assert(trip.RevardDay==3 and trip.RevardTime==14)
Stats.update(s)
Stats.update(s)
assert(rewards==1 and game.rate==1 and sky["Animate Time of Day"])
apply(7,1,false)
assert(not master.get() and timer.FloatProperty_652==0.5 and track.rate==1.5)
assert(actors.Spanner_C.Scree==21 and actors.Shitka_C.Clear==15)
actors.TableCraft_C.BoolProperty_652=nil
assert(Stats.apply(master,true):find("7 / 8") and not master.get())
apply(7,1,false)

-- Two parts share a game ID. The code must stay unique even if it is
-- also a substring of another class name (C19 and Prec19).
local objects={}
local function part(k,short,name,id,tier)
    local path="/Game/Blueprints/Item/"..k.."/"..short.."."
    local key=path..short.."_C"
    objects[key]={IsValid=valid,code=k,GetFullName=function() return "BlueprintGeneratedClass "..key end}
    objects[path.."Default__"..short.."_C"]={
        IsValid=valid,ID_Dital=id,RarityType=tier,
        Setings={NameDetal_10_04FB4A3A424101FAA2A08596C60688BB={ToString=function() return name end}}
    }
    return objects[key]
end
local center=part("C","Center19","T-1001",7,5)
local sight=part("P","Prec1","Red Dot",61,0)
local other=part("P","Prec19","Sight",7,1)
local water="/Game/Blueprints/Item/MovebalItem/WaterBotl."
objects[water.."WaterBotl_C"]={IsValid=valid}
objects[water.."Default__WaterBotl_C"]={IsValid=valid,Name={ToString=function() return "Water Bottle" end}}
local food="/Game/Blueprints/Item/MovebalItem/SnecBox."
objects[food.."SnecBox_C"]={IsValid=valid}
objects[food.."Default__SnecBox_C"]={IsValid=valid,Name={ToString=function() return "Food Box" end}}
function StaticFindObject(path) return objects[path] end
local rows={}
require("spawn").rows(rows,hero,{{"C","Receivers"},{"P","Sights"}},function() return {other,sight,center} end)
local function spawnRow(i,v) return Stats.apply(rows[i],v) end
local function matches(text)
    local label,code=rows[4].detail()
    return (label.." "..code):find(text,1,true)
end
assert(matches("1 / 5"))
spawnRow(1,"C19")
assert(matches("1 / 1") and matches("T-1001"))
spawnRow(1,"7")
assert(matches("1 / 2"))
spawnRow(4,-1)
assert(matches("2 / 2") and matches("P19"))
spawnRow(3,-1)
assert(matches("1 / 1") and matches("C19"))
spawnRow(2,2)
assert(matches("No ") and spawnRow(7):find("No "))
spawnRow(8)
spawnRow(1,"Red-dot")
assert(matches("P01"))
spawnRow(1,"p1")
assert(matches("Red Dot"))
spawnRow(1,"61")
assert(matches("Red Dot"))
spawnRow(6,3)
local before=#box.AllItem
assert(spawnRow(7):find("3 x Red Dot") and #box.AllItem==before+3 and box.AllItem[before+3]==sight)
box.capacity=before+4
assert(spawnRow(7):find("1 of 3"))
spawnRow(6,1000)
assert(rows[6].get()==99)
for _,q in ipairs({"box food","food box","FOOD","box of food","s02","water","water jug","bottled water","S01"}) do
    spawnRow(8)
    spawnRow(2,1)
    spawnRow(3,1)
    spawnRow(1,q)
    local expected=({water=true,["water jug"]=true,["bottled water"]=true,S01=true})[q] and "S01" or "S02"
    assert(matches(expected) and matches("1 / 1"),q.." not found")
    assert(rows[5].get()=="In front" and rows[6].get()<=6)
end
assert(rows[6].get()==6)
spawnRow(9)
assert(matches("1 / 2") and matches("S01") and rows[2].get()=="Supplies")
spawnRow(4,1)
assert(matches("S02") and rows[5].get()=="In front")
spawnRow(3,1)
assert(matches("S02"))
spawnRow(4,-1)
assert(matches("S01"))
assert(#box.AllItem==before+4)

local sent={}
local world={IsValid=valid}
function hero:GetWorld() return world end
function hero:K2_GetActorLocation() return {X=0,Y=0,Z=100} end
function hero:GetActorForwardVector() return {X=1,Y=0} end
function hero:K2_GetActorRotation() return {Yaw=0} end
local system={IsValid=valid,blocked=true}
objects["/Script/Engine.Default__KismetSystemLibrary"]=system
objects["/Game/Blueprints/Item/BaseItem.BaseItem_C"]={IsValid=valid}
function system:LineTraceSingle(_,a,b,_,_,_,_,out)
    if a.Z==b.Z then return self.blocked and b.X>150 end
    out.ImpactNormal,out.ImpactPoint,out.Distance={Z=1},{Z=0},100
    out.Actor={get=noop}
    return true
end
function world:SpawnActor(cls,pos)
    assert(cls==objects[water.."WaterBotl_C"] or cls==objects[food.."SnecBox_C"])
    local obj={IsValid=valid}
    function obj:GetActorBounds(_,origin,extent) origin.Z=pos.Z extent.Z=8 end
    function obj:K2_GetActorLocation() return pos end
    function obj:K2_SetActorLocation(p)
        assert(p.Z==9 and p.X>0)
        sent[#sent+1]=p
        return true
    end
    return obj
end
assert(spawnRow(7):find("blocked") and #sent==0)
system.blocked=false
assert(spawnRow(7):find("6 x Water Bottle") and #sent==6)
assert(sent[1].X<sent[4].X and sent[1].Y<sent[2].Y and sent[2].Y<sent[3].Y)
spawnRow(6,1)
spawnRow(1,"box food")
assert(spawnRow(7):find("1 x Food Box") and #sent==7)
spawnRow(8)
assert(rows[5].get()=="Box" and #box.AllItem==before+4)
spawnRow(2,1)
spawnRow(3,1)
local undo=rows[1].undo()
spawnRow(1,"water jug")
assert(matches("Water Bottle"))
undo()
assert(rows[1].get()=="" and rows[2].get()=="Receivers" and rows[3].get()=="0 - Gray")
-- Supplies must be available before the workbench and its item classes load.
local supplies={}
objects[food.."Default__SnecBox_C"]=nil
objects[water.."Default__WaterBotl_C"]=nil
objects[water.."WaterBotl_C"]=nil
function LoadAsset(path)
    assert(path==water.."WaterBotl_C")
    objects[path]={IsValid=valid}
    return objects[path]
end
require("spawn").rows(supplies,hero,{{"C","Receivers"}},function() return nil end)
Stats.apply(supplies[9])
assert(supplies[4].detail():find("Water Bottle"))
assert(Stats.apply(supplies[7]):find("1 x Water Bottle") and #sent==8)
Stats.apply(supplies[4],1)
assert(supplies[4].detail():find("Food Box"))
print("OK - eleven tabs, Glow, Noclip, resets, blueprints, Box, instant actions, expeditions and item spawning")
