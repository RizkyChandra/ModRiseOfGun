-- Workshop | F8 menu for Rise of Gun 6.5.2 / UE4SS 4
local Stats = require("stats")
local Glow = require("glow")
local session, ui
local page, selected = 1, 1
local layout, input, game
local draft, message, undoSearch, replaceSearch
local W,H,SIDE = 1300,882,304
local TAB_Y,TAB_STEP,TAB_H = 137,52,46
local function valid(o) return o and o:IsValid() end
local function color(hex,alpha)
    local function channel(i) return (tonumber(hex:sub(i,i+1),16)/255)^2.2 end
    return {R=channel(1),G=channel(3),B=channel(5),A=alpha or 1}
end
local C={
    veil=color("040708",0.54), bg=color("151D21"), side=color("10171A"),
    line=color("2D393E"), dim=color("94ABB1"), white=color("EDF4F3"),
    dark=color("11191A"), panel=color("202B30"), focus=color("2B3E3E"),
    field=color("101719"), active=color("C4EE89"), soft=color("97D1C3"),
    muted=color("6F888F"), hover=color("3C5054")
}
local function log(text) print("[Workshop] "..tostring(text).."\n") end
local function fmt(n)
    local v=tostring(math.floor(n))
    return v:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end
local function row() return session.pages[page].rows[selected] end
local function setText(t,s)
    if t.last~=s then
        t.o:SetText(FText(s))
        t.last=s
    end
end
local function tint(t,c)
    if t.color==c then return end
    if t.label then
        t.o:SetColorAndOpacity({SpecifiedColor=c,ColorUseRule=0})
    else
        t.o:SetColorAndOpacity(c)
    end
    t.color=c
end
local function visible(t,state)
    if t.shown~=state then
        t.o:SetVisibility(state and 0 or 1)
        t.shown=state
    end
end
local function make(kind,parent,x,y,w,h,z)
    local cls=StaticFindObject("/Script/UMG."..kind)
    local o=StaticConstructObject(cls,ui.tree,0,0,0,nil,false,false,nil)
    local slot=parent:AddChildToCanvas(o)
    slot:SetPosition({X=x,Y=y})
    slot:SetSize({X=w,Y=h})
    slot:SetZOrder(z or 1)
    return {o=o, slot=slot, shown=true}
end
local function box(x,y,w,h,c)
    local t=make("Image",ui.canvas.o,x,y,w,h,1)
    tint(t,c)
    return t
end
local function label(x,y,w,size,text,c,center,regular)
    local t=make("TextBlock",ui.canvas.o,x,y,w,size*2+6,3)
    t.label=true
    local font=t.o.Font
    font.Size=size
    if regular then font.TypefaceFontName=FName("Regular") end
    t.o:SetFont(font)
    if center then t.o:SetJustification(1) end
    tint(t,c)
    setText(t,text)
    return t
end
local function frame()
    local size=layout:GetViewportSize(session.hero)
    local scale=layout:GetViewportScale(session.hero)
    local w,h=size.X/scale,size.Y/scale
    local factor=math.min(1,(w-32)/W,(h-32)/H)
    ui.x,ui.y,ui.factor=(w-W*factor)/2,(h-H*factor)/2,factor
    ui.canvas.slot:SetPosition({X=ui.x,Y=ui.y})
    ui.canvas.o:SetRenderTransformPivot({X=0,Y=0})
    ui.canvas.o:SetRenderScale({X=factor,Y=factor})
    ui.scale,ui.w,ui.h=scale,w,h
    ui.shade.slot:SetSize({X=w,Y=h})
end

local function draw()
    local tree=session.hero.MyHUD.WidgetTree
    ui.tree=tree
    local root=tree.RootWidget
    ui.shade=make("Image",root,0,0,1,1,10000)
    tint(ui.shade,C.veil)
    ui.canvas=make("CanvasPanel",root,0,0,W,H,10001)
    frame()
    box(0,0,W,H,C.bg)
    box(0,0,SIDE,H,C.side)
    box(0,0,SIDE,5,C.active)
    box(SIDE,0,W-SIDE,5,C.line)
    -- Draw the three bars directly in UMG.
    for i=0,2 do box(35+12*i,57-8*i,7,15+i*8,C.active) end
    label(83,36,218,23,"WORKSHOP",C.white)
    label(35,92,250,15,"RISE OF GUN    /    6.5.2",C.dim)
    ui.tabs={}
    for i,p in ipairs(session.pages) do
        local top=TAB_Y+(i-1)*TAB_STEP
        ui.tabs[i]={
            bg=box(16,top,272,TAB_H,C.side),
            bar=box(16,top,5,TAB_H,C.side),
            num=label(35,top+10,45,16,string.format("%02d",i),C.muted),
            title=label(81,top+7,206,20,p.title,C.white)
        }
    end
    box(35,H-161,230,2,C.line)
    ui.lvl=label(35,H-135,240,19,"",C.white)
    label(35,H-94,240,16,"Game paused",C.soft,false,true)
    label(35,H-56,250,15,"F8   /   Close menu",C.dim)
    ui.title=label(345,27,790,31,"",C.white)
    ui.desc=label(346,87,920,16,"",C.dim,false,true)
    ui.quit=box(W-105,31,68,48,C.panel)
    label(W-105,39,68,20,"X",C.white,true)
    ui.rows={}
    for i=1,9 do
        local y=139+(i-1)*68
        ui.rows[i]={
            y=y,bg=box(342,y,920,60,C.panel),edge=box(342,y,4,60,C.panel),
            name=label(365,y+13,505,20,"",C.white,false,true),
            field=box(945,y+7,244,46,C.field),
            value=label(945,y+12,244,20,"",C.active,true),
            minus=box(883,y+7,52,46,C.line),plus=box(1199,y+7,52,46,C.line),
            minusTxt=label(883,y+8,52,23,"-",C.white,true),
            plusTxt=label(1199,y+8,52,23,"+",C.white,true)
        }
    end
    box(342,770,920,2,C.line)
    ui.hint=label(345,792,915,17,"",C.active)
    ui.keys=label(345,835,925,15,"PgUp / PgDn    Tabs       Arrows    Select & adjust       Enter    Apply       Esc    Cancel",C.dim,false,true)
end

local function paint()
    local p=session.pages[page]
    setText(ui.title,p.title)
    setText(ui.desc,p.description)
    setText(ui.lvl,"Level  "..session.hero.Statleval.Current_Leval)
    tint(ui.quit,ui.hover=="quit" and C.hover or C.panel)
    for i,t in ipairs(ui.tabs) do
        local active=page==i
        local bg=active and C.focus or (ui.hover=="tab"..i and C.panel or C.side)
        tint(t.bg,bg)
        tint(t.bar,active and C.active or bg)
        tint(t.title,active and C.active or C.white)
        tint(t.num,active and C.soft or C.muted)
    end
    for i,t in ipairs(ui.rows) do
        local r=p.rows[i]
        local show=r~=nil
        local adjustable=show and (r.step~=nil or r.choice) or false
        for _,widget in ipairs({t.bg,t.edge,t.name,t.field,t.value}) do visible(widget,show) end
        for _,widget in ipairs({t.minus,t.minusTxt,t.plus,t.plusTxt}) do visible(widget,adjustable) end
        if show then
            local chosen=selected==i
            local editing=chosen and draft~=nil
            local hot=ui.hover=="value"..i
            local bg=chosen and C.focus or C.panel
            tint(t.bg,bg)
            tint(t.edge,chosen and C.active or bg)
            local name,button=r.label,nil
            if r.detail then name,button=r.detail() end
            setText(t.name,name)
            local v=r.get and r.get()
            local text
            if r.button then text=button or r.button
            elseif r.switch then text=v and "ON" or "OFF"
            elseif r.choice then text=button or v
            elseif r.search then
                text=editing and draft or v
                if #text>13 then text="..."..text:sub(-10) end
                if editing then text=text.."|" elseif text=="" then text="Type here" end
            elseif editing then text=draft.."|"
            else text=fmt(v)..r.suffix end
            setText(t.value,text)
            local bright=editing or (r.switch and v)
            tint(t.field,bright and C.active or (hot and C.hover or (r.button and C.line or C.field)))
            tint(t.value,bright and C.dark or (r.switch and C.dim or (r.button and C.soft or C.active)))
            tint(t.minus,ui.hover=="minus"..i and C.hover or C.line)
            tint(t.plus,ui.hover=="plus"..i and C.hover or C.line)
            setText(t.minusTxt,r.choice and "<" or "-")
            setText(t.plusTxt,r.choice and ">" or "+")
        end
    end
    local r=row()
    local hint=message
    if not hint then
        if r.switch then hint="Click or press Enter to toggle this setting."
        elseif r.search then hint="Search by name, code or ID (Red Dot, P01, 61).     Enter   Done     Esc   Cancel"
        elseif r.choice then hint="Click < or > to cycle through options. Press Enter for the next option."
        elseif r.button then hint="Click the button or press Enter to run this action."
        else
            local lo,hi=Stats.bounds(r)
            hint=(draft and "Type a number and press Enter" or "Click the value or type a number")..
                "     /     "..fmt(lo).." - "..fmt(hi).."     /     Step "..fmt(r.step)
        end
    end
    setText(ui.hint,hint)
end

local function close()
    local old=ui
    ui,draft,message,undoSearch,replaceSearch=nil,nil,nil,nil,nil
    if not old then return end
    local h=session.hero
    if valid(h) and valid(h.Controller) then
        h.Controller.bShowMouseCursor=false
        pcall(function() input:SetInputMode_GameOnly(h.Controller) end)
        if old.paused then pcall(function() game:SetGamePaused(h,false) end) end
    end
    for _,t in pairs({old.canvas,old.shade}) do
        if valid(t.o) then t.o:RemoveFromParent() end
    end
end

local function endSession()
    if session then
        local ok,err=pcall(Glow.clear,session)
        if not ok then log(err) end
    end
    if session and session.flight then
        local ok,err=pcall(Stats.stopFlight,session,true)
        if not ok then log(err) end
    end
    session=nil
end

local function open()
    local h=FindFirstOf("CH_Hero_C")
    if not valid(h) or not valid(h.Controller) or not valid(h.MyHUD) or
       not h.MyHUD:IsInViewport() or h.Controller.bShowMouseCursor then return end
    game=StaticFindObject("/Script/Engine.Default__GameplayStatics")
    if game:IsGamePaused(h) then return end
    layout=StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
    input=StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    if not session or not valid(session.hero) or session.hero:GetAddress()~=h:GetAddress() then
        endSession()
        session=Stats.new(h)
        page,selected=1,1
    end
    Glow.hide(session)
    local p=session.pages[page]
    if p.onOpen then p.onOpen() end
    ui={}
    draw()
    paint()
    ui.paused=game:SetGamePaused(h,true)
    h.Controller.bShowMouseCursor=true
    input:SetInputMode_UIOnlyEx(h.Controller,nil,0)
end

local function navigate(i)
    page,selected=(i-1)%#session.pages+1,1
    local p=session.pages[page]
    if p.onOpen then p.onOpen() end
    message,draft=nil,nil
end
local function safe(fn)
    local ok,err=pcall(fn)
    if not ok then
        log(err)
        pcall(close)
        endSession()
    end
end
local function apply(v)
    local r=row()
    local before=session.flight
    message=Stats.apply(r,v)
    local g=session.glow
    if not g.drawing and g.labels and (g.enabled[1] or g.enabled[2]) then
        g.drawing=true
        LoopInGameThreadWithDelay(16,function()
            if not session or session.glow~=g or not g.labels or not (g.enabled[1] or g.enabled[2]) then
                g.drawing=false
                return true
            end
            if not ui then safe(function() Glow.draw(session,layout,game) end) end
        end)
    end
    if not before and session.flight then
        local flight=session.flight
        LoopInGameThreadWithDelay(8,function()
            if not session or session.flight~=flight then return true end
            if not ui then safe(function() Stats.fly(session,game) end) end
        end)
    end
    if not message then
        if r.button then message=r.label.."   /   Done"
        elseif r.switch then message=r.label.."   /   "..(r.get() and "On" or "Off")
        elseif r.step then message=r.label.."   /   "..fmt(r.get())..r.suffix end
    end
    draft=nil
end
local function enter()
    local r=row()
    if r.switch then apply(not r.get())
    elseif r.button then apply()
    elseif r.choice then apply(1)
    elseif r.search then
        if draft then draft=nil
        else undoSearch,replaceSearch,draft=r.undo(),true,r.get() end
    elseif draft==nil then draft=""
    elseif draft=="" then draft=nil
    else
        local lo,hi=Stats.bounds(r)
        local v=tonumber(draft)
        if v<lo or v>hi then message="Enter a number between "..fmt(lo).." and "..fmt(hi).."."
        else apply(v) end
    end
end
local function step(sign)
    local r=row()
    if r.switch then apply(sign==1)
    elseif r.choice then apply(sign)
    elseif r.step then apply((tonumber(draft) or r.get())+sign*r.step) end
end
local function point()
    local xy=layout:GetMousePositionOnViewport(session.hero)
    local x,y=(xy.X-ui.x)/ui.factor,(xy.Y-ui.y)/ui.factor
    if x<0 or y<0 or x>W or y>H then return end
    if x>=W-105 and x<W-37 and y>=31 and y<=79 then return "quit" end
    if x>=16 and x<=288 and y>=TAB_Y and (y-TAB_Y)%TAB_STEP<=TAB_H then
        local i=math.floor((y-TAB_Y)/TAB_STEP)+1
        if session.pages[i] then return "tab",i end
    end
    if x>=342 and x<=1262 and y>=139 and (y-139)%68<=60 then
        local i=math.floor((y-139)/68)+1
        local r=session.pages[page].rows[i]
        if not r then return end
        if x>=945 and x<=1189 then return "value",i end
        if r.step or r.choice then
            if x>=883 and x<=935 then return "minus",i end
            if x>=1199 and x<=1251 then return "plus",i end
        end
        return "label",i
    end
end
local function click()
    local kind,i=point()
    if kind=="quit" then close()
    elseif kind=="tab" then navigate(i)
    elseif i then
        if i~=selected then draft=nil end
        selected=i
        if kind=="minus" then step(-1)
        elseif kind=="plus" then step(1)
        elseif kind=="value" then enter()
        else draft=nil end
    end
end
local function key(k)
    if k=="menu" then
        if ui then close() else open() end
        return
    end
    if not ui then return end
    message=nil
    if k=="cancel" then
        if draft~=nil then
            if row().search and undoSearch then undoSearch() end
            draft=nil
        else close() end
    elseif k=="mouse" then click()
    elseif k=="next" then navigate(page+1)
    elseif k=="prev" then navigate(page-1)
    elseif k=="up" or k=="down" then
        selected=(selected-1+(k=="up" and -1 or 1))%#session.pages[page].rows+1
        draft=nil
    elseif k=="left" or k=="right" then step(k=="left" and -1 or 1)
    elseif k=="enter" then enter()
    elseif row().search and (k=="back" or type(k)=="number" or #k==1) then
        if not draft then
            undoSearch,replaceSearch,draft=row().undo(),true,row().get()
        end
        if replaceSearch and k~="back" then draft="" end
        replaceSearch=false
        if k=="back" then draft=draft:sub(1,-2)
        elseif #draft<32 then draft=draft..k end
        Stats.apply(row(),draft)
    elseif k=="back" and draft then draft=draft:sub(1,-2)
    elseif type(k)=="number" and row().step then
        if not draft or #draft<8 then draft=(draft or "")..k end
    end
    if ui then paint() end
end
local function bind(code,k)
    RegisterKeyBind(code,function()
        if k=="menu" or (ui and (type(k)~="string" or #k~=1 or row().search)) then
            ExecuteInGameThread(function() safe(function() key(k) end) end)
        end
    end)
end
for name,action in pairs({
    F8="menu", ESCAPE="cancel", RETURN="enter", BACKSPACE="back", TAB="next",
    UP_ARROW="up",DOWN_ARROW="down",LEFT_ARROW="left",RIGHT_ARROW="right",
    PAGE_UP="prev",PAGE_DOWN="next",LEFT_MOUSE_BUTTON="mouse",
}) do bind(Key[name],action) end
for i=65,90 do bind(Key[string.char(i)],string.char(i+32)) end
bind(Key.SPACE," ")
bind(0xBD,"-")
bind(0xBE,".")
for i,name in ipairs({"ZERO","ONE","TWO","THREE","FOUR","FIVE","SIX","SEVEN","EIGHT","NINE"}) do
    bind(Key[name],i-1)
    bind(Key["NUM_"..name],i-1)
end
local function tick()
    if not session then return end
    local h=session.hero
    if not valid(h) or not valid(h.Controller) or not valid(h.MyHUD) then
        if ui then close() end
        endSession()
    elseif ui then
        if not h.MyHUD:IsInViewport() then close() return end
        local viewport=layout:GetViewportSize(h)
        if math.abs(viewport.X-ui.w*ui.scale)>1 or math.abs(viewport.Y-ui.h*ui.scale)>1 then frame() end
        local kind,i=point()
        local hover=kind and (kind..(i or "")) or nil
        if hover~=ui.hover then ui.hover=hover paint() end
    else
        Stats.update(session)
    end
end
LoopInGameThreadWithDelay(100,function() safe(tick) end)
log("Menu ready. Press F8 in game.")
