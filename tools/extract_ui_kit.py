#!/usr/bin/env python3
"""
Tidewood UI Kit & Boss Glow Extractor (v0.4.0)
Extracts clean, reusable 9-slice carved textures into assets/art_sliced/ui/kit/
from UI-00, UI-02, UI-05, UI-08, and M0-11, plus unshaded boss/beast glow masks
from M3-02, without altering any raw file inside assets/art/.
"""
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
KIT_DIR = ROOT / "assets" / "art_sliced" / "ui" / "kit"
M3_02_DIR = ROOT / "assets" / "art_sliced" / "enemies" / "m3_02"


def find_components(im: Image.Image, alpha_t: int = 25, min_area: int = 1500):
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
                    out.append((x0, y0, x1 + 1, y1 + 1, cnt))
    out.sort(key=lambda b: (b[1] // 80, b[0]))
    return out


def clear_bright_trough(img: Image.Image, x0: int, y0: int, x1: int, y1: int, lum_thresh: int = 205) -> Image.Image:
    """Clears near-white placeholder trough pixels inside a health bar frame."""
    arr = np.array(img.convert("RGBA"))
    sub = arr[y0:y1, x0:x1]
    lum = (0.299 * sub[:, :, 0] + 0.587 * sub[:, :, 1] + 0.114 * sub[:, :, 2])
    sat = sub[:, :, :3].max(axis=2) - sub[:, :, :3].min(axis=2)
    mask = (sub[:, :, 3] > 20) & (lum >= lum_thresh) & (sat <= 35)
    sub[mask, 3] = 0
    arr[y0:y1, x0:x1] = sub
    return Image.fromarray(arr)


def clear_inner_red_trough(img: Image.Image, pad_x: int, pad_y: int) -> Image.Image:
    """Replaces the painted fill inside a small enemy health bar with a dark empty trough."""
    # Clear faint ghost shading inside a small enemy health bar to a clean dark trough
    arr = np.array(img.convert("RGBA"))
    h, w, _ = arr.shape
    sub = arr[pad_y:h - pad_y, pad_x:w - pad_x]
    # Preserve outer dark rim, clear red/orange/yellow painted fill pixels to dark trough
    is_red = (sub[:, :, 0] > 105) & (sub[:, :, 0] > sub[:, :, 1] * 1.25) & (sub[:, :, 3] > 20)
    is_bright = (sub[:, :, 0] > 150) & (sub[:, :, 1] > 110) & (sub[:, :, 2] < 100) & (sub[:, :, 3] > 20)
    fill_mask = is_red | is_bright
    sub[fill_mask, :3] = np.array([28, 22, 24], dtype=np.uint8)
    sub[fill_mask, 3] = 240
    arr[pad_y:h - pad_y, pad_x:w - pad_x] = sub
    return Image.fromarray(arr)


def resize_nn(img: Image.Image, w: int, h: int) -> Image.Image:
    return img.resize((w, h), Image.Resampling.NEAREST)


def main():
    KIT_DIR.mkdir(parents=True, exist_ok=True)
    M3_02_DIR.mkdir(parents=True, exist_ok=True)

    # 1. UI-02 carved wood-brass button states (normal, hover/active, disabled) + pressed tint
    ui02 = Image.open(ROOT / "assets/art/ui/ui_02_title_logo_and_menu_buttons.png").convert("RGBA")
    c02 = find_components(ui02, min_area=2000)
    wide_btns = sorted([b for b in c02 if (b[2] - b[0]) > 300 and (b[3] - b[1]) < 200], key=lambda b: b[0])
    btn_normal = resize_nn(ui02.crop(wide_btns[0][:4]), 120, 48)
    btn_hover = resize_nn(ui02.crop(wide_btns[1][:4]), 120, 48)
    btn_disabled = resize_nn(ui02.crop(wide_btns[2][:4]), 120, 48)

    # Slightly darker pressed state derived cleanly from normal
    p_arr = np.array(btn_normal, dtype=np.float32)
    p_arr[:, :, :3] = np.clip(p_arr[:, :, :3] * 0.78, 0, 255)
    btn_pressed = Image.fromarray(p_arr.astype(np.uint8))

    btn_normal.save(KIT_DIR / "btn_wood_normal.png")
    btn_hover.save(KIT_DIR / "btn_wood_hover.png")
    btn_pressed.save(KIT_DIR / "btn_wood_pressed.png")
    btn_disabled.save(KIT_DIR / "btn_wood_disabled.png")

    # Slim carved wood strip (for top resource bar / compact single-row dock backing)
    strip_src = ui02.crop(wide_btns[0][:4])
    resize_nn(strip_src, 148, 28).save(KIT_DIR / "strip_wood_brass.png")

    # 2. UI-00 carved panels, parchment card backing, wood header plaque, and carved slot frames
    ui00 = Image.open(ROOT / "assets/art/ui/ui_00_panels_inventory_crafting_map.png").convert("RGBA")
    c00 = find_components(ui00, min_area=4000)
    top00 = sorted([b for b in c00 if b[1] < 200], key=lambda b: b[0])
    inv_raw = ui00.crop(top00[0][:4])   # 579x403
    craft_raw = ui00.crop(top00[1][:4]) # 580x403

    # Full blank carved panel with top wood plaque preserved and clean interior dark walnut wood
    inv_panel = resize_nn(inv_raw, 320, 212)
    ip_arr = np.array(inv_panel)
    orig_top = ip_arr.copy()
    wood_tile_patch = np.array(ui02.crop((145, 420, 360, 480)).resize((290, 184), Image.Resampling.NEAREST))[:, :, :3]
    dark_walnut = np.clip(wood_tile_patch.astype(np.float32) * 0.44 + np.array([14, 9, 7]), 0, 255).astype(np.uint8)
    # Cover interior cleanly starting below top beam (y=19) so zero horizontal seam or corner notch appears.
    ip_arr[19:198, 15:305, :3] = dark_walnut[5:, :]
    ip_arr[19:198, 15:305, 3] = 255
    ip_arr[0:19, 28:292] = orig_top[0:19, 28:292]
    ip_arr[0:22, 0:30] = orig_top[0:22, 0:30]
    ip_arr[0:22, 290:320] = orig_top[0:22, 290:320]
    plaque_crop = inv_raw.crop((116, 0, 463, 45))
    plaque_sm = resize_nn(plaque_crop, 192, 23)
    p_np = np.array(plaque_sm)
    px0 = (320 - 192) // 2
    mask_p = p_np[:, :, 3] > 20
    region = ip_arr[0:23, px0:px0 + 192]
    region[mask_p] = p_np[mask_p]
    ip_arr[0:23, px0:px0 + 192] = region
    Image.fromarray(ip_arr).save(KIT_DIR / "panel_modal_wood.png")

    # Symmetrical parchment inner card backing mirrored cleanly from right half of Crafting panel
    right_half = craft_raw.crop((435, 72, 540, 362))
    rh = np.array(right_half)
    full_p = np.concatenate([np.fliplr(rh), rh], axis=1)
    clean_band = full_p[26:48, 30:full_p.shape[1] - 30, :3]
    base_col = np.median(clean_band.reshape(-1, 3), axis=0).astype(np.int16)
    rng = np.random.default_rng(408)
    ih, iw = full_p.shape[0] - 40, full_p.shape[1] - 40
    noise = rng.integers(-5, 6, size=(ih, iw, 1))
    grain = rng.integers(-3, 4, size=(ih, 1, 1))
    full_p[20:-20, 20:-20, :3] = np.clip(base_col + noise + grain, 0, 255).astype(np.uint8)
    full_p[20:-20, 20:-20, 3] = 255
    resize_nn(Image.fromarray(full_p), 160, 140).save(KIT_DIR / "parchment_card.png")

    # Carved wood header plaque
    resize_nn(plaque_crop, 180, 28).save(KIT_DIR / "header_plaque_wood.png")

    # Single carved inventory slot frame from UI-00 (top-left slot in 4x4 grid of inv_raw)
    slot_crop = inv_raw.crop((43, 62, 129, 144))
    slot_arr = np.array(slot_crop)
    # Paint clean recessed walnut center while keeping full brass-corner bevel border intact
    slot_arr[11:-11, 11:-11, :3] = np.array([56, 39, 29], dtype=np.uint8)
    slot_arr[11:-11, 11:-11, 3] = 255
    slot_normal = resize_nn(Image.fromarray(slot_arr), 38, 38)
    slot_normal.save(KIT_DIR / "slot_normal.png")

    # Selected brass-highlight slot derived cleanly with crisp golden corner & rim glow
    sel_arr = np.array(slot_normal, dtype=np.float32)
    h_s, w_s, _ = sel_arr.shape
    for y in range(h_s):
        for x in range(w_s):
            edge = (x < 4 or x >= w_s - 4 or y < 4 or y >= h_s - 4)
            if edge and sel_arr[y, x, 3] > 20:
                sel_arr[y, x, 0] = min(255.0, sel_arr[y, x, 0] * 1.35 + 48.0)
                sel_arr[y, x, 1] = min(255.0, sel_arr[y, x, 1] * 1.25 + 34.0)
                sel_arr[y, x, 2] = min(255.0, sel_arr[y, x, 2] * 0.90)
            elif not edge:
                sel_arr[y, x, :3] = np.clip(sel_arr[y, x, :3] * 1.24 + np.array([18, 10, 2]), 0, 255)
    Image.fromarray(sel_arr.astype(np.uint8)).save(KIT_DIR / "slot_selected.png")

    # Also extract carved wooden swatch frame from M0-11 (bottom right swatch box #11)
    m011 = Image.open(ROOT / "assets/art/ui/m0_11_mobile_controls_charms_swatches.png").convert("RGBA")
    c11 = find_components(m011, min_area=2000)
    sw_boxes = sorted([b for b in c11 if b[0] > 600 and b[1] > 400], key=lambda b: (b[1], b[0]))
    if sw_boxes:
        sw = m011.crop(sw_boxes[0][:4])
        # Cut transparent square hole inside wooden border so swatch color shows cleanly inside!
        sw_arr = np.array(resize_nn(sw, 32, 32))
        sw_arr[7:25, 7:25, 3] = 0
        Image.fromarray(sw_arr).save(KIT_DIR / "swatch_frame_wood.png")

    # 3. UI-08 Relic Upgrade Cards, ornate Boss Health Bar + Fill, Slim Enemy Bars, Victory/Defeat Ribbons
    ui08 = Image.open(ROOT / "assets/art/ui/ui_08_relic_cards_boss_bar_banners.png").convert("RGBA")
    c08 = find_components(ui08, min_area=2000)
    cards = sorted([b for b in c08 if b[1] < 200 and (b[3] - b[1]) > 250], key=lambda b: b[0])
    resize_nn(ui08.crop(cards[0][:4]), 116, 156).save(KIT_DIR / "card_relic_common.png")
    resize_nn(ui08.crop(cards[1][:4]), 116, 156).save(KIT_DIR / "card_relic_rare.png")
    resize_nn(ui08.crop(cards[2][:4]), 122, 162).save(KIT_DIR / "card_relic_boss.png")

    # Boss health bar frame (#3) and crimson fill (#6 — cropped to bright glowing bar only)
    bars_left = sorted([b for b in c08 if b[0] < 200 and b[1] >= 400 and b[1] < 620], key=lambda b: b[1])
    boss_frame_raw = ui08.crop(bars_left[0][:4])
    boss_frame_clean = clear_bright_trough(boss_frame_raw, 28, 34, boss_frame_raw.width - 28, boss_frame_raw.height - 34, lum_thresh=195)
    resize_nn(boss_frame_clean, 240, 48).save(KIT_DIR / "boss_bar_frame.png")

    boss_fill_raw = ui08.crop(bars_left[1][:4])
    # Trim off the right dark empty section so 100% progress fills cleanly across the whole bar!
    trim_w = int(boss_fill_raw.width * 0.87)
    resize_nn(boss_fill_raw.crop((2, 2, trim_w, boss_fill_raw.height - 2)), 200, 14).save(KIT_DIR / "boss_bar_fill.png")

    # Slim enemy bars (#4 wood/iron, #5 ornate elite) — clear painted fill to clean dark trough!
    enemy_bars = sorted([b for b in c08 if b[0] > 700 and b[1] >= 420 and b[1] < 620], key=lambda b: b[1])
    e_basic = clear_inner_red_trough(ui08.crop(enemy_bars[0][:4]), 10, 10)
    e_elite = clear_inner_red_trough(ui08.crop(enemy_bars[1][:4]), 24, 18)
    # Also ensure right-side dark trough interior is uniformly clean
    ee_arr = np.array(e_elite)
    ee_arr[24:ee_arr.shape[0] - 24, 30:ee_arr.shape[1] - 30, :3] = np.array([28, 22, 24], dtype=np.uint8)
    ee_arr[24:ee_arr.shape[0] - 24, 30:ee_arr.shape[1] - 30, 3] = 240
    eb_arr = np.array(e_basic)
    eb_arr[14:eb_arr.shape[0] - 14, 12:eb_arr.shape[1] - 12, :3] = np.array([28, 22, 24], dtype=np.uint8)
    eb_arr[14:eb_arr.shape[0] - 14, 12:eb_arr.shape[1] - 12, 3] = 240
    resize_nn(Image.fromarray(eb_arr), 64, 14).save(KIT_DIR / "enemy_bar_frame.png")
    resize_nn(Image.fromarray(ee_arr), 72, 18).save(KIT_DIR / "enemy_bar_elite_frame.png")

    # Clean crimson fill slice for enemy overhead bars
    resize_nn(boss_fill_raw.crop((8, 6, trim_w - 8, boss_fill_raw.height - 6)), 48, 8).save(KIT_DIR / "enemy_bar_fill.png")

    # Victory / Defeat ribbons (#7 golden, #8 crimson)
    ribbons = sorted([b for b in c08 if b[1] >= 620], key=lambda b: b[0])
    resize_nn(ui08.crop(ribbons[0][:4]), 220, 74).save(KIT_DIR / "ribbon_victory.png")
    resize_nn(ui08.crop(ribbons[1][:4]), 220, 62).save(KIT_DIR / "ribbon_defeat.png")

    # 4. Extract M3-02 unshaded glow masks cleanly (Crimson Boss eyes+runes, plus blue/amber/orange eyes)
    m302 = Image.open(ROOT / "assets/art/enemies/m3_02_crimson_boss_and_glow_masks.png").convert("RGBA")
    resize_nn(m302.crop((23, 74, 650, 702)), 64, 64).save(M3_02_DIR / "boss_base.png")
    resize_nn(m302.crop((740, 150, 938, 250)), 48, 24).save(M3_02_DIR / "eyes_blue.png")
    resize_nn(m302.crop((1078, 150, 1274, 250)), 48, 24).save(M3_02_DIR / "eyes_amber.png")
    resize_nn(m302.crop((734, 510, 944, 620)), 48, 24).save(M3_02_DIR / "eyes_orange.png")
    # Combine boss crimson eyes + chest rune mask aligned to 64x64 boss frame!
    boss_glow_crop = m302.crop((1040, 446, 1312, 698))
    resize_nn(boss_glow_crop, 44, 42).save(M3_02_DIR / "boss_crimson_emit.png")

    print("Extracted UI kit into", KIT_DIR)
    for p in sorted(KIT_DIR.glob("*.png")):
        im = Image.open(p)
        print(f"  {p.name}: {im.size}")
    print("Extracted M3-02 boss & eye glow masks into", M3_02_DIR)


if __name__ == "__main__":
    main()
