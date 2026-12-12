require 'cairo'

local W, H = 640, 300
local SCALE, OX, OY = 1, 0, 0
local TEXT_EXT = cairo_text_extents_t:create()
local CACHE_DIR = (os.getenv('XDG_CACHE_HOME') or (os.getenv('HOME') .. '/.cache')) .. '/conky/mars-weather'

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

local WX = {
    updated = '', source_max_sol = 0, data_source = '', data_source_label = '',
    sol = '', earth_date = '', ls = '', season = '',
    air_min = '', air_max = '', air_mean = '', pressure_min = '', pressure_max = '',
    pressure_mean = '', humidity_mean = '', humidity_max = '', ground_min = '',
    ground_max = '', ground_mean = '', hours = '', coverage_pct = '', error = '',
    series = {},
}
local LAST_RAW = nil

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

local function panel_path(cr, inset, tl, tr, br, bl)
    local x, y, w, h = inset, inset, W - inset * 2, H - inset * 2
    cairo_new_path(cr)
    cairo_move_to(cr, x + tl, y)
    cairo_line_to(cr, x + w - tr, y)
    cairo_line_to(cr, x + w, y + tr)
    cairo_line_to(cr, x + w, y + h - br)
    cairo_line_to(cr, x + w - br, y + h)
    cairo_line_to(cr, x + bl, y + h)
    cairo_line_to(cr, x, y + h - bl)
    cairo_line_to(cr, x, y + tl)
    cairo_close_path(cr)
end

local function parse_series(raw)
    local out = {}
    for row in raw:gmatch('([^;]+)') do
        local f = {}
        for v in row:gmatch('([^,]*)') do f[#f + 1] = v end
        local sol = tonumber(f[1])
        if sol then
            out[#out + 1] = {
                sol = sol,
                tmin = tonumber(f[2]),
                tmax = tonumber(f[3]),
                tmean = tonumber(f[4]),
                pmean = tonumber(f[5]),
            }
        end
    end
    return out
end

local function read_status()
    local f = io.open(CACHE_DIR .. '/status', 'r')
    if not f then return end
    local raw = f:read('*a')
    f:close()
    if raw == LAST_RAW then return end
    LAST_RAW = raw

    WX.series = {}
    for line in raw:gmatch('[^\n]+') do
        local k, v = line:match('^([%w_]+)=(.*)$')
        if k == 'series' then
            WX.series = parse_series(v)
        elseif k == 'source_max_sol' then
            WX.source_max_sol = tonumber(v) or 0
        elseif WX[k] ~= nil then
            WX[k] = v
        end
    end
end

local function parse_date(date)
    local y, m, d = date:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)')
    if not y then return nil end
    return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
end

local function lag_days()
    local t = parse_date(WX.earth_date)
    if not t then return nil end
    return math.max(0, math.floor((os.time() - t) / 86400))
end

local function draw_panel(cr)
    panel_path(cr, 8, 12, 22, 12, 18)
    source(cr, C.panel, 0.96)
    cairo_fill(cr)
    panel_path(cr, 8, 12, 22, 12, 18)
    source(cr, C.edge, 0.95)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
    panel_path(cr, 12, 9, 18, 9, 14)
    source(cr, C.edge_soft, 0.6)
    cairo_set_line_width(cr, 0.7)
    cairo_stroke(cr)
end

local function draw_header(cr)
    set_font(cr, 'DejaVu Sans', 17, true)
    cairo_text_extents(cr, 'MARS ', TEXT_EXT)
    local mw = TEXT_EXT.x_advance
    draw_text(cr, 'MARS', 24, 35, 'DejaVu Sans', 17, C.rust, 1, 'left', true)
    draw_text(cr, 'WEATHER', 24 + mw, 35, 'DejaVu Sans', 17, C.bone, 1, 'left', true)
    draw_text(cr, 'MEDA · JEZERO', W - 34, 34, 'DejaVu Sans', 12, C.muted, 1, 'right', false)
    local src = WX.data_source_label
    if src == '' then src = 'NASA PDS / SOL INDEX' end
    draw_text(cr, src .. ' · DAILY ARCHIVE', 24, 58, 'DejaVu Sans', 12, C.faint, 1, 'left', false)
    local lag = lag_days()
    local lag_text = lag and string.format('LAG %d D', lag) or 'ARCHIVE'
    draw_text(cr, lag_text, W - 34, 58, 'DejaVu Sans', 11.5, C.faint, 1, 'right', false)
end

local function ymap(v, lo, hi, y, h)
    if hi <= lo then return y + h * 0.5 end
    return y + h - (v - lo) / (hi - lo) * h
end

local function draw_temp_chart(cr)
    local x, y, w, h = 230, 96, 376, 88
    local lo, hi = 999, -999
    for _, p in ipairs(WX.series) do
        if p.tmin then lo = math.min(lo, p.tmin) end
        if p.tmax then hi = math.max(hi, p.tmax) end
    end
    if lo == 999 or hi == -999 then lo, hi = -100, 0 end
    lo = math.floor(lo / 10) * 10
    hi = math.ceil(hi / 10) * 10
    local n = #WX.series
    local function xmap(i) return x + ((i - 1) / math.max(1, n - 1)) * w end

    for j = 0, 2 do
        local gy = y + h * j / 2
        cairo_new_path(cr)
        cairo_move_to(cr, x, gy)
        cairo_line_to(cr, x + w, gy)
        source(cr, C.edge_soft, 0.15)
        cairo_set_line_width(cr, 0.5)
        cairo_stroke(cr)
    end

    local began = false
    cairo_new_path(cr)
    for i, p in ipairs(WX.series) do
        if p.tmin and p.tmax then
            cairo_line_to(cr, xmap(i), ymap(p.tmax, lo, hi, y, h))
            began = true
        end
    end
    if began then
        for i = n, 1, -1 do
            local p = WX.series[i]
            if p.tmin and p.tmax then
                cairo_line_to(cr, xmap(i), ymap(p.tmin, lo, hi, y, h))
            end
        end
        cairo_close_path(cr)
        source(cr, C.dust, 0.14)
        cairo_fill(cr)
    end

    local started = false
    cairo_new_path(cr)
    for i, p in ipairs(WX.series) do
        if p.tmean then
            local px, py = xmap(i), ymap(p.tmean, lo, hi, y, h)
            if not started then cairo_move_to(cr, px, py); started = true
            else cairo_line_to(cr, px, py) end
        end
    end
    if started then
        source(cr, C.dust, 0.95)
        cairo_set_line_width(cr, 1.25)
        cairo_stroke(cr)
    end

    if n > 0 and WX.series[n].tmean then
        cairo_new_path(cr)
        cairo_arc(cr, xmap(n), ymap(WX.series[n].tmean, lo, hi, y, h), 2.2, 0, math.pi * 2)
        source(cr, C.bone, 1)
        cairo_fill(cr)
    end

    cairo_new_path(cr)
    cairo_rectangle(cr, x + 0.5, y + 0.5, w - 1, h - 1)
    source(cr, C.edge_soft, 0.4)
    cairo_set_line_width(cr, 0.6)
    cairo_stroke(cr)
end

local function draw_pressure_chart(cr)
    local x, y, w, h = 230, 214, 376, 40
    local lo, hi = 9999, 0
    for _, p in ipairs(WX.series) do
        if p.pmean then
            lo = math.min(lo, p.pmean)
            hi = math.max(hi, p.pmean)
        end
    end
    if lo == 9999 or hi == 0 then lo, hi = 700, 800 end
    lo = math.floor(lo / 10) * 10
    hi = math.ceil(hi / 10) * 10
    local n = #WX.series
    local function xmap(i) return x + ((i - 1) / math.max(1, n - 1)) * w end

    local started = false
    cairo_new_path(cr)
    for i, p in ipairs(WX.series) do
        if p.pmean then
            local px, py = xmap(i), ymap(p.pmean, lo, hi, y, h)
            if not started then cairo_move_to(cr, px, py); started = true
            else cairo_line_to(cr, px, py) end
        end
    end
    if started then
        source(cr, C.atmo, 0.9)
        cairo_set_line_width(cr, 1.15)
        cairo_stroke(cr)
    end

    if n > 0 and WX.series[n].pmean then
        cairo_new_path(cr)
        cairo_arc(cr, xmap(n), ymap(WX.series[n].pmean, lo, hi, y, h), 2.0, 0, math.pi * 2)
        source(cr, C.bone, 1)
        cairo_fill(cr)
    end

    cairo_new_path(cr)
    cairo_rectangle(cr, x + 0.5, y + 0.5, w - 1, h - 1)
    source(cr, C.edge_soft, 0.4)
    cairo_set_line_width(cr, 0.6)
    cairo_stroke(cr)
end

local function val(v, suffix)
    if v == nil or v == '' then return '—' end
    return v .. (suffix or '')
end

local function draw_left(cr)
    draw_text(cr, 'LATEST PUBLISHED SOL', 24, 86, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, val(WX.sol), 24, 124, 'DejaVu Sans Mono', 34, C.bone, 1, 'left', true)
    draw_text(cr, val(WX.earth_date), 24, 144, 'DejaVu Sans', 11.5, C.muted, 1, 'left', false)
    local season = WX.season:gsub('NORTHERN ', 'N. ')
    draw_text(cr, 'Ls ' .. val(WX.ls, '°') .. ' · ' .. val(season), 24, 160, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, val(WX.hours) .. '/24 HRS · ' .. val(WX.coverage_pct, '% COVERAGE'), 24, 176, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)

    cairo_new_path(cr)
    cairo_move_to(cr, 24, 188)
    cairo_line_to(cr, 206, 188)
    source(cr, C.edge_soft, 0.35)
    cairo_set_line_width(cr, 0.6)
    cairo_stroke(cr)

    draw_text(cr, 'AIR MEAN', 24, 204, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, val(WX.air_mean, ' °C'), 24, 222, 'DejaVu Sans Mono', 16, C.dust, 1, 'left', false)
    draw_text(cr, 'PRESSURE', 118, 204, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, val(WX.pressure_mean, ' Pa'), 118, 222, 'DejaVu Sans Mono', 16, C.atmo, 1, 'left', false)
    draw_text(cr, 'HUMIDITY', 24, 242, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, val(WX.humidity_mean, '%'), 24, 260, 'DejaVu Sans Mono', 16, C.bone, 1, 'left', false)
    draw_text(cr, 'GROUND', 118, 242, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, val(WX.ground_mean, ' °C'), 118, 260, 'DejaVu Sans Mono', 16, C.muted, 1, 'left', false)
end

local function draw_charts(cr)
    draw_text(cr, '40-SOL AIR TEMPERATURE', 230, 86, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, 'MIN / MAX BAND', 606, 86, 'DejaVu Sans', 11.5, C.faint, 1, 'right', false)
    draw_temp_chart(cr)
    draw_text(cr, 'DAILY MEAN PRESSURE', 230, 204, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    draw_text(cr, 'Pa', 606, 204, 'DejaVu Sans', 11.5, C.faint, 1, 'right', false)
    draw_pressure_chart(cr)
end

local function draw_footer(cr)
    local src = WX.data_source_label
    if src == '' then src = 'NASA PDS / SOL INDEX' end
    draw_text(cr, 'MEDA DAILY ARCHIVE · NOT REAL-TIME · ' .. src, 24, 280, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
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
    read_status()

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
    draw_left(cr)
    draw_charts(cr)
    draw_footer(cr)

    cairo_restore(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
