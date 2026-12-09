require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local STATUS_PATH = XDG_CACHE .. '/conky/harbor-radar/status.json'

local W, H = 210, 620
local PAGE_SECONDS = 8

local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
end

local BG = {0.055, 0.094, 0.118}
local BG2 = {0.078, 0.125, 0.153}
local BRASS = {0.78, 0.62, 0.32}
local BRASS2 = {0.56, 0.43, 0.22}
local BRASS_DIM = {0.40, 0.31, 0.17}
local CREAM = {0.90, 0.87, 0.78}
local CREAM_DIM = {0.67, 0.70, 0.66}
local AMBER = {0.92, 0.72, 0.34}
local RED = {0.86, 0.34, 0.28}
local CLASS_COLORS = {
    CARGO = {0.90, 0.87, 0.78},
    TANKER = {0.93, 0.52, 0.38},
    TUG = {0.92, 0.74, 0.36},
    FISHING = {0.58, 0.82, 0.60},
    PASSENGER = {0.62, 0.76, 0.92},
    OTHER = {0.70, 0.72, 0.72},
}
local CLASS_ROWS = {
    {'CARGO', 'TANKER', 'TUG'},
    {'FISHING', 'PASSENGER', 'OTHER'},
}

local FS = 'DejaVu Sans'
local FM = 'DejaVu Sans Mono'
local TEXT_EXT = cairo_text_extents_t:create()

local cache = {vessels = {}, updated = 0}
local last_read = 0

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end
local function setc(cr, c, a) cairo_set_source_rgba(cr, c[1], c[2], c[3], a or 1) end

local function rrect(cr, x, y, w, h, r)
    r = math.max(0, math.min(r, w * 0.5, h * 0.5))
    cairo_new_path(cr)
    cairo_move_to(cr, x + r, y)
    cairo_line_to(cr, x + w - r, y)
    cairo_arc(cr, x + w - r, y + r, r, -math.pi / 2, 0)
    cairo_line_to(cr, x + w, y + h - r)
    cairo_arc(cr, x + w - r, y + h - r, r, 0, math.pi / 2)
    cairo_line_to(cr, x + r, y + h)
    cairo_arc(cr, x + r, y + h - r, r, math.pi / 2, math.pi)
    cairo_line_to(cr, x, y + r)
    cairo_arc(cr, x + r, y + r, r, math.pi, 3 * math.pi / 2)
    cairo_close_path(cr)
end

local function setfont(cr, size, mono, bold)
    cairo_select_font_face(cr, mono and FM or FS, CAIRO_FONT_SLANT_NORMAL,
        bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
    cairo_set_font_size(cr, size)
end

local function text(cr, x, y, s, col, size, mono, bold, a)
    if not s or s == '' then return end
    setfont(cr, size, mono, bold)
    setc(cr, col, a or 1)
    cairo_move_to(cr, x, y)
    cairo_show_text(cr, s)
end

local function text_center(cr, cx, y, s, col, size, mono, bold, a)
    if not s or s == '' then return end
    setfont(cr, size, mono, bold)
    cairo_text_extents(cr, s, TEXT_EXT)
    local x = cx - (TEXT_EXT.width / 2 + TEXT_EXT.x_bearing)
    setc(cr, col, a or 1)
    cairo_move_to(cr, x, y)
    cairo_show_text(cr, s)
end

local function text_right(cr, rx, y, s, col, size, mono, bold, a)
    if not s or s == '' then return end
    setfont(cr, size, mono, bold)
    cairo_text_extents(cr, s, TEXT_EXT)
    local x = rx - (TEXT_EXT.width + TEXT_EXT.x_bearing)
    setc(cr, col, a or 1)
    cairo_move_to(cr, x, y)
    cairo_show_text(cr, s)
end

local function fit_text(cr, s, maxw, size, mono, bold)
    if not s or s == '' then return '' end
    setfont(cr, size, mono, bold)
    cairo_text_extents(cr, s, TEXT_EXT)
    if TEXT_EXT.x_advance <= maxw then return s end
    local t = s
    while #t > 1 do
        t = t:sub(1, #t - 1)
        cairo_text_extents(cr, t .. '...', TEXT_EXT)
        if TEXT_EXT.x_advance <= maxw then return t .. '...' end
    end
    return s:sub(1, 1)
end

local function fmt(v, f)
    if v == nil then return '--' end
    local ok, s = pcall(string.format, f, v)
    if ok then return s end
    return '--'
end

local function dir16(v)
    if v == nil then return '--' end
    local d = {"N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"}
    local i = math.floor(((tonumber(v) or 0) / 22.5) + 0.5) % 16 + 1
    return d[i]
end

local function age_str(sec)
    if sec == nil then return '--' end
    if sec < 60 then return string.format('%ds', sec) end
    if sec < 3600 then return string.format('%dm', math.floor(sec / 60)) end
    return string.format('%dh', math.floor(sec / 3600))
end

local function vessel_class(v)
    local t = tonumber(v and v.type)
    if t then
        if t >= 70 and t <= 79 then return 'CARGO' end
        if t >= 80 and t <= 89 then return 'TANKER' end
        if t == 31 or t == 32 or t == 52 then return 'TUG' end
        if t == 30 then return 'FISHING' end
        if t >= 60 and t <= 69 then return 'PASSENGER' end
    end
    return 'OTHER'
end

local function vessel_color(v)
    local cls = vessel_class(v)
    local col = CLASS_COLORS[cls] or CLASS_COLORS.OTHER
    local age = tonumber(v and v.age_s)
    local alpha = 0.95
    if age and age > 1800 then alpha = 0.38
    elseif age and age > 600 then alpha = 0.62 end
    return col, alpha, cls
end

local function json_decode(str)
    local i = 1
    local function skip()
        while true do
            local c = str:sub(i, i)
            if c == '' then return end
            if c == ' ' or c == '\n' or c == '\r' or c == '\t' then i = i + 1 else return end
        end
    end
    local function parse_str()
        if str:sub(i, i) ~= '"' then return nil end
        i = i + 1
        local out = {}
        while i <= #str do
            local c = str:sub(i, i)
            if c == '"' then i = i + 1; return table.concat(out) end
            if c == '\\' then
                local n = str:sub(i + 1, i + 1)
                if n == '"' or n == '\\' or n == '/' then out[#out+1] = n; i = i + 2
                elseif n == 'n' then out[#out+1] = '\n'; i = i + 2
                elseif n == 'r' then out[#out+1] = '\r'; i = i + 2
                elseif n == 't' then out[#out+1] = '\t'; i = i + 2
                elseif n == 'u' then
                    local hex = str:sub(i + 2, i + 5)
                    if #hex == 4 then
                        local cp = tonumber(hex, 16) or 63
                        if cp < 128 then out[#out+1] = string.char(cp)
                        elseif cp < 2048 then
                            out[#out+1] = string.char(192 + math.floor(cp / 64), 128 + (cp % 64))
                        else
                            out[#out+1] = string.char(224 + math.floor(cp / 4096), 128 + (math.floor(cp / 64) % 64), 128 + (cp % 64))
                        end
                        i = i + 6
                    else i = i + 2 end
                else i = i + 2 end
            else
                out[#out+1] = c
                i = i + 1
            end
        end
        return table.concat(out)
    end
    local function parse_num()
        local s, e = str:find('^-?%d+%.?%d*[eE]?[+-]?%d*', i)
        if not s then return nil end
        i = e + 1
        return tonumber(str:sub(s, e))
    end
    local parse_val
    local function parse_arr()
        local arr = {}
        i = i + 1
        skip()
        if str:sub(i, i) == ']' then i = i + 1; return arr end
        while true do
            skip()
            local v = parse_val()
            arr[#arr+1] = v
            skip()
            local c = str:sub(i, i)
            if c == ',' then i = i + 1 else break end
        end
        if str:sub(i, i) == ']' then i = i + 1 end
        return arr
    end
    local function parse_obj()
        local obj = {}
        i = i + 1
        skip()
        if str:sub(i, i) == '}' then i = i + 1; return obj end
        while true do
            skip()
            local k = parse_str()
            skip()
            if str:sub(i, i) == ':' then i = i + 1 end
            skip()
            obj[k] = parse_val()
            skip()
            local c = str:sub(i, i)
            if c == ',' then i = i + 1 else break end
        end
        if str:sub(i, i) == '}' then i = i + 1 end
        return obj
    end
    parse_val = function()
        skip()
        local c = str:sub(i, i)
        if c == '"' then return parse_str() end
        if c == '{' then return parse_obj() end
        if c == '[' then return parse_arr() end
        if c == 't' and str:sub(i, i + 3) == 'true' then i = i + 4; return true end
        if c == 'f' and str:sub(i, i + 4) == 'false' then i = i + 5; return false end
        if c == 'n' and str:sub(i, i + 3) == 'null' then i = i + 4; return nil end
        return parse_num()
    end
    local ok, res = pcall(parse_val)
    if ok then return res end
    return nil
end

local function read_cache()
    local now = os.time()
    if now - last_read < 2 then return end
    last_read = now
    local f = io.open(STATUS_PATH, 'r')
    if not f then return end
    local s = f:read('*a')
    f:close()
    if not s or s == '' then return end
    local d = json_decode(s)
    if type(d) == 'table' then cache = d end
end

local function draw_plate(cr)
    rrect(cr, 10, 10, W - 20, H - 20, 16)
    local p = cairo_pattern_create_linear(0, 10, 0, H - 10)
    cairo_pattern_add_color_stop_rgba(p, 0, BG2[1], BG2[2], BG2[3], 0.96)
    cairo_pattern_add_color_stop_rgba(p, 1, BG[1], BG[2], BG[3], 0.97)
    cairo_set_source(cr, p)
    cairo_fill(cr)
    cairo_pattern_destroy(p)
    rrect(cr, 17, 17, W - 34, H - 34, 12)
    setc(cr, BRASS2, 0.30)
    cairo_set_line_width(cr, 1.1)
    cairo_stroke(cr)
    rrect(cr, 10, 10, W - 20, H - 20, 16)
    setc(cr, BRASS, 0.82)
    cairo_set_line_width(cr, 2.0)
    cairo_stroke(cr)
    local rivets = {{26,26},{W-26,26},{26,H-26},{W-26,H-26},{W/2,26},{W/2,H-26}}
    for _, pt in ipairs(rivets) do
        local rx, ry = pt[1], pt[2]
        cairo_new_path(cr)
        cairo_arc(cr, rx, ry, 3.0, 0, math.pi * 2)
        local rg = cairo_pattern_create_radial(rx-1, ry-1, 0.4, rx, ry, 3.2)
        cairo_pattern_add_color_stop_rgba(rg, 0, BRASS[1], BRASS[2], BRASS[3], 0.95)
        cairo_pattern_add_color_stop_rgba(rg, 1, BRASS_DIM[1], BRASS_DIM[2], BRASS_DIM[3], 0.95)
        cairo_set_source(cr, rg)
        cairo_fill(cr)
        cairo_pattern_destroy(rg)
    end
end



local function draw_legend(cr)
    local y = H - 54
    for _, row in ipairs(CLASS_ROWS) do
        local widths, total = {}, 0
        for i, cls in ipairs(row) do
            setfont(cr, 7, false, false)
            cairo_text_extents(cr, cls, TEXT_EXT)
            widths[i] = 5 + 4 + TEXT_EXT.width
            total = total + widths[i] + (i > 1 and 8 or 0)
        end
        local x = (W - total) / 2
        for i, cls in ipairs(row) do
            local col = CLASS_COLORS[cls] or CLASS_COLORS.OTHER
            cairo_new_path(cr)
            cairo_rectangle(cr, x, y - 5, 5, 5)
            setc(cr, col, 0.95)
            cairo_fill(cr)
            text(cr, x + 9, y, cls, CREAM_DIM, 7, false, false, 0.9)
            x = x + widths[i] + 8
        end
        y = y + 12
    end
end

local function draw_body(cr)
    local vessels = cache.vessels or {}
    local now = os.time()
    local age = nil
    if cache.updated and cache.updated > 0 then age = now - cache.updated end
    local stamp = 'NO FEED'
    local scol = RED
    if age then
        if age < 180 then stamp = 'LIVE ' .. os.date('%H:%M', cache.updated); scol = AMBER
        else stamp = 'STALE ' .. age_str(age); scol = RED end
    end

    local left, right = 28, W - 28
    local y = 82
    local row_h = 44
    local max_rows = math.max(1, math.floor((H - y - 44) / row_h))
    local pages = math.max(1, math.ceil(#vessels / max_rows))
    local page = (math.floor(now / PAGE_SECONDS) % pages) + 1
    local first = (page - 1) * max_rows + 1
    local last = math.min(#vessels, first + max_rows - 1)

    text_center(cr, W / 2, 40, 'HARBOR TRAFFIC', BRASS, 12, false, true)
    text(cr, left, 40, page .. '/' .. pages, CREAM_DIM, 8, true, false, 0.9)
    text_center(cr, W / 2, 56, stamp .. '  ·  ' .. tostring(#vessels) .. ' VESSELS', scol, 8, false, true)

    if #vessels == 0 then
        text_center(cr, W / 2, 120, 'No AIS targets in range', CREAM_DIM, 9, false, false)
    else
        for i = first, last do
            local v = vessels[i]
            local nx = left + 21
            local name = fit_text(cr, tostring(v.name or 'UNKNOWN'), right - nx, 10, false, true)
            local col, alpha = vessel_color(v)
            text(cr, left, y, string.format('%02d', i), BRASS, 9, true, true, 0.9)
            text(cr, nx, y, name, col, 10, false, true, alpha)
            local dist = fmt(v.dist_nm, '%.1f') .. ' nm'
            local brg = dir16(v.bearing_deg) .. ' ' .. fmt(v.bearing_deg, '%.0f') .. '°'
            local sog = fmt(v.sog, '%.1f') .. ' kt'
            text(cr, nx, y + 16, dist .. '  ' .. brg, CREAM_DIM, 8, false, false)
            text_right(cr, right, y + 16, sog, AMBER, 9, true, true)
            cairo_new_path(cr)
            cairo_move_to(cr, left, y + 24)
            cairo_line_to(cr, right, y + 24)
            setc(cr, BRASS_DIM, 0.20)
            cairo_set_line_width(cr, 0.7)
            cairo_stroke(cr)
            y = y + row_h
        end
    end

    draw_legend(cr)
    text_center(cr, W / 2, H - 28, 'NEAREST FIRST  ·  AUTO-PAGE  ·  OPEN WATERS AIS', BRASS_DIM, 7, false, false)
end

function conky_main()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    layout()
    read_cache()
    draw_plate(cr)
    draw_body(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
