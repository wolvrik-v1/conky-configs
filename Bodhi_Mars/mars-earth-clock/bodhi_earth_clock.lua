require 'cairo'

local TEXT_EXT = cairo_text_extents_t:create()
local MONTHS = {"JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"}

local function set_color(cr, hex, alpha)
    hex = hex:gsub("#", "")
    local r = tonumber("0x" .. hex:sub(1, 2)) / 255
    local g = tonumber("0x" .. hex:sub(3, 4)) / 255
    local b = tonumber("0x" .. hex:sub(5, 6)) / 255
    cairo_set_source_rgba(cr, r, g, b, alpha or 1.0)
end

local function draw_sculpted_hand(cr, cx, cy, angle, length, tail_length, half_w, hex, alpha, flute_hex)
    cairo_save(cr)
    cairo_translate(cr, cx, cy)
    cairo_rotate(cr, angle)

    cairo_move_to(cr, 0, -length)
    cairo_line_to(cr, half_w, -length * 0.25)
    cairo_line_to(cr, half_w * 0.75, tail_length)
    cairo_line_to(cr, -half_w * 0.75, tail_length)
    cairo_line_to(cr, -half_w, -length * 0.25)
    cairo_close_path(cr)

    set_color(cr, hex, alpha)
    cairo_fill(cr)

    if flute_hex and length > 25 then
        cairo_move_to(cr, 0, -length * 0.78)
        cairo_line_to(cr, half_w * 0.28, -length * 0.25)
        cairo_line_to(cr, 0, tail_length * 0.5)
        cairo_line_to(cr, -half_w * 0.28, -length * 0.25)
        cairo_close_path(cr)
        set_color(cr, flute_hex, 0.55)
        cairo_fill(cr)
    end

    cairo_restore(cr)
end

local function draw_second_hand(cr, cx, cy, angle, length, tail_length, width, hex, alpha)
    cairo_save(cr)
    cairo_translate(cr, cx, cy)
    cairo_rotate(cr, angle)

    cairo_set_line_width(cr, width)
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
    set_color(cr, hex, alpha)
    cairo_move_to(cr, 0, tail_length * 0.65)
    cairo_line_to(cr, 0, -length)
    cairo_stroke(cr)

    cairo_arc(cr, 0, tail_length * 0.55, width * 1.9, 0, 2 * math.pi)
    cairo_fill(cr)

    cairo_restore(cr)
end

function conky_draw_clock()
    if conky_window == nil then return end

    local cs = cairo_xlib_surface_create(
        conky_window.display,
        conky_window.drawable,
        conky_window.visual,
        conky_window.width,
        conky_window.height
    )
    local cr = cairo_create(cs)

    local cx = conky_window.width / 2
    local cy = conky_window.height / 2
    local R = 85

    -- 1. Outer Drop Shadow
    local shadow_pat = cairo_pattern_create_radial(cx + 3, cy + 4, R - 5, cx + 3, cy + 4, R + 10)
    cairo_pattern_add_color_stop_rgba(shadow_pat, 0.0, 0.01, 0.02, 0.02, 0.82)
    cairo_pattern_add_color_stop_rgba(shadow_pat, 0.6, 0.01, 0.02, 0.02, 0.36)
    cairo_pattern_add_color_stop_rgba(shadow_pat, 1.0, 0.01, 0.02, 0.02, 0.0)
    cairo_set_source(cr, shadow_pat)
    cairo_arc(cr, cx + 3, cy + 4, R + 10, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(shadow_pat)

    -- 2. Terracotta / Rust Outer Bezel (Mars family palette)
    local bezel_pat = cairo_pattern_create_linear(cx - R, cy - R, cx + R, cy + R)
    cairo_pattern_add_color_stop_rgba(bezel_pat, 0.00, 0.90, 0.60, 0.42, 0.98) -- Dust highlight
    cairo_pattern_add_color_stop_rgba(bezel_pat, 0.40, 0.76, 0.36, 0.24, 0.96) -- Edge terracotta
    cairo_pattern_add_color_stop_rgba(bezel_pat, 0.75, 0.56, 0.24, 0.16, 0.96) -- Deep rust
    cairo_pattern_add_color_stop_rgba(bezel_pat, 1.00, 0.28, 0.13, 0.10, 0.98) -- Shadow umber
    cairo_set_source(cr, bezel_pat)
    cairo_arc(cr, cx, cy, R, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(bezel_pat)

    set_color(cr, "E5996B", 0.50)
    cairo_set_line_width(cr, 1.0)
    cairo_arc(cr, cx, cy, R - 0.8, 0, 2 * math.pi)
    cairo_stroke(cr)

    set_color(cr, "E5996B", 0.18)
    cairo_set_line_width(cr, 1.0)
    cairo_arc(cr, cx, cy, R + 2.0, 0, 2 * math.pi)
    cairo_stroke(cr)

    set_color(cr, "E5996B", 0.10)
    cairo_set_line_width(cr, 0.7)
    cairo_arc(cr, cx, cy, R + 4.0, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 3. Stepped Regolith Flange
    set_color(cr, "2B1E1A", 1.0)
    cairo_arc(cr, cx, cy, R - 7.5, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "C25C3D", 0.80)
    cairo_set_line_width(cr, 1.1)
    cairo_arc(cr, cx, cy, R - 9.0, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 4. Dark Martian Panel Dial Face
    local dial_R = R - 9.5
    local dial_pat = cairo_pattern_create_radial(cx - 8, cy - 14, 4, cx, cy, dial_R)
    cairo_pattern_add_color_stop_rgba(dial_pat, 0.0, 0.22, 0.15, 0.13, 0.96)
    cairo_pattern_add_color_stop_rgba(dial_pat, 0.65, 0.15, 0.10, 0.09, 0.97)
    cairo_pattern_add_color_stop_rgba(dial_pat, 1.0, 0.10, 0.07, 0.06, 0.98)
    cairo_set_source(cr, dial_pat)
    cairo_arc(cr, cx, cy, dial_R, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(dial_pat)

    -- Faint topographic contour rings on dial
    for c_i = 1, 2 do
        set_color(cr, "EDE0C9", 0.055)
        cairo_set_line_width(cr, 0.8)
        cairo_arc(cr, cx, cy, dial_R * (0.45 + c_i * 0.22), 0, 2 * math.pi)
        cairo_stroke(cr)
    end

    -- Inner recessed shadow
    local edge_shadow = cairo_pattern_create_radial(cx, cy, dial_R - 9, cx, cy, dial_R)
    cairo_pattern_add_color_stop_rgba(edge_shadow, 0.0, 0.0, 0.0, 0.0, 0.0)
    cairo_pattern_add_color_stop_rgba(edge_shadow, 1.0, 0.03, 0.015, 0.01, 0.72)
    cairo_set_source(cr, edge_shadow)
    cairo_arc(cr, cx, cy, dial_R, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(edge_shadow)

    -- Inner chapter ring
    set_color(cr, "C7A894", 0.25)
    cairo_set_line_width(cr, 0.8)
    cairo_arc(cr, cx, cy, dial_R - 14, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 5. Hour & Minute Indices
    for i = 0, 59 do
        local angle = (i * 6) * (math.pi / 180)
        local is_hour = (i % 5 == 0)
        local is_cardinal = (i % 15 == 0)
        local near_date = (i >= 13 and i <= 17)

        if not near_date then
            local r_outer = dial_R - 3.5
            local r_inner = is_cardinal and (dial_R - 13) or (is_hour and (dial_R - 10.5) or (dial_R - 7))

            local x1 = cx + math.sin(angle) * r_inner
            local y1 = cy - math.cos(angle) * r_inner
            local x2 = cx + math.sin(angle) * r_outer
            local y2 = cy - math.cos(angle) * r_outer

            cairo_move_to(cr, x1, y1)
            cairo_line_to(cr, x2, y2)

            if is_cardinal then
                set_color(cr, "E5996B", 0.98) -- Martian dust at cardinals
                cairo_set_line_width(cr, 2.5)
            elseif is_hour then
                set_color(cr, "EDE0C9", 0.95) -- Bone
                cairo_set_line_width(cr, 1.8)
            else
                set_color(cr, "C7A894", 0.45) -- Muted sand/bone
                cairo_set_line_width(cr, 0.9)
            end
            cairo_stroke(cr)
        end
    end

    -- 6. Small-Seconds Subdial at 6 o'clock
    local sub_cx = cx
    local sub_cy = cy + (dial_R * 0.42)
    local sub_R = dial_R * 0.24

    set_color(cr, "17100E", 0.85)
    cairo_arc(cr, sub_cx, sub_cy, sub_R, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "C25C3D", 0.65)
    cairo_set_line_width(cr, 0.9)
    cairo_arc(cr, sub_cx, sub_cy, sub_R, 0, 2 * math.pi)
    cairo_stroke(cr)

    for s_i = 0, 11 do
        local sa = (s_i * 30) * (math.pi / 180)
        local inner_s = (s_i % 3 == 0) and (sub_R - 4.2) or (sub_R - 2.5)
        cairo_move_to(cr, sub_cx + math.sin(sa) * inner_s, sub_cy - math.cos(sa) * inner_s)
        cairo_line_to(cr, sub_cx + math.sin(sa) * (sub_R - 0.8), sub_cy - math.cos(sa) * (sub_R - 0.8))
        set_color(cr, (s_i % 3 == 0) and "D8B48A" or "C7A894", 0.82)
        cairo_set_line_width(cr, (s_i % 3 == 0) and 1.2 or 0.7)
        cairo_stroke(cr)
    end

    -- 7. Earth local time
    local now = os.date('*t')
    local date_str = string.format("%d %s", now.day, MONTHS[now.month])

    -- 8. Digital readouts above the hands (drawn before hands so hands pass over)
    local dw, dh = 28, 15
    local dx = cx + dial_R * 0.54 - (dw / 2)
    local dy = cy - (dh / 2)

    set_color(cr, "120C0B", 0.96)
    cairo_rectangle(cr, dx, dy, dw, dh)
    cairo_fill(cr)

    set_color(cr, "C25C3D", 0.80)
    cairo_set_line_width(cr, 0.9)
    cairo_rectangle(cr, dx, dy, dw, dh)
    cairo_stroke(cr)

    cairo_select_font_face(cr, "DejaVu Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, 6.2)
    cairo_text_extents(cr, "DATE", TEXT_EXT)
    set_color(cr, "C7A894", 0.92)
    cairo_move_to(cr, dx + (dw - TEXT_EXT.x_advance) / 2, dy - 6.0)
    cairo_show_text(cr, "DATE")

    cairo_select_font_face(cr, "DejaVu Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, 6.5)
    cairo_text_extents(cr, date_str, TEXT_EXT)
    set_color(cr, "EDE0C9", 0.98)
    cairo_move_to(cr, dx + (dw - TEXT_EXT.x_advance) / 2, dy + (dh - TEXT_EXT.height) / 2 - TEXT_EXT.y_bearing)
    cairo_show_text(cr, date_str)

    local hh = now.hour
    local mm = now.min
    local time_str = string.format("%02d:%02d", hh, mm)

    cairo_select_font_face(cr, "DejaVu Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, 8.8)
    cairo_text_extents(cr, time_str, TEXT_EXT)
    set_color(cr, "120B0A", 0.55)
    cairo_move_to(cr, cx - (TEXT_EXT.x_advance / 2) + 0.8, cy - dial_R * 0.60 + 0.8)
    cairo_show_text(cr, time_str)
    set_color(cr, "EDE0C9", 0.92)
    cairo_move_to(cr, cx - (TEXT_EXT.x_advance / 2), cy - dial_R * 0.60)
    cairo_show_text(cr, time_str)

    cairo_select_font_face(cr, "DejaVu Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, 6.0)
    cairo_text_extents(cr, "EARTH", TEXT_EXT)
    set_color(cr, "C7A894", 0.92)
    cairo_move_to(cr, cx - (TEXT_EXT.x_advance / 2), cy - dial_R * 0.48)
    cairo_show_text(cr, "EARTH")

    -- 9. Time Calculations
    local secs = now.sec or 0
    local mins = now.min + secs / 60.0
    local hours = (now.hour % 12) + mins / 60.0

    local sec_angle = secs * (math.pi / 30)
    local min_angle = mins * (math.pi / 30)
    local hour_angle = hours * (math.pi / 6)

    -- Small-seconds hand (light rock accent, Earth identifier)
    draw_second_hand(cr, sub_cx, sub_cy, sec_angle, sub_R - 2.5, sub_R * 0.25, 1.0, "D8B48A", 1.0)
    set_color(cr, "D8B48A", 1.0)
    cairo_arc(cr, sub_cx, sub_cy, 1.8, 0, 2 * math.pi)
    cairo_fill(cr)

    -- 10. Main Sculpted Hands (bone with dust flutes & shadow)
    draw_sculpted_hand(cr, cx + 1.8, cy + 2.2, hour_angle, dial_R * 0.54, 10, 4.6, "120B0A", 0.55, nil)
    draw_sculpted_hand(cr, cx, cy, hour_angle, dial_R * 0.54, 10, 4.6, "EDE0C9", 0.98, "E5996B")

    draw_sculpted_hand(cr, cx + 1.8, cy + 2.2, min_angle, dial_R * 0.78, 12, 3.4, "120B0A", 0.55, nil)
    draw_sculpted_hand(cr, cx, cy, min_angle, dial_R * 0.78, 12, 3.4, "F7F0E2", 0.99, "E5996B")

    -- Center Pinion Cap
    set_color(cr, "120B0A", 0.55)
    cairo_arc(cr, cx + 1.2, cy + 1.5, 4.5, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "D8B48A", 1.0)
    cairo_arc(cr, cx, cy, 4.4, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "1F1513", 1.0)
    cairo_arc(cr, cx, cy, 1.8, 0, 2 * math.pi)
    cairo_fill(cr)
    set_color(cr, "C7A894", 0.92)
    cairo_move_to(cr, jtx, jty)
    cairo_show_text(cr, "EARTH")

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end