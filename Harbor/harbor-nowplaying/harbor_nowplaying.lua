require 'cairo'

local HOME = os.getenv('HOME') or os.getenv('USERPROFILE') or ''
local XDG_CACHE = os.getenv('XDG_CACHE_HOME') or (HOME .. '/.cache')
local XDG_CONFIG = os.getenv('XDG_CONFIG_HOME') or (HOME .. '/.config')
local STATUS_PATH = XDG_CACHE .. '/conky/pianobar-widget.status'
local COVER_JPG = XDG_CONFIG .. '/pianobar/coverArt.jpg'
local COVER_PNG = XDG_CACHE .. '/conky/clockwork_pianobar_cover.png'

local W, H = 430, 200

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
local RED = {0.86, 0.34, 0.28}

local FS = 'DejaVu Sans'
local FM = 'DejaVu Sans Mono'
local TEXT_EXT = cairo_text_extents_t:create()

local cache = {title='', artist='', album='', duration=0, position=0, state='stopped'}
local last_read = 0
local pos_anchor = {raw=0, at=0, state='stopped', key=''}
local cover = {path=nil, mtime=0, size=0, surface=nil, w=0, h=0}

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

local function format_time(sec)
    sec = math.max(0, math.floor((tonumber(sec) or 0) + 0.5))
    local m = math.floor(sec / 60)
    local s = sec % 60
    return string.format('%d:%02d', m, s)
end

local function file_stat(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local size = f:seek('end') or 0
    f:close()
    local mtime = 0
    local p = io.popen('stat -c %Y ' .. string.format('%q', path) .. ' 2>/dev/null')
    if p then
        mtime = tonumber(p:read('*l') or '') or 0
        p:close()
    end
    return {mtime = mtime, size = size}
end

local function ensure_cover(size)
    local jpg = file_stat(COVER_JPG)
    local png = file_stat(COVER_PNG)
    local src, src_mtime, src_size
    if jpg and jpg.size > 0 and (not png or png.size == 0 or jpg.mtime >= png.mtime) then
        src, src_mtime, src_size = COVER_JPG, jpg.mtime, jpg.size
    elseif png and png.size > 0 then
        src, src_mtime, src_size = COVER_PNG, png.mtime, png.size
    else
        if cover.surface then cairo_surface_destroy(cover.surface) end
        cover = {path=nil, mtime=0, size=0, surface=nil, w=0, h=0}
        return
    end
    if cover.surface and cover.path == src and cover.mtime == src_mtime and cover.size == src_size then
        return
    end
    local tmp = XDG_CACHE .. '/conky/harbor_nowplaying_cover.png'
    os.execute(string.format("ffmpeg -loglevel error -y -i %q -vf %q %q >/dev/null 2>&1",
        src, 'scale=' .. size .. ':' .. size .. ':force_original_aspect_ratio=increase,crop=' .. size .. ':' .. size, tmp))
    local st = file_stat(tmp)
    if not st or st.size == 0 then return end
    local surf = cairo_image_surface_create_from_png(tmp)
    if not surf or cairo_surface_status(surf) ~= 0 then
        if surf then cairo_surface_destroy(surf) end
        return
    end
    if cover.surface then cairo_surface_destroy(cover.surface) end
    cover = {path=src, mtime=src_mtime, size=src_size, surface=surf,
        w=cairo_image_surface_get_width(surf), h=cairo_image_surface_get_height(surf)}
end

local function read_status()
    local now = os.time()
    if now - last_read < 1 then return end
    last_read = now
    local f = io.open(STATUS_PATH, 'r')
    if not f then return end
    local line = f:read('*l') or ''
    f:close()
    if line == '' then return end
    local title, artist, album, dur, pos, state = line:match('^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$')
    if not title then return end
    cache.title = title or ''
    cache.artist = artist or ''
    cache.album = album or ''
    cache.duration = tonumber(dur) or 0
    cache.position = tonumber(pos) or 0
    cache.state = (state or ''):lower()
end

local function smooth_position(now)
    local raw = math.max(0, cache.position or 0)
    local state = cache.state or 'stopped'
    local key = table.concat({cache.title, cache.artist, cache.album, tostring(cache.duration)}, '|')
    if key ~= pos_anchor.key or state ~= pos_anchor.state or math.abs(raw - (pos_anchor.raw or 0)) > 1.5 then
        pos_anchor = {raw = raw, at = now, state = state, key = key}
    end
    local display = raw
    if state == 'playing' then
        display = raw + math.max(0, now - (pos_anchor.at or now))
    end
    if cache.duration and cache.duration > 0 then display = math.min(display, cache.duration) end
    return display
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

local function draw_cover(cr, x, y, size)
    ensure_cover(size)
    rrect(cr, x, y, size, size, 8)
    setc(cr, SEA, 0.95)
    cairo_fill(cr)
    if cover.surface then
        cairo_save(cr)
        rrect(cr, x, y, size, size, 8)
        cairo_clip(cr)
        cairo_set_source_surface(cr, cover.surface, x, y)
        cairo_paint(cr)
        cairo_restore(cr)
    else
        text_center(cr, x + size/2, y + size/2 + 6, 'NO ART', CREAM_DIM, 10, false, true)
    end
    rrect(cr, x, y, size, size, 8)
    setc(cr, BRASS2, 0.75)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
end

local function draw_body(cr)
    local t = os.time()
    local pos = smooth_position(t)
    local dur = math.max(0, cache.duration or 0)
    local playing = (cache.state == 'playing')
    local active = cache.state ~= 'stopped' and (cache.title ~= '' or cache.artist ~= '')

    text(cr, 34, 42, 'HARBOR NOW PLAYING', BRASS, 12, false, true)
    local status = 'STOPPED'
    local scol = CREAM_DIM
    if cache.state == 'playing' then status = 'PLAYING'; scol = AMBER
    elseif cache.state == 'paused' then status = 'PAUSED'; scol = CREAM_DIM end
    text_right(cr, W - 34, 42, status, scol, 9, false, true)

    local art = 118
    local ax, ay = 34, 54
    draw_cover(cr, ax, ay, art)

    local tx = ax + art + 18
    local tw = W - tx - 34
    local title = fit_text(cr, active and (cache.title ~= '' and cache.title or 'Unknown title') or 'Awaiting signal', tw, 16, false, true)
    local artist = fit_text(cr, active and (cache.artist ~= '' and cache.artist or 'Unknown artist') or 'Pianobar idle', tw, 11, false, false)
    local album = fit_text(cr, active and (cache.album ~= '' and cache.album or '') or '', tw, 9, false, false)

    text(cr, tx, 78, title, CREAM, 16, false, true)
    text(cr, tx, 100, artist, AMBER, 11, false, false)
    if album ~= '' then text(cr, tx, 118, album, CREAM_DIM, 9, false, false) end

    local by = 152
    local bw = tw
    rrect(cr, tx, by, bw, 6, 3)
    setc(cr, {0.10, 0.13, 0.14}, 0.95)
    cairo_fill(cr)
    local frac = 0
    if dur > 0 then frac = clamp(pos / dur, 0, 1) end
    if frac > 0 then
        rrect(cr, tx, by, math.max(6, bw * frac), 6, 3)
        setc(cr, AMBER, playing and 0.95 or 0.55)
        cairo_fill(cr)
    end
    rrect(cr, tx, by, bw, 6, 3)
    setc(cr, BRASS_DIM, 0.45)
    cairo_set_line_width(cr, 0.8)
    cairo_stroke(cr)

    text(cr, tx, 174, format_time(pos), CREAM_DIM, 9, true, false)
    text_center(cr, tx + bw/2, 174, dur > 0 and ('OF ' .. format_time(dur)) or '--:--', BRASS_DIM, 8, true, false)
    text_right(cr, tx + bw, 174, '-' .. format_time(math.max(0, dur - pos)), CREAM_DIM, 9, true, false)
end

function conky_main()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height)
    local cr = cairo_create(cs)
    layout()
    read_status()
    draw_plate(cr)
    draw_body(cr)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
