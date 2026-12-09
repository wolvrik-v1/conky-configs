require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local STATUS_PATH = XDG_CACHE .. '/conky/harbor-weather/status.json'

local W, H = 840, 110
local MX0, MX1 = 34, 806

local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
    MX0 = 34
    MX1 = W - 34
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

local cache = {marine_forecast = {}, updated = 0}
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

local function wrap_line(cr, s, maxw, size, mono, bold)
    setfont(cr, size, mono, bold)
    local out, line = {}, ''
    for word in tostring(s or ''):gmatch('%S+') do
        local cand = (line == '') and word or (line .. ' ' .. word)
        cairo_text_extents(cr, cand, TEXT_EXT)
        if TEXT_EXT.x_advance > maxw and line ~= '' then
            out[#out+1] = line
            line = word
        else
            line = cand
        end
    end
    if line ~= '' then out[#out+1] = line end
    return out
end

local function draw_plate(cr)
    rrect(cr, 10, 10, W - 20, H - 20, 14)
    local p = cairo_pattern_create_linear(0, 10, 0, H - 10)
    cairo_pattern_add_color_stop_rgba(p, 0, BG2[1], BG2[2], BG2[3], 0.96)
    cairo_pattern_add_color_stop_rgba(p, 1, BG[1], BG[2], BG[3], 0.97)
    cairo_set_source(cr, p)
    cairo_fill(cr)
    cairo_pattern_destroy(p)

    rrect(cr, 17, 17, W - 34, H - 34, 10)
    setc(cr, BRASS2, 0.30)
    cairo_set_line_width(cr, 1.1)
    cairo_stroke(cr)

    rrect(cr, 10, 10, W - 20, H - 20, 14)
    setc(cr, BRASS, 0.82)
    cairo_set_line_width(cr, 2.0)
    cairo_stroke(cr)

    local rivets = {{26,26},{W-26,26},{26,H-26},{W-26,H-26},{W/2,26},{W/2,H-26}}
    for _, pt in ipairs(rivets) do
        local rx, ry = pt[1], pt[2]
        cairo_new_path(cr)
        cairo_arc(cr, rx, ry, 2.8, 0, math.pi * 2)
        local rg = cairo_pattern_create_radial(rx-1, ry-1, 0.4, rx, ry, 3.0)
        cairo_pattern_add_color_stop_rgba(rg, 0, BRASS[1], BRASS[2], BRASS[3], 0.95)
        cairo_pattern_add_color_stop_rgba(rg, 1, BRASS_DIM[1], BRASS_DIM[2], BRASS_DIM[3], 0.95)
        cairo_set_source(cr, rg)
        cairo_fill(cr)
        cairo_pattern_destroy(rg)
    end
end

local function draw_body(cr)
    local mf = cache.marine_forecast or {}
    local periods = mf.periods or {}
    text(cr, MX0, 38, 'HARBOR FORECAST', BRASS, 12, false, true)
    local name = tostring(mf.name or 'LEZ149 NEARSHORE')
    text(cr, MX0 + 165, 38, string.upper(name), CREAM_DIM, 8, false, false)

    local issued = tostring(mf.issued or '')
    local age = nil
    if cache.updated and cache.updated > 0 then age = os.time() - cache.updated end
    local stamp = 'NWS NSH'
    if issued ~= '' then stamp = 'NWS NSH · ' .. issued:sub(1, 16):gsub('T', ' ') .. 'Z' end
    if age and age > 3 * 3600 then
        text_right(cr, MX1, 38, stamp .. ' · AGED', RED, 8, false, true)
    else
        text_right(cr, MX1, 38, stamp, BRASS_DIM, 8, false, false)
    end

    cairo_new_path(cr)
    cairo_move_to(cr, MX0, 46)
    cairo_line_to(cr, MX1, 46)
    setc(cr, BRASS_DIM, 0.35)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)

    local y = 64
    local shown = 0
    for _, p in ipairs(periods) do
        if shown >= 2 then break end
        local label = tostring(p.label or '')
        local msg = tostring(p.text or '')
        if label == 'ADVISORY' then
            text(cr, MX0, y, msg, AMBER, 9, false, true)
            y = y + 16
            shown = shown + 1
        elseif msg ~= '' then
            local prefix = label ~= '' and (label .. ': ') or ''
            local lines = wrap_line(cr, prefix .. msg, MX1 - MX0, 9, false, false)
            for li = 1, math.min(#lines, (shown == 0 and 2 or 1)) do
                local line = lines[li]
                if li == 1 and label ~= '' then
                    setfont(cr, 9, false, true)
                    cairo_text_extents(cr, label .. ': ', TEXT_EXT)
                    local lw = TEXT_EXT.x_advance
                    text(cr, MX0, y, label .. ':', CREAM, 9, false, true)
                    local rest = line:sub(#(label .. ': ') + 1)
                    if rest ~= '' then text(cr, MX0 + lw, y, rest, CREAM_DIM, 9, false, false) end
                else
                    text(cr, MX0, y, line, CREAM_DIM, 9, false, false)
                end
                y = y + 15
            end
            shown = shown + 1
        end
    end
    if shown == 0 then
        text(cr, MX0, 68, 'Waiting for NWS nearshore marine forecast...', CREAM_DIM, 9, false, false)
    end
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
