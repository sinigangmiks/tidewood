#!/usr/bin/env python3
"""
Tidewood v1.0.0 Targeted Kit Extractor
Cleanly crops UI-13, UI-14, UI-16, UI-18 cards, M4-18 organic paths/runes,
full-bleed M5-09 16x16 autotile atlas, pixel-aligned M2-12 cabins + _emit masks,
and uniform 5x8 H0-01 Witch frames without modifying raw assets/art/ masters.
"""
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent


def find_components(im: Image.Image, alpha_t: int = 24, min_area: int = 400):
    a = np.array(im.convert("RGBA"))[:, :, 3] > alpha_t
    h, w = a.shape
    vis = np.zeros_like(a, dtype=bool)
    out = []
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
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and a[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                if cnt >= min_area:
                    out.append((x0, y0, x1 + 1, y1 + 1, cnt))
    return out


def resize_nn(im: Image.Image, w: int, h: int) -> Image.Image:
    return im.resize((w, h), Image.Resampling.NEAREST)


def fit_scale(im: Image.Image, max_w: int, max_h: int) -> Image.Image:
    sc = min(max_w / max(1, im.width), max_h / max(1, im.height))
    return resize_nn(im, max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc))))


def tight_crop(im: Image.Image) -> Image.Image:
    b = im.getbbox()
    return im.crop(b) if b else im


def extract_ui_16():
    out = ROOT / "assets/art_sliced/ui/ui_16"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/ui/ui_16_minimalist_hud_dock.png").convert("RGBA")
    comps = find_components(im, min_area=1000)
    # Sort into top region, mid fills, bottom dock
    top = sorted([c for c in comps if c[1] < 160], key=lambda c: c[0])
    mid = sorted([c for c in comps if 160 <= c[1] < 400], key=lambda c: c[1])
    bot = sorted([c for c in comps if c[1] >= 400], key=lambda c: c[4], reverse=True)

    # top[0] = portrait+2 bars frame, top[1] = mini companion ring, top[2] = compass, top[3] = sun/moon
    # Preserve exact aspect ratio so circles stay crisp & round!
    fit_scale(im.crop(top[0][:4]), 136, 46).save(out / "portrait_bars_frame.png")
    fit_scale(im.crop(top[1][:4]), 34, 34).save(out / "pet_ring.png")
    fit_scale(im.crop(top[2][:4]), 48, 48).save(out / "compass_medallion.png")
    fit_scale(im.crop(top[3][:4]), 48, 48).save(out / "daynight_medallion.png")
    if len(mid) >= 2:
        resize_nn(im.crop(mid[0][:4]), 84, 10).save(out / "hp_fill.png")
        resize_nn(im.crop(mid[1][:4]), 60, 8).save(out / "xp_fill.png")
    if bot:
        fit_scale(im.crop(bot[0][:4]), 248, 56).save(out / "dock_halfwheel.png")
    print(f"UI-16 extracted: top={len(top)} mid={len(mid)} bot={len(bot)}")


def extract_ui_13():
    out = ROOT / "assets/art_sliced/ui/ui_13"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/ui/ui_13_controls_xp_toasts_dialog_3x4.png").convert("RGBA")
    comps = find_components(im, min_area=1200)
    row0 = sorted([c for c in comps if c[1] < 280], key=lambda c: c[0])
    row1 = sorted([c for c in comps if 280 <= c[1] < 560], key=lambda c: c[0])
    row2 = sorted([c for c in comps if c[1] >= 560], key=lambda c: c[0])

    # Row 0: slider, toggle_off, toggle_on, scrollbar_v
    if len(row0) >= 4:
        fit_scale(im.crop(row0[0][:4]), 120, 26).save(out / "slider_frame.png")
        fit_scale(im.crop(row0[1][:4]), 42, 22).save(out / "toggle_off.png")
        fit_scale(im.crop(row0[2][:4]), 42, 22).save(out / "toggle_on.png")
        fit_scale(im.crop(row0[3][:4]), 18, 96).save(out / "scrollbar_v.png")
    # Row 1: xp_frame (upper-left), xp_fill (lower-left), arrow_l, arrow_r, toast, gear, sound
    r1_xp = sorted([c for c in row1 if c[0] < 360], key=lambda c: c[1])
    r1_rest = sorted([c for c in row1 if c[0] >= 360], key=lambda c: c[0])
    if len(r1_xp) >= 2:
        resize_nn(im.crop(r1_xp[0][:4]), 120, 22).save(out / "xp_bar_frame.png")
        resize_nn(im.crop(r1_xp[1][:4]), 108, 12).save(out / "xp_bar_fill.png")
    r1_map = ["arrow_left.png", "arrow_right.png", "toast_banner.png", "btn_gear.png", "btn_sound.png"]
    r1_sizes = [(24, 24), (24, 24), (156, 36), (26, 26), (26, 26)]
    for i, nm in enumerate(r1_map):
        if i < len(r1_rest):
            fit_scale(im.crop(r1_rest[i][:4]), r1_sizes[i][0], r1_sizes[i][1]).save(out / nm)
    # Row 2: tooltip, speech, btn_x, btn_check
    r2_map = ["tooltip_box.png", "speech_box.png", "btn_x_brass.png", "btn_check_brass.png"]
    r2_sizes = [(128, 72), (160, 72), (28, 28), (28, 28)]
    for i, nm in enumerate(r2_map):
        if i < len(row2):
            fit_scale(im.crop(row2[i][:4]), r2_sizes[i][0], r2_sizes[i][1]).save(out / nm)
    print(f"UI-13 clean component extract: r0={len(row0)} r1_xp={len(r1_xp)} r1_rest={len(r1_rest)} r2={len(row2)}")


def extract_ui_14():
    out = ROOT / "assets/art_sliced/ui/ui_14"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/ui/ui_14_radial_quickwheel_gestures.png").convert("RGBA")
    comps = find_components(im, min_area=2000)
    top = sorted([c for c in comps if c[1] < 500], key=lambda c: c[0])
    bot = sorted([c for c in comps if c[1] >= 500], key=lambda c: c[0])
    if len(top) >= 2:
        fit_scale(im.crop(top[0][:4]), 144, 144).save(out / "radial_wheel.png")
        fit_scale(im.crop(top[1][:4]), 76, 76).save(out / "radial_wedge.png")
    names = ["gesture_tap.png", "gesture_drag.png", "gesture_swipe.png", "gesture_pinch.png"]
    for i, nm in enumerate(names):
        if i < len(bot):
            fit_scale(im.crop(bot[i][:4]), 48, 48).save(out / nm)
    print(f"UI-14 extracted: top={len(top)} bot={len(bot)}")


def extract_ui_18_cards():
    out = ROOT / "assets/art_sliced/ui/ui_18"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/ui/ui_18_hero_select_cards_plaques_3x4.png").convert("RGBA")
    w, h = im.size
    cw, ch = w / 4.0, h / 3.0
    c_neutral = tight_crop(im.crop((0, int(round(2 * ch)), int(round(cw)), h)))
    c_active = tight_crop(im.crop((int(round(cw)), int(round(2 * ch)), int(round(2 * cw)), h)))
    fit_scale(c_neutral, 96, 128).save(out / "card_neutral.png")
    fit_scale(c_active, 108, 140).save(out / "card_active.png")
    print("UI-18 card frames extracted cleanly.")


def extract_m4_18():
    out = ROOT / "assets/art_sliced/terrain/m4_18"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/terrain/m4_18_trails_riverbanks_runes_3x4.png").convert("RGBA")
    w, h = im.size
    arr = np.array(im)
    # Row 0: trail_v (x:0..290), trail_t (x:300..875), flagstones (x:880..1152)
    fit_scale(tight_crop(im.crop((0, 0, int(w * 0.25), int(h * 0.34)))), 32, 48).save(out / "trail_v.png")
    fit_scale(tight_crop(im.crop((int(w * 0.26), 0, int(w * 0.76), int(h * 0.34)))), 96, 48).save(out / "trail_t.png")
    fit_scale(tight_crop(im.crop((int(w * 0.76), 0, w, int(h * 0.34)))), 48, 48).save(out / "flagstones.png")
    # Row 1: cliff_l, cliff_r, rapids, surf_rocks (4 cols)
    r1y0, r1y1 = int(h * 0.34), int(h * 0.67)
    r1_names = ["cliff_l.png", "cliff_r.png", "rapids.png", "surf_rocks.png"]
    for i, nm in enumerate(r1_names):
        crop = tight_crop(im.crop((int(round(i * w / 4)), r1y0, int(round((i + 1) * w / 4)), r1y1)))
        fit_scale(crop, 48, 48).save(out / nm)
    # Row 2: rune_arch, rune_stones, rune_arch_emit, rune_pillar (4 cols)
    r2y0 = int(h * 0.67)
    r2_names = ["rune_arch.png", "rune_stones.png", "rune_arch_emit.png", "rune_pillar.png"]
    for i, nm in enumerate(r2_names):
        crop = tight_crop(im.crop((int(round(i * w / 4)), r2y0, int(round((i + 1) * w / 4)), h)))
        fit_scale(crop, 64, 64).save(out / nm)
    print("M4-18 extracted cleanly.")


def extract_m5_09_atlas():
    src = ROOT / "assets/art/terrain/m5_09_seamless_corners_caves_4x4.png"
    out = ROOT / "assets/art_sliced/terrain/m5_09_atlas.png"
    im = Image.open(src).convert("RGBA")
    cw, ch = im.width / 4.0, im.height / 4.0
    atlas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    for r in range(4):
        for c in range(4):
            cell = im.crop((int(round(c * cw)), int(round(r * ch)), int(round((c + 1) * cw)), int(round((r + 1) * ch))))
            tight = tight_crop(cell)
            atlas.paste(resize_nn(tight, 16, 16), (c * 16, r * 16))
    atlas.save(out)
    print("Saved m5_09_atlas.png (64x64)")


def extract_m2_12_aligned():
    """Extracts each cabin AND its EXACT pixel-aligned window emission mask."""
    out = ROOT / "assets/art_sliced/base/m2_12"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/base/m2_12_homestead_cabins_emit_2x4.png").convert("RGBA")
    w, h = im.size
    arr = np.array(im)
    # Find the 4 cabin horizontal spans strictly from Row 0 (top half)
    row0_a = arr[:h // 2, :, 3] > 24
    col_has = row0_a.any(axis=0)
    spans = []
    in_s = False
    sx = 0
    for x in range(w):
        if col_has[x] and not in_s:
            sx = x; in_s = True
        elif not col_has[x] and in_s:
            if x - sx > 40:
                spans.append((sx, x))
            in_s = False
    if in_s and w - sx > 40:
        spans.append((sx, w))
    # Find vertical offset between Row 0 and Row 1 (both drawn on equal halves)
    y0_half = h // 2
    target_sizes = [(72, 68), (88, 76), (124, 92), (68, 68)]
    for i, (x0, x1) in enumerate(spans[:4]):
        sub0 = im.crop((x0, 0, x1, y0_half))
        b0 = sub0.getbbox()
        if not b0:
            continue
        bx0, by0, bx1, by1 = b0
        # Use EXACT same (x0+bx0..x0+bx1, y0_half+by0..y0_half+by1) box for _emit mask alignment!
        cabin_crop = sub0.crop(b0)
        # Measure vertical offset of emits vs cabin half (align centers using centroid shift check)
        emit_band = im.crop((x0 + bx0, y0_half, x0 + bx1, h))
        tw, th = target_sizes[i]
        # Scale uniformly to fit target
        sc = min(tw / max(1, cabin_crop.width), th / max(1, cabin_crop.height))
        nw = max(1, int(round(cabin_crop.width * sc)))
        nh = max(1, int(round(cabin_crop.height * sc)))
        cab_out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        cab_rs = resize_nn(cabin_crop, nw, nh)
        ox = (tw - nw) // 2
        oy = th - nh
        cab_out.paste(cab_rs, (ox, oy), cab_rs)
        cab_out.save(out / f"cabin_{i}.png")

        # Align emit vertically inside same relative frame offset (shift row1 by actual detected y_shift!)
        # Detect bright yellow pixels inside cabin_crop vs emit_band to lock exact pixel offset!
        c_np = np.array(cabin_crop)
        e_np = np.array(emit_band)
        c_yel = (c_np[:, :, 3] > 180) & (c_np[:, :, 0] > 235) & (c_np[:, :, 1] > 195) & (c_np[:, :, 2] < 160)
        e_yel = (e_np[:, :, 3] > 100)
        ys_c = np.where(c_yel.any(axis=1))[0]
        ys_e = np.where(e_yel.any(axis=1))[0]
        dy = 0
        if len(ys_c) and len(ys_e):
            dy = int(round(np.mean(ys_e) - np.mean(ys_c)))
        emit_aligned = Image.new("RGBA", cabin_crop.size, (0, 0, 0, 0))
        src_y0 = max(0, dy)
        src_y1 = min(emit_band.height, dy + cabin_crop.height)
        dst_y0 = max(0, -dy)
        if src_y1 > src_y0:
            slice_e = emit_band.crop((0, src_y0, emit_band.width, src_y1))
            emit_aligned.paste(slice_e, (0, dst_y0), slice_e)
        em_out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        em_rs = resize_nn(emit_aligned, nw, nh)
        em_out.paste(em_rs, (ox, oy), em_rs)
        em_out.save(out / f"cabin_{i}_emit.png")
    print(f"M2-12 aligned cabins + emits extracted ({len(spans)} cabins).")


def extract_h0_01_grid():
    """Uniform 5x8 grid slice for Starlight Witch so zero touching-alpha frames merge."""
    out = ROOT / "assets/art_sliced/characters/h0_01"
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(ROOT / "assets/art/characters/h0_01_witch_hero_5x8.png").convert("RGBA")
    cw, ch = im.width / 8.0, im.height / 5.0
    tw, th = 40, 40
    crops = []
    max_w = max_h = 1
    for r in range(5):
        row = []
        for c in range(8):
            cell = im.crop((int(round(c * cw)), int(round(r * ch)), int(round((c + 1) * cw)), int(round((r + 1) * ch))))
            tc = tight_crop(cell)
            max_w = max(max_w, tc.width)
            max_h = max(max_h, tc.height)
            row.append(tc)
        crops.append(row)
    sc = min(tw / max_w, th / max_h)
    sheet = Image.new("RGBA", (8 * tw, 5 * th), (0, 0, 0, 0))
    for r in range(5):
        for c in range(8):
            cr = crops[r][c]
            nw = max(1, min(tw, int(round(cr.width * sc))))
            nh = max(1, min(th, int(round(cr.height * sc))))
            rs = resize_nn(cr, nw, nh)
            frame = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
            frame.paste(rs, ((tw - nw) // 2, th - nh), rs)
            frame.save(out / f"r{r}_c{c}.png")
            sheet.paste(frame, (c * tw, r * th), frame)
    sheet.save(out / "h0_01_sheet.png")
    print("H0-01 uniform 5x8 Witch frames extracted cleanly.")


def main():
    extract_ui_16()
    extract_ui_13()
    extract_ui_14()
    extract_ui_18_cards()
    extract_m4_18()
    extract_m5_09_atlas()
    extract_m2_12_aligned()
    extract_h0_01_grid()


if __name__ == "__main__":
    main()
