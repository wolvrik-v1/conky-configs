require 'cairo'

local W, H = 440, 320
local SCALE, OX, OY = 1, 0, 0
local TEXT_EXT = cairo_text_extents_t:create()
local HOME = os.getenv('HOME') or ''
local CACHE_HOME = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local STATUS_PATH = CACHE_HOME .. '/conky/mars-perseverance/status'

local C = {
    panel = { 0.13, 0.09, 0.08, 0.96 },
    panel2 = { 0.09, 0.07, 0.06, 0.86 },
    edge = { 0.76, 0.36, 0.24, 0.95 },
    edge_soft = { 0.46, 0.24, 0.18, 0.75 },
    rust = { 0.82, 0.34, 0.18, 1.0 },
    dust = { 0.90, 0.60, 0.42, 1.0 },
    bone = { 0.93, 0.87, 0.79, 1.0 },
    muted = { 0.78, 0.66, 0.58, 1.0 },
    faint = { 0.66, 0.56, 0.50, 1.0 },
    atmo = { 0.63, 0.78, 0.86, 1.0 },
    track = { 0.22, 0.16, 0.14, 1.0 },
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function source(cr, c, a)
    cairo_set_source_rgba(cr, c[1], c[2], c[3], a or c[4] or 1)
end

local function set_font(cr, face, size, bold)
    cairo_select_font_face(cr, face, CAIRO_FONT_SLANT_NORMAL, bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, size)
end

local function text_width(cr, s)
    cairo_text_extents(cr, s, TEXT_EXT)
    return TEXT_EXT.x_advance
end

local function draw_text(cr, s, x, y, face, size, c, alpha, align, bold)
    set_font(cr, face, size, bold)
    cairo_text_extents(cr, s, TEXT_EXT)
    local xx = x
    if align == 'right' then
        xx = x - TEXT_EXT.x_advance
    elseif align == 'center' then
        xx = x - TEXT_EXT.x_advance * 0.5
    end
    cairo_new_path(cr)
    cairo_move_to(cr, xx, y)
    source(cr, c, alpha)
    cairo_show_text(cr, s)
end

local function chamfer_path(cr, x, y, w, h, c)
    cairo_new_path(cr)
    cairo_move_to(cr, x + c, y)
    cairo_line_to(cr, x + w - c, y)
    cairo_line_to(cr, x + w, y + c)
    cairo_line_to(cr, x + w, y + h - c)
    cairo_line_to(cr, x + w - c, y + h)
    cairo_line_to(cr, x + c, y + h)
    cairo_line_to(cr, x, y + h - c)
    cairo_line_to(cr, x, y + c)
    cairo_close_path(cr)
end

local function read_status()
    local f = io.open(STATUS_PATH, 'r')
    if not f then return nil end
    local t = {}
    for line in f:lines() do
        local k, v = line:match('^([%w_]+)=(.*)$')
        if k then t[k] = v end
    end
    f:close()
    t.sol = tonumber(t.sol) or 0
    t.site = t.site or '?'
    t.drive = t.drive or '?'
    t.lat = tonumber(t.lat) or 0
    t.lon = tonumber(t.lon) or 0
    t.elev = tonumber(t.elev) or 0
    t.tilt = tonumber(t.tilt) or 0
    t.dist_total_m = tonumber(t.dist_total_m) or 0
    local raw_path = t.path or ''
    t.path = {}
    for pair in raw_path:gmatch('%S+') do
        local lon, lat = pair:match('([^,]+),([^,]+)')
        if lon and lat then
            t.path[#t.path + 1] = { tonumber(lon), tonumber(lat) }
        end
    end
    return t
end

local function short_time(s)
    if not s or s == '' then return 'NO TIMESTAMP' end
    local d, t = s:match('^(%d+-%d+-%d+)T(%d+:%d+)')
    if d and t then return d .. ' ' .. t .. 'Z' end
    return s
end

local function lat_label(v)
    if v < 0 then return string.format('%.4f° S', -v) end
    return string.format('%.4f° N', v)
end

local function lon_label(v)
    if v < 0 then return string.format('%.4f° W', -v) end
    return string.format('%.4f° E', v)
end

local function draw_panel(cr)
    chamfer_path(cr, 8, 8, W - 16, H - 16, 12)
    source(cr, C.panel, 0.96)
    cairo_fill(cr)
    chamfer_path(cr, 8, 8, W - 16, H - 16, 12)
    source(cr, C.edge, 0.95)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
    chamfer_path(cr, 12, 12, W - 24, H - 24, 9)
    source(cr, C.edge_soft, 0.6)
    cairo_set_line_width(cr, 0.7)
    cairo_stroke(cr)
end

local function draw_rover(cr, x, y, s)
    cairo_save(cr)
    cairo_translate(cr, x, y)
    cairo_scale(cr, s, s)

    source(cr, C.dust, 0.92)
    cairo_new_path(cr)
    cairo_rectangle(cr, 0, 7, 28, 8)
    cairo_fill(cr)

    source(cr, C.bone, 0.92)
    cairo_new_path(cr)
    cairo_rectangle(cr, 6, 2, 14, 5)
    cairo_fill(cr)

    cairo_new_path(cr)
    cairo_move_to(cr, 20, 2)
    cairo_line_to(cr, 22, -4)
    cairo_line_to(cr, 27, -4)
    cairo_set_line_width(cr, 1.4)
    cairo_stroke(cr)

    cairo_new_path(cr)
    cairo_move_to(cr, 1, 7)
    cairo_line_to(cr, -3, 0)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)

    source(cr, C.bone, 0.78)
    for _, wx in ipairs({ 4, 14, 24 }) do
        cairo_new_path(cr)
        cairo_arc(cr, wx, 18, 4.2, 0, 2 * math.pi)
        cairo_set_line_width(cr, 1.6)
        cairo_stroke(cr)
    end

    cairo_restore(cr)
end

local function draw_header(cr)
    set_font(cr, 'DejaVu Sans', 17, true)
    local mw = text_width(cr, 'MARS ')
    draw_text(cr, 'MARS', 24, 35, 'DejaVu Sans', 17, C.rust, 1, 'left', true)
    draw_text(cr, 'PERSEVERANCE', 24 + mw, 35, 'DejaVu Sans', 17, C.bone, 1, 'left', true)
    draw_rover(cr, 370, 28, 1.0)
    draw_text(cr, 'LAST KNOWN DOWNLINK · NOT REAL-TIME', 24, 59, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    cairo_new_path(cr)
    cairo_move_to(cr, 24, 70)
    cairo_line_to(cr, W - 24, 70)
    source(cr, C.edge_soft, 0.55)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)
end

local function draw_stats(cr, st)
    draw_text(cr, 'SOL', 24, 92, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%d', st.sol), 24, 126, 'DejaVu Sans Mono', 30, C.bone, 1, 'left', true)
    draw_text(cr, 'SITE / DRIVE', 24, 148, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%s / %s', st.site, st.drive), 24, 168, 'DejaVu Sans Mono', 14, C.dust, 1, 'left', false)
    draw_text(cr, string.format('TILT %.1f°', st.tilt), 24, 184, 'DejaVu Sans', 12, C.muted, 1, 'left', false)

    draw_text(cr, 'LAST POSITION', 220, 92, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, lat_label(st.lat), 220, 114, 'DejaVu Sans Mono', 16, C.bone, 1, 'left', false)
    draw_text(cr, lon_label(st.lon), 220, 136, 'DejaVu Sans Mono', 16, C.bone, 1, 'left', false)
    draw_text(cr, string.format('ELEV %.0f m', st.elev), 220, 158, 'DejaVu Sans Mono', 12.5, C.dust, 1, 'left', false)
    draw_text(cr, string.format('ODO %.2f km', st.dist_total_m / 1000), 220, 180, 'DejaVu Sans Mono', 12.5, C.dust, 1, 'left', false)
end

local function draw_traverse(cr, st)
    local mx, my, mw, mh = 24, 196, W - 48, 88
    chamfer_path(cr, mx, my, mw, mh, 8)
    source(cr, C.panel2, 0.9)
    cairo_fill(cr)
    chamfer_path(cr, mx, my, mw, mh, 8)
    source(cr, C.edge_soft, 0.65)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)

    draw_text(cr, string.format('TRAVERSE · JEZERO TO SOL %d', st.sol), mx + 8, my + 15, 'DejaVu Sans', 11.5, C.muted, 1, 'left', false)

    local ax, ay, aw, ah = mx + 8, my + 22, mw - 16, mh - 30

    local function marker_tag(label, x, y, color)
        set_font(cr, 'DejaVu Sans', 11.5, false)
        local tw = text_width(cr, label)
        local bw = tw + 8
        local bh = 15
        local bx = clamp(x - 4, ax + 2, ax + aw - bw - 2)
        local by = clamp(y - 11, ay + 2, ay + ah - bh - 2)
        chamfer_path(cr, bx, by, bw, bh, 3)
        source(cr, C.panel2, 1)
        cairo_fill(cr)
        chamfer_path(cr, bx, by, bw, bh, 3)
        source(cr, C.edge_soft, 0.45)
        cairo_set_line_width(cr, 0.6)
        cairo_stroke(cr)
        draw_text(cr, label, bx + 4, by + bh - 4, 'DejaVu Sans', 11.5, color, 1, 'left', false)
    end

    source(cr, C.edge_soft, 0.16)
    cairo_set_line_width(cr, 0.5)
    for i = 1, 3 do
        local gx = ax + aw * i / 4
        cairo_new_path(cr)
        cairo_move_to(cr, gx, ay)
        cairo_line_to(cr, gx, ay + ah)
        cairo_stroke(cr)
        local gy = ay + ah * i / 4
        cairo_new_path(cr)
        cairo_move_to(cr, ax, gy)
        cairo_line_to(cr, ax + aw, gy)
        cairo_stroke(cr)
    end

    if #st.path >= 2 then
        local minlon, maxlon = st.path[1][1], st.path[1][1]
        local minlat, maxlat = st.path[1][2], st.path[1][2]
        for i = 2, #st.path do
            local p = st.path[i]
            minlon = math.min(minlon, p[1])
            maxlon = math.max(maxlon, p[1])
            minlat = math.min(minlat, p[2])
            maxlat = math.max(maxlat, p[2])
        end
        local dlon = math.max(maxlon - minlon, 1e-6)
        local dlat = math.max(maxlat - minlat, 1e-6)
        local pad = 0.08
        minlon = minlon - dlon * pad
        maxlon = maxlon + dlon * pad
        minlat = minlat - dlat * pad
        maxlat = maxlat + dlat * pad
        dlon = maxlon - minlon
        dlat = maxlat - minlat
        local function sx(lon) return ax + (lon - minlon) / dlon * aw end
        local function sy(lat) return ay + (maxlat - lat) / dlat * ah end

        cairo_new_path(cr)
        for i, p in ipairs(st.path) do
            local x, y = sx(p[1]), sy(p[2])
            if i == 1 then cairo_move_to(cr, x, y) else cairo_line_to(cr, x, y) end
        end
        source(cr, C.atmo, 0.9)
        cairo_set_line_width(cr, 1.6)
        cairo_stroke(cr)

        local first = st.path[1]
        local last = st.path[#st.path]
        local lx, ly = sx(first[1]), sy(first[2])
        local cx, cy = sx(last[1]), sy(last[2])

        cairo_new_path(cr)
        cairo_arc(cr, lx, ly, 3.0, 0, 2 * math.pi)
        source(cr, C.bone, 0.65)
        cairo_fill(cr)

        cairo_new_path(cr)
        cairo_arc(cr, cx, cy, 5.6, 0, 2 * math.pi)
        source(cr, C.rust, 0.22)
        cairo_fill(cr)
        cairo_new_path(cr)
        cairo_arc(cr, cx, cy, 2.8, 0, 2 * math.pi)
        source(cr, C.rust, 1)
        cairo_fill(cr)

        local sw = text_width(cr, 'START')
        local sx = lx + 6
        if sx + sw > ax + aw then sx = lx - 6 - sw end
        marker_tag('START', sx, ly - 5, C.faint)

        local nw = text_width(cr, 'NOW')
        local nx = cx + 7
        if nx + nw > ax + aw then nx = cx - 7 - nw end
        marker_tag('NOW', nx, cy - 5, C.dust)
    else
        draw_text(cr, 'AWAITING TRAVERSE', ax, ay + ah * 0.5, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    end
end

local function draw_footer(cr, st)
    draw_text(cr, 'JPL MMGIS / SOL INDEX · UPDATED ' .. short_time(st.updated), 24, 304, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
end

local function draw_waiting(cr)
    draw_panel(cr)
    draw_header(cr)
    draw_text(cr, 'WAITING FOR DOWNLINK', 24, 120, 'DejaVu Sans', 18, C.dust, 1, 'left', true)
    draw_text(cr, 'The local fetcher has not cached rover data yet.', 24, 146, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
end

local function layout()
    local cw = conky_window.width or W
    local ch = conky_window.height or H
    SCALE = math.min(cw / W, ch / H)
    OX = (cw - W * SCALE) * 0.5
    OY = (ch - H * SCALE) * 0.5
end

function conky_main()
    if conky_window == nil then return end
    local w = math.max(conky_window.width or W, 1)
    local h = math.max(conky_window.height or H, 1)
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable, conky_window.visual, w, h)
    if not cs then return end
    local cr = cairo_create(cs)
    layout()
    local st = read_status()

    cairo_save(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR)
    cairo_paint(cr)
    cairo_restore(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER)

    cairo_save(cr)
    cairo_translate(cr, OX, OY)
    cairo_scale(cr, SCALE, SCALE)

    if st then
        draw_panel(cr)
        draw_header(cr)
        draw_stats(cr, st)
        draw_traverse(cr, st)
        draw_footer(cr, st)
    else
        draw_waiting(cr)
    end

    cairo_restore(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
