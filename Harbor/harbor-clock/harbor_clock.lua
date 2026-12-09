require 'cairo'

local W, H = 210, 280

local function layout()
    W = (conky_window and conky_window.width) or W
    H = (conky_window and conky_window.height) or H
end

local BG = {0.055, 0.094, 0.118}
local BG2 = {0.078, 0.125, 0.153}
local SEA = {0.082, 0.145, 0.176}
local GRID_DIM = {0.42, 0.52, 0.50}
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

local function draw_clock(cr)
    local t = os.time()
    local lt = os.date('*t', t)
    local utc = os.date('!*t', t)

    local cx = W / 2
    local cy = 162
    local r = 58

    text_center(cr, W / 2, 40, 'HARBOR CLOCK', BRASS, 13, false, true)
    text_center(cr, W / 2, 56, 'SHIP TIME', CREAM_DIM, 9, false, true)
    text_center(cr, W / 2, 82, os.date('%H:%M:%S', t), CREAM, 20, true, true)

    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, r + 6, 0, math.pi * 2)
    setc(cr, BRASS_DIM, 0.32)
    cairo_set_line_width(cr, 7)
    cairo_stroke(cr)

    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, r + 3, 0, math.pi * 2)
    setc(cr, BRASS2, 0.72)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)

    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, r, 0, math.pi * 2)
    setc(cr, SEA, 0.90)
    cairo_fill_preserve(cr)
    setc(cr, BRASS2, 0.45)
    cairo_set_line_width(cr, 1.0)
    cairo_stroke(cr)

    for i = 0, 59 do
        local a = math.rad(i * 6 - 90)
        local major = (i % 5 == 0)
        local r1 = r - (major and 8 or 4)
        cairo_new_path(cr)
        cairo_move_to(cr, cx + math.cos(a) * r1, cy + math.sin(a) * r1)
        cairo_line_to(cr, cx + math.cos(a) * (r - 2), cy + math.sin(a) * (r - 2))
        setc(cr, major and CREAM or GRID_DIM, major and 0.85 or 0.45)
        cairo_set_line_width(cr, major and 1.5 or 0.8)
        cairo_stroke(cr)
    end

    local nums = {{12,0},{3,90},{6,180},{9,270}}
    for _, n in ipairs(nums) do
        local a = math.rad(n[2] - 90)
        local rr = r - 18
        text_center(cr, cx + math.cos(a) * rr, cy + math.sin(a) * rr + 4, tostring(n[1]), CREAM_DIM, 10, false, true)
    end

    local sec = lt.sec
    local min = lt.min + sec / 60
    local hour = (lt.hour % 12) + min / 60

    local function hand(angle, len, width, col, alpha)
        local a = math.rad(angle - 90)
        local bx = cx - math.cos(a) * (len * 0.18)
        local by = cy - math.sin(a) * (len * 0.18)
        local tx = cx + math.cos(a) * len
        local ty = cy + math.sin(a) * len
        cairo_new_path(cr)
        cairo_move_to(cr, bx, by)
        cairo_line_to(cr, tx, ty)
        setc(cr, col, alpha)
        cairo_set_line_width(cr, width)
        cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
        cairo_stroke(cr)
        cairo_set_line_cap(cr, CAIRO_LINE_CAP_BUTT)
    end

    hand(hour * 30, r * 0.52, 3.0, CREAM, 0.95)
    hand(min * 6, r * 0.78, 1.9, CREAM, 0.95)
    hand(sec * 6, r * 0.84, 1.0, AMBER, 0.95)

    cairo_new_path(cr)
    cairo_arc(cr, cx, cy, 3.2, 0, math.pi * 2)
    setc(cr, AMBER, 0.95)
    cairo_fill(cr)

    text_center(cr, W / 2, 254, os.date('%A', t), CREAM_DIM, 10, false, false)
    text_center(cr, W / 2, 272, os.date('%d %B %Y', t), CREAM, 10, false, false)
    text_center(cr, W / 2, 296, 'UTC ' .. string.format('%02d:%02d Z', utc.hour, utc.min), AMBER, 11, true, true)
    text_center(cr, W / 2, 314, os.date('%Z', t) .. ' LOCAL', CREAM_DIM, 9, false, false)
end

function conky_main()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    layout()
    draw_plate(cr)
    draw_clock(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
