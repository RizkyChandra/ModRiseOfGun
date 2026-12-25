-- Only spawn classes in the game catalog. Never use search input
-- as an object name or file path.
local Spawn = {}
local nameField="NameDetal_10_04FB4A3A424101FAA2A08596C60688BB"
local colors={"0 - Gray","1 - Green","2 - Blue","3 - Purple","4 - Red","5 - Gold"}
local extras={
    {"M01","Ammo/BaseAmmo9mm"}, {"M02","Ammo/BaseAmmo45"},
    {"M03","Ammo/BaseAmmo556"}, {"M04","Ammo/BaseAmmo762"},
    {"M05","Ammo/BaseAmmo12g"}, {"M06","Ammo/BaseAmmo12-2"},
    {"S01","WaterBotl",{"Water Bottle","water","bottle","water jug","drinking water","bottled water","bottle of water","cooler bottle"}},
    {"S02","SnecBox",{"Food Box","box food","food","snacks","box of food","food crate","snack box"}},
}
local function valid(o) return o and o:IsValid() end
-- The game spells UndeadCannon with a Cyrillic C.
local function normalize(text) return (text:gsub("С","C"):lower():gsub("[^a-z0-9]","")) end
local supplyCodes={}
for _,extra in ipairs(extras) do
    for _,name in ipairs(extra[3] or {}) do supplyCodes[normalize(name)]=extra[1] end
end

-- Cache metadata only. Research can reorder the A/L recipe arrays.
local function catalog(classes,parts)
    local entries,groups={},{}
    for i,part in ipairs(parts) do groups[part[1]]=i end
    local function add(code,group,path,class,aliases)
        local obj=StaticFindObject(path..".Default__"..class)
        if not valid(obj) and not aliases then return false end
        local item={code=code,group=group,path=path.."."..class}
        if group<=#parts then
            item.name=obj.Setings[nameField]:ToString()
            item.id=tostring(obj.ID_Dital)
            item.rarity=obj.RarityType
        else
            item.name=valid(obj) and obj.Name:ToString() or aliases[1]
        end
        item.key=normalize(item.name).." "..normalize(class:sub(1,-3))
        for _,alias in ipairs(aliases or {}) do item.key=item.key.." "..normalize(alias) end
        entries[#entries+1]=item
        return true
    end
    for _,cls in ipairs(classes) do
        local path,class=cls:GetFullName():match(" (/Game/Blueprints/Item/.-)%.([^%.]+)$")
        local prefix=path and path:match("/Item/(%u)/")
        local n=class and tonumber(class:match("(%d+)_C$"))
        if not groups[prefix] or not n then return nil end
        if not add(string.format("%s%02d",prefix,n),groups[prefix],path,class) then return nil end
    end
    for _,extra in ipairs(extras) do
        local code,suffix=extra[1],extra[2]
        local path="/Game/Blueprints/Item/MovebalItem/"..suffix
        local class=suffix:match("([^/]+)$").."_C"
        local group=#parts+(code:sub(1,1)=="M" and 1 or 2)
        add(code,group,path,class,extra[3])
    end
    table.sort(entries,function(a,b)
        if a.group~=b.group then return a.group<b.group end
        return a.code<b.code
    end)
    return entries
end

-- Items do not fall automatically. Check the path and floor for every
-- item before spawning up to two rows of three actors each.
local function positions(h,count)
    local system=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    local base=StaticFindObject("/Game/Blueprints/Item/BaseItem.BaseItem_C")
    if not valid(system) or not valid(base) then return end
    local function hit(a,b)
        local out={}
        if system:LineTraceSingle(h,a,b,0,false,{},0,out,true,{},{},0) then return out end
    end
    local v,f=h:K2_GetActorLocation(),h:GetActorForwardVector()
    local origin={X=v.X,Y=v.Y,Z=v.Z}
    local list={}
    for index=0,count-1 do
        local line=math.floor(index/3)
        local width=math.min(3,count-3*line)
        local side=(index%3-(width-1)/2)*84
        local ahead=102+line*80
        local x,y=v.X+f.X*ahead-f.Y*side,v.Y+f.Y*ahead+f.X*side
        local top={X=x,Y=y,Z=v.Z}
        if hit(origin,top) then return end
        local floor=hit(top,{X=x,Y=y,Z=v.Z-180})
        if not floor or floor.ImpactNormal.Z<0.85 or floor.Distance<72 then return end
        local below=floor.Actor:get()
        if valid(below) and below:IsA(base) then return end
        list[#list+1]={X=x,Y=y,Z=floor.ImpactPoint.Z+1}
    end
    return list
end

local function deliver(h,item,count,front)
    if not front and not item.id then return "Ammo and supplies can only be placed in front of you." end
    local cls=StaticFindObject(item.path)
    if not valid(cls) and not item.id then cls=LoadAsset(item.path) end
    if not valid(cls) then return "Item not loaded. Reload this save slot." end
    local box,world,spots,rot
    if front then
        world=h:GetWorld()
        spots=positions(h,count)
        if not valid(world) or not spots then
            return "Space blocked. Face a clear, flat surface or reduce the quantity."
        end
        rot={Pitch=0,Yaw=h:K2_GetActorRotation().Yaw,Roll=0}
    else
        box=h.BoxInventory
        if not valid(box) then return "Box unavailable." end
    end
    local function send(i)
        if box then
            local before=#box.AllItem
            box:AddPart(cls)
            return #box.AllItem==before+1
        end
        local pos=spots[i]
        local o=world:SpawnActor(cls,pos,rot)
        if not valid(o) then return false end
        -- The pivot can be at the center or the bottom of the model.
        local center,extent={},{}
        o:GetActorBounds(true,center,extent,false)
        pos.Z=pos.Z+(o:K2_GetActorLocation().Z-center.Z+extent.Z)
        if not o:K2_SetActorLocation(pos,false,{},true) then
            o:K2_DestroyActor()
            return false
        end
        return true
    end
    for i=1,count do
        local ok,done=pcall(send,i)
        if not ok then print("[Workshop] "..tostring(done).."\n") end
        if not ok or not done then return "Stopped after "..(i-1).." of "..count..". Check the items." end
    end
    return count.." x "..item.name..(front and " placed in front of you. Close the menu and look down." or " added to the Box.")
end

function Spawn.rows(rows,h,parts,getClasses)
    local categories={"All"}
    for _,part in ipairs(parts) do table.insert(categories,part[2]) end
    table.insert(categories,"Ammo")
    table.insert(categories,"Supplies")
    local query,category,rarity,index="",0,-1,1
    local front,quantity=false,1
    local entries,results,complete
    local function filter()
        local q=normalize(query)
        local prefix,n=q:upper():match("^([CPBRADNGMS])(%d%d?)$")
        local code=supplyCodes[q] or (prefix and string.format("%s%02d",prefix,tonumber(n)))
        results={}
        for _,item in ipairs(entries) do
            if (category==0 or category==item.group) and (rarity==-1 or rarity==item.rarity)
               and (code==item.code or (not code and (q==item.id or item.key:find(q,1,true)))) then
                results[#results+1]=item
            end
        end
        index=1
        -- Prefer a numeric ID when the same digits also occur in an item name.
        for i,item in ipairs(results) do
            if item.id==q then index=i break end
        end
        if results[index] and not results[index].id then quantity=math.min(quantity,6) end
    end
    local function current()
        if not complete then
            local classes=getClasses()
            local loaded=classes and catalog(classes,parts)
            if loaded or not entries then
                complete=loaded~=nil
                entries=loaded or catalog({},parts)
                filter()
            end
        end
        return results[index]
    end
    local function update()
        if entries then filter() end
    end
    local function search(text)
        query=text
        local q=normalize(text)
        if supplyCodes[q] or q:match("^s0?[12]$") then
            if category~=#categories-1 then category=0 end
            rarity=-1
        end
        update()
    end
    rows[1]={label="Search by name or ID",search=true,get=function() return query end,set=search,
        undo=function()
            local old,group,tier,position,count=query,category,rarity,index,quantity
            return function()
                query,category,rarity=old,group,tier
                update()
                index,quantity=position,count
            end
        end}
    rows[2]={label="Category",choice=true,get=function() return categories[category+1] end,
        set=function(delta)
            category=(category+delta)%#categories
            if category>#parts then rarity=-1 end
            update()
        end}
    rows[3]={label="Rarity",choice=true,get=function() return colors[rarity+1] or "All" end,
        set=function(delta)
            if category>#parts then return "Ammo and supplies have no rarity." end
            rarity=(rarity+1+delta)%(#colors+1)-1
            update()
        end}
    rows[4]={label="Results",choice=true,detail=function()
        local item=current()
        if not item and not complete then return "Parts list not ready","-" end
        if not item then return "No results","0 / 0" end
        local id=item.id and "   /   ID "..item.id or ""
        return index.." / "..#results.."      "..item.name,item.code..id
    end,set=function(delta)
        if current() then
            index=(index-1+delta)%#results+1
            if not results[index].id then quantity=math.min(quantity,6) end
        end
    end}
    local function groundOnly()
        local item=results and results[index]
        return item and not item.id
    end
    local function limit() return (front or groundOnly()) and 6 or 99 end
    local function changeTarget()
        if groundOnly() then return "Ammo and supplies always appear in front of you." end
        front=not front
        if quantity>limit() then
            quantity=limit()
            return "Ground spawns are limited to 6 items. Quantity set to 6."
        end
    end
    rows[5]={label="Destination",choice=true,get=function() return (front or groundOnly()) and "In front" or "Box" end,
        set=changeTarget}
    rows[6]={label="Quantity",step=1,min=1,max=limit,suffix="",
        get=function() return quantity end,set=function(n) quantity=n end}
    rows[7]={label="Spawn",button="Spawn",detail=function()
        local item=current()
        if not item then return "Select an item first","-" end
        local color=colors[(item.rarity or -1)+1]
        local info=categories[item.group+1].."    /    "..(color or "Unrated")
        return info,"Spawn x "..quantity
    end,set=function()
        local item=current()
        if not item then return "No item selected. Try resetting the filters." end
        return deliver(h,item,quantity,front or not item.id)
    end}
    rows[8]={label="Search and filters",button="Reset",set=function()
        query,category,rarity="",0,-1
        update()
        return "Showing all items."
    end}
    rows[9]={label="Water Bottle and Food Box",button="Supplies",set=function()
        query,category,rarity="",#categories-1,-1
        update()
        return "Use the result arrows to choose Water Bottle or Food Box, then click Spawn."
    end}
end

return Spawn
