local imgui=require('imgui')
local bit=require('bit')
local panel={width=554,height=426,percent=100}
local origin, hits, boxes, labels = nil, {}, {}, {}
local screen_w,screen_h=1920,1080
function panel.screen(w,h,ui)
    if w~=screen_w or h~=screen_h then
        screen_w,screen_h=w,h
        ui.dirty=true
    end
end
local plain = false
local mouse_x, mouse_y = -1, -1
local capture, drag
local colors
local function px(value)
    return math.floor(value * panel.percent / 100 + 0.5)
end

local function bounds(x, y, w, h)
    local left, top = px(x), px(y)
    return left, top, math.max(1,px(x+w)-left), math.max(1,px(y+h)-top)
end

local function inside(x, y, w, h)
    return mouse_x >= px(x) and mouse_x < px(x+w) and mouse_y >= px(y) and mouse_y < px(y+h)
end

function panel.clamp(book)
    local width,height=screen_w,screen_h
    panel.fit = math.max(1, math.floor(100 * math.min(width/panel.width,height/panel.height)))
    panel.percent = math.min(book.scale,panel.fit)
    book.x = math.max(0, math.min(book.x, width - px(panel.width)))
    book.y = math.max(0, math.min(book.y, height - px(panel.height)))
end


local function packed(c)
    if type(c)=='string' then c=colors[c] end
    return 4278190080+c[1]+c[2]*256+c[3]*65536
end
function panel.rect(x,y,w,h,color)
    if not plain then boxes[#boxes+1]={x,y,w,h,packed(color)} end
end
function panel.label(str,x,y,w,h,color,size,bold,align)
    labels[#labels+1]={str=str,x=x,y=y,w=w,h=h,color=packed(plain and color=='ink' and 'primary' or color or 'white'),
                      size=size or 10,bold=bold,align=align}
end
local flags=bit.bor(ImGuiWindowFlags_NoDecoration,ImGuiWindowFlags_NoInputs,
    ImGuiWindowFlags_NoSavedSettings,ImGuiWindowFlags_NoBackground,ImGuiWindowFlags_NoFocusOnAppearing)
local scale_font=imgui.SetWindowFontScale or function() end
local open={true}
function panel.render()
    if not origin then return end
    local x,y=origin.x,origin.y
    imgui.SetNextWindowPos({x,y},ImGuiCond_Always)
    imgui.SetNextWindowSize({px(panel.width),px(panel.height)},ImGuiCond_Always)
    if imgui.Begin('##TrustDeck',open,flags) then
        local dl=imgui.GetWindowDrawList()
        for _,r in ipairs(boxes) do
            dl:AddRectFilled({x+px(r[1]),y+px(r[2])},{x+px(r[1]+r[3]),y+px(r[2]+r[4])},r[5])
        end
        local base=imgui.GetFontSize()
        for _,item in ipairs(labels) do
            local l,t,w,h=bounds(item.x,item.y,item.w,item.h)
            scale_font(math.max(8,px(item.size*1.33))/base)
            local tw,th=imgui.CalcTextSize(item.str)
            if type(tw)~='number' then tw,th=tw.x,tw.y end
            th=th or imgui.GetFontSize()
            if tw>w then
                scale_font(imgui.GetFontSize()/base*w/tw)
                th,tw=th*w/tw,w
            end
            local dx=item.align=='center' and (w-tw)/2 or item.align=='right' and w-tw or 0
            local a,b=math.floor(x+l+dx),math.floor(y+t+(h-th)/2)
            if plain then dl:AddRectFilled({a-2,b-1},{a+tw+2,b+th+1},packed('base')) end
            dl:AddText({a,b},item.color,item.str)
            if item.bold and panel.percent>=100 then dl:AddText({a+1,b},item.color,item.str) end
        end
        scale_font(1)
    end
    imgui.End()
end

function panel.hit(x, y, w, h, callback)
    if callback then
        table.insert(hits, {x=x,y=y,w=w,h=h,run=callback})
        return inside(x,y,w,h)
    end
end

function panel.button(str, x, y, w, h, callback, style, align, row)
    local hot = panel.hit(x,y,w,h,callback)
    local bg, fg = 'button', 'white'
    if style == 'primary' then bg, fg = 'primary', 'ink'
    elseif style == 'danger' then fg = 'red'
    elseif style == 'selected' then bg, fg = 'selected', 'bright'
    elseif style == 'row' then bg = 'row'
    elseif style == 'field' then bg = 'field'
    elseif style == 'focus' then bg, fg = 'field', 'bright' end
    if hot then bg = style == 'primary' and 'bright' or 'hover' end
    if not callback then bg, fg = 'row', 'dim' end
    panel.rect(x,y,w,h,bg)
    if style == 'selected' then panel.rect(x,y,3,h,'primary') end
    if style == 'focus' then panel.rect(x,y+h-2,w,2,'primary') end
    -- Use the exact scaled button edges for centering. Rounding inset edges
    -- independently can leave unequal margins at fractional UI scales.
    align = align or 'center'
    local pad = align == 'center' and 0 or align == 'left' and 10 or 3
    panel.label(str,x+pad,y,w-2*pad,h,fg,10,style ~= 'row',align,row)
end

function panel.theme_card(theme, x, y, selected, choose)
    local c = theme.colors
    local hot = panel.hit(x,y,256,59,choose)
    panel.rect(x,y,256,59,selected and 'primary' or hot and 'white' or 'line')
    local edge = selected and 2 or 1
    panel.rect(x+edge,y+edge,256-2*edge,59-2*edge,c.top)
    local title = (selected and '>  ' or '')..theme.name
    panel.label(title,x+13,y+6,154,24,plain and 'white' or c.white,11,true)
    panel.label(theme.description,x+13,y+29,164,22,plain and 'muted' or c.muted,9)
    for i,swatch in ipairs({c.line,c.primary,c.gold}) do
        panel.rect(x+180+(i-1)*21,y+20,17,19,swatch)
    end
end

function panel.begin(book, title, close, theme)
    panel.clamp(book)
    colors = theme.colors
    hits, origin, boxes, labels = {}, book, {}, {}
    panel.rect(0,0,554,426,'base')
    panel.rect(0,0,554,48,'top')
    panel.rect(0,0,554,2,'primary')
    if theme.id ~= 'original' then
        panel.rect(0,47,554,1,'line')
        panel.rect(0,424,554,2,'line')
        for _,x in ipairs({0,530}) do
            panel.rect(x,0,24,2,'gold')
            panel.rect(x,424,24,2,'gold')
        end
    end
    for _,run in ipairs(theme.runs) do
        panel.rect(28+run.x,24+run.y,run.w,2,run.color)
    end
    panel.label('TrustDeck',52,1,129,46,'white',15,true)
    panel.label(title,328,2,159,44,'muted',10,false,'right')
    panel.button('X',505,10,33,28,close)
    panel.rect(16,383,522,1,'line')
end

function panel.finish(status, compact)
    if compact and #status > 46 then
        local split = status:sub(1,46):match('^.*() ') or 46
        panel.label(status:sub(1,split-1),16,385,347,19,'gold',9)
        panel.label(status:sub(split):gsub('^ ',''),16,404,347,19,'gold',9)
    else
        panel.label(status,16,385,compact and 347 or 522,39,'gold',10)
    end
end

function panel.hide()
    -- Keep capture so the release of the click that closed the panel is
    -- also kept from the game.
    origin, hits, boxes, labels, drag=nil, {}, {}, {}, nil
end

function panel.toggle_plain()
    plain = not plain
    return plain
end

local function target()
    for i=#hits,1,-1 do
        local b = hits[i]
        if inside(b.x,b.y,b.w,b.h) then return i end
    end
end

function panel.mouse(event, x, y, delta, blocked, ui)
    if event == 2 and capture then
        capture = nil
        if drag then drag = nil; ui.moved() end
        return true
    end
    if blocked or not ui.visible or not origin then return end
    local old = target()
    mouse_x, mouse_y = x-origin.x, y-origin.y
    local index = target()
    if event == 0 then
        if drag then
            origin.x, origin.y = x-drag.x, y-drag.y
            panel.clamp(origin)
            ui.draw()
            return true
        end
        if old ~= index then ui.draw() end
    elseif event == 1 then
        if not inside(0,0,panel.width,panel.height) then
            ui.release_keyboard()
            ui.draw()
            return
        end
        ui.blur()
        capture = true
        if index then
            hits[index].run()
        elseif mouse_y < px(48) then
            drag = {x=mouse_x, y=mouse_y}
        end
        ui.draw()
        return true
    elseif event == 10 and inside(0,48,231,330) then
        ui.page(delta > 0 and -1 or 1)
        ui.draw()
        return true
    end
end

return panel
