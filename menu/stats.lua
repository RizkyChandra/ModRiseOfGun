-- Rise of Gun 6.5.2 player state. Object references belong to one player.
local Stats = {}
local Spawn = require("spawn")
local Glow = require("glow")

local function valid(obj)
    return obj and obj:IsValid()
end

local function round(n)
    return math.floor(n + 0.5)
end

local function clamp(n, lo, hi)
    return math.max(lo, math.min(hi, n))
end

local function updateMoney(h)
    local hud = h.MyHUD
    hud:CE_Many(h.Money)
    hud:CE_Scrap(h.Scrap)
    hud:CE_Candy(h.Candy)
end

local function updateTools(h)
    h.MyHUD:CE_UpdateInventTool(h.Inv_Drel, h.Inv_Cut, h.Inv_Spanner, h.Inv_FetLook)
    h.MyHUD:CE_UpdateTool(h.RemDrel, h.RemCut, h.RemSpanner, h.RemFetLook)
end

local resources = { "Money", "Scrap", "Candy" }
local tools = {
    {"Drill", "Inv_Drel", "RemDrel"},
    {"Grinder", "Inv_Cut", "RemCut"},
    {"Wrench", "Inv_Spanner", "RemSpanner"},
    {"Brush", "Inv_FetLook", "RemFetLook"},
}

local function trackBalances(s)
    for _,k in ipairs(resources) do s.balance[k] = s.hero[k] end
end

local function refill(s)
    local body = s.hero.StatHumen
    body.Energy = body["Max Energy"]
    body.Hangry = body["Max Hangry"]
end

local function repair(h)
    for _,tool in ipairs(tools) do
        if h[tool[2]] > 0 then h[tool[3]] = 100 end
    end
    updateTools(h)
end

-- TableCraft DetalTapy order. MoveItemInArey uses zero-based indices.
local parts = {
    {"C","Receivers"}, {"P","Sights"}, {"B","Stocks"}, {"R","Grips"},
    {"A","Magazines"}, {"D","Barrels"}, {"N","Underbarrels"}, {"G","Suppressors"},
}

-- Read both arrays without unlocking recipes or advancing research.
-- Validate the entire selection before sending any parts to the Box.
local function partCatalog(t,first,last)
    local items,seen={},{}
    for i=first,last do
        local prefix=parts[i][1].."_item_"
        local count=#items
        for _,suffix in ipairs({"A","L"}) do
            local entries=t[prefix..suffix]
            for j=1,#entries do
                local item=entries[j]
                if not valid(item) then return nil end
                local id=item:GetAddress()
                if not seen[id] then
                    seen[id]=true
                    items[#items+1]=item
                end
            end
        end
        if #items==count then return nil end
    end
    return items
end

local function inventoryRows(rows,hero,workbench)
    local function add(label,first,last)
        local r={label=label,button="Add"}
        function r.detail()
            local b,t=hero.BoxInventory,workbench()
            if not valid(b) or not t then return label,"Not ready" end
            local count=0
            for i=first,last do
                local prefix=parts[i][1].."_item_"
                count=count+#t[prefix.."A"]+#t[prefix.."L"]
            end
            local owned=first==last and #b[parts[first][1].."_item"] or #b.AllItem
            return label.."      "..owned.." in Box","Add "..count
        end
        function r.set()
            local b,t=hero.BoxInventory,workbench()
            if not valid(b) or not t then return "Inventory or workbench unavailable." end
            local items=partCatalog(t,first,last)
            if not items then return "Parts list not ready. Try again after the game loads." end
            local before=#b.AllItem
            for i,item in ipairs(items) do
                -- AddPart updates AllItem, the category list and the new item flag.
                b:AddPart(item)
                if #b.AllItem~=before+i then
                    return "Box accepted "..(#b.AllItem-before).." of "..#items.." parts. Stopped adding items."
                end
            end
            return #items.." parts added to the Box. Close the menu and press F5 to save."
        end
        table.insert(rows,r)
    end
    add("Add All Parts",1,#parts)
    for i,part in ipairs(parts) do add(part[2],i,i) end
end

local function blueprintRows(rows,workbench)
    local function add(label,first,last,button)
        local r={label=label,button=button}
        function r.detail()
            local t=workbench()
            if not t then return label,"Not ready" end
            local have,locked=0,0
            for i=first,last do
                local prefix=parts[i][1].."_item_"
                have=have+#t[prefix.."A"]
                locked=locked+#t[prefix.."L"]
            end
            if have+locked==0 then return label,"Not ready" end
            return label.."      "..have.." / "..(have+locked),locked==0 and "Complete" or button
        end
        function r.set()
            local t=workbench()
            if not t then return "Workbench unavailable." end
            local scanner=FindFirstOf("Craf_Bp_C")
            if valid(scanner) and scanner.IsCraft then
                return "Wait for blueprint research to finish."
            end
            local added,have=0,0
            for i=first,last do
                local prefix=parts[i][1].."_item_"
                local available,locked=t[prefix.."A"],t[prefix.."L"]
                -- The game also updates new item flags and the research pool.
                -- The first entry changes each time the game moves a blueprint.
                for remaining=#locked,1,-1 do
                    local item,previous=locked[1],#available
                    if not valid(item) then return "Blueprint data not ready. Unlocked "..added.."." end
                    t:MoveItemInArey(item,i-1)
                    if #locked~=remaining-1 or #available~=previous+1 then
                        return "Stopped early. Check the blueprint count in the menu."
                    end
                    added=added+1
                end
                have=have+#available
            end
            if have==0 then return "Blueprint list unavailable." end
            if added==0 then return "All selected blueprints are already unlocked." end
            return added.." blueprints unlocked. Close the menu and press F5 to save."
        end
        table.insert(rows,r)
    end
    add("Unlock All Blueprints",1,#parts,"Unlock all")
    for i,part in ipairs(parts) do add(part[2],i,i,"Unlock group") end
end

-- Switches only affect actors in the current slot. The ROG_instant
-- package supplies the machine flags and hold durations.
local instantOptions = {
    {label="Parts", class="TableCraft", tracks={"T_Porshe","T_Cap","T_luk","T_StaartCraft","Timeline_0","Timeline_1"}},
    {label="Ammo", class="StanokAmmo", tracks={"Pres","Timeline_0","Timeline_1","Timeline_2"}},
    {label="Blueprint research", class="Craf_Bp", tracks={"DetalAttach","AnimCraft","Timeline_0","Timeline_1","Timeline_2"}},
    {label="Recycling", class="Drobilka", tracks={"Timeline_1"}},
    {label="Building, upgrades and trash removal", hold=true},
    {label="Wrench repairs", class="Spanner", amount="Scree", tracks={"Timeline_0","Timeline_1"}},
    {label="Brush cleaning", class="Shitka", amount="Clear", tracks={"Timeline_0","Timeline_1"}},
    {label="Map expeditions", class="Manager_Map", travel=true},
}
local holdClasses = {"BaseGrowBuild","BP_Musor","BaseWerstack","WaterCollector","BaseTir",
                     "BaseShelf","BaseStorage","Bead_L1","BaseBox"}

local function restore(changes)
    for i=#changes,1,-1 do
        local c=changes[i]
        if valid(c.obj) then
            if c.field then c.obj[c.field]=c.before
            else c.obj:SetPlayRate(c.before) end
        end
    end
end

local function accelerate(opt,changes)
    local function set(o,k,value)
        local before=o[k]
        if type(before)~=type(value) then return false end
        changes[#changes+1]={obj=o,field=k,before=before}
        o[k]=value
        return true
    end
    if opt.hold then
        for _,name in ipairs(holdClasses) do
            for _,o in ipairs(FindAllOf(name.."_C") or {}) do
                if valid(o) then set(o,"FloatProperty_652",0.025) end
            end
        end
        return #changes>0
    end
    local o=FindFirstOf(opt.class.."_C")
    if not valid(o) then return false end
    if opt.travel then
        changes.map=o
        return true
    end
    if opt.amount then
        if not set(o,opt.amount,100) then return false end
    elseif not set(o,"BoolProperty_652",true) then
        return false
    end
    for _,name in ipairs(opt.tracks) do
        local track=o[name]
        if valid(track) and not track:IsLooping() then
            changes[#changes+1]={obj=track,before=track:GetPlayRate()}
            track:SetPlayRate(100)
        end
    end
    return true
end

local function instantRows(s,rows)
    local enabled={}
    local function set(opt,on)
        if not on then
            if enabled[opt] then restore(enabled[opt]) end
            enabled[opt]=nil
            if opt.travel then s.expedition=nil end
            return true
        end
        if enabled[opt] then return true end
        local changes={}
        local ok,ready=pcall(accelerate,opt,changes)
        if not ok or not ready then
            restore(changes)
            if not ok then print("[Workshop] "..tostring(ready).."\n") end
            return false
        end
        enabled[opt]=changes
        if opt.travel then s.expedition=changes.map end
        return true
    end
    local function all()
        for _,opt in ipairs(instantOptions) do
            if not enabled[opt] then return false end
        end
        return true
    end
    rows[1]={label="Instant Everything",switch=true,get=all,set=function(on)
        local count=0
        for _,opt in ipairs(instantOptions) do
            if set(opt,on) then count=count+1 end
        end
        if not on then return "Instant mode off. Previous timings restored." end
        if count<#instantOptions then
            return count.." / "..#instantOptions.." active. Check the instant package and available machines."
        end
        return "All active. Close the menu to claim your current expedition."
    end}
    for _,opt in ipairs(instantOptions) do
        rows[#rows+1]={label=opt.label,switch=true,
            get=function() return enabled[opt]~=nil end,
            set=function(on)
                if not set(opt,on) then return "Unavailable. Check the instant package and the machine." end
            end}
    end
end

local function finishExpedition(s)
    local m=s.expedition
    if not m then return end
    if not valid(m) then s.expedition=nil return end
    if not m.CurentMove or m.IsRevard then return end
    -- Only change the deadline. The game calculates the rewards
    -- and the player still collects them manually.
    m.RevardDay=m.CurentDay
    m.RevardTime=m.CurentTime
    m["ChecAdd Reward"](m)
end

local WALKING,FLYING=1,5
local DEFAULT_FLIGHT_SPEED=450

-- Sweep the entire character capsule downward. A single ray can miss
-- shoulders that still intersect a wall or ceiling.
local function landing(h,flight)
    local c=h.CapsuleComponent
    local system=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    if not valid(c) or not valid(system) then return end
    local v=h:K2_GetActorLocation()
    local radius=math.max(flight.radius,c:GetScaledCapsuleRadius())
    local half=math.max(flight.half,c:GetScaledCapsuleHalfHeight())
    local function sweep(z)
        local hit={}
        local found=system:CapsuleTraceSingleByProfile(h,{X=v.X,Y=v.Y,Z=z},
            {X=v.X,Y=v.Y,Z=v.Z-50000},radius,half,FName("Pawn"),false,{},0,hit,true,{},{},0)
        if found and hit.ImpactNormal.Z>=flight.move.WalkableFloorZ then return hit end
    end
    local hit=sweep(v.Z)
    -- The shop floor is above street level. Allow one step up,
    -- then check that the capsule fits at its new height.
    if hit and hit.Distance<=0 and hit.PenetrationDepth<=flight.move.MaxStepHeight then
        hit=sweep(v.Z+hit.PenetrationDepth+2)
    end
    if not hit or hit.Distance<=0 or hit.PenetrationDepth>0 then return end
    return {X=v.X,Y=v.Y,Z=hit.Location.Z+math.min(2,hit.Distance)}
end

function Stats.stopFlight(s,home)
    local f,h=s.flight,s.hero
    if not f then return end
    if not valid(h) then s.flight=nil return end
    local move=f.move
    local target
    if valid(move) then
        move:StopMovementImmediately()
        if not home then target=landing(h,f) end
    end
    if target and not h:K2_SetActorLocation(target,false,{},true) then target=nil end
    if not target then h:K2_SetActorLocation(f.origin,false,{},true) end
    h:SetActorEnableCollision(true)
    if valid(move) then
        move.MaxFlySpeed=f.speed
        move.BrakingDecelerationFlying=f.brake
        move:SetMovementMode(WALKING,0)
    end
    s.flight=nil
    if target then return "Noclip off. Landed on the surface below." end
    if home then return "Noclip off. Returned to the starting point." end
    return "No safe landing spot. Returned to the starting point."
end

local function startFlight(s)
    if s.flight then return end
    local h=s.hero
    local move,c=h.CharacterMovement,h.CapsuleComponent
    if not valid(move) or not valid(c) or move.MovementMode~=WALKING
       or not h:GetActorEnableCollision() or h:IsMoveInputIgnored() then
        return "Enable Noclip while standing on the ground."
    end
    local v=h:K2_GetActorLocation()
    s.flight={origin={X=v.X,Y=v.Y,Z=v.Z},move=move,speed=move.MaxFlySpeed,
        brake=move.BrakingDecelerationFlying,radius=c:GetScaledCapsuleRadius(),
        half=c:GetScaledCapsuleHalfHeight(),up={KeyName=FName("SpaceBar")},down={KeyName=FName("C")}}
    move:StopMovementImmediately()
    h:SetActorEnableCollision(false)
    move:SetMovementMode(FLYING,0)
    move.MaxFlySpeed=s.flySpeed
    move.BrakingDecelerationFlying=6000
    if move.MovementMode~=FLYING or h:GetActorEnableCollision() then
        Stats.stopFlight(s,true)
        return "Could not enable Noclip. Movement restored."
    end
    return "Noclip on. Use WASD to move, Space to rise and C to descend."
end

-- Unreal handles WASD and acceleration. Only add vertical input.
function Stats.fly(s,game)
    local h,f=s.hero,s.flight
    if not f or not valid(h) then return end
    local pc=h.Controller
    if not valid(f.move) or f.move.MovementMode~=FLYING or h:GetActorEnableCollision() then
        Stats.stopFlight(s,true)
        return
    end
    if not valid(pc) or pc.bShowMouseCursor or game:IsGamePaused(h) or h:IsMoveInputIgnored() then return end
    local dir=(pc:IsInputKeyDown(f.up) and 1 or 0)-(pc:IsInputKeyDown(f.down) and 1 or 0)
    if dir~=0 then h:AddMovementInput({X=0,Y=0,Z=1},dir,false) end
end

function Stats.new(h)
    local s = { hero=h, balance={}, walk=300, sprint=600, flySpeed=DEFAULT_FLIGHT_SPEED, pages={} }
    local body, level, perk, move = h.StatHumen, h.Statleval, h.ManagerPerk, h.CharacterMovement
    local gm = h["As GM Hero"]
    local sky = FindFirstOf("Ultra_Dynamic_Sky_C")
    local gameplay = StaticFindObject("/Script/Engine.Default__GameplayStatics")
    local page
    local function group(title, description)
        page = {title=title, description=description, rows={}}
        table.insert(s.pages, page)
    end
    local function row(label, get, set, min, max, step, suffix)
        local item = {label=label, get=get, set=set, min=min, max=max, step=step, suffix=suffix or ""}
        table.insert(page.rows, item)
        return item
    end
    local function number(label,obj,key,lo,hi,step,after,suffix)
        return row(label, function() return round(obj[key]) end,
            function(v)
                obj[key]=v
                if after then after() end
            end, lo, hi, step, suffix)
    end
    local function toggle(label, key, after)
        local r = row(label, function() return s[key] == true end, function(on)
            s[key] = on
            if after then after(on) end
        end)
        r.switch = true
    end
    local function action(label, button, run)
        local r = row(label, nil, run)
        r.button = button
    end

    group("Wallet", "Click a value to edit it. Balances are saved with your game.")
    local function balances()
        trackBalances(s)
        updateMoney(h)
    end
    number("Money",h,"Money",0,99999999,1000,balances)
    number("Scrap",h,"Scrap",0,999999,100,balances)
    number("Candy",h,"Candy",0,99999,10,balances)
    toggle("Prevent balances from decreasing","wallet",function() trackBalances(s) end)
    action("Top up and lock balances","Top up & lock",function()
        h.Money, h.Scrap, h.Candy = math.max(h.Money,999999), math.max(h.Scrap,9999), math.max(h.Candy,999)
        s.wallet = true
        balances()
    end)
    action("Cash bonus","Add 10,000",function()
        h.Money = math.max(h.Money,math.min(99999999,h.Money+10000))
        balances()
    end)

    group("Vitals", "The game may recalculate maximum values when your perks change.")
    local function bodyRow(label,field,maximum,lock,drain)
        local prior
        local function hold(on)
            if on then
                if not prior then prior=body[drain] end
                body[drain]=0
                body[field]=body[maximum]
            elseif prior then
                if body[drain]==0 then body[drain]=prior end
                prior=nil
            end
        end
        number(label,body,field,1,function() return math.floor(body[maximum]) end,5,function()
            s[lock]=false
            hold(false)
        end)
        number("Maximum "..label:lower(),body,maximum,100,500,10,function()
            body[field]=math.min(body[field],body[maximum])
            if s[lock] then body[field]=body[maximum] end
        end)
        toggle(label.." always full",lock,hold)
    end
    bodyRow("Energy","Energy","Max Energy","energy","EnergyMinus")
    bodyRow("Fullness","Hangry","Max Hangry","food","HungryMinus")
    action("Energy and fullness","Refill both",function() refill(s) end)

    group("Level & perks", "Level up through the XP system. Spend spins in the game's perk menu.")
    action("Character level","Gain 1 level",function()
        local before = level.Current_Leval
        if before >= 100 or level.Max_XP <= 0 then return "Level limit reached." end
        level:CE_Add_Xp(math.max(1,level.Max_XP-level.Current_XP),false)
        return "Level "..before.."  >  "..level.Current_Leval..". The game determines your rewards."
    end)
    page.rows[1].detail = function() return "Character level    "..level.Current_Leval end
    number("Current XP",level,"Current_XP",0,function() return math.max(0,level.Max_XP-1) end,100,
        function() h:CE_UPdateXP() end)
    page.rows[2].detail = function() return "Current XP    / "..level.Max_XP end
    number("Perk spins",perk,"Spin",0,999,1,function() h.MyHUD:CE_VisualSpin(perk.Spin) end)
    number("Rerolls",perk,"Reroll",0,99,1)
    action("Prepare to level up","1 XP to go",function()
        level.Current_XP=math.max(0,level.Max_XP-1)
        h:CE_UPdateXP()
    end)

    group("Tools","Adjust tool counts and durability. Maximum durability is 100%.")
    for _,tool in ipairs(tools) do
        number(tool[1].."   /   quantity",h,tool[2],1,99,1,function() updateTools(h) end)
        number(tool[1].."   /   durability",h,tool[3],1,100,10,function()
            s.durable=false
            updateTools(h)
        end,"%")
    end
    toggle("Keep tools at full durability","durable",function(on) if on then repair(h) end end)

    group("Movement", "Noclip    /    WASD to move, Space to rise, C to descend. Turn off before saving.")
    local function speed(label,key,lo,hi)
        number(label,s,key,lo,hi,25,function()
            if valid(move) then
                local current = move.MaxWalkSpeed
                if current == 300 or current == 600 or current == s.lastSpeed then
                    if current ~= s.lastSpeed then s.running = current == 600 end
                    move.MaxWalkSpeed = s.running and s.sprint or s.walk
                    s.lastSpeed = move.MaxWalkSpeed
                end
            end
        end)
    end
    speed("Walk speed","walk",150,550)
    speed("Sprint speed","sprint",600,1500)
    number("Jump strength",move,"JumpZVelocity",300,850,20)
    number("Interaction range",h,"DistanceInterect",150,500,25)
    number("Item drop range",h,"DistanceDrop",150,500,25)
    action("Movement settings","Reset defaults",function()
        local notice=Stats.stopFlight(s,false)
        s.flySpeed=DEFAULT_FLIGHT_SPEED
        s.walk,s.sprint=300,600
        if move.MaxWalkSpeed == s.lastSpeed then move.MaxWalkSpeed = s.running and 600 or 300 end
        s.lastSpeed=nil
        move.JumpZVelocity,h.DistanceInterect,h.DistanceDrop=420,200,250
        return notice
    end)
    local noclip=row("Noclip",function() return s.flight~=nil end,function(on)
        if on then return startFlight(s) end
        return Stats.stopFlight(s,false)
    end)
    noclip.switch=true
    number("Flight speed",s,"flySpeed",100,1500,50,function()
        if s.flight then move.MaxFlySpeed=s.flySpeed end
    end)
    action("Noclip starting point","Return",function()
        if not s.flight then return "The starting point is recorded when you enable Noclip." end
        return Stats.stopFlight(s,true)
    end)

    group("Shop & time", "Adjust the clock without skipping days or changing quest progress.")
    if valid(gm) then
        row("Shop reputation",function() return gm.Reputation end,function(v)
            local diff = v-gm.Reputation
            if diff~=0 then gm:CE_SetAIReputation(diff>0,math.abs(diff)) end
            gm:CE_UpdateProcent()
        end,0,100,5,"%")
        action("Cleanliness penalty", "Clear penalty",function()
            gm.MusorAi=0
            gm:CE_UpdateProcent()
            return "Trash penalty cleared. Trash remains in the world."
        end)
    end
    if valid(sky) then
        number("Day length",sky,"Day Length",5,120,1,nil," min")
        number("Night length",sky,"Night Length",5,120,1,nil," min")
        local freeze = row("Freeze clock",function() return not sky["Animate Time of Day"] end,
            function(on) sky["Animate Time of Day"] = not on end)
        freeze.switch = true
    end
    row("Game speed",function() return round(gameplay:GetGlobalTimeDilation(h)*100) end,
        function(v) gameplay:SetGlobalTimeDilation(h,v/100) end,50,200,25,"%")
    action("Game speed and clock","Reset defaults",function()
        gameplay:SetGlobalTimeDilation(h,1)
        if valid(sky) then
            local game=FindFirstOf("BaseGameInstans_C")
            sky["Animate Time of Day"]=true
            sky["Day Length"]=valid(game) and game.TimeD or 16
            sky["Night Length"]=valid(game) and game.TimeN or 12
        end
    end)
    local station
    local function workbench()
        if not valid(station) then station=FindFirstOf("TableCraft_C") end
        if valid(station) then return station end
    end
    group("Instant", "Materials are still required. Active expeditions finish when you close the menu.")
    instantRows(s,page.rows)
    group("Glow", "Highlight unclaimed items. Distance markers are visible through walls.")
    Glow.setup(s,page)
    group("Spawn Item", "The Box accepts parts. Choose In front to place any item in the world.")
    Spawn.rows(page.rows,h,parts,function()
        local t=workbench()
        if t then return partCatalog(t,1,#parts) end
    end)
    group("Parts", "Each click adds one of each part to the Box, including parts you already own.")
    inventoryRows(page.rows,h,workbench)
    group("Blueprints", "Unlock all blueprints or a single category. Changes are saved with this slot.")
    blueprintRows(page.rows,workbench)
    return s
end

function Stats.bounds(r)
    local max = type(r.max)=="function" and r.max() or r.max
    return r.min,max
end

function Stats.apply(r,value)
    if r.button then return r.set() end
    if r.switch or r.choice or r.search then return r.set(value) end
    local lo,hi=Stats.bounds(r)
    return r.set(clamp(round(value),lo,hi))
end

function Stats.update(s)
    Glow.tick(s)
    finishExpedition(s)
    local h=s.hero
    if s.wallet then
        local dirty=false
        for _,k in ipairs(resources) do
            if h[k]<s.balance[k] then
                h[k]=s.balance[k]
                dirty=true
            else
                s.balance[k]=h[k]
            end
        end
        if dirty then updateMoney(h) end
    end
    if s.durable then
        for _,t in ipairs(tools) do
            if h[t[2]]>0 and h[t[3]]<100 then repair(h) break end
        end
    end
    if s.energy then h.StatHumen.EnergyMinus=0 h.StatHumen.Energy = h.StatHumen["Max Energy"] end
    if s.food then h.StatHumen.HungryMinus=0 h.StatHumen.Hangry = h.StatHumen["Max Hangry"] end
    if s.walk~=300 or s.sprint~=600 then
        local move=h.CharacterMovement
        local current=move.MaxWalkSpeed
        if current==300 or current==600 then
            s.running=current==600
            s.lastSpeed=s.running and s.sprint or s.walk
            if current~=s.lastSpeed then move.MaxWalkSpeed=s.lastSpeed end
        end
    end
end

return Stats
