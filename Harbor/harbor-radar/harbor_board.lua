require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local STATUS_PATH = XDG_CACHE .. '/conky/harbor-radar/status.json'

local W, H = 720, 495
local ROW_H = 28
local ROWS = 10

local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
    ROWS = math.max(3, math.floor((H - 130) / ROW_H) - 1)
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

local FS = 'DejaVu Sans'
local FM = 'DejaVu Sans Mono'
local TEXT_EXT = cairo_text_extents_t:create()

local cache = {vessels = {}, updated = 0, station = {name = 'Presque Isle'}, error = ''}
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

local function age_str(sec)
    if sec == nil then return '--' end
    if sec < 60 then return string.format('%ds', sec) end
    if sec < 3600 then return string.format('%dm', math.floor(sec / 60)) end
    return string.format('%dh', math.floor(sec / 3600))
end

local function short_name(s, n)
    if not s or s == '' then return 'UNKNOWN' end
    if #s <= n then return s end
    return s:sub(1, n - 3) .. '...'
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
    rrect(cr, 10, 10, W - 20, H - 20, 18)
    local p = cairo_pattern_create_linear(0, 10, 0, H - 10)
    cairo_pattern_add_color_stop_rgba(p, 0, BG2[1], BG2[2], BG2[3], 0.96)
    cairo_pattern_add_color_stop_rgba(p, 1, BG[1], BG[2], BG[3], 0.97)
    cairo_set_source(cr, p)
    cairo_fill(cr)
    cairo_pattern_destroy(p)

    rrect(cr, 18, 18, W - 36, H - 36, 13)
    setc(cr, BRASS2, 0.30)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)

    rrect(cr, 10, 10, W - 20, H - 20, 18)
    setc(cr, BRASS, 0.82)
    cairo_set_line_width(cr, 2.2)
    cairo_stroke(cr)

    local rivets = {{28,28},{W-28,28},{28,H-28},{W-28,H-28},{W/2,28},{W/2,H-28}}
    for _, pt in ipairs(rivets) do
        local rx, ry = pt[1], pt[2]
        cairo_new_path(cr)
        cairo_arc(cr, rx, ry, 3.2, 0, math.pi * 2)
        local rg = cairo_pattern_create_radial(rx-1, ry-1, 0.4, rx, ry, 3.4)
        cairo_pattern_add_color_stop_rgba(rg, 0, BRASS[1], BRASS[2], BRASS[3], 0.95)
        cairo_pattern_add_color_stop_rgba(rg, 1, BRASS_DIM[1], BRASS_DIM[2], BRASS_DIM[3], 0.95)
        cairo_set_source(cr, rg)
        cairo_fill(cr)
        cairo_pattern_destroy(rg)
    end
end

local function draw_header(cr)
    text(cr, 40, 42, 'HARBOR BOARD', BRASS, 19, false, true)
    local st = (cache.station and cache.station.name) or 'Presque Isle'
    text(cr, 42, 61, string.upper(st) .. ' · NEAREST REPORTS', CREAM_DIM, 9, false, false)
    local age = nil
    if cache.updated and cache.updated > 0 then age = os.time() - cache.updated end
    local status = age and (age < 180 and ('LIVE ' .. age_str(age)) or ('STALE ' .. age_str(age))) or 'NO FEED'
    local scol = (age and age < 180) and AMBER or RED
    text_right(cr, W - 42, 42, status, scol, 11, false, true)
    text_right(cr, W - 42, 61, 'AIS AGE SHOWN PER TARGET', CREAM_DIM, 8.5, false, false)
end

local function draw_table(cr)
    local x0 = 34
    local y0 = 72
    local row_h = ROW_H
    local inner_w = W - x0 * 2
    local fracs = {0.245, 0.107, 0.068, 0.068, 0.19, 0.14, 0.08, 0.102}
    local labels = {'VESSEL','RANGE/BRG','SPD','COG','DESTINATION','ETA','AGE','MMSI'}
    local cols = {}
    local acc = 0
    for i, f in ipairs(fracs) do
        cols[i] = {x = x0 + acc * inner_w, w = f * inner_w, label = labels[i]}
        acc = acc + f
    end

    local table_h = row_h * (ROWS + 1) + 8
    rrect(cr, x0, y0, inner_w, table_h, 7)
    setc(cr, {0.05, 0.07, 0.08}, 0.80)
    cairo_fill_preserve(cr)
    setc(cr, BRASS2, 0.45)
    cairo_set_line_width(cr, 1)
    cairo_stroke(cr)

    local hy = y0 + 18
    for i, c in ipairs(cols) do
        if i == 8 then
            text_right(cr, x0 + inner_w - 6, hy, c.label, BRASS, 9.5, false, true)
        else
            text(cr, c.x + 4, hy, c.label, BRASS, 9.5, false, true)
        end
    end
    cairo_new_path(cr)
    cairo_move_to(cr, x0 + 6, hy + 7)
    cairo_line_to(cr, x0 + inner_w - 6, hy + 7)
    setc(cr, BRASS2, 0.55)
    cairo_stroke(cr)

    local vessels = cache.vessels or {}
    local n = math.min(ROWS, #vessels)
    for i = 1, n do
        local v = vessels[i]
        local ry = y0 + row_h * i + 17
        if i % 2 == 0 then
            cairo_new_path(cr)
            cairo_rectangle(cr, x0 + 4, ry - 16, inner_w - 8, row_h - 2)
            setc(cr, CREAM, 0.035)
            cairo_fill(cr)
        end
        local age = tonumber(v.age_s)
        local col, alpha = CREAM, 0.92
        if age and age > 1800 then col, alpha = RED, 0.72
        elseif age and age > 600 then col, alpha = AMBER, 0.82 end

        text(cr, cols[1].x + 4, ry, short_name(v.name, 20), col, 11, false, true, alpha)
        local rng = v.dist_nm and string.format('%.1f', v.dist_nm) or '--'
        local brg = v.bearing_deg and string.format('%.0f', v.bearing_deg) or '--'
        text(cr, cols[2].x + 4, ry, rng .. '/' .. brg, CREAM_DIM, 10.5, true, false, alpha)
        text(cr, cols[3].x + 4, ry, v.sog and string.format('%.1f', v.sog) or '--', CREAM_DIM, 10.5, true, false, alpha)
        text(cr, cols[4].x + 4, ry, v.cog and string.format('%.0f', v.cog) or '--', CREAM_DIM, 10.5, true, false, alpha)
        text(cr, cols[5].x + 4, ry, short_name(v.dest or '--', 20), CREAM_DIM, 10.5, false, false, alpha)
        text_right(cr, cols[6].x + cols[6].w - 6, ry, (v.eta ~= '' and v.eta or '--'), CREAM_DIM, 10.5, true, false, alpha)
        text(cr, cols[7].x + 4, ry, age_str(age), col, 10.5, true, false, alpha)
        text_right(cr, x0 + inner_w - 6, ry, short_name(v.mmsi, 9), CREAM_DIM, 10.5, true, false, alpha)
    end

    if n == 0 then
        text_center(cr, W / 2, y0 + row_h * 3, (cache.error ~= '' and cache.error) or 'NO VESSEL REPORTS IN RANGE', CREAM_DIM, 13, false, false)
    end
end

local function draw_footer(cr)
    local y = H - 50
    text(cr, 40, y + 13, 'DESTINATION / ETA ARE CREW-ENTERED AIS FIELDS · NOT NAVIGATION DATA', CREAM_DIM, 8.5, false, false, 0.8)
    text_center(cr, W / 2, y + 31, cache.attribution or 'Open Waters AIS (https://openwaters.io/ais/)', CREAM_DIM, 8.5, false, false, 0.75)
end

function conky_main()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    layout()
    read_cache()
    draw_plate(cr)
    draw_header(cr)
    draw_table(cr)
    draw_footer(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
