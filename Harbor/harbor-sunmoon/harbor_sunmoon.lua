require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local WEATHER_PATH = XDG_CACHE .. '/conky/harbor-weather/status.json'

local W, H = 210, 500
local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
end

local BG = {0.055, 0.094, 0.118}
local BG2 = {0.078, 0.125, 0.153}
local SEA = {0.082, 0.145, 0.176}
local BRASS = {0.78, 0.62, 0.32}
local BRASS2 = {0.56, 0.43, 0.22}
local BRASS_DIM = {0.40, 0.31, 0.17}
local CREAM = {0.90, 0.87, 0.78}
local CREAM_DIM = {0.67, 0.70, 0.66}
local AMBER = {0.92, 0.72, 0.34}
local BLUE = {0.55, 0.72, 0.82}
local MOON = {0.84, 0.86, 0.80}

local FS = 'DejaVu Sans'
local FM = 'DejaVu Sans Mono'
local TEXT_EXT = cairo_text_extents_t:create()

local cache = {station = {name = 'Presque Isle', lat = 42.156, lon = -80.101}}
local last_read = 0

local function clamp(v, lo, hi) if v < lo then return lo end if v > hi then return hi end return v end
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
                        elseif cp < 2048 then out[#out+1] = string.char(192 + math.floor(cp / 64), 128 + (cp % 64))
                        else out[#out+1] = string.char(224 + math.floor(cp / 4096), 128 + (math.floor(cp / 64) % 64), 128 + (cp % 64)) end
                        i = i + 6
                    else i = i + 2 end
                else i = i + 2 end
            else out[#out+1] = c; i = i + 1 end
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
        local arr = {} i = i + 1 skip()
        if str:sub(i, i) == ']' then i = i + 1; return arr end
        while true do skip(); arr[#arr+1] = parse_val(); skip(); local c = str:sub(i,i); if c == ',' then i=i+1 else break end end
        if str:sub(i,i) == ']' then i = i + 1 end
        return arr
    end
    local function parse_obj()
        local obj = {} i = i + 1 skip()
        if str:sub(i, i) == '}' then i = i + 1; return obj end
        while true do skip(); local k = parse_str(); skip(); if str:sub(i,i) == ':' then i=i+1 end; skip(); obj[k]=parse_val(); skip(); local c=str:sub(i,i); if c==',' then i=i+1 else break end end
        if str:sub(i,i) == '}' then i = i + 1 end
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
    if now - last_read < 10 then return end
    last_read = now
    local f = io.open(WEATHER_PATH, 'r')
    if not f then return end
    local s = f:read('*a')
    f:close()
    if not s or s == '' then return end
    local d = json_decode(s)
    if type(d) == 'table' and type(d.station) == 'table' then cache.station = d.station end
end

local function jd_from_unix(t)
    return t / 86400 + 2440587.5
end

local function sun_coords(jd)
    local d = jd - 2451545.0
    local g = math.rad((357.529 + 0.98560028 * d) % 360)
    local q = (280.459 + 0.98564736 * d) % 360
    local L = math.rad((q + 1.915 * math.sin(g) + 0.020 * math.sin(2*g)) % 360)
    local e = math.rad(23.439 - 0.00000036 * d)
    local ra = math.atan2(math.cos(e) * math.sin(L), math.cos(L))
    local dec = math.asin(math.sin(e) * math.sin(L))
    return ra, dec
end

local function local_tz_offset_hours()
    local now = os.time()
    local utc = os.date('!*t', now)
    local loc = os.date('*t', now)
    utc.isdst = loc.isdst
    return os.difftime(os.time(loc), os.time(utc)) / 3600
end

local function sun_altitude(jd, lat, lon)
    local ra, dec = sun_coords(jd)
    local d = jd - 2451545.0
    local gmst = (280.46061837 + 360.98564736629 * d) % 360
    local lst = math.rad((gmst + lon) % 360)
    local ha = lst - ra
    local latr = math.rad(lat)
    return math.deg(math.asin(math.sin(latr) * math.sin(dec) + math.cos(latr) * math.cos(dec) * math.cos(ha)))
end

local function sun_event_time(day_t, lat, lon, target_alt, rising)
    local best = nil
    local prev_alt = nil
    for m = 0, 24*60, 2 do
        local t = day_t + m * 60
        local alt = sun_altitude(jd_from_unix(t), lat, lon)
        if prev_alt then
            if rising and prev_alt < target_alt and alt >= target_alt then
                local frac = (target_alt - prev_alt) / ((alt - prev_alt) ~= 0 and (alt - prev_alt) or 1)
                best = t - 120 + frac * 120
                break
            end
            if (not rising) and prev_alt > target_alt and alt <= target_alt then
                local frac = (prev_alt - target_alt) / ((prev_alt - alt) ~= 0 and (prev_alt - alt) or 1)
                best = t - 120 + frac * 120
                break
            end
        end
        prev_alt = alt
    end
    return best
end

local function moon_phase_info(t)
    local jd = jd_from_unix(t)
    local syn = 29.530588853
    local ref = 2451550.1
    local age = (jd - ref) % syn
    if age < 0 then age = age + syn end
    local phase = age / syn
    local illum = (1 - math.cos(2 * math.pi * phase)) / 2
    local name
    if age < 1.84566 then name = 'New Moon'
    elseif age < 5.53699 then name = 'Waxing Crescent'
    elseif age < 9.22831 then name = 'First Quarter'
    elseif age < 12.91963 then name = 'Waxing Gibbous'
    elseif age < 16.61096 then name = 'Full Moon'
    elseif age < 20.30228 then name = 'Waning Gibbous'
    elseif age < 23.99361 then name = 'Last Quarter'
    elseif age < 27.68493 then name = 'Waning Crescent'
    else name = 'New Moon' end
    return age, illum, name, phase
end

local function moon_altitude(jd, lat, lon)
    local d = jd - 2451545.0
    local L = math.rad((218.316 + 13.176396 * d) % 360)
    local M = math.rad((134.963 + 13.064993 * d) % 360)
    local F = math.rad((93.272 + 13.229350 * d) % 360)
    local lon_m = L + math.rad(6.289) * math.sin(M)
    local lat_m = math.rad(5.128) * math.sin(F)
    local dist = 385001 - 20905 * math.cos(M)
    local e = math.rad(23.439 - 0.00000036 * d)
    local ra = math.atan2(math.sin(lon_m) * math.cos(e) - math.tan(lat_m) * math.sin(e), math.cos(lon_m))
    local dec = math.asin(math.sin(lat_m) * math.cos(e) + math.cos(lat_m) * math.sin(e) * math.sin(lon_m))
    local gmst = (280.46061837 + 360.98564736629 * d) % 360
    local lst = math.rad((gmst + lon) % 360)
    local ha = lst - ra
    local latr = math.rad(lat)
    local alt = math.deg(math.asin(math.sin(latr) * math.sin(dec) + math.cos(latr) * math.cos(dec) * math.cos(ha)))
    local pa = math.asin(math.sin(math.rad(6378.14/384400)) * math.cos(math.rad(alt)))
    return alt - math.deg(pa)
end

local function moon_event_time(day_t, lat, lon, rising)
    local best = nil
    local prev_alt = nil
    for m = 0, 24*60, 5 do
        local t = day_t + m * 60
        local alt = moon_altitude(jd_from_unix(t), lat, lon)
        if prev_alt then
            if rising and prev_alt < 0 and alt >= 0 then
                local frac = (0 - prev_alt) / ((alt - prev_alt) ~= 0 and (alt - prev_alt) or 1)
                best = t - 300 + frac * 300
                break
            end
            if (not rising) and prev_alt > 0 and alt <= 0 then
                local frac = (prev_alt - 0) / ((prev_alt - alt) ~= 0 and (prev_alt - alt) or 1)
                best = t - 300 + frac * 300
                break
            end
        end
        prev_alt = alt
    end
    return best
end

local function fmt_time(t)
    if not t then return '--:--' end
    return os.date('%H:%M', math.floor(t))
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

local function draw_sun_arc(cr, cx, cy, r, rise_t, set_t, now_t)
    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, r, math.pi, 2 * math.pi)
    setc(cr, BRASS_DIM, 0.35)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
    cairo_new_path(cr)
    cairo_move_to(cr, cx - r - 8, cy)
    cairo_line_to(cr, cx + r + 8, cy)
    setc(cr, BRASS2, 0.45)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)

    if rise_t and set_t and set_t > rise_t then
        local p = clamp((now_t - rise_t) / (set_t - rise_t), 0, 1)
        local a = math.pi + p * math.pi
        local sx = cx + math.cos(a) * r
        local sy = cy + math.sin(a) * r
        if now_t >= rise_t and now_t <= set_t then
            cairo_new_path(cr)
            cairo_arc(cr, cx, cy, r, math.pi, a)
            setc(cr, AMBER, 0.55)
            cairo_set_line_width(cr, 2.0)
            cairo_stroke(cr)
            cairo_new_path(cr)
            cairo_arc(cr, sx, sy, 5.5, 0, math.pi * 2)
            setc(cr, AMBER, 0.95)
            cairo_fill(cr)
            cairo_new_path(cr)
            cairo_arc(cr, sx, sy, 8.5, 0, math.pi * 2)
            setc(cr, AMBER, 0.18)
            cairo_fill(cr)
        else
            local nx = cx + (now_t < rise_t and -r or r)
            cairo_new_path(cr)
            cairo_arc(cr, nx, cy, 4.0, 0, math.pi * 2)
            setc(cr, CREAM_DIM, 0.35)
            cairo_fill(cr)
        end
    end
end

local function draw_moon_icon(cr, cx, cy, r, phase)
    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, r, 0, math.pi * 2)
    setc(cr, SEA, 0.9)
    cairo_fill_preserve(cr)
    setc(cr, BRASS2, 0.5)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)

    local p = phase % 1
    local illum = (1 - math.cos(2 * math.pi * p)) / 2
    if illum < 0.01 then return end
    if illum > 0.99 then
        cairo_new_path(cr)
        cairo_arc(cr, cx, cy, r - 1, 0, math.pi * 2)
        setc(cr, MOON, 0.92)
        cairo_fill(cr)
        return
    end

    local k = math.cos(2 * math.pi * p)
    cairo_save(cr)
    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, r - 1, 0, math.pi * 2)
    cairo_clip(cr)
    for y = -(r-1), (r-1) do
        local xlim = math.sqrt(math.max(0, (r-1)*(r-1) - y*y))
        local xn = xlim * k
        local x1, x2
        if p < 0.5 then
            x1, x2 = xn, xlim
        else
            x1, x2 = -xlim, xn
        end
        if x2 > x1 then
            cairo_new_path(cr)
            cairo_rectangle(cr, cx + x1, cy + y, x2 - x1, 1)
            setc(cr, MOON, 0.90)
            cairo_fill(cr)
        end
    end
    cairo_restore(cr)
end

local function draw_row(cr, y, label, value, lc, vc)
    text(cr, 34, y, label, lc or CREAM_DIM, 9, false, true)
    text_right(cr, W - 34, y, value, vc or CREAM, 11, false, true)
end

local function draw_rule(cr, y)
    cairo_new_path(cr)
    cairo_move_to(cr, 30, y)
    cairo_line_to(cr, W - 30, y)
    setc(cr, BRASS_DIM, 0.25)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)
end

local function draw_body(cr)
    local lat = tonumber((cache.station or {}).lat) or 42.156
    local lon = tonumber((cache.station or {}).lon) or -80.101
    local now = os.time()
    local day = os.date('*t', now)
    local day_start = os.time({year=day.year, month=day.month, day=day.day, hour=0, min=0, sec=0, isdst=day.isdst})

    local sr = sun_event_time(day_start, lat, lon, -0.833, true)
    local ss = sun_event_time(day_start, lat, lon, -0.833, false)
    local dawn = sun_event_time(day_start, lat, lon, -6.0, true)
    local dusk = sun_event_time(day_start, lat, lon, -6.0, false)
    local naut_dawn = sun_event_time(day_start, lat, lon, -12.0, true)
    local naut_dusk = sun_event_time(day_start, lat, lon, -12.0, false)

    local mage, millum, mname, mphase = moon_phase_info(now)
    local mr = moon_event_time(day_start, lat, lon, true)
    local ms = moon_event_time(day_start, lat, lon, false)

    text_center(cr, W / 2, 40, 'HARBOR SUN / MOON', BRASS, 11, false, true)
    text_center(cr, W / 2, 56, os.date('%a %d %b %Y', now), CREAM_DIM, 8, false, false)

    draw_sun_arc(cr, W / 2, 132, 62, sr, ss, now)
    text_center(cr, W / 2 - 62, 148, fmt_time(sr), AMBER, 9, true, true)
    text_center(cr, W / 2 + 62, 148, fmt_time(ss), AMBER, 9, true, true)
    text_center(cr, W / 2, 162, 'SUNRISE / SUNSET', CREAM_DIM, 8, false, false)

    draw_rule(cr, 174)
    draw_row(cr, 194, 'CIVIL DAWN', fmt_time(dawn))
    draw_row(cr, 212, 'CIVIL DUSK', fmt_time(dusk))
    draw_row(cr, 230, 'NAUT DAWN', fmt_time(naut_dawn), CREAM_DIM, BLUE)
    draw_row(cr, 248, 'NAUT DUSK', fmt_time(naut_dusk), CREAM_DIM, BLUE)

    local daylen = '--'
    if sr and ss and ss > sr then
        local mins = math.floor((ss - sr) / 60)
        daylen = string.format('%dh %02dm', math.floor(mins/60), mins%60)
    end
    draw_row(cr, 266, 'DAY LENGTH', daylen, CREAM_DIM, AMBER)

    draw_rule(cr, 280)
    text_center(cr, W / 2, 300, 'MOON', BRASS, 10, false, true)
    draw_moon_icon(cr, W / 2, 348, 34, mphase)
    text_center(cr, W / 2, 400, mname, CREAM, 10, false, true)
    text_center(cr, W / 2, 416, string.format('%.0f%% illuminated  ·  day %.1f', millum * 100, mage), CREAM_DIM, 8, false, false)

    draw_row(cr, 440, 'MOONRISE', fmt_time(mr))
    draw_row(cr, 458, 'MOONSET', fmt_time(ms))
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
