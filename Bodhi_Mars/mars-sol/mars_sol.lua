require 'cairo'

local W, H = 440, 300
local SCALE, OX, OY = 1, 0, 0
local TEXT_EXT = cairo_text_extents_t:create()

local SITE = {
    name = 'JEZERO',
    lat = 18.4447,
    lon = 77.4508,
}

local C = {
    panel = { 0.13, 0.09, 0.08, 0.96 },
    panel2 = { 0.17, 0.12, 0.10, 0.96 },
    edge = { 0.76, 0.36, 0.24, 0.95 },
    edge_soft = { 0.46, 0.24, 0.18, 0.75 },
    rust = { 0.82, 0.34, 0.18, 1.0 },
    dust = { 0.90, 0.60, 0.42, 1.0 },
    bone = { 0.93, 0.87, 0.79, 1.0 },
    muted = { 0.78, 0.66, 0.58, 1.0 },
    faint = { 0.66, 0.56, 0.50, 1.0 },
    atmo = { 0.63, 0.78, 0.86, 1.0 },
    track = { 0.22, 0.16, 0.14, 1.0 },
    sky_day = { 0.86, 0.62, 0.42 },
    sky_night = { 0.12, 0.12, 0.17 },
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function mix(a, b, t)
    t = clamp(t, 0, 1)
    return {
        a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t,
        a[3] + (b[3] - a[3]) * t,
    }
end

local function smooth(t)
    t = clamp(t, 0, 1)
    return t * t * (3 - 2 * t)
end

local function source(cr, c, alpha)
    cairo_set_source_rgba(cr, c[1], c[2], c[3], alpha or c[4] or 1)
end

local function set_font(cr, face, size, bold)
    local weight = bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL
    cairo_select_font_face(cr, face, CAIRO_FONT_SLANT_NORMAL, weight)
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

local function hms(hours)
    local total = math.floor((hours % 24) * 3600 + 0.5)
    local hh = math.floor(total / 3600) % 24
    local mm = math.floor(total / 60) % 60
    local ss = total % 60
    return string.format('%02d:%02d:%02d', hh, mm, ss)
end

local function mars_clock()
    local t = os.time()
    local jd = t / 86400 + 2440587.5
    local msd = (jd - 2405522.0028779) / 1.0274912517
    local sol = math.floor(msd)
    local frac = msd - sol
    local mtc = frac * 24
    local lmst = (mtc + SITE.lon / 15) % 24
    local ls = ((msd - 28892.213995) * 0.52403840) % 360
    local my = 1 + math.floor((msd - 28892.213995) / 668.5991)
    return {
        msd = msd,
        sol = sol,
        frac = frac,
        mtc = mtc,
        lmst = lmst,
        ls = ls,
        my = my,
        earth = os.date('%H:%M:%S'),
    }
end

local function season_name(ls)
    if ls < 90 then return 'N. SPRING' end
    if ls < 180 then return 'N. SUMMER' end
    if ls < 270 then return 'N. AUTUMN' end
    return 'N. WINTER'
end

local function sky_color(lmst)
    if lmst >= 8 and lmst <= 16 then return C.sky_day end
    if lmst >= 6 and lmst < 8 then
        return mix(C.sky_night, C.sky_day, smooth((lmst - 6) / 2))
    end
    if lmst > 16 and lmst <= 20 then
        return mix(C.sky_day, C.sky_night, smooth((lmst - 16) / 4))
    end
    return C.sky_night
end

local function contour(cr, y, amp, phase)
    cairo_new_path(cr)
    cairo_move_to(cr, 20, y)
    for x = 20, 420, 8 do
        local yy = y + math.sin((x + phase) * 0.018) * amp
            + math.sin((x + phase) * 0.007) * amp * 0.45
        cairo_line_to(cr, x, yy)
    end
    source(cr, C.bone, 0.055)
    cairo_set_line_width(cr, 0.7)
    cairo_stroke(cr)
end

local function draw_panel(cr)
    chamfer_path(cr, 8, 8, W - 16, H - 16, 12)
    source(cr, C.panel, 0.96)
    cairo_fill(cr)
    chamfer_path(cr, 8, 8, W - 16, H - 16, 12)
    source(cr, C.edge, 0.92)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
    chamfer_path(cr, 12, 12, W - 24, H - 24, 9)
    source(cr, C.edge_soft, 0.55)
    cairo_set_line_width(cr, 0.7)
    cairo_stroke(cr)
end

local function draw_sky(cr, lmst)
    local x, y, w, h = 18, 50, W - 36, 40
    local sr, sg, sb = sky_color(lmst)[1], sky_color(lmst)[2], sky_color(lmst)[3]
    local sun_x = x + (lmst / 24) * w
    local f = clamp((sun_x - x) / w, 0.001, 0.999)
    local pat = cairo_pattern_create_linear(x, 0, x + w, 0)
    cairo_pattern_add_color_stop_rgba(pat, 0, sr * 0.24, sg * 0.22, sb * 0.28, 1)
    cairo_pattern_add_color_stop_rgba(pat, f, sr, sg, sb, 1)
    cairo_pattern_add_color_stop_rgba(pat, 1, sr * 0.24, sg * 0.22, sb * 0.28, 1)
    cairo_new_path(cr)
    cairo_rectangle(cr, x, y, w, h)
    cairo_set_source(cr, pat)
    cairo_fill(cr)
    cairo_pattern_destroy(pat)

    cairo_new_path(cr)
    cairo_move_to(cr, x, y)
    cairo_line_to(cr, x + w, y)
    cairo_move_to(cr, x, y + h)
    cairo_line_to(cr, x + w, y + h)
    source(cr, C.edge, 0.55)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)

    if lmst >= 6 and lmst <= 20 then
        cairo_new_path(cr)
        cairo_move_to(cr, sun_x, y + 6)
        cairo_line_to(cr, sun_x, y + h - 7)
        source(cr, C.bone, 0.72)
        cairo_set_line_width(cr, 1.4)
        cairo_stroke(cr)
        cairo_new_path(cr)
        cairo_move_to(cr, sun_x - 4, y + h - 7)
        cairo_line_to(cr, sun_x + 4, y + h - 7)
        source(cr, C.bone, 0.45)
        cairo_set_line_width(cr, 0.8)
        cairo_stroke(cr)
    end
end

local function draw_header(cr)
    set_font(cr, 'DejaVu Sans', 17, true)
    local mw = text_width(cr, 'MARS ')
    draw_text(cr, 'MARS', 24, 35, 'DejaVu Sans', 17, C.rust, 1, 'left', true)
    draw_text(cr, 'SOL', 24 + mw, 35, 'DejaVu Sans', 17, C.bone, 1, 'left', true)
    draw_text(cr, SITE.name, W - 24, 34, 'DejaVu Sans', 12, C.muted, 1, 'right', false)
end

local function draw_clock(cr, m)
    draw_text(cr, 'LOCAL SOL TIME', 24, 113, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, hms(m.lmst), 22, 160, 'DejaVu Sans Mono', 50, C.bone, 1, 'left', true)

    draw_text(cr, 'MTC', 308, 113, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, hms(m.mtc), 308, 132, 'DejaVu Sans Mono', 17, C.dust, 1, 'left', false)
    draw_text(cr, 'EARTH', 308, 152, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, m.earth, 308, 170, 'DejaVu Sans Mono', 17, C.bone, 0.95, 'left', false)

    cairo_new_path(cr)
    cairo_move_to(cr, 24, 180)
    cairo_line_to(cr, W - 24, 180)
    source(cr, C.edge_soft, 0.75)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)
end

local function draw_stats(cr, m)
    draw_text(cr, 'SOL', 24, 195, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%d', m.sol), 24, 219, 'DejaVu Sans Mono', 18, C.bone, 1, 'left', true)

    draw_text(cr, 'MARS YEAR', 118, 195, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%d', m.my), 118, 219, 'DejaVu Sans Mono', 18, C.dust, 1, 'left', true)

    draw_text(cr, 'Ls', 220, 195, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%06.1f°', m.ls), 220, 219, 'DejaVu Sans Mono', 18, C.bone, 1, 'left', true)

    draw_text(cr, 'SEASON', 324, 195, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, season_name(m.ls), 324, 219, 'DejaVu Sans', 13, C.atmo, 1, 'left', true)
end

local function draw_progress(cr, m)
    local x, y, w, h = 24, 250, W - 48, 6
    local fill = w * m.frac
    draw_text(cr, 'SOL PROGRESS', 24, 241, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, string.format('%.1f%%', m.frac * 100), W - 24, 241, 'DejaVu Sans Mono', 12, C.muted, 1, 'right', false)

    cairo_new_path(cr)
    cairo_rectangle(cr, x, y, w, h)
    source(cr, C.track, 1)
    cairo_fill(cr)

    cairo_new_path(cr)
    cairo_rectangle(cr, x, y, fill, h)
    source(cr, C.rust, 0.95)
    cairo_fill(cr)

    for i = 0, 24 do
        local tx = x + (w / 24) * i
        cairo_new_path(cr)
        cairo_move_to(cr, tx, y)
        cairo_line_to(cr, tx, y + h)
        source(cr, C.bone, 0.16)
        cairo_set_line_width(cr, 0.6)
        cairo_stroke(cr)
    end

    cairo_new_path(cr)
    cairo_move_to(cr, x, y)
    cairo_line_to(cr, x + w, y)
    cairo_move_to(cr, x, y + h)
    cairo_line_to(cr, x + w, y + h)
    source(cr, C.edge_soft, 0.65)
    cairo_set_line_width(cr, 0.6)
    cairo_stroke(cr)
end

local function draw_footer(cr, m)
    draw_text(cr, 'SITE JEZERO CRATER  ·  18.44N 77.45E', 24, 278, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, string.format('MSD %.3f', m.msd), W - 24, 278, 'DejaVu Sans Mono', 11.5, C.faint, 1, 'right', false)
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

    cairo_save(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR)
    cairo_paint(cr)
    cairo_restore(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER)

    cairo_save(cr)
    cairo_translate(cr, OX, OY)
    cairo_scale(cr, SCALE, SCALE)

    local m = mars_clock()
    draw_panel(cr)
    contour(cr, 228, 5, m.sol)
    contour(cr, 264, 4, m.sol + 70)
    draw_header(cr)
    draw_sky(cr, m.lmst)
    draw_clock(cr, m)
    draw_stats(cr, m)
    draw_progress(cr, m)
    draw_footer(cr, m)

    cairo_restore(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
