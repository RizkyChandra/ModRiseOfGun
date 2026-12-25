-- Rise of Gun 6.5.2 uses Custom Depth to outline items.
local Glow={}
local groups={
    {class="BaseClocetionsItem_C",field="StaticMesh",name="Collectibles",tag="Item",
        color={R=1,G=0.66,B=0.12,A=1}},
    {class="Caseta_C",field="cassette_cassette_B",name="Cassettes",tag="Tape",
        color={R=0.14,G=0.92,B=1,A=1}},
}
local function valid(o) return o and o:IsValid() end
local function available(o,m)
    -- Exclude shelf replicas. Collected actors may remain in the level
    -- with hidden meshes and collision disabled.
    return valid(o) and valid(m) and not o.bHidden and not m.bHiddenInGame
        and m:IsVisible() and o:GetActorEnableCollision() and m:GetCollisionEnabled()~=0
        and not valid(o:GetAttachParentActor())
end

local function hide(item)
    if item.tag and item.tag.shown and valid(item.tag.panel) then
        item.tag.panel:SetVisibility(1)
        item.tag.shown=false
    end
end
local function removeTag(item)
    if item.tag and valid(item.tag.panel) then item.tag.panel:RemoveFromParent() end
    item.tag=nil
end
local function release(item)
    removeTag(item)
    if item.changed and valid(item.mesh) then item.mesh:SetRenderCustomDepth(false) end
end

function Glow.clear(s)
    local g=s.glow
    if not g then return end
    for _,item in pairs(g.tracked) do release(item) end
    g.tracked={}
end
function Glow.hide(s)
    for _,item in pairs(s.glow.tracked) do hide(item) end
end

local function illuminate(item)
    if not item.mesh.bRenderCustomDepth then
        item.mesh:SetRenderCustomDepth(true)
        item.changed=true
    end
end

local function scan(g)
    local found={}
    for i,group in ipairs(groups) do
        local count=0
        for _,o in ipairs(FindAllOf(group.class) or {}) do
            local m=valid(o) and o[group.field]
            if available(o,m) then
                count=count+1
                if g.enabled[i] then
                    local id=m:GetAddress()
                    local item=g.tracked[id]
                    if not item or not valid(item.mesh) then
                        item={actor=o,mesh=m,group=group}
                        g.tracked[id]=item
                    end
                    local p=m:K2_GetComponentLocation()
                    item.pos={X=p.X,Y=p.Y,Z=p.Z}
                    found[id]=true
                    illuminate(item)
                    if not g.labels then removeTag(item) end
                end
            end
        end
        g.count[i]=count
    end
    for id,item in pairs(g.tracked) do
        if not found[id] then release(item) g.tracked[id]=nil end
    end
    g.nextScan=10
end

function Glow.setup(s,page)
    local g={enabled={false,false},count={0,0},tracked={},labels=true}
    s.glow=g
    local rows=page.rows
    page.onOpen=function() scan(g) end
    rows[1]={label="Glow All",switch=true,
        get=function() return g.enabled[1] and g.enabled[2] end,
        set=function(on)
            g.enabled[1],g.enabled[2]=on,on
            scan(g)
            if not on then return "All outlines and markers disabled." end
            return "Collectibles  "..g.count[1].."     /     Cassettes  "..g.count[2].."."
        end}
    for i,group in ipairs(groups) do
        rows[i+1]={label=group.name,switch=true,
            detail=function() return group.name.."     /     "..g.count[i].." left" end,
            get=function() return g.enabled[i] end,
            set=function(on) g.enabled[i]=on scan(g) end}
    end
    rows[4]={label="Distance markers",switch=true,get=function() return g.labels end,
        set=function(on)
            g.labels=on
            scan(g)
            if on then return "Gold marks collectibles. Blue marks cassettes. Turn on a highlight to see markers." end
            return "Markers off. The switches above still control item outlines."
        end}
end

-- Scan for actors about once per second. Refresh tracked meshes more
-- often because the game resets outlines when the crosshair moves.
function Glow.tick(s)
    local g=s.glow
    if not g.enabled[1] and not g.enabled[2] then return end
    g.nextScan=g.nextScan-1
    if g.nextScan<=0 then scan(g) return end
    for id,item in pairs(g.tracked) do
        if available(item.actor,item.mesh) then illuminate(item)
        else release(item) g.tracked[id]=nil end
    end
end

local width,height=134,33
local function widget(kind,tree,parent,x,y,w,h,z)
    local cls=StaticFindObject("/Script/UMG."..kind)
    local o=StaticConstructObject(cls,tree,0,0,0,nil,false,false,nil)
    local slot=parent:AddChildToCanvas(o)
    slot:SetSize({X=w,Y=h})
    slot:SetPosition({X=x,Y=y})
    slot:SetZOrder(z)
    return o,slot
end
local function marker(tree,group)
    local panel,slot=widget("CanvasPanel",tree,tree.RootWidget,0,0,width,height,9900)
    panel:SetVisibility(3)
    local bg=widget("Image",tree,panel,0,0,width,height,1)
    bg:SetColorAndOpacity({R=0.004,G=0.009,B=0.012,A=0.90})
    local bar=widget("Image",tree,panel,0,0,4,height,2)
    bar:SetColorAndOpacity(group.color)
    local label=widget("TextBlock",tree,panel,3,4,width-3,height-4,3)
    local font=label.Font
    font.Size=14
    label:SetFont(font)
    label:SetJustification(1)
    label:SetColorAndOpacity({SpecifiedColor=group.color,ColorUseRule=0})
    local stem,stemSlot=widget("Image",tree,panel,0,height,2,12,1)
    stem:SetColorAndOpacity(group.color)
    local dot,dotSlot=widget("Image",tree,panel,0,height+12,6,6,2)
    dot:SetColorAndOpacity(group.color)
    return {panel=panel,slot=slot,label=label,stem=stemSlot,dot=dotSlot,shown=true}
end

local function drawTag(tree,item,x,y,dx,length)
    if not item.tag or not valid(item.tag.panel) then item.tag=marker(tree,item.group) end
    local t=item.tag
    if not t.shown then t.panel:SetVisibility(3) t.shown=true end
    if item.meters~=t.meters then
        t.label:SetText(FText(item.group.tag.."   "..item.meters.." m"))
        t.meters=item.meters
    end
    if t.length~=length or t.dx~=dx then
        t.stem:SetPosition({X=dx-1,Y=height})
        t.stem:SetSize({X=2,Y=length})
        t.dot:SetPosition({X=dx-3,Y=height+length-3})
        t.length,t.dx=length,dx
    end
    if t.x~=x or t.y~=y then t.slot:SetPosition({X=x,Y=y}) t.x,t.y=x,y end
end

-- Projection returns pixels, while the canvas uses UMG coordinates.
-- Place nearby labels first to keep them closest to their targets.
function Glow.draw(s,layout,game)
    local h,g=s.hero,s.glow
    if not valid(h) or not valid(h.Controller) or not valid(h.MyHUD) then return end
    local pc=h.Controller
    if pc.bShowMouseCursor or not h.MyHUD:IsInViewport() or game:IsGamePaused(h) then
        Glow.hide(s)
        return
    end
    local viewport=layout:GetViewportSize(h)
    local scale=layout:GetViewportScale(h)
    if scale<=0 then return end
    local w,ht=viewport.X/scale,viewport.Y/scale
    local v=h:K2_GetActorLocation()
    local visible={}
    for _,item in pairs(g.tracked) do
        local p,screen=item.pos,{}
        local d=math.sqrt((p.X-v.X)^2+(p.Y-v.Y)^2+(p.Z-v.Z)^2)/100
        if d>2 and pc:ProjectWorldLocationToScreen(p,screen,true)
           and screen.X>0 and screen.X<viewport.X and screen.Y>0 and screen.Y<viewport.Y then
            item.x=math.floor(screen.X/scale+0.5)
            item.y=math.floor(screen.Y/scale+0.5)
            item.meters=math.floor(d+0.5)
            visible[#visible+1]=item
        else hide(item) end
    end
    table.sort(visible,function(a,b)
        if a.meters==b.meters then return a.x<b.x end
        return a.meters<b.meters
    end)
    local placed={}
    for _,item in ipairs(visible) do
        local x=math.max(4,math.min(w-width-4,item.x-width/2))
        local y=math.min(ht-height-4,item.y-height-17)
        for _=1,#placed do
            local old=y
            for _,b in ipairs(placed) do
                if math.abs(x-b.x)<width+4 and math.abs(y-b.y)<height+4 then y=b.y-height-4 end
            end
            if old==y then break end
        end
        if y>=3 then
            drawTag(h.MyHUD.WidgetTree,item,x,y,item.x-x,item.y-y-height)
            placed[#placed+1]={x=x,y=y}
        else hide(item) end
    end
end

return Glow
