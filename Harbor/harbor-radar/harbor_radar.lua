require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local STATUS_PATH = XDG_CACHE .. '/conky/harbor-radar/status.json'

local RANGE_NM = tonumber(os.getenv('HARBOR_RADAR_RANGE_NM') or '') or 60
if RANGE_NM ~= 40 and RANGE_NM ~= 60 and RANGE_NM ~= 80 then RANGE_NM = 60 end

local W, H = 520, 560
local CX, CY, R = 260, 290, 180
local HEADER_H = 66
local FOOTER_H = 54

local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
    R = math.min((W - 96) / 2, (H - 198) / 2)
    if R < 40 then R = 40 end
    CX = W / 2
    CY = HEADER_H + 30 + R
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
local CLASS_COLORS = {
    CARGO = {0.90, 0.87, 0.78},
    TANKER = {0.93, 0.52, 0.38},
    TUG = {0.92, 0.74, 0.36},
    FISHING = {0.58, 0.82, 0.60},
    PASSENGER = {0.62, 0.76, 0.92},
    OTHER = {0.70, 0.72, 0.72},
}
local OWN = {0.96, 0.82, 0.42}
local LAND = {0.30, 0.33, 0.26}
local LAND_EDGE = {0.60, 0.60, 0.45}

local SHORE = {
    { -83.0768,42.3044, -83.0900,42.2852, -83.0983,42.2629, -83.1130,42.1380, -83.1240,42.0901, -83.1236,42.0721, -83.1068,42.0556, -83.0514,42.0450, -83.0232,42.0303, -82.9895,42.0235, -82.9590,42.0032, -82.9188,41.9888, -82.8742,41.9844, -82.8294,41.9897, -82.7125,42.0353, -82.6676,42.0441, -82.6227,42.0380, -82.5822,42.0168, -82.5487,41.9873, -82.5231,41.9520, -82.5066,41.9137, -82.4991,41.9137, -82.5066,41.9282, -82.4867,42.0350, -82.4577,42.0656, -82.3869,42.1260, -82.3700,42.1366, -82.1230,42.2358, -82.0846,42.2549, -82.0612,42.2614, -81.9237,42.2637, -81.9312,42.2843, -81.8556,42.3253, -81.8591,42.3014, -81.8869,42.2752, -81.8971,42.2564, -81.8740,42.2505, -81.8566,42.2590, -81.8457,42.2776, -81.8375,42.3229, -81.8188,42.3594, -81.8145,42.3771, -81.7932,42.4047, -81.6569,42.4827, -81.5402,42.5716, -81.5053,42.5825, -81.4790,42.6005, -81.4581,42.6090, -81.4173,42.6202, -81.3591,42.6494, -81.2290,42.6697, -80.9325,42.6667, -80.7556,42.6343, -80.7036,42.6117, -80.5775,42.5908, -80.5112,42.5722, -80.3583,42.5793, -80.2516,42.5581, -80.1526,42.5513, -80.1097,42.5425, -80.0737,42.5569, -80.0461,42.5581, -80.0956,42.5713, -80.3000,42.5825, -80.3286,42.5890, -80.3411,42.6031, -80.4434,42.5996, -80.4538,42.6182, -80.4440,42.6373, -80.4039,42.6717, -80.3704,42.6882, -80.3580,42.6711, -80.3479,42.6679, -80.3348,42.6797, -80.3184,42.7206, -80.2880,42.7356, -80.2317,42.7777, -80.1877,42.7924, -79.8748,42.8324, -79.8346,42.8324, -79.7173,42.8672, -79.6429,42.8451, -79.6062,42.8586, -79.5791,42.8616, -79.4955,42.8575, -79.4845,42.8595, -79.4604,42.8781, -79.4470,42.8807, -79.3685,42.8731, -79.2029,42.8801, -79.1561,42.8734, -79.1130,42.8536, -79.0949,42.8501, -79.0872,42.8634, -79.0767,42.8704, -78.9654,42.8899, -78.9435,42.8990, -78.9258,42.9113, -78.9153,42.9319, -78.9270,42.9458, -78.9705,42.9620, -79.0198,42.9896, -79.0422,43.0100, -79.0425,43.0276, -79.0319,43.0553, -79.0755,43.0888, -79.0662,43.1062, -79.0262,43.0865, -78.9149,43.0765, -78.8880,43.0515, -78.8931,43.0294, -78.9280,43.0020, -78.9364,42.9796, -78.9321,42.9708, -78.9090,42.9523, -78.9017,42.9081, -78.8694,42.8545, -78.8675,42.8224, -78.8709,42.7983, -78.8806,42.7806, -78.9159,42.7574, -78.9939,42.7312, -79.0313,42.7141, -79.0593,42.6885, -79.0803,42.6517, -79.0964,42.6343, -79.1221,42.6229, -79.1388,42.5958, -79.1561,42.5769, -79.2352,42.5569, -79.2559,42.5354, -79.3083,42.5098, -79.3684,42.4898, -79.3941,42.4657, -79.4239,42.4545, -79.4708,42.4071, -79.5267,42.3838, -79.5601,42.3582, -79.6284,42.3388, -79.7035,42.2944, -79.7315,42.2843, -79.7518,42.2720, -79.8891,42.2296, -79.9330,42.2055, -79.9742,42.1954, -80.0192,42.1672, -80.0619,42.1554, -80.1110,42.1316, -80.1355,42.1260, -80.1355,42.1336, -80.1166,42.1513, -80.0872,42.1545, -80.0768,42.1581, -80.0673,42.1672, -80.0896,42.1743, -80.1496,42.1413, -80.1626,42.1183, -80.1820,42.1110, -80.2107,42.0924, -80.3758,42.0235, -80.4393,42.0138, -80.4702,41.9970, -80.7806,41.9190, -80.8124,41.9017, -80.8693,41.8934, -80.8960,41.8728, -80.9317,41.8672, -80.9572,41.8552, -81.0262,41.8454, -81.3484,41.7295, -81.6722,41.5222, -81.7090,41.5134, -81.7430,41.4975, -81.7667,41.4954, -81.8078,41.5096, -81.8391,41.4922, -81.8775,41.4901, -81.9979,41.5119, -82.0408,41.5110, -82.1732,41.4828, -82.2509,41.4501, -82.2943,41.4410, -82.3631,41.4389, -82.4384,41.3992, -82.4582,41.3936, -82.5048,41.3957, -82.5465,41.4116, -82.6164,41.4545, -82.6507,41.4687, -82.6741,41.4925, -82.6847,41.4954, -82.6717,41.4740, -82.6090,41.4277, -82.6571,41.4542, -82.6839,41.4645, -82.7090,41.4687, -82.7596,41.4628, -82.7877,41.4760, -82.8291,41.4707, -82.8785,41.4469, -82.9256,41.4325, -82.9590,41.4545, -82.9795,41.4436, -82.9887,41.4460, -82.9926,41.4581, -83.0615,41.4619, -83.0453,41.4684, -83.0091,41.4695, -82.9926,41.4760, -82.9792,41.4687, -82.9590,41.4893, -82.9397,41.4943, -82.8454,41.5046, -82.8218,41.4954, -82.8001,41.5087, -82.7664,41.5152, -82.6984,41.5172, -82.7109,41.5431, -82.7210,41.5481, -82.7590,41.5517, -82.7856,41.5437, -82.8045,41.5581, -82.8282,41.5864, -82.8458,41.5917, -82.8464,41.5735, -82.8560,41.5508, -82.8845,41.5364, -82.9378,41.5314, -82.9895,41.5437, -83.0189,41.5537, -83.0700,41.6017, -83.0956,41.6197, -83.1222,41.6197, -83.1561,41.6261, -83.2185,41.6462, -83.2448,41.6603, -83.2915,41.6977, -83.3148,41.7089, -83.3663,41.7015, -83.4591,41.7215, -83.4646,41.7292, -83.4662,41.7462, -83.4624,41.7595, -83.4531,41.7674, -83.4418,41.7692, -83.4246,41.7636, -83.4207,41.8104, -83.4126,41.8275, -83.3708,41.8775, -83.3541,41.8896, -83.3358,41.8872, -83.3264,41.9149, -83.3096,41.9352, -83.2871,41.9435, -83.2602,41.9343, -83.2528,41.9597, -83.2572,41.9723, -83.2669,41.9826, -83.2370,41.9853, -83.2213,41.9947, -83.1994,42.0380, -83.1782,42.0168, -83.1880,42.0509, -83.1994,42.0653, -83.1969,42.0795, -83.1879,42.0954, -83.1919,42.1057, -83.1782,42.1260, -83.1461,42.2328, -83.1255,42.2684, -83.0816,42.3091 },
    { -78.9817,42.9790, -78.9644,42.9764, -78.9127,43.0370, -78.9086,43.0494, -78.9174,43.0585, -78.9589,43.0709, -79.0114,43.0653, -79.0098,43.0509, -79.0231,43.0170, -79.0220,43.0105, -78.9981,42.9911 },
    { -83.1449,42.1077, -83.1418,42.1372, -83.1434,42.1949, -83.1509,42.1887, -83.1668,42.1325, -83.1698,42.1024, -83.1577,42.0924 },
    { -82.6383,41.7474, -82.6227,41.7498, -82.6287,41.7598, -82.6443,41.8245, -82.6443,41.8381, -82.6775,41.8081, -82.6844,41.7954, -82.6835,41.7336, -82.6748,41.7295, -82.6623,41.7330 },
}

local FS = 'DejaVu Sans'
local FM = 'DejaVu Sans Mono'
local TEXT_EXT = cairo_text_extents_t:create()

local cache = {vessels = {}, updated = 0, station = {name = 'Presque Isle', lat = 42.156, lon = -80.101}, error = ''}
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
    return s:sub(1, n)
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

    local rivets = {{28,28},{W-28,28},{28,H-28},{W-28,H-28},{W/2,28},{W/2,H-28},{28,H/2},{W-28,H/2}}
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
    text(cr, 40, 46, 'HARBOR RADAR', BRASS, 17, false, true)
    local st = (cache.station and cache.station.name) or 'Presque Isle'
    text(cr, 42, 66, string.upper(st) .. ' · LAKE ERIE', CREAM_DIM, 9, false, false)
    local age = nil
    if cache.updated and cache.updated > 0 then age = os.time() - cache.updated end
    local status = 'NO FEED'
    local scol = RED
    if age then
        if age < 180 then status = 'FEED LIVE ' .. age_str(age); scol = AMBER
        else status = 'FEED STALE ' .. age_str(age); scol = RED end
    end
    if cache.error and cache.error ~= '' and not age then
        status = 'FEED ERROR'
    end
    local bw, bh = 150, 30
    local bx, by = W - 38 - bw, 28
    rrect(cr, bx, by, bw, bh, 6)
    setc(cr, {0.05, 0.07, 0.08}, 0.9)
    cairo_fill_preserve(cr)
    setc(cr, scol, 0.75)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)
    text_center(cr, bx + bw / 2, by + 19, status, scol, 10, false, true)
end

local function draw_compass_rose(cr)
    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, R + 14, 0, math.pi * 2)
    setc(cr, BRASS_DIM, 0.35)
    cairo_set_line_width(cr, 10)
    cairo_stroke(cr)

    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, R + 10, 0, math.pi * 2)
    setc(cr, BRASS2, 0.70)
    cairo_set_line_width(cr, 1.4)
    cairo_stroke(cr)

    for deg = 0, 359, 10 do
        local a = (deg - 90) * math.pi / 180
        local major = (deg % 30 == 0)
        local card = (deg % 90 == 0)
        local r1 = R + (card and 2 or (major and 5 or 7))
        local r2 = R + 12
        cairo_new_path(cr)
        cairo_move_to(cr, CX + math.cos(a) * r1, CY + math.sin(a) * r1)
        cairo_line_to(cr, CX + math.cos(a) * r2, CY + math.sin(a) * r2)
        setc(cr, major and BRASS or GRID_DIM, major and 0.8 or 0.45)
        cairo_set_line_width(cr, card and 1.8 or (major and 1.2 or 0.8))
        cairo_stroke(cr)
    end

    local labels = {{0,'N',AMBER},{90,'E',CREAM_DIM},{180,'S',CREAM_DIM},{270,'W',CREAM_DIM}}
    for _, l in ipairs(labels) do
        local a = (l[1] - 90) * math.pi / 180
        local tx = CX + math.cos(a) * (R + 28)
        local ty = CY + math.sin(a) * (R + 28)
        text_center(cr, tx, ty + 5, l[2], l[3], 13, false, true)
    end
end

local function project_xy(lat, lon, sla, slo)
    local Rearth = 3440.065
    local p1 = math.rad(sla)
    local p2 = math.rad(lat)
    local dl = math.rad(lon - slo)
    local dp = p2 - p1
    local a = math.sin(dp / 2) ^ 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ^ 2
    local dnm = 2 * Rearth * math.asin(math.min(1, math.sqrt(a)))
    local brg = math.atan2(math.sin(dl) * math.cos(p2),
        math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl))
    local rr = (dnm / RANGE_NM) * R
    local ang = brg - math.pi / 2
    return CX + math.cos(ang) * rr, CY + math.sin(ang) * rr
end

local function shore_path(cr, ring, sla, slo)
    for i = 1, #ring, 2 do
        local x, y = project_xy(ring[i + 1], ring[i], sla, slo)
        if i == 1 then cairo_move_to(cr, x, y) else cairo_line_to(cr, x, y) end
    end
    cairo_close_path(cr)
end

local function draw_land(cr)
    if #SHORE == 0 then return end
    local sta = cache.station or {}
    local sla = tonumber(sta.lat) or 42.156
    local slo = tonumber(sta.lon) or -80.101

    cairo_new_path(cr)
    cairo_rectangle(cr, CX - R - 24, CY - R - 24, 2 * R + 48, 2 * R + 48)
    for _, ring in ipairs(SHORE) do
        shore_path(cr, ring, sla, slo)
    end
    cairo_set_fill_rule(cr, CAIRO_FILL_RULE_EVEN_ODD)
    setc(cr, LAND, 0.55)
    cairo_fill(cr)
    cairo_set_fill_rule(cr, CAIRO_FILL_RULE_WINDING)

    for _, ring in ipairs(SHORE) do
        cairo_new_path(cr)
        shore_path(cr, ring, sla, slo)
        setc(cr, LAND_EDGE, 0.70)
        cairo_set_line_width(cr, 0.9)
        cairo_stroke(cr)
    end
end

local function draw_scope(cr)
    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, R, 0, math.pi * 2)
    local sea = cairo_pattern_create_radial(CX, CY - R * 0.2, R * 0.1, CX, CY, R)
    cairo_pattern_add_color_stop_rgba(sea, 0, SEA[1] + 0.03, SEA[2] + 0.04, SEA[3] + 0.04, 0.98)
    cairo_pattern_add_color_stop_rgba(sea, 1, SEA[1], SEA[2], SEA[3], 0.98)
    cairo_set_source(cr, sea)
    cairo_fill(cr)
    cairo_pattern_destroy(sea)

    cairo_save(cr)
    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, R - 1, 0, math.pi * 2)
    cairo_clip(cr)

    draw_land(cr)

    for _, rn in ipairs({20, 40, 60, 80}) do
        if rn <= RANGE_NM then
            local rr = (rn / RANGE_NM) * R
            cairo_new_path(cr)
            cairo_arc(cr, CX, CY, rr, 0, math.pi * 2)
            setc(cr, GRID, rn == RANGE_NM and 0.42 or 0.26)
            cairo_set_line_width(cr, rn == RANGE_NM and 1.1 or 0.8)
            if rn ~= RANGE_NM then cairo_set_dash(cr, {4, 4}, 0) end
            cairo_stroke(cr)
            cairo_set_dash(cr, {}, 0)
            text(cr, CX + 8, CY - rr - 5, tostring(rn) .. ' NM', CREAM_DIM, 8.5, true, false, 0.9)
        end
    end

    for deg = 0, 359, 30 do
        local a = (deg - 90) * math.pi / 180
        cairo_new_path(cr)
        cairo_move_to(cr, CX + math.cos(a) * 18, CY + math.sin(a) * 18)
        cairo_line_to(cr, CX + math.cos(a) * (R - 2), CY + math.sin(a) * (R - 2))
        setc(cr, GRID, (deg % 90 == 0) and 0.28 or 0.16)
        cairo_set_line_width(cr, (deg % 90 == 0) and 1.0 or 0.7)
        cairo_set_dash(cr, {3, 5}, 0)
        cairo_stroke(cr)
        cairo_set_dash(cr, {}, 0)
    end

    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, 4.0, 0, math.pi * 2)
    setc(cr, OWN, 0.95)
    cairo_fill(cr)
    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, 9.0, 0, math.pi * 2)
    setc(cr, OWN, 0.55)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)

    cairo_restore(cr)

    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, R, 0, math.pi * 2)
    setc(cr, BRASS2, 0.85)
    cairo_set_line_width(cr, 1.6)
    cairo_stroke(cr)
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

local function ship_color(v)
    local cls = vessel_class(v)
    local col = CLASS_COLORS[cls] or CLASS_COLORS.OTHER
    local age = tonumber(v and v.age_s)
    local alpha = 0.94
    if age and age > 1800 then alpha = 0.38
    elseif age and age > 600 then alpha = 0.62 end
    return col, alpha
end

local function label_rect(cr, s, x, y)
    setfont(cr, 8, false, true)
    cairo_text_extents(cr, s, TEXT_EXT)
    local bx = x + TEXT_EXT.x_bearing
    local by = y + TEXT_EXT.y_bearing
    return {bx, by, bx + TEXT_EXT.width, by + TEXT_EXT.height}
end

local function rect_overlap(a, b, pad)
    pad = pad or 0
    return not (a[3] + pad < b[1] or b[3] + pad < a[1]
        or a[4] + pad < b[2] or b[4] + pad < a[2])
end

local function rect_inside_circle(r, cx, cy, radius)
    local dx = math.max(math.abs(cx - r[1]), math.abs(cx - r[3]))
    local dy = math.max(math.abs(cy - r[2]), math.abs(cy - r[4]))
    return dx * dx + dy * dy <= radius * radius
end

local function label_positions(x, y, w, preferred_right)
    local out = {}
    if preferred_right then
        out[#out + 1] = {x + 9, y - 7}
        out[#out + 1] = {x + 9, y + 12}
        out[#out + 1] = {x - 9 - w, y - 7}
        out[#out + 1] = {x - 9 - w, y + 12}
    else
        out[#out + 1] = {x - 9 - w, y - 7}
        out[#out + 1] = {x - 9 - w, y + 12}
        out[#out + 1] = {x + 9, y - 7}
        out[#out + 1] = {x + 9, y + 12}
    end
    out[#out + 1] = {x - w / 2, y - 14}
    out[#out + 1] = {x - w / 2, y + 18}
    return out
end

local function try_label(cr, s, x, y, preferred_right, col, alpha, occupied)
    setfont(cr, 8, false, true)
    cairo_text_extents(cr, s, TEXT_EXT)
    local w = TEXT_EXT.width
    for _, p in ipairs(label_positions(x, y, w, preferred_right)) do
        local r = label_rect(cr, s, p[1], p[2])
        local ok = rect_inside_circle(r, CX, CY, R - 7)
        if ok then
            for _, o in ipairs(occupied) do
                if rect_overlap(r, o, 1) then
                    ok = false
                    break
                end
            end
        end
        if ok then
            text(cr, p[1], p[2], s, col, 8, true, false, alpha)
            occupied[#occupied + 1] = r
            return true
        end
    end
    return false
end

local function draw_vessels(cr)
    local vessels = cache.vessels or {}
    cairo_save(cr)
    cairo_new_path(cr)
    cairo_arc(cr, CX, CY, R - 6, 0, math.pi * 2)
    cairo_clip(cr)

    local marks = {}
    for i, v in ipairs(vessels) do
        local d = tonumber(v.dist_nm)
        local b = tonumber(v.bearing_deg)
        if d and b and d <= RANGE_NM then
            local rr = (d / RANGE_NM) * R
            local a = (b - 90) * math.pi / 180
            local x = CX + math.cos(a) * rr
            local y = CY + math.sin(a) * rr
            local col, alpha = ship_color(v)
            local cog = tonumber(v.cog)
            local sog = tonumber(v.sog) or 0

            if cog and sog > 0.3 then
                local ca = (cog - 90) * math.pi / 180
                local len = clamp((sog / 20) * 30, 10, 34)
                cairo_new_path(cr)
                cairo_move_to(cr, x, y)
                cairo_line_to(cr, x + math.cos(ca) * len, y + math.sin(ca) * len)
                setc(cr, col, alpha * 0.65)
                cairo_set_line_width(cr, 1.4)
                cairo_set_dash(cr, {2, 2}, 0)
                cairo_stroke(cr)
                cairo_set_dash(cr, {}, 0)
            end

            local ha = ((cog or b) - 90) * math.pi / 180
            local s = 6.0
            cairo_new_path(cr)
            cairo_move_to(cr, x + math.cos(ha) * s, y + math.sin(ha) * s)
            cairo_line_to(cr, x + math.cos(ha + 2.5) * s * 0.85, y + math.sin(ha + 2.5) * s * 0.85)
            cairo_line_to(cr, x + math.cos(ha + math.pi) * s * 0.5, y + math.sin(ha + math.pi) * s * 0.5)
            cairo_line_to(cr, x + math.cos(ha - 2.5) * s * 0.85, y + math.sin(ha - 2.5) * s * 0.85)
            cairo_close_path(cr)
            setc(cr, col, alpha)
            cairo_fill_preserve(cr)
            setc(cr, BG, 0.85)
            cairo_set_line_width(cr, 0.9)
            cairo_stroke(cr)

            marks[#marks + 1] = {
                x = x, y = y, d = d, idx = i,
                label = short_name(v.name, 12),
                col = col, alpha = alpha,
            }
        end
    end

    local occupied = {}
    for _, m in ipairs(marks) do
        occupied[#occupied + 1] = {m.x - 5, m.y - 5, m.x + 5, m.y + 5}
    end
    occupied[#occupied + 1] = {CX - 10, CY - 10, CX + 10, CY + 10}
    table.sort(marks, function(a, b) return a.d < b.d end)

    for _, m in ipairs(marks) do
        if m.d < RANGE_NM - 6 then
            local placed = try_label(cr, m.label, m.x, m.y, m.x < CX,
                m.col, m.alpha * 0.95, occupied)
            if not placed then
                try_label(cr, string.format('%02d', m.idx), m.x, m.y, m.x < CX,
                    m.col, m.alpha * 0.95, occupied)
            end
        end
    end
    cairo_restore(cr)
    return #marks
end

local function draw_footer(cr, drawn)
    local y = H - 66
    rrect(cr, 36, y, W - 72, 44, 8)
    setc(cr, {0.05, 0.07, 0.08}, 0.88)
    cairo_fill_preserve(cr)
    setc(cr, BRASS2, 0.6)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)

    local count = cache.vessel_count or #(cache.vessels or {})
    text(cr, 50, y + 16, 'TARGETS', CREAM_DIM, 9, false, true)
    text(cr, 50, y + 33, tostring(drawn) .. ' / ' .. tostring(count), CREAM, 12, true, false)
    text_center(cr, CX, y + 16, 'RANGE', CREAM_DIM, 9, false, true)
    text_center(cr, CX, y + 33, RANGE_NM .. ' NM  ·  N-UP', CREAM, 12, true, false)
    text_right(cr, W - 50, y + 16, 'AIS AGE', CREAM_DIM, 9, false, true)
    local max_age = 0
    for _, v in ipairs(cache.vessels or {}) do
        local a = tonumber(v.age_s) or 0
        if a > max_age then max_age = a end
    end
    text_right(cr, W - 50, y + 33, age_str(max_age), CREAM, 12, true, false)

    local src = (cache.attribution or cache.source or 'Open Waters AIS')
    text_center(cr, CX, H - 14, src, CREAM_DIM, 7.5, false, false, 0.7)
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
    draw_compass_rose(cr)
    draw_scope(cr)
    local drawn = draw_vessels(cr)
    draw_footer(cr, drawn)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
