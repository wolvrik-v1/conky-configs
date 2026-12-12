require 'cairo'

-- Helper to convert hex + alpha to RGBA
local function set_color(cr, hex, alpha)
    hex = hex:gsub("#", "")
    local r = tonumber("0x" .. hex:sub(1, 2)) / 255
    local g = tonumber("0x" .. hex:sub(3, 4)) / 255
    local b = tonumber("0x" .. hex:sub(5, 6)) / 255
    cairo_set_source_rgba(cr, r, g, b, alpha or 1.0)
end

-- Helper to draw a sculpted/tapered hand with optional center flute
local function draw_sculpted_hand(cr, cx, cy, angle, length, tail_length, half_w, hex, alpha, flute_hex)
    cairo_save(cr)
    cairo_translate(cr, cx, cy)
    cairo_rotate(cr, angle)

    -- Main body (diamond/tapered profile)
    cairo_move_to(cr, 0, -length)
    cairo_line_to(cr, half_w, -length * 0.25)
    cairo_line_to(cr, half_w * 0.75, tail_length)
    cairo_line_to(cr, -half_w * 0.75, tail_length)
    cairo_line_to(cr, -half_w, -length * 0.25)
    cairo_close_path(cr)

    set_color(cr, hex, alpha)
    cairo_fill(cr)

    -- Subtle inner flute highlight on larger hands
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

-- Helper to draw a sweeping second hand with counterweight
local function draw_second_hand(cr, cx, cy, angle, length, tail_length, width, hex, alpha)
    cairo_save(cr)
    cairo_translate(cr, cx, cy)
    cairo_rotate(cr, angle)

    -- Shaft
    cairo_set_line_width(cr, width)
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
    set_color(cr, hex, alpha)
    cairo_move_to(cr, 0, tail_length * 0.65)
    cairo_line_to(cr, 0, -length)
    cairo_stroke(cr)

    -- Counterweight disc near tail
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
    local R = 85 -- 170px outer diameter

    -- 1. Layered Drop Shadow (lifts clock off the marble veins)
    local shadow_pat = cairo_pattern_create_radial(cx + 3, cy + 4, R - 5, cx + 3, cy + 4, R + 10)
    cairo_pattern_add_color_stop_rgba(shadow_pat, 0.0, 0.02, 0.04, 0.07, 0.80)
    cairo_pattern_add_color_stop_rgba(shadow_pat, 0.6, 0.02, 0.04, 0.07, 0.35)
    cairo_pattern_add_color_stop_rgba(shadow_pat, 1.0, 0.02, 0.04, 0.07, 0.0)
    cairo_set_source(cr, shadow_pat)
    cairo_arc(cr, cx + 3, cy + 4, R + 10, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(shadow_pat)

    -- 2. Sculpted Steel-Blue Outer Bezel (matches wallpaper's metallic dividers)
    local bezel_pat = cairo_pattern_create_linear(cx - R, cy - R, cx + R, cy + R)
    cairo_pattern_add_color_stop_rgba(bezel_pat, 0.00, 0.55, 0.72, 0.88, 1.0)
    cairo_pattern_add_color_stop_rgba(bezel_pat, 0.35, 0.34, 0.49, 0.65, 1.0)
    cairo_pattern_add_color_stop_rgba(bezel_pat, 0.70, 0.20, 0.31, 0.43, 1.0)
    cairo_pattern_add_color_stop_rgba(bezel_pat, 1.00, 0.10, 0.16, 0.24, 1.0)
    cairo_set_source(cr, bezel_pat)
    cairo_arc(cr, cx, cy, R, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(bezel_pat)

    -- Crisp outer & inner bevel rim lines
    set_color(cr, "9DC0DF", 0.55)
    cairo_set_line_width(cr, 1.0)
    cairo_arc(cr, cx, cy, R - 0.8, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 3. Stepped Dark Slate Flange
    set_color(cr, "161F2A", 1.0)
    cairo_arc(cr, cx, cy, R - 7.5, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "6A8EAE", 0.85)
    cairo_set_line_width(cr, 1.1)
    cairo_arc(cr, cx, cy, R - 9.0, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 4. Rich Lapis-Cobalt Dial Face with Subtle Sunburst/Radial Depth
    local dial_R = R - 9.5
    local dial_pat = cairo_pattern_create_radial(cx - 8, cy - 14, 4, cx, cy, dial_R)
    cairo_pattern_add_color_stop_rgba(dial_pat, 0.0, 0.14, 0.29, 0.52, 0.90)
    cairo_pattern_add_color_stop_rgba(dial_pat, 0.65, 0.07, 0.16, 0.32, 0.92)
    cairo_pattern_add_color_stop_rgba(dial_pat, 1.0, 0.03, 0.08, 0.17, 0.96)
    cairo_set_source(cr, dial_pat)
    cairo_arc(cr, cx, cy, dial_R, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(dial_pat)

    -- Faint radial sunburst rays for tactile depth
    cairo_save(cr)
    for r_i = 0, 35 do
        local a = (r_i * 10) * (math.pi / 180)
        cairo_move_to(cr, cx + math.sin(a) * 10, cy - math.cos(a) * 10)
        cairo_line_to(cr, cx + math.sin(a) * (dial_R - 2), cy - math.cos(a) * (dial_R - 2))
        set_color(cr, "6898C8", (r_i % 2 == 0) and 0.05 or 0.025)
        cairo_set_line_width(cr, 1.4)
        cairo_stroke(cr)
    end
    cairo_restore(cr)

    -- Inner recessed edge shadow
    local edge_shadow = cairo_pattern_create_radial(cx, cy, dial_R - 9, cx, cy, dial_R)
    cairo_pattern_add_color_stop_rgba(edge_shadow, 0.0, 0.0, 0.0, 0.0, 0.0)
    cairo_pattern_add_color_stop_rgba(edge_shadow, 1.0, 0.01, 0.03, 0.06, 0.70)
    cairo_set_source(cr, edge_shadow)
    cairo_arc(cr, cx, cy, dial_R, 0, 2 * math.pi)
    cairo_fill(cr)
    cairo_pattern_destroy(edge_shadow)

    -- Faint inner chapter ring
    set_color(cr, "8AB2D6", 0.25)
    cairo_set_line_width(cr, 0.8)
    cairo_arc(cr, cx, cy, dial_R - 14, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 5. Hour & Minute Markers (skipping markers right behind 3 o'clock date window)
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
                set_color(cr, "D4B483", 0.98) -- Warm travertine gold
                cairo_set_line_width(cr, 2.5)
            elseif is_hour then
                set_color(cr, "EEF3F8", 0.95) -- Crisp silver-white
                cairo_set_line_width(cr, 1.8)
            else
                set_color(cr, "88AAD0", 0.45)
                cairo_set_line_width(cr, 0.9)
            end
            cairo_stroke(cr)
        end
    end

    -- 6. Small-Seconds Subdial at 6 o'clock
    local sub_cx = cx
    local sub_cy = cy + (dial_R * 0.42)
    local sub_R = dial_R * 0.24

    set_color(cr, "081426", 0.72)
    cairo_arc(cr, sub_cx, sub_cy, sub_R, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "7C9EC2", 0.55)
    cairo_set_line_width(cr, 0.9)
    cairo_arc(cr, sub_cx, sub_cy, sub_R, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- 12 subdial ticks
    for s_i = 0, 11 do
        local sa = (s_i * 30) * (math.pi / 180)
        local inner_s = (s_i % 3 == 0) and (sub_R - 4.2) or (sub_R - 2.5)
        cairo_move_to(cr, sub_cx + math.sin(sa) * inner_s, sub_cy - math.cos(sa) * inner_s)
        cairo_line_to(cr, sub_cx + math.sin(sa) * (sub_R - 0.8), sub_cy - math.cos(sa) * (sub_R - 0.8))
        set_color(cr, (s_i % 3 == 0) and "D4B483" or "9AB8D8", 0.80)
        cairo_set_line_width(cr, (s_i % 3 == 0) and 1.2 or 0.7)
        cairo_stroke(cr)
    end

    -- 7. Crisp Framed Date Aperture at 3 o'clock
    local day_str = os.date("%d")
    local dw, dh = 18, 13
    local dx = cx + dial_R * 0.54 - (dw / 2)
    local dy = cy - (dh / 2)

    set_color(cr, "071120", 0.95)
    cairo_rectangle(cr, dx, dy, dw, dh)
    cairo_fill(cr)

    set_color(cr, "88AAD0", 0.75)
    cairo_set_line_width(cr, 0.9)
    cairo_rectangle(cr, dx, dy, dw, dh)
    cairo_stroke(cr)

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
    cairo_set_font_size(cr, 9.0)
    local ext = cairo_text_extents_t:create()
    cairo_text_extents(cr, day_str, ext)
    set_color(cr, "F2F6FA", 0.98)
    cairo_move_to(cr, dx + (dw - ext.width) / 2 - ext.x_bearing, dy + (dh - ext.height) / 2 - ext.y_bearing)
    cairo_show_text(cr, day_str)

    -- 8. Time & Sub-second Calculations
    -- Note: update_interval = 1.0 ticks once per second; smooth sub-second requires ~0.05s in .conf
    local secs = tonumber(os.date("%S"))
    local mins = tonumber(os.date("%M")) + secs / 60.0
    local hours = (tonumber(os.date("%I")) % 12) + mins / 60.0

    local sec_angle = secs * (math.pi / 30)
    local min_angle = mins * (math.pi / 30)
    local hour_angle = hours * (math.pi / 6)

    -- Subdial seconds hand (travertine gold)
    draw_second_hand(cr, sub_cx, sub_cy, sec_angle, sub_R - 2.5, sub_R * 0.25, 1.0, "D4B483", 1.0)
    set_color(cr, "D4B483", 1.0)
    cairo_arc(cr, sub_cx, sub_cy, 1.8, 0, 2 * math.pi)
    cairo_fill(cr)

    -- 9. Main Sculpted Hour & Minute Hands (with shadows)
    -- Hour Hand
    draw_sculpted_hand(cr, cx + 1.8, cy + 2.2, hour_angle, dial_R * 0.54, 10, 4.6, "040912", 0.50, nil)
    draw_sculpted_hand(cr, cx, cy, hour_angle, dial_R * 0.54, 10, 4.6, "EEF3F8", 0.98, "9CBAD8")

    -- Minute Hand
    draw_sculpted_hand(cr, cx + 1.8, cy + 2.2, min_angle, dial_R * 0.78, 12, 3.4, "040912", 0.50, nil)
    draw_sculpted_hand(cr, cx, cy, min_angle, dial_R * 0.78, 12, 3.4, "F7FAFC", 0.99, "B8D0E8")

    -- Center Pinion Cap
    set_color(cr, "040912", 0.55)
    cairo_arc(cr, cx + 1.2, cy + 1.5, 4.5, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "D4B483", 1.0)
    cairo_arc(cr, cx, cy, 4.4, 0, 2 * math.pi)
    cairo_fill(cr)

    set_color(cr, "13294B", 1.0)
    cairo_arc(cr, cx, cy, 1.8, 0, 2 * math.pi)
    cairo_fill(cr)

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end