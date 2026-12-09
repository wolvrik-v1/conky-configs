require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local STATUS_PATH = XDG_CACHE .. '/conky/harbor-weather/status.json'

local W, H = 840, 200
local MX0, MX1 = 34, 806
local STRIP_Y, STRIP_H = 150, 26
local MAIN_TOP, MAIN_BOT, MAIN_CY = 28, 142, 91
local TITLE_X, TITLE_W = 34, 176
local WIND_CX, WIND_CY, WIND_R = 266, 91, 30
local WAVE_CX, COND_CX = 370, 478
local FX0, FX1, FCOLS = 538, 806, 8

local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
    MX0 = 34
    MX1 = W - 34
    STRIP_H = 26
    STRIP_Y = H - 24 - STRIP_H
    MAIN_TOP = 28
    MAIN_BOT = STRIP_Y - 8
    MAIN_CY = math.floor((MAIN_TOP + MAIN_BOT) / 2 + 4)
    local gap = 8
    TITLE_X = MX0
    TITLE_W = math.min(182, math.max(148, math.floor(W * 0.205)))
    local wx0 = TITLE_X + TITLE_W + gap
    WIND_R = 30
    WIND_CX = wx0 + 48
    WIND_CY = MAIN_CY
    local waves0 = wx0 + 96 + gap
    WAVE_CX = waves0 + 48
    local cond0 = waves0 + 96 + gap
    COND_CX = cond0 + 52
    FX0 = cond0 + 104 + gap
    FX1 = MX1
    FCOLS = 8
end

local BG = {0.055, 0.094, 0.118}
local BG2 = {0.078, 0.125, 0.153}
local SEA = {0.082, 0.145, 0.176}
local GRID = {0.72, 0.78, 0.74}
local GRID_DIM = {0.42, 0.52, 0.50}
local BRASS = {0.78, 0.62, 0.32}
local BRASS2 = {0.56, 0.43, 0.22}
local BRASS_DIM = {0.40, 0.31, 0.17}
local CREAM = {0.90, 0.87, 0.78}
local CREAM_DIM = {0.67, 0.70, 0.66}
local AMBER = {0.92, 0.72, 0.34}
local RED = {0.86, 0.34, 0.28}
local BLUE = {0.55, 0.72, 0.82}

local FS = 'DejaVu Sans'
local FM = 'DejaVu Sans Mono'
local TEXT_EXT = cairo_text_extents_t:create()

local cache = {current = {}, forecast = {}, alerts = {}, updated = 0, station = {name = 'Presque Isle'}}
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

local function fmt(v, f)
    if v == nil then return '--' end
    local ok, s = pcall(string.format, f, v)
    if ok then return s end
    return '--'
end

local function dir_str(v)
    if v == nil then return '--' end
    return string.format('%.0f°', v)
end

local function age_str(sec)
    if sec == nil then return '--' end
    if sec < 60 then return string.format('%ds', sec) end
    if sec < 3600 then return string.format('%dm', math.floor(sec / 60)) end
    return string.format('%dh', math.floor(sec / 3600))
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
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)

    rrect(cr, 10, 10, W - 20, H - 20, 16)
    setc(cr, BRASS, 0.82)
    cairo_set_line_width(cr, 2.0)
    cairo_stroke(cr)

    local rivets = {{26,26},{W-26,26},{26,H-26},{W-26,H-26},{W/2,26},{W/2,H-26},{26,H/2},{W-26,H/2}}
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

local function feed_age()
    if not cache.updated or cache.updated <= 0 then return nil end
    return os.time() - cache.updated
end

local function draw_title(cr)
    text(cr, TITLE_X, 46, 'HARBOR WEATHER', BRASS, 15, false, true)
    local st = (cache.station and cache.station.name) or 'Presque Isle'
    text(cr, TITLE_X + 1, 64, string.upper(st), CREAM_DIM, 9, false, false)
    text(cr, TITLE_X + 1, 78, 'LAKE ERIE · MARINE', CREAM_DIM, 9, false, false)

    local age = feed_age()
    local label = 'WAITING FOR FEED'
    local col = RED
    if age then
        local hm = os.date('%H:%M', cache.updated)
        if age < 600 then label = 'LIVE · ' .. hm; col = AMBER
        elseif age < 1800 then label = 'AGED ' .. age_str(age); col = AMBER
        else label = 'STALE ' .. age_str(age); col = RED end
    elseif cache.error and cache.error ~= '' then
        label = 'FEED ERROR'
    end
    text(cr, TITLE_X + 1, 97, label, col, 9, false, true)

    local div_x = TITLE_X + TITLE_W + 2
    cairo_new_path(cr)
    cairo_move_to(cr, div_x, MAIN_TOP + 6)
    cairo_line_to(cr, div_x, MAIN_BOT)
    setc(cr, BRASS_DIM, 0.35)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)
end

local function draw_wind_wheel(cr)
    local c = cache.current or {}
    local dir = tonumber(c.wind_dir)
    text_center(cr, WIND_CX, MAIN_TOP + 12, 'WIND', CREAM_DIM, 8, false, true)

    cairo_new_path(cr)
    cairo_arc(cr, WIND_CX, WIND_CY, WIND_R, 0, math.pi * 2)
    setc(cr, SEA, 0.55)
    cairo_fill_preserve(cr)
    setc(cr, BRASS2, 0.55)
    cairo_set_line_width(cr, 1.1)
    cairo_stroke(cr)

    for deg = 0, 330, 30 do
        local a = math.rad(deg)
        local r1 = WIND_R - (deg % 90 == 0 and 7 or 4)
        cairo_new_path(cr)
        cairo_move_to(cr, WIND_CX + math.sin(a) * (WIND_R - 1), WIND_CY - math.cos(a) * (WIND_R - 1))
        cairo_line_to(cr, WIND_CX + math.sin(a) * r1, WIND_CY - math.cos(a) * r1)
        setc(cr, GRID_DIM, 0.5)
        cairo_set_line_width(cr, 0.8)
        cairo_stroke(cr)
    end

    if dir then
        local to = math.rad((dir + 180) % 360)
        local dx, dy = math.sin(to), -math.cos(to)
        local px, py = math.cos(to), math.sin(to)
        local bx = WIND_CX - dx * WIND_R * 0.30
        local by = WIND_CY - dy * WIND_R * 0.30
        local tx = WIND_CX + dx * (WIND_R - 5)
        local ty = WIND_CY + dy * (WIND_R - 5)
        cairo_new_path(cr)
        cairo_move_to(cr, bx, by)
        cairo_line_to(cr, tx, ty)
        setc(cr, AMBER, 0.95)
        cairo_set_line_width(cr, 2.0)
        cairo_stroke(cr)
        cairo_new_path(cr)
        cairo_move_to(cr, tx, ty)
        cairo_line_to(cr, tx - dx * 8 + px * 4, ty - dy * 8 + py * 4)
        cairo_move_to(cr, tx, ty)
        cairo_line_to(cr, tx - dx * 8 - px * 4, ty - dy * 8 - py * 4)
        setc(cr, AMBER, 0.95)
        cairo_set_line_width(cr, 1.8)
        cairo_stroke(cr)
    end

    text_center(cr, WIND_CX, WIND_CY + 7, fmt(c.wind_kt, '%.0f'), CREAM, 20, false, true)
    text_center(cr, WIND_CX, WIND_CY + 19, 'kt', CREAM_DIM, 8, false, true)

    text_center(cr, WIND_CX, MAIN_CY + 40, 'G ' .. fmt(c.gust_kt, '%.0f'), CREAM_DIM, 9, false, false)
    text_center(cr, WIND_CX, MAIN_CY + 52, 'FROM ' .. dir_str(dir), CREAM_DIM, 9, false, false)
end

local function draw_waves(cr)
    local c = cache.current or {}
    text_center(cr, WAVE_CX, MAIN_TOP + 12, 'WAVES', CREAM_DIM, 9, false, true)
    text_center(cr, WAVE_CX, MAIN_CY - 10, fmt(c.wave_m, '%.1f'), BLUE, 22, false, true)
    text_center(cr, WAVE_CX, MAIN_CY + 2, 'METRES', CREAM_DIM, 8, false, false)
    text_center(cr, WAVE_CX, MAIN_CY + 20, fmt(c.wave_period_s, '%.1f') .. ' s period', CREAM, 9, false, false)
    text_center(cr, WAVE_CX, MAIN_CY + 36, 'FROM ' .. dir_str(c.wave_dir), CREAM_DIM, 9, false, false)
end

local function draw_cond(cr)
    local c = cache.current or {}
    text_center(cr, COND_CX, MAIN_TOP + 12, 'AIR', CREAM_DIM, 9, false, true)
    text_center(cr, COND_CX, MAIN_CY - 12, fmt(c.air_temp_c, '%.1f') .. '°', CREAM, 20, false, true)
    text_center(cr, COND_CX, MAIN_CY + 2, 'CELSIUS', CREAM_DIM, 8, false, false)
    text_center(cr, COND_CX, MAIN_CY + 20, fmt(c.pressure_hpa, '%.1f'), CREAM, 12, false, true)
    text_center(cr, COND_CX, MAIN_CY + 34, 'hPa', CREAM_DIM, 9, false, false)
end

local function draw_col_arrow(cr, cx, cy, dir, size, col)
    if not dir then return end
    local to = math.rad((dir + 180) % 360)
    local dx, dy = math.sin(to), -math.cos(to)
    local px, py = math.cos(to), math.sin(to)
    local tx, ty = cx + dx * size, cy + dy * size
    cairo_new_path(cr)
    cairo_move_to(cr, cx - dx * size, cy - dy * size)
    cairo_line_to(cr, tx, ty)
    cairo_move_to(cr, tx, ty)
    cairo_line_to(cr, tx - dx * 4 + px * 2.5, ty - dy * 4 + py * 2.5)
    cairo_move_to(cr, tx, ty)
    cairo_line_to(cr, tx - dx * 4 - px * 2.5, ty - dy * 4 - py * 2.5)
    setc(cr, col, 0.85)
    cairo_set_line_width(cr, 1.1)
    cairo_stroke(cr)
end

local function draw_forecast(cr)
    local list = cache.forecast or {}
    text(cr, FX0, MAIN_TOP + 4, 'NEXT 24 HOURS', CREAM_DIM, 9, false, true)
    text_right(cr, FX1, MAIN_TOP + 4, 'WIND kt · WAVE m', BRASS_DIM, 8, false, false)

    cairo_new_path(cr)
    cairo_move_to(cr, FX0 - 8, MAIN_TOP)
    cairo_line_to(cr, FX0 - 8, MAIN_BOT)
    setc(cr, BRASS_DIM, 0.30)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)

    local n = FCOLS
    local cw = (FX1 - FX0) / n
    for i = 1, n do
        local f = list[i]
        local cx = FX0 + (i - 0.5) * cw
        if i > 1 then
            cairo_new_path(cr)
            cairo_move_to(cr, FX0 + (i - 1) * cw, MAIN_TOP + 2)
            cairo_line_to(cr, FX0 + (i - 1) * cw, MAIN_BOT)
            setc(cr, GRID_DIM, 0.14)
            cairo_set_line_width(cr, 0.8)
            cairo_stroke(cr)
        end
        if f then
            text_center(cr, cx, MAIN_TOP + 22, f.label or '--', CREAM_DIM, 9, false, true)
            draw_col_arrow(cr, cx, MAIN_TOP + 34, tonumber(f.wind_dir), 6, AMBER)
            text_center(cr, cx, MAIN_TOP + 54, fmt(f.wind_kt, '%.0f'), CREAM, 12, false, true)
            text_center(cr, cx, MAIN_TOP + 76, fmt(f.wave_m, '%.1f'), BLUE, 10, false, true)
            text_center(cr, cx, MAIN_TOP + 90, 'g' .. fmt(f.gust_kt, '%.0f'), CREAM_DIM, 8, false, false)
        end
    end
end

local function alert_color(sev)
    if sev == 'Extreme' or sev == 'Severe' then return RED end
    return AMBER
end

local function draw_alert(cr)
    local list = cache.alerts or {}
    local x, y, w, h = MX0, STRIP_Y, MX1 - MX0, STRIP_H
    rrect(cr, x, y, w, h, 5)
    setc(cr, {0.04, 0.06, 0.07}, 0.88)
    cairo_fill(cr)

    local a = list[1]
    if a then
        local col = alert_color(a.severity)
        rrect(cr, x, y, w, h, 5)
        setc(cr, col, 0.70)
        cairo_set_line_width(cr, 1.1)
        cairo_stroke(cr)
        local extra = (#list > 1) and ('  +' .. (#list - 1)) or ''
        local msg = 'ALERT · ' .. string.upper(a.event or 'MARINE')
        local until_txt = a['until']
        if until_txt and until_txt ~= '' then msg = msg .. ' · until ' .. until_txt end
        text(cr, x + 10, y + 17, msg .. extra, col, 10, false, true)
    else
        setc(cr, BRASS_DIM, 0.30)
        rrect(cr, x, y, w, h, 5)
        cairo_set_line_width(cr, 1.0)
        cairo_stroke(cr)
        text(cr, x + 10, y + 17, 'NO ACTIVE MARINE ALERTS', CREAM_DIM, 10, false, false)
    end

    text_right(cr, MX1 - 8, y + 17, 'OPEN-METEO · NWS · NOT FOR NAVIGATION', BRASS_DIM, 8, false, false)
end

function conky_main()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    layout()
    read_cache()
    draw_plate(cr)
    draw_title(cr)
    draw_wind_wheel(cr)
    draw_waves(cr)
    draw_cond(cr)
    draw_forecast(cr)
    draw_alert(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
