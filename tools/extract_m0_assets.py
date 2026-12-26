#!/usr/bin/env python3
"""
Exact component extractor for Tidewood Milestone 0 raw sheets.
Reads untouched masters from assets/art/ and writes clean, aligned,
nearest-neighbor assets into assets/art_sliced/ for Godot 4.8 wiring.
"""
from collections import deque
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "assets" / "art"
OUT = ROOT / "assets" / "art_sliced"


def find_1d(mask: np.ndarray, min_span: int = 4, merge_gap: int = 3):
    bands = []
    in_b = False
    start = 0
    for i, v in enumerate(mask):
        if v and not in_b:
            start, in_b = i, True
        elif not v and in_b:
            bands.append([start, i])
            in_b = False
    if in_b:
        bands.append([start, len(mask)])
    out = []
    for b in bands:
        if out and b[0] - out[-1][1] <= merge_gap:
            out[-1][1] = b[1]
        else:
            out.append(b)
    return [tuple(b) for b in out if b[1] - b[0] >= min_span]


def connected_components(img: Image.Image, alpha_t: int = 25, min_area: int = 1000):
    a = np.array(img.convert("RGBA"))[:, :, 3] > alpha_t
    h, w = a.shape
    vis = np.zeros_like(a, dtype=bool)
    comps = []
    for y in range(h):
        for x in range(w):
            if a[y, x] and not vis[y, x]:
                q = deque([(y, x)])
                vis[y, x] = True
                x0 = x1 = x
                y0 = y1 = y
                cnt = 0
                while q:
                    cy, cx = q.popleft()
                    cnt += 1
                    if cx < x0:
                        x0 = cx
                    if cx > x1:
                        x1 = cx
                    if cy < y0:
                        y0 = cy
                    if cy > y1:
                        y1 = cy
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and a[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                if cnt >= min_area:
                    comps.append((x0, y0, x1 + 1, y1 + 1))
    comps.sort(key=lambda b: (b[1] // 40, b[0]))
    return comps


def save_nearest(im: Image.Image, path: Path, size: tuple[int, int] | None = None):
    path.parent.mkdir(parents=True, exist_ok=True)
    if size is not None:
        im = im.resize(size, Image.Resampling.NEAREST)
    im.save(path)


def extract_m0_01_water():
    src = Image.open(ART / "terrain/m0_01_ocean_tide_water_3x3.png").convert("RGBA")
    a = np.array(src)[:, :, 3] > 200
    rows = find_1d(a.any(axis=1), 50, 6)
    out_dir = OUT / "terrain/m0_01_tiles"
    out_dir.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    for r, (y0, y1) in enumerate(rows):
        cols = find_1d(a[y0:y1].any(axis=0), 50, 6)
        for c, (x0, x1) in enumerate(cols):
            # Inset 2px to avoid any antialiased white edge bleed from sheet background
            crop = src.crop((x0 + 2, y0 + 2, x1 - 2, y1 - 2)).convert("RGB").convert("RGBA")
            tile = crop.resize((16, 16), Image.Resampling.NEAREST)
            tile.save(out_dir / f"r{r}_c{c}.png")
            atlas.paste(tile, (c * 16, r * 16))
    atlas.save(out_dir / "m0_01_seamless_atlas.png")
    print(f"[M0-01] extracted 3x3 seamless 16x16 water tiles")


def extract_m0_02_tiles(contact_sheet_path: Path):
    src = Image.open(ART / "terrain/m0_02_beach_meadow_cliff_tileset.png").convert("RGBA")
    arr = np.array(src)
    a = arr[:, :, 3] > 180
    rows = find_1d(a.any(axis=1), 20, 3)
    out_dir = OUT / "terrain/m0_02_tiles"
    out_dir.mkdir(parents=True, exist_ok=True)

    # Known cell size ~90x96 px in raw 1024x1024 sheet
    extracted = []
    for r, (y0, y1) in enumerate(rows):
        cols = find_1d(a[y0:y1].any(axis=0), 20, 3)
        for c, (x0, x1) in enumerate(cols):
            bw, bh = x1 - x0, y1 - y0
            # Handle the wide 4x1 sand strip at r0_c0 and 2x1 stairs at r6/r7
            crop = src.crop((x0, y0, x1, y1))
            if r == 0 and c == 0 and bw > 300:
                # Split wide sand strip into 4 square tiles
                sw = bw / 4.0
                for k in range(4):
                    sub = src.crop((int(round(x0 + k * sw)) + 1, y0 + 1, int(round(x0 + (k + 1) * sw)) - 1, y1 - 1))
                    sub = sub.resize((16, 16), Image.Resampling.NEAREST)
                    name = f"r0_s{k}.png"
                    sub.save(out_dir / name)
                    extracted.append((name, sub))
            elif bw > 140:
                # Wide stairs or 2-tile piece -> 32x16
                sub = crop.resize((32, 16), Image.Resampling.NEAREST)
                name = f"r{r}_c{c}_w2.png"
                sub.save(out_dir / name)
                extracted.append((name, sub))
            else:
                # Keep alpha for non-opaque decorative/edge tiles (like cliff tops, ferns)
                sub = crop.resize((16, 16), Image.Resampling.NEAREST)
                name = f"r{r}_c{c}.png"
                sub.save(out_dir / name)
                extracted.append((name, sub))

    # Also build a clean 16x16 uniform atlas (12 cols) for TileSet convenience
    # Actually place single-tile 16x16 entries into a JSON-indexed atlas
    # Create a labeled contact sheet at 4x zoom in scratch so we can verify every tile visually
    cols_cs = 10
    rows_cs = (len(extracted) + cols_cs - 1) // cols_cs
    cell_px = 68
    sheet = Image.new("RGBA", (cols_cs * cell_px, rows_cs * cell_px), (40, 44, 52, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, (name, im) in enumerate(extracted):
        gx = (idx % cols_cs) * cell_px
        gy = (idx // cols_cs) * cell_px
        draw.rectangle([gx + 2, gy + 2, gx + cell_px - 3, gy + cell_px - 3], outline=(80, 90, 105, 255))
        scaled = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        if scaled.width > 60:
            scaled = im.resize((60, 30), Image.Resampling.NEAREST)
        sheet.paste(scaled, (gx + (cell_px - scaled.width) // 2, gy + 16), scaled)
        draw.text((gx + 4, gy + 3), name.replace(".png", ""), fill=(240, 240, 220, 255))
    sheet.save(contact_sheet_path)
    print(f"[M0-02] extracted {len(extracted)} tiles -> contact sheet {contact_sheet_path}")


def extract_m0_07_shadows_sunbeams():
    src = Image.open(ART / "vfx/m0_07_shadows_and_sunbeams.png").convert("RGBA")
    out_dir = OUT / "vfx/m0_07"
    out_dir.mkdir(parents=True, exist_ok=True)
    # Left half: 3 oval shadows (x < 520)
    left = src.crop((0, 0, 525, src.height))
    la = np.array(left)[:, :, 3] > 20
    s_rows = find_1d(la.any(axis=1), 20, 8)
    names = ["shadow_sm.png", "shadow_md.png", "shadow_lg.png"]
    target_sizes = [(16, 8), (24, 12), (40, 18)]
    for i, (y0, y1) in enumerate(s_rows[:3]):
        sub = left.crop((0, y0, left.width, y1))
        bbox = sub.getbbox()
        crop = sub.crop(bbox)
        # Preserve crisp dithered oval shadow
        save_nearest(crop, out_dir / names[i], target_sizes[i])

    # Right half: 2 sunbeams (x >= 510)
    right = src.crop((510, 0, src.width, src.height))
    ra = np.array(right)[:, :, 3] > 20
    b_cols = find_1d(ra.any(axis=0), 40, 18)
    for i, (x0, x1) in enumerate(b_cols[:2]):
        sub = right.crop((x0, 0, x1, right.height))
        bbox = sub.getbbox()
        crop = sub.crop(bbox)
        # Scale sunbeam height to ~180px preserving aspect ratio
        scale = 180.0 / crop.height
        tw = max(8, int(round(crop.width * scale)))
        save_nearest(crop, out_dir / f"sunbeam_{i}.png", (tw, 180))
    print(f"[M0-07] shadows={len(s_rows)} sunbeams={len(b_cols)}")


def find_best_overlay_offset(base_rgba: np.ndarray, mask_rgba: np.ndarray) -> tuple[int, int]:
    """Find (dx, dy) placing mask_rgba inside base_rgba maximizing weighted RGB similarity on opaque mask pixels."""
    ma = mask_rgba[:, :, 3] > 180
    # Focus on bright flame core pixels for sharp alignment
    lum = (0.3 * mask_rgba[:, :, 0] + 0.59 * mask_rgba[:, :, 1] + 0.11 * mask_rgba[:, :, 2])
    core = ma & (lum > 150)
    if core.sum() < 20:
        core = ma
    cy, cx = np.where(core)
    y0, y1 = int(cy.min()), int(cy.max()) + 1
    x0, x1 = int(cx.min()), int(cx.max()) + 1
    tmpl = mask_rgba[y0:y1, x0:x1, :3].astype(np.float32)
    t_mask = core[y0:y1, x0:x1]
    th, tw = tmpl.shape[:2]
    bh, bw = base_rgba.shape[:2]
    base_rgb = base_rgba[:, :, :3].astype(np.float32)
    base_a = (base_rgba[:, :, 3] > 180)

    best_err = 1e18
    best_pos = (0, 0)
    # Coarse search step 4, then refine +-4 at step 1
    for step_info in ((4, range(0, max(1, bh - th + 1), 4), range(0, max(1, bw - tw + 1), 4)),):
        _, ys, xs = step_info
        for dy in ys:
            for dx in xs:
                patch_a = base_a[dy:dy + th, dx:dx + tw]
                if patch_a[t_mask].mean() < 0.8:
                    continue
                diff = base_rgb[dy:dy + th, dx:dx + tw] - tmpl
                err = float(np.mean(np.sum(diff[t_mask] ** 2, axis=1)))
                if err < best_err:
                    best_err = err
                    best_pos = (dx, dy)
    bx, by = best_pos
    for dy in range(max(0, by - 6), min(bh - th + 1, by + 7)):
        for dx in range(max(0, bx - 6), min(bw - tw + 1, bx + 7)):
            patch_a = base_a[dy:dy + th, dx:dx + tw]
            if patch_a[t_mask].mean() < 0.8:
                continue
            diff = base_rgb[dy:dy + th, dx:dx + tw] - tmpl
            err = float(np.mean(np.sum(diff[t_mask] ** 2, axis=1)))
            if err < best_err:
                best_err = err
                best_pos = (dx, dy)
    # Convert matched core origin back to full mask origin
    return best_pos[0] - x0, best_pos[1] - y0


def extract_m0_08_campfire_aligned():
    src = Image.open(ART / "lighting/m0_08_campfire_hearth_2x4.png").convert("RGBA")
    arr = np.array(src)
    a = arr[:, :, 3] > 18
    rows = find_1d(a.any(axis=1), 40, 8)
    r0_cols = find_1d(a[rows[0][0]:rows[0][1]].any(axis=0), 40, 8)
    r1_cols = find_1d(a[rows[1][0]:rows[1][1]].any(axis=0), 40, 8)

    out_dir = OUT / "lighting/m0_08_aligned"
    out_dir.mkdir(parents=True, exist_ok=True)

    # Determine shared scale across the 4 hearth frames so fire fits cleanly in 32x32
    hearth_crops = []
    emit_crops = []
    for c in range(4):
        hy0, hy1 = rows[0]
        hx0, hx1 = r0_cols[c]
        hc = src.crop((hx0, hy0, hx1, hy1))
        hb = hc.getbbox()
        hearth_crops.append(hc.crop(hb))

        ey0, ey1 = rows[1]
        ex0, ex1 = r1_cols[c]
        ec = src.crop((ex0, ey0, ex1, ey1))
        eb = ec.getbbox()
        emit_crops.append(ec.crop(eb))

    max_w = max(im.width for im in hearth_crops)
    max_h = max(im.height for im in hearth_crops)
    scale = min(32.0 / max_w, 32.0 / max_h)

    for c in range(4):
        hc = hearth_crops[c]
        ec = emit_crops[c]
        dx, dy = find_best_overlay_offset(np.array(hc), np.array(ec))

        # Place hearth bottom-center in full-res canvas matching 32x32 scaled frame
        cw = int(round(32.0 / scale))
        ch = int(round(32.0 / scale))
        ox = (cw - hc.width) // 2
        oy = ch - hc.height

        base_canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        base_canvas.paste(hc, (ox, oy), hc)
        emit_canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        emit_canvas.paste(ec, (ox + dx, oy + dy), ec)

        base_out = base_canvas.resize((32, 32), Image.Resampling.NEAREST)
        emit_out = emit_canvas.resize((32, 32), Image.Resampling.NEAREST)
        base_out.save(out_dir / f"hearth_{c}.png")
        emit_out.save(out_dir / f"hearth_emit_{c}.png")
        print(f"[M0-08] frame {c}: emit offset=({dx},{dy}) in raw")


def extract_m0_09_lantern_aligned():
    src = Image.open(ART / "lighting/m0_09_lantern_post_1x3.png").convert("RGBA")
    arr = np.array(src)
    a = arr[:, :, 3] > 18
    cols = find_1d(a.any(axis=0), 40, 12)
    crops = []
    for x0, x1 in cols[:3]:
        sub = src.crop((x0, 0, x1, src.height))
        crops.append(sub.crop(sub.getbbox()))

    unlit, lit, flame = crops[0], crops[1], crops[2]
    # Shared canvas sized to lit lantern (slightly wider due to glow halo)
    target_w, target_h = 24, 36
    scale = min(target_w / max(unlit.width, lit.width), target_h / max(unlit.height, lit.height))
    cw = int(round(target_w / scale))
    ch = int(round(target_h / scale))

    # Align unlit post horizontally by aligning its wooden post left/bottom to lit post
    # Check width difference: lit has soft yellow halo on right side
    dx_f, dy_f = find_best_overlay_offset(np.array(lit), np.array(flame))

    out_dir = OUT / "lighting/m0_09_aligned"
    out_dir.mkdir(parents=True, exist_ok=True)

    # Align unlit post directly onto lit post using opaque silhouette match (excluding low alpha halo)
    lit_solid = np.array(lit).copy()
    lit_solid[:, :, 3] = np.where(lit_solid[:, :, 3] > 200, 255, 0)
    unlit_solid = np.array(unlit).copy()
    unlit_solid[:, :, 3] = np.where(unlit_solid[:, :, 3] > 200, 255, 0)
    # Find horizontal offset aligning left wooden post column
    lit_xs = np.where((lit_solid[:, :, 3] > 0).any(axis=0))[0]
    unlit_xs = np.where((unlit_solid[:, :, 3] > 0).any(axis=0))[0]
    post_dx = int(lit_xs[0] - unlit_xs[0])
    # Place lit horizontally centered, unlit shifted to match post X
    ox_lit = (cw - lit.width) // 2
    oy_lit = ch - lit.height

    unlit_c = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    unlit_c.paste(unlit, (ox_lit + post_dx, ch - unlit.height), unlit)

    lit_c = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    lit_c.paste(lit, (ox_lit, oy_lit), lit)

    emit_c = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    emit_c.paste(flame, (ox_lit + dx_f, oy_lit + dy_f), flame)

    unlit_c.resize((target_w, target_h), Image.Resampling.NEAREST).save(out_dir / "lantern_unlit.png")
    lit_c.resize((target_w, target_h), Image.Resampling.NEAREST).save(out_dir / "lantern_lit.png")
    emit_c.resize((target_w, target_h), Image.Resampling.NEAREST).save(out_dir / "lantern_emit.png")
    print(f"[M0-09] flame offset=({dx_f},{dy_f}), post_dx={post_dx}")


def extract_m0_10_clock_ui():
    src = Image.open(ART / "ui/m0_10_hud_clock_tide_weather.png").convert("RGBA")
    comps = connected_components(src, 25, 1000)
    out_dir = OUT / "ui/m0_10"
    out_dir.mkdir(parents=True, exist_ok=True)
    # Sort explicitly by visual role using y/x coordinates
    clock_box = [b for b in comps if (b[2] - b[0]) > 350][0]
    pips_box = [b for b in comps if (b[2] - b[0]) > 250 and b[1] > 580][0]
    gem_box = [b for b in comps if (b[2] - b[0]) < 80 and b[1] > 580][0]
    tide_boxes = sorted([b for b in comps if b[0] > 450 and b[1] < 450], key=lambda b: b[0])
    weather_boxes = sorted([b for b in comps if b[0] > 450 and b[1] >= 450], key=lambda b: b[0])

    # Keep clock dial crisp at 64x64 (looks super sharp on 480x270 HUD!)
    clock_im = src.crop(clock_box)
    save_nearest(clock_im, out_dir / "clock_dial.png", (64, 64))
    save_nearest(clock_im, out_dir / "clock_dial_128.png", (128, 128))
    save_nearest(src.crop(pips_box), out_dir / "tide_pips_bar.png", (64, 18))
    save_nearest(src.crop(gem_box), out_dir / "crimson_gem.png", (10, 16))
    for i, b in enumerate(tide_boxes):
        save_nearest(src.crop(b), out_dir / f"tide_{i}.png", (24, 24))
    for i, b in enumerate(weather_boxes):
        save_nearest(src.crop(b), out_dir / f"weather_{i}.png", (24, 24))
    print(f"[M0-10] clock, pips, gem, {len(tide_boxes)} tide icons, {len(weather_boxes)} weather icons")


def extract_m0_11_controls_charms():
    src = Image.open(ART / "ui/m0_11_mobile_controls_charms_swatches.png").convert("RGBA")
    comps = connected_components(src, 25, 1000)
    out_dir = OUT / "ui/m0_11"
    out_dir.mkdir(parents=True, exist_ok=True)
    # Row 0 (y < 360): joystick ring, knob, 3 autopilot buttons
    r0 = sorted([b for b in comps if b[1] < 360], key=lambda b: b[0])
    save_nearest(src.crop(r0[0]), out_dir / "joystick_ring.png", (64, 64))
    save_nearest(src.crop(r0[1]), out_dir / "joystick_knob.png", (32, 32))
    for name, b in zip(["auto_fight", "auto_work", "auto_home"], r0[2:5]):
        save_nearest(src.crop(b), out_dir / f"{name}.png", (28, 28))

    # Left half y >= 360: 4 starter charms (2x2)
    charms = sorted([b for b in comps if b[1] >= 360 and b[0] < 600], key=lambda b: (b[1] // 150, b[0]))
    charm_names = ["charm_sun", "charm_shell", "charm_leaf", "charm_crystal"]
    for name, b in zip(charm_names, charms):
        save_nearest(src.crop(b), out_dir / f"{name}.png", (28, 28))

    # Right half y >= 360: 4 swatch frames (2x2)
    swatches = sorted([b for b in comps if b[1] >= 360 and b[0] >= 600], key=lambda b: (b[1] // 150, b[0]))
    for i, b in enumerate(swatches):
        save_nearest(src.crop(b), out_dir / f"swatch_{i}.png", (28, 28))
    print(f"[M0-11] joystick, {len(r0)-2} auto, {len(charms)} charms, {len(swatches)} swatches")


def extract_ui_02_menu():
    src = Image.open(ART / "ui/ui_02_title_logo_and_menu_buttons.png").convert("RGBA")
    comps = connected_components(src, 25, 1000)
    out_dir = OUT / "ui/ui_02"
    out_dir.mkdir(parents=True, exist_ok=True)
    logo = [b for b in comps if b[1] < 200][0]
    btns = sorted([b for b in comps if 300 <= b[1] < 500], key=lambda b: b[0])
    icons = sorted([b for b in comps if b[1] >= 500], key=lambda b: b[0])
    # Logo aspect ~722x297 -> 218x90
    save_nearest(src.crop(logo), out_dir / "logo_tidewood.png", (218, 90))
    for name, b in zip(["btn_normal", "btn_hover", "btn_disabled"], btns):
        save_nearest(src.crop(b), out_dir / f"{name}.png", (110, 46))
    for name, b in zip(["icon_settings", "icon_sound_on", "icon_sound_off", "icon_save", "icon_pause", "icon_close"], icons):
        save_nearest(src.crop(b), out_dir / f"{name}.png", (24, 24))
    print(f"[UI-02] logo, {len(btns)} menu buttons, {len(icons)} icon buttons")


def extract_ui_05_hud():
    src = Image.open(ART / "ui/ui_05_hud_bars_compass_actions_loader.png").convert("RGBA")
    comps = connected_components(src, 25, 1000)
    out_dir = OUT / "ui/ui_05"
    out_dir.mkdir(parents=True, exist_ok=True)
    bars = sorted([b for b in comps if b[1] < 200], key=lambda b: b[0])
    compass = [b for b in comps if 200 <= b[1] < 380 and (b[2] - b[0]) > 400][0]
    pins = sorted([b for b in comps if 200 <= b[1] < 380 and (b[2] - b[0]) < 150], key=lambda b: b[0])
    actions = sorted([b for b in comps if 380 <= b[1] < 600], key=lambda b: b[0])
    loader_parts = sorted([b for b in comps if b[1] >= 600], key=lambda b: b[1])

    for name, b in zip(["bar_hp", "bar_stamina", "bar_comfort"], bars):
        crop = src.crop(b)
        save_nearest(crop, out_dir / f"{name}.png", (96, 34))
        # Also save raw-resolution crop so we can make crisp sub-parts if needed
        # Extract the circular left icon medallion for crisp live progress bar framing
        crop_arr = np.array(crop)
        # Keep medallion (x < 106 in 319px wide bar)
        med = crop.crop((0, 0, 106, crop.height))
        save_nearest(med, out_dir / f"{name}_medallion.png", (28, 30))

    save_nearest(src.crop(compass), out_dir / "compass_strip.png", (180, 42))
    for name, b in zip(["pin_home", "pin_waystone", "pin_anchor", "pin_mine", "pin_boss"], pins):
        save_nearest(src.crop(b), out_dir / f"{name}.png", (14, 20))
    for name, b in zip(["act_sword", "act_build", "act_interact", "act_rest", "act_bag", "act_map"], actions):
        save_nearest(src.crop(b), out_dir / f"{name}.png", (30, 30))

    save_nearest(src.crop(loader_parts[0]), out_dir / "loader_frame.png", (240, 36))
    wave_raw = src.crop(loader_parts[1])
    # Extract clean turquoise wave portion (left ~60% where wave is colorful, excluding pure white empty right side)
    warr = np.array(wave_raw)
    # Find rightmost column containing non-white turquoise pixels
    sat = (warr[:, :, 0].astype(int) < 235) & (warr[:, :, 3] > 200)
    # Measure inside vertical middle rows to avoid cyan border at top/bottom
    mid = sat[12:warr.shape[0] - 12, :]
    blue_cols = np.where(mid.mean(axis=0) > 0.35)[0]
    cut_x = int(blue_cols[-1]) if len(blue_cols) > 0 else int(warr.shape[1] * 0.58)
    # Crop just the turquoise wave strip (excluding top/bottom/left borders) and tile cleanly to full width
    wave_tile = wave_raw.crop((8, 6, max(16, cut_x - 8), wave_raw.height - 6))
    full_wave = Image.new("RGBA", (228, 16), (0, 0, 0, 0))
    scaled_tile = wave_tile.resize((int(round(wave_tile.width * (16.0 / wave_tile.height))), 16), Image.Resampling.NEAREST)
    x = 0
    while x < 228:
        full_wave.paste(scaled_tile, (x, 0))
        x += scaled_tile.width
    full_wave.save(out_dir / "loader_wave_fill.png")
    save_nearest(wave_raw, out_dir / "loader_wave_raw.png", (228, 16))
    print(f"[UI-05] 3 bars, compass, {len(pins)} pins, {len(actions)} actions, loader frame & wave (cut_x={cut_x})")


def main():
    scratch = Path(r"C:\Users\Neian\.gemini\antigravity\brain\691d82d9-54be-4f64-a2af-9ebfa3881a9a\scratch")
    scratch.mkdir(parents=True, exist_ok=True)
    extract_m0_01_water()
    extract_m0_02_tiles(scratch / "m0_02_labeled.png")
    extract_m0_07_shadows_sunbeams()
    extract_m0_08_campfire_aligned()
    extract_m0_09_lantern_aligned()
    extract_m0_10_clock_ui()
    extract_m0_11_controls_charms()
    extract_ui_02_menu()
    extract_ui_05_hud()
    print("All M0 extracted assets complete.")


if __name__ == "__main__":
    main()
