require 'cairo'

local W, H = 230, 575
local SCALE, OX, OY = 1, 0, 0
local TEXT_EXT = cairo_text_extents_t:create()
local CACHE_DIR = (os.getenv('XDG_CACHE_HOME') or ((os.getenv('HOME') or '') .. '/.cache')) .. '/conky/mars-sky'

local C = {
    panel = {0.13, 0.09, 0.08},
    panel2 = {0.17, 0.12, 0.10},
    edge = {0.76, 0.36, 0.24, 0.95},
    edge_soft = {0.46, 0.24, 0.18, 0.75},
    rust = {0.82, 0.34, 0.18, 1.0},
    dust = {0.90, 0.60, 0.42, 1.0},
    bone = {0.93, 0.87, 0.79, 1.0},
    muted = {0.78, 0.66, 0.58, 1.0},
    faint = {0.66, 0.56, 0.50, 1.0},
    atmo = {0.63, 0.78, 0.86, 1.0},
    night = {0.08, 0.06, 0.08, 1.0},
    track = {0.22, 0.16, 0.14, 1.0},
}

local S = {}
local LAST_RAW = nil

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function num(v, d)
    local n = tonumber(v)
    if n == nil then return d end
    return n
end

local function source(cr, c, a) cairo_set_source_rgba(cr, c[1], c[2], c[3], a or c[4] or 1) end

local function set_font(cr, face, size, bold)
    cairo_select_font_face(cr, face, CAIRO_FONT_SLANT_NORMAL, bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, size)
end

local function draw_text(cr, s, x, y, face, size, c, a, align, bold)
    s = tostring(s or '')
    set_font(cr, face, size, bold)
    cairo_text_extents(cr, s, TEXT_EXT)
    local xx = x
    if align == 'right' then xx = x - TEXT_EXT.x_advance
    elseif align == 'center' then xx = x - (TEXT_EXT.width / 2 + TEXT_EXT.x_bearing) end
    cairo_new_path(cr)
    cairo_move_to(cr, xx, y)
    source(cr, c, a)
    cairo_show_text(cr, s)
end

local function panel_path(cr, x, y, w, h)
    -- tall instrument-slate silhouette with four matching chamfers
    local c = 12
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
    local f = io.open(CACHE_DIR .. '/status', 'r')
    if not f then return end
    local raw = f:read('*a')
    f:close()
    if not raw or raw == LAST_RAW then return end
    LAST_RAW = raw
    for line in raw:gmatch('[^\n]+') do
        local k, v = line:match('^([%w_]+)=(.*)$')
        if k then S[k] = v end
    end
end

local function layout()
    local ww = conky_window.width
    local hh = conky_window.height
    if ww <= 0 then ww = W end
    if hh <= 0 then hh = H end
    SCALE = math.min(ww / W, hh / H)
    OX = (ww - (W * SCALE)) / 2
    OY = (hh - (H * SCALE)) / 2
end

local function draw_panel(cr)
    panel_path(cr, 8, 8, W - 16, H - 16)
    local p = cairo_pattern_create_linear(0, 8, 0, H - 8)
    cairo_pattern_add_color_stop_rgba(p, 0, C.panel2[1], C.panel2[2], C.panel2[3], 0.97)
    cairo_pattern_add_color_stop_rgba(p, 1, C.panel[1], C.panel[2], C.panel[3], 0.97)
    cairo_set_source(cr, p)
    cairo_fill_preserve(cr)
    cairo_pattern_destroy(p)
    source(cr, C.edge, 0.9)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)

    panel_path(cr, 14, 14, W - 28, H - 28)
    source(cr, C.edge_soft, 0.45)
    cairo_set_line_width(cr, 0.7)
    cairo_stroke(cr)

end

local function draw_header(cr)
    set_font(cr, 'DejaVu Sans', 17, true)
    cairo_text_extents(cr, 'MARS ', TEXT_EXT)
    local mw = TEXT_EXT.x_advance
    draw_text(cr, 'MARS', 24, 38, 'DejaVu Sans', 17, C.rust, 1, 'left', true)
    draw_text(cr, 'SKY', 24 + mw, 38, 'DejaVu Sans', 17, C.bone, 1, 'left', true)
    draw_text(cr, 'JEZERO HORIZON', 24, 58, 'DejaVu Sans', 11.5, C.muted, 1, 'left', false)
    local phase = S.phase or 'NIGHT'
    local pc = C.dust
    if phase == 'NIGHT' then pc = C.atmo
    elseif phase:find('TWILIGHT') then pc = C.muted end
    draw_text(cr, phase, W - 24, 58, 'DejaVu Sans', 11.5, pc, 1, 'right', false)
    draw_text(cr, 'LOCAL TRUE SOLAR TIME', 24, 76, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
end

local function sky_color(cr, alt)
    local t = clamp((alt + 18) / 36, 0, 1)
    local r = 0.06 + (0.72 - 0.06) * t
    local g = 0.04 + (0.30 - 0.04) * t
    local b = 0.06 + (0.16 - 0.06) * t
    return r, g, b
end

local function draw_horizon(cr)
    local x, y, w, h = 24, 96, W - 48, 160
    local alt = num(S.alt, -30)
    local az = num(S.az, 180)

    local r, g, b = sky_color(cr, alt)
    cairo_new_path(cr)
    cairo_rectangle(cr, x, y, w, h)
    local sky = cairo_pattern_create_linear(0, y, 0, y + h)
    cairo_pattern_add_color_stop_rgba(sky, 0, r * 0.7, g * 0.75, b * 0.9, 0.95)
    cairo_pattern_add_color_stop_rgba(sky, 0.62, r, g, b, 0.95)
    cairo_pattern_add_color_stop_rgba(sky, 1, C.panel[1], C.panel[2], C.panel[3], 0.95)
    cairo_set_source(cr, sky)
    cairo_fill(cr)
    cairo_pattern_destroy(sky)

    -- horizon line
    local hy = y + h * 0.62
    cairo_new_path(cr)
    cairo_move_to(cr, x, hy)
    cairo_line_to(cr, x + w, hy)
    source(cr, C.dust, 0.45)
    cairo_set_line_width(cr, 1)
    cairo_stroke(cr)

    -- terrain silhouette
    cairo_new_path(cr)
    cairo_move_to(cr, x, y + h)
    cairo_line_to(cr, x, hy + 18)
    cairo_line_to(cr, x + w * 0.12, hy + 10)
    cairo_line_to(cr, x + w * 0.28, hy - 8)
    cairo_line_to(cr, x + w * 0.44, hy + 6)
    cairo_line_to(cr, x + w * 0.63, hy - 16)
    cairo_line_to(cr, x + w * 0.80, hy + 2)
    cairo_line_to(cr, x + w, hy + 12)
    cairo_line_to(cr, x + w, y + h)
    cairo_close_path(cr)
    source(cr, {0.09, 0.06, 0.06}, 0.92)
    cairo_fill(cr)

    -- sun marker
    local sx = x + (az / 360.0) * w
    local sy = hy - (alt / 90.0) * (h * 0.56)
    sy = clamp(sy, y + 10, y + h - 10)
    if alt > -6 then
        local glow = cairo_pattern_create_radial(sx, sy, 0, sx, sy, 18)
        cairo_pattern_add_color_stop_rgba(glow, 0, C.dust[1], C.dust[2], C.dust[3], 0.45)
        cairo_pattern_add_color_stop_rgba(glow, 1, C.dust[1], C.dust[2], C.dust[3], 0.0)
        cairo_set_source(cr, glow)
        cairo_new_path(cr)
        cairo_arc(cr, sx, sy, 18, 0, math.pi * 2)
        cairo_fill(cr)
        cairo_pattern_destroy(glow)
    end
    cairo_new_path(cr)
    cairo_arc(cr, sx, sy, 4.5, 0, math.pi * 2)
    source(cr, alt > 0 and C.dust or C.atmo, alt > -6 and 0.95 or 0.55)
    cairo_fill(cr)

    cairo_new_path(cr)
    cairo_rectangle(cr, x + 0.5, y + 0.5, w - 1, h - 1)
    source(cr, C.edge_soft, 0.55)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)

    local ly = y + h - 6
    draw_text(cr, '0°', x + 2, ly, 'DejaVu Sans', 10, C.faint, 1, 'left', false)
    draw_text(cr, '90°', x + w * 0.25, ly, 'DejaVu Sans', 10, C.faint, 1, 'center', false)
    draw_text(cr, '180°', x + w * 0.5, ly, 'DejaVu Sans', 10, C.faint, 1, 'center', false)
    draw_text(cr, '270°', x + w * 0.75, ly, 'DejaVu Sans', 10, C.faint, 1, 'center', false)
    draw_text(cr, '360°', x + w - 2, ly, 'DejaVu Sans', 10, C.faint, 1, 'right', false)
end

local function draw_metric(cr, label, value, x, y, value_color)
    draw_text(cr, label, x, y, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, value, W - 24, y, 'DejaVu Sans Mono', 13, value_color or C.bone, 1, 'right', false)
end

local function draw_metrics(cr)
    local ltst = S.ltst or '--:--'
    local sunrise = S.sunrise or '--:--'
    local sunset = S.sunset or '--:--'
    local alt = num(S.alt, 0)
    local az = num(S.az, 0)
    local ls = S.ls or '--'
    local dec = S.dec or '--'
    local eot = S.eot_min or '--'

    draw_text(cr, ltst, 42, 292, 'DejaVu Sans Mono', 34, C.bone, 1, 'left', true)
    draw_text(cr, 'LMST ' .. (S.lmst or '--:--'), 42, 312, 'DejaVu Sans', 12, C.muted, 1, 'left', false)

    cairo_new_path(cr)
    cairo_move_to(cr, 42, 328)
    cairo_line_to(cr, W - 24, 328)
    source(cr, C.edge_soft, 0.35)
    cairo_set_line_width(cr, 0.6)
    cairo_stroke(cr)

    local y = 352
    draw_metric(cr, 'SUNRISE', sunrise, 42, y, C.dust); y = y + 26
    draw_metric(cr, 'SUNSET', sunset, 42, y, C.dust); y = y + 26
    draw_metric(cr, 'ALTITUDE', string.format('%.1f°', alt), 42, y, alt > 0 and C.bone or C.atmo); y = y + 26
    draw_metric(cr, 'AZIMUTH', string.format('%.1f°', az), 42, y, C.bone); y = y + 26
    draw_metric(cr, 'Ls', ls .. '°', 42, y, C.muted); y = y + 26
    draw_metric(cr, 'DECLINATION', dec .. '°', 42, y, C.muted); y = y + 26
    draw_metric(cr, 'EQ. OF TIME', eot .. ' min', 42, y, C.muted)
end

local function draw_footer(cr)
    local lat = num(S.lat, 18.44)
    local lon = num(S.lon_e, 77.45)
    draw_text(cr, string.format('JEZERO %.2fN %.2fE', lat, lon), 24, H - 46, 'DejaVu Sans', 10.5, C.faint, 1, 'left', false)
    draw_text(cr, 'MARS24 SOLAR MODEL · NOT LIVE', 24, H - 30, 'DejaVu Sans', 10.5, C.faint, 1, 'left', false)
end

function conky_main()
    if conky_window == nil then return end
    local w = conky_window.width
    local h = conky_window.height
    if w <= 0 or h <= 0 then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable, conky_window.visual, w, h)
    local cr = cairo_create(cs)

    cairo_save(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR)
    cairo_paint(cr)
    cairo_restore(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER)

    layout()
    read_status()

    cairo_save(cr)
    cairo_translate(cr, OX, OY)
    cairo_scale(cr, SCALE, SCALE)

    draw_panel(cr)
    draw_header(cr)
    draw_horizon(cr)
    draw_metrics(cr)
    draw_footer(cr)

    cairo_restore(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
