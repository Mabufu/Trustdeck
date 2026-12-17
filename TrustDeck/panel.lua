-- The layout is specified at 100%. Keep the window origin and mouse in UI
-- pixels, and round the same edges for painting and pointer hit tests.
local prim, text = windower.prim, windower.text
local panel = {width=554, height=426, percent=100}
local rectangles, labels = {}, {}
local box_state, text_state = {}, {}
local nr, nt, hits, origin, pending, rebuild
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
    local settings = windower.get_windower_settings()
    local width, height = settings.ui_x_res, settings.ui_y_res
    panel.fit = math.max(1, math.floor(100 * math.min(width/panel.width,height/panel.height)))
    panel.percent = math.min(book.scale,panel.fit)
    book.x = math.max(0, math.min(book.x, width - px(panel.width)))
    book.y = math.max(0, math.min(book.y, height - px(panel.height)))
end

function panel.rect(x, y, w, h, color)
    if plain then return end
    -- Cache the actual RGB table, since the same role changes across themes.
    color = type(color)=='table' and color or colors[color]
    nr = nr + 1
    local name = rectangles[nr]
    if not name then
        name = 'TrustDeck_box_'..nr
        rectangles[nr] = name
        rebuild = true
        prim.create(name)
        prim.set_fit_to_texture(name, false)
        prim.set_texture(name, windower.addon_path..'solid.bmp')
        box_state[nr] = {}
    end
    local old = box_state[nr]
    x, y, w, h = bounds(x,y,w,h)
    x, y = origin.x+x, origin.y+y
    if old.x ~= x or old.y ~= y then prim.set_position(name,x,y) end
    if old.w ~= w or old.h ~= h then prim.set_size(name,w,h) end
    if old.color ~= color then prim.set_color(name,255,unpack(color)) end
    if not old.visible then prim.set_visibility(name,true) end
    old.x, old.y, old.w, old.h, old.color, old.visible = x, y, w, h, color, true
end

-- Queue every label until the backgrounds have been laid out. A text
-- object used for a trust never doubles as a button or a status label.
function panel.label(str, x, y, w, h, color, size, bold, align, row)
    local key = row
    if not key then
        nt = nt + 1
        key = 'text_'..nt
    end
    x, y, w, h = bounds(x,y,w,h)
    pending[key] = {str=str, x=x, y=y, w=w, h=h, color=color or 'white',
        size=math.max(1,px(size or 10)), bold=bold or false, align=align, trust=row ~= nil}
end

local function clear_text()
    for _,name in pairs(labels) do text.delete(name) end
    labels, text_state = {}, {}
end

local function draw_label(key, item)
    local name = labels[key]
    if not name then
        name = 'TDK_'..key
        labels[key] = name
        text.create(name)
        text.set_font(name, item.trust and 'Arial' or 'Segoe UI', 'Tahoma')
        text.set_bg_visibility(name, plain)
        text.set_bg_border_size(name, 0)
        text.set_stroke_width(name, 0)
        text_state[key] = {}
    end
    local old = text_state[key]
    local color = plain and item.color == 'ink' and 'primary' or item.color
    color = type(color)=='table' and color or colors[color]
    if plain and old.bg ~= colors.base then
        text.set_bg_color(name,240,unpack(colors.base))
        old.bg = colors.base
    end
    if old.size ~= item.size then text.set_font_size(name,item.size) end
    if old.bold ~= item.bold then text.set_bold(name,item.bold) end
    if item.trust or old.color ~= color then text.set_color(name,255,unpack(color)) end
    local x, y = origin.x+item.x, origin.y+item.y
    if item.trust then
        -- The name column is left aligned. Avoid an extent read immediately
        -- after set_text, when Windower can still be measuring the old label.
        -- Always repaint on refresh, including after a window/device reset.
        text.set_location(name,x,y+math.floor((item.h-px(16))/2))
        text.set_text(name,item.str)
        text.set_visibility(name,true)
    else
        local changed = old.size ~= item.size or old.bold ~= item.bold or old.str ~= item.str
            or old.w ~= item.w or old.align ~= item.align
        if changed then
            text.set_text(name,item.str)
        end
        -- Windower can report the previous caption's width until it renders.
        -- Recheck centered captions on refresh instead of caching that width.
        if changed or item.align == 'center' then
            local tw, th = text.get_extents(name)
            if tw > item.w and (item.align ~= 'center' or not changed) then
                local len = math.max(1, math.floor(#item.str * item.w / tw) - 2)
                repeat
                    text.set_text(name,item.str:sub(1,len)..'...')
                    tw, th = text.get_extents(name)
                    len = len-1
                until tw <= item.w or len < 1
            end
            if changed or (tw > 0 and th > 0) then old.tw, old.th = tw, th end
        end
        local offset = item.align == 'center' and (item.w-old.tw)/2
            or item.align == 'right' and item.w-old.tw or 0
        x, y = x+math.floor(offset), y+math.floor((item.h-old.th)/2)
        if old.x ~= x or old.y ~= y then text.set_location(name,x,y) end
        if not old.visible then text.set_visibility(name,true) end
    end
    old.size, old.bold, old.str, old.w, old.align = item.size, item.bold, item.str, item.w, item.align
    old.x, old.y, old.color, old.visible = x, y, color, true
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
    nr, nt, hits, origin, pending = 0, 0, {}, book, {}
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

local function hide_unused(boxes)
    for i=boxes+1,#rectangles do
        if box_state[i].visible then prim.set_visibility(rectangles[i],false) end
        box_state[i].visible = false
    end
    for key,name in pairs(labels) do
        if not pending[key] and text_state[key].visible then
            text.set_visibility(name,false)
            text_state[key].visible = false
        end
    end
end

function panel.finish(status, compact)
    if compact and #status > 46 then
        local split = status:sub(1,46):match('^.*() ') or 46
        panel.label(status:sub(1,split-1),16,385,347,19,'gold',9)
        panel.label(status:sub(split):gsub('^ ',''),16,404,347,19,'gold',9)
    else
        panel.label(status,16,385,compact and 347 or 522,39,'gold',10)
    end
    -- Keep text later in creation order even if a larger screen (e.g.
    -- the editor) needed extra rectangles after the first draw.
    if rebuild then clear_text(); rebuild = false end
    hide_unused(nr)
    for key,item in pairs(pending) do draw_label(key,item) end
end

function panel.hide()
    pending = {}
    hide_unused(0)
    drag, hits = nil, {}
end

function panel.destroy()
    for _,name in ipairs(rectangles) do prim.delete(name) end
    clear_text()
end

function panel.toggle_plain()
    plain = not plain
    rebuild = true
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
