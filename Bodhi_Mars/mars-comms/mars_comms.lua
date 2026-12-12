require 'cairo'

local W, H = 440, 280
local SCALE, OX, OY = 1, 0, 0
local TEXT_EXT = cairo_text_extents_t:create()

local C = {
    panel = { 0.13, 0.09, 0.08 },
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

local net = { last_rx = nil, last_tx = nil, last_t = nil, rx = 0, tx = 0 }

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function source(cr, c, a) cairo_set_source_rgba(cr, c[1], c[2], c[3], a or c[4] or 1) end

local function set_font(cr, face, size, bold)
    cairo_select_font_face(cr, face, CAIRO_FONT_SLANT_NORMAL, bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, size)
end

local function draw_text(cr, s, x, y, face, size, c, a, align, bold)
    set_font(cr, face, size, bold)
    cairo_text_extents(cr, s, TEXT_EXT)
    local xx = x
    if align == 'right' then xx = x - TEXT_EXT.x_advance
    elseif align == 'center' then xx = x - TEXT_EXT.x_advance * 0.5 end
    cairo_new_path(cr)
    cairo_move_to(cr, xx, y)
    source(cr, c, a)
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

local function fmt_rate(bps)
    local v = bps
    local unit = 'B/s'
    if v >= 1024 then v = v / 1024; unit = 'KB/s' end
    if v >= 1024 then v = v / 1024; unit = 'MB/s' end
    return string.format('%.1f %s', v, unit)
end

local function read_net()
    local f = io.open('/proc/net/dev', 'r')
    if not f then return end
    local rx, tx = 0, 0
    for line in f:lines() do
        local iface, rest = line:match('^%s*([%w%-%.]+):%s*(.*)$')
        if iface and iface ~= 'lo' and rest then
            local n = {}
            for v in rest:gmatch('(%-?%d+)') do n[#n + 1] = tonumber(v) end
            if #n >= 16 then
                rx = rx + (n[1] or 0)
                tx = tx + (n[9] or 0)
            end
        end
    end
    f:close()
    local now = os.time()
    if net.last_rx and net.last_t and now > net.last_t then
        local dt = now - net.last_t
        net.rx = math.max(0, (rx - net.last_rx) / dt)
        net.tx = math.max(0, (tx - net.last_tx) / dt)
    end
    net.last_rx, net.last_tx, net.last_t = rx, tx, now
end

local function light_time()
    local jd = os.time() / 86400 + 2440587.5
    local d = jd - 2451545.0
    local ME = math.rad((357.529 + 0.98560028 * d) % 360)
    local LE = math.rad((280.466 + 0.98564736 * d) % 360)
    local rE = 1.00014 - 0.01671 * math.cos(ME) - 0.00014 * math.cos(2 * ME)
    local MM = math.rad((19.373 + 0.52402068 * d) % 360)
    local LM = math.rad((355.453 + 0.52406932 * d) % 360)
    local rM = 1.523679 - 0.093315 * math.cos(MM) - 0.004903 * math.cos(2 * MM) + 0.000054 * math.cos(3 * MM)
    local au = math.sqrt(rE * rE + rM * rM - 2 * rE * rM * math.cos(LM - LE))
    local sec = au * 499.00478384
    return au, sec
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

local function draw_header(cr)
    set_font(cr, 'DejaVu Sans', 17, true)
    cairo_text_extents(cr, 'MARS ', TEXT_EXT)
    local mw = TEXT_EXT.x_advance
    draw_text(cr, 'MARS', 24, 35, 'DejaVu Sans', 17, C.rust, 1, 'left', true)
    draw_text(cr, 'COMMS', 24 + mw, 35, 'DejaVu Sans', 17, C.bone, 1, 'left', true)
    draw_text(cr, 'DEEP LINK', W - 24, 34, 'DejaVu Sans', 12, C.muted, 1, 'right', false)
end

local function draw_delay(cr, au, sec)
    local minv = sec / 60
    local norm = clamp((minv - 4.45) / (21.03 - 4.45), 0, 1)
    draw_text(cr, 'EARTH / MARS ONE-WAY LIGHT TIME', 24, 62, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%.2f MIN', minv), 24, 108, 'DejaVu Sans Mono', 38, C.bone, 1, 'left', true)
    draw_text(cr, string.format('%.3f AU', au), W - 24, 84, 'DejaVu Sans Mono', 13, C.dust, 1, 'right', false)
    draw_text(cr, string.format('%.0f S ROUND TRIP %.0f MIN', sec, sec * 2 / 60), W - 24, 106, 'DejaVu Sans', 11.5, C.faint, 1, 'right', false)

    local x, y, w, h = 24, 122, W - 48, 7
    cairo_new_path(cr); cairo_rectangle(cr, x, y, w, h); source(cr, C.track, 1); cairo_fill(cr)
    cairo_new_path(cr); cairo_rectangle(cr, x, y, w * norm, h); source(cr, C.atmo, 0.9); cairo_fill(cr)
    cairo_new_path(cr); cairo_move_to(cr, x, y); cairo_line_to(cr, x + w, y); cairo_move_to(cr, x, y + h); cairo_line_to(cr, x + w, y + h)
    source(cr, C.edge_soft, 0.65); cairo_set_line_width(cr, 0.6); cairo_stroke(cr)
    draw_text(cr, '4.4 MIN', x, y + 22, 'DejaVu Sans Mono', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, '21.0 MIN', x + w, y + 22, 'DejaVu Sans Mono', 11.5, C.faint, 1, 'right', false)
end

local function draw_net(cr)
    draw_text(cr, 'LOCAL LINK THROUGHPUT', 24, 168, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, 'RX', 24, 194, 'DejaVu Sans Mono', 12, C.atmo, 1, 'left', true)
    draw_text(cr, fmt_rate(net.rx), 54, 194, 'DejaVu Sans Mono', 18, C.bone, 1, 'left', false)
    draw_text(cr, 'TX', 24, 226, 'DejaVu Sans Mono', 12, C.dust, 1, 'left', true)
    draw_text(cr, fmt_rate(net.tx), 54, 226, 'DejaVu Sans Mono', 18, C.bone, 1, 'left', false)

    local maxr = math.max(net.rx, net.tx, 1024)
    local bx, bw = 250, 166
    for i, row in ipairs({ {v = net.rx, y = 181, c = C.atmo}, {v = net.tx, y = 213, c = C.dust} }) do
        cairo_new_path(cr); cairo_rectangle(cr, bx, row.y, bw, 8); source(cr, C.track, 1); cairo_fill(cr)
        cairo_new_path(cr); cairo_rectangle(cr, bx, row.y, bw * clamp(row.v / maxr, 0, 1), 8); source(cr, row.c, 0.9); cairo_fill(cr)
    end
end

local function draw_footer(cr)
    draw_text(cr, 'LOCAL NET /PROC/NET/DEV  ·  DELAY EPHEMERIS APPROX', 24, 260, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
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
    read_net()
    local au, sec = light_time()

    cairo_save(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR)
    cairo_paint(cr)
    cairo_restore(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER)

    cairo_save(cr)
    cairo_translate(cr, OX, OY)
    cairo_scale(cr, SCALE, SCALE)

    draw_panel(cr)
    draw_header(cr)
    draw_delay(cr, au, sec)
    draw_net(cr)
    draw_footer(cr)

    cairo_restore(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
