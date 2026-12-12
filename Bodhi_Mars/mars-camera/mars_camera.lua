require 'cairo'

local W, H = 440, 410
local SCALE, OX, OY = 1, 0, 0
local TEXT_EXT = cairo_text_extents_t:create()
local CACHE_DIR = (os.getenv('XDG_CACHE_HOME') or (os.getenv('HOME') .. '/.cache')) .. '/conky/mars-camera'
local IMG = nil
local IMG_LAST = 0
local IMG_INDEX = 0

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

local status = { updated = '', count = 0, error = '', frames = {} }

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

local function text_width(cr, s)
    set_font(cr, 'DejaVu Sans', 11.5, false)
    cairo_text_extents(cr, s, TEXT_EXT)
    return TEXT_EXT.x_advance
end

local function chamfer_path(cr, x, y, w, h, c)
    cairo_new_path(cr)
    cairo_move_to(cr, x + c, y)
    cairo_line_to(cr, x + w - c, y)
    cairo_line_to(cr, x + w, y + c)
    cairo_line_to(cr, x + w, y + h - c)
    cairo_line_to(cr, x + w - c, y + h)
    cairo_line_to(cr, x + c, y + h)
    cairo_line_to(cr, x, y + h - c)
    cairo_line_to(cr, x, y + c)
    cairo_close_path(cr)
end

local function read_status()
    status.count = 0
    status.error = ''
    status.frames = {}
    local f = io.open(CACHE_DIR .. '/status', 'r')
    if not f then return end
    for line in f:lines() do
        local idx, key, val = line:match('^(%d+)_([%w_]+)=(.*)$')
        if idx then
            local i = tonumber(idx)
            local fr = status.frames[i]
            if not fr then fr = {}; status.frames[i] = fr end
            fr[key] = val
        else
            local k, v = line:match('^([%w_]+)=(.*)$')
            if k == 'updated' then status.updated = v
            elseif k == 'count' then status.count = tonumber(v) or 0
            elseif k == 'error' then status.error = v end
        end
    end
    f:close()
    if status.count < 1 then
        for i = 1, #status.frames do status.count = i end
    end
    for i = 1, status.count do
        local fr = status.frames[i]
        if fr then
            fr.date = (fr.date or ''):gsub('T', ' '):gsub('%.%d+$', ''):gsub('Z$', '')
            fr.camera = (fr.camera or ''):gsub('_', ' ')
        end
    end
end

local function current_frame()
    if status.count < 1 then return nil, 0 end
    local idx = (math.floor(os.time() / 600) % status.count) + 1
    return status.frames[idx], idx
end

local function ensure_image(idx)
    local now = os.time()
    if not idx or idx < 1 then
        if IMG then cairo_surface_destroy(IMG); IMG = nil; IMG_INDEX = 0 end
        return
    end
    if IMG and idx == IMG_INDEX and now - IMG_LAST < 1800 then return end
    if IMG then cairo_surface_destroy(IMG); IMG = nil end
    IMG_INDEX = 0
    local fr = status.frames[idx]
    local file = fr and fr.image or ''
    if file ~= '' then
        local s = cairo_image_surface_create_from_png(CACHE_DIR .. '/' .. file)
        if s and cairo_surface_status(s) == 0 then
            IMG = s
            IMG_INDEX = idx
        elseif s then
            cairo_surface_destroy(s)
        end
    end
    IMG_LAST = now
end

local function draw_panel(cr)
    chamfer_path(cr, 8, 8, W - 16, H - 16, 12)
    source(cr, C.panel, 0.96)
    cairo_fill(cr)
    chamfer_path(cr, 8, 8, W - 16, H - 16, 12)
    source(cr, C.edge, 0.95)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
    chamfer_path(cr, 12, 12, W - 24, H - 24, 9)
    source(cr, C.edge_soft, 0.6)
    cairo_set_line_width(cr, 0.7)
    cairo_stroke(cr)
end

local function draw_header(cr, fr, idx)
    set_font(cr, 'DejaVu Sans', 17, true)
    cairo_text_extents(cr, 'MARS ', TEXT_EXT)
    local mw = TEXT_EXT.x_advance
    draw_text(cr, 'MARS', 24, 35, 'DejaVu Sans', 17, C.rust, 1, 'left', true)
    draw_text(cr, 'CAMERA', 24 + mw, 35, 'DejaVu Sans', 17, C.bone, 1, 'left', true)
    local cam = fr and fr.camera ~= '' and fr.camera or 'RAW FRAME'
    draw_text(cr, cam, W - 24, 34, 'DejaVu Sans', 11.5, C.muted, 1, 'right', false)
    draw_text(cr, 'SCENIC RAW FRAMES · NASA/JPL-CALTECH', 24, 58, 'DejaVu Sans', 12, C.faint, 1, 'left', false)
    local counter = status.count > 0 and string.format('FRAME %d/%d', idx, status.count) or 'FRAME —'
    draw_text(cr, counter, W - 24, 58, 'DejaVu Sans', 11.5, C.faint, 1, 'right', false)
end

local function draw_image(cr)
    local ix, iy, iw, ih = 24, 70, 392, 294
    if IMG then
        local sw = cairo_image_surface_get_width(IMG)
        local sh = cairo_image_surface_get_height(IMG)
        if sw > 0 and sh > 0 then
            local s = math.max(iw / sw, ih / sh)
            cairo_save(cr)
            cairo_new_path(cr)
            cairo_rectangle(cr, ix, iy, iw, ih)
            cairo_clip(cr)
            cairo_translate(cr, ix + (iw - sw * s) * 0.5, iy + (ih - sh * s) * 0.5)
            cairo_scale(cr, s, s)
            cairo_set_source_surface(cr, IMG, 0, 0)
            cairo_paint(cr)
            cairo_restore(cr)
        end
    else
        cairo_new_path(cr)
        cairo_rectangle(cr, ix, iy, iw, ih)
        source(cr, C.track, 1)
        cairo_fill(cr)
        draw_text(cr, 'NO FRAME CACHED', ix + iw / 2, iy + ih / 2, 'DejaVu Sans', 14, C.faint, 1, 'center', false)
    end
    cairo_new_path(cr)
    cairo_rectangle(cr, ix + 0.5, iy + 0.5, iw - 1, ih - 1)
    source(cr, C.edge_soft, 0.55)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)
end

local function draw_footer(cr, fr)
    local sol = fr and fr.sol ~= '' and ('SOL ' .. fr.sol) or 'SOL —'
    local date = fr and fr.date ~= '' and fr.date or '—'
    draw_text(cr, sol .. ' · ' .. date .. ' UTC', 24, 382, 'DejaVu Sans', 12, C.muted, 1, 'left', false)
    local site = fr and fr.site ~= '' and fr.site or '—'
    local drive = fr and fr.drive ~= '' and fr.drive or '—'
    draw_text(cr, 'SITE ' .. site .. ' / DRIVE ' .. drive, W - 24, 382, 'DejaVu Sans', 12, C.muted, 1, 'right', false)
    draw_text(cr, 'NASA/JPL-CALTECH · NOT LIVE', 24, 396, 'DejaVu Sans', 11.5, C.faint, 1, 'left', false)
    draw_text(cr, 'PERSEVERANCE · MARS 2020', W - 24, 396, 'DejaVu Sans', 11.5, C.faint, 1, 'right', false)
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
    local fr, idx = current_frame()
    ensure_image(idx)

    cairo_save(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR)
    cairo_paint(cr)
    cairo_restore(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER)

    cairo_save(cr)
    cairo_translate(cr, OX, OY)
    cairo_scale(cr, SCALE, SCALE)

    draw_panel(cr)
    draw_header(cr, fr, idx)
    draw_image(cr)
    draw_footer(cr, fr)

    cairo_restore(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
