#!/usr/bin/env python3
"""
Milestone 0 visual polish asset builder.
Reads untouched masters from assets/art/ and updates derived assets in assets/art_sliced/:
1. M0-10 clock_dial_clean.png (static vertical needle removed cleanly)
2. UI-05 carved status bar frames + fills (HP, Stamina, Comfort)
3. M0-02 organic grass-to-dirt clearing border tiles (N/S/E/W/NW/NE/SW/SE)
4. M0-01 mathematically seamless periodic water & surf tiles
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "assets" / "art"
OUT = ROOT / "assets" / "art_sliced"
SCRATCH = Path(r"C:\Users\Neian\.gemini\antigravity\brain\691d82d9-54be-4f64-a2af-9ebfa3881a9a\scratch")


def build_clean_clock_dial():
    m10 = np.array(Image.open(ART / "ui/m0_10_hud_clock_tide_weather.png").convert("RGBA"))
    dial = m10[159:574, 34:446].copy()  # 412x415
    h, w = dial.shape[:2]
    cx = w // 2  # 206

    # 1. Remove static vertical brass needle from top sky semicircle (y=82..182)
    # Left of needle (x < 191) is sunny daylight blue sky; right of needle (x > 221) is moonlit navy sky.
    # For each sky row, split cleanly at x=cx using smooth gradient sampling from safe flanking columns!
    for y in range(74, 182):
        # Detect needle pixels via warm/brown hue (R > B - 8) or dark outline (max(R,G,B) < 95) near center
        band_x0 = cx - 22
        band_x1 = cx + 23
        # Skip outer brass rim at very top (y < 84) if already brass
        if y < 86:
            continue
        # Sample clean sky pixels just outside the needle zone
        left_rgb = dial[y, cx - 28 : cx - 20, :3].mean(axis=0)
        right_rgb = dial[y, cx + 22 : cx + 30, :3].mean(axis=0)
        for x in range(band_x0, band_x1):
            r, g, b, a = [int(v) for v in dial[y, x]]
            if a < 10:
                continue
            is_brass_or_outline = (r > b - 10) or (max(r, g, b) < 92 and y > 105)
            # Inside the central dome medallion (below y=156, |x-cx| <= 46) leave the dome intact except the needle!
            if y >= 158 and abs(x - cx) < 18:
                continue
            if is_brass_or_outline or (abs(x - cx) <= 13 and y >= 92 and y < 158):
                # Sharp split at x=cx matching the dial's day|night sky division
                src_rgb = left_rgb if x < cx else right_rgb
                # Gentle 3px seam softening right at day/night dividing line
                if abs(x - cx) <= 1:
                    t = 0.5 + (x - cx) * 0.25
                    src_rgb = left_rgb * (1.0 - t) + right_rgb * t
                dial[y, x, :3] = np.clip(src_rgb, 0, 255).astype(np.uint8)

    # 2. Clean the bottom needle tip on the cream parchment (y=207..275)
    # Parchment center rows are smooth cream (~230,202,152) with subtle horizontal grain.
    for y in range(207, 276):
        left_p = dial[y, cx - 34 : cx - 22, :3].mean(axis=0)
        right_p = dial[y, cx + 22 : cx + 34, :3].mean(axis=0)
        # Only touch center strip where needle tail sits (|x-cx| <= 20)
        for x in range(cx - 20, cx + 21):
            r, g, b, a = [int(v) for v in dial[y, x]]
            if a < 10:
                continue
            # Parchment is bright warm cream (R>200, G>175, B>125)
            if r < 200 or g < 175 or b < 125:
                t = (x - (cx - 20)) / 40.0
                fill = left_p * (1.0 - t) + right_p * t
                dial[y, x, :3] = np.clip(fill, 0, 255).astype(np.uint8)

    # 3. Clean vertical shaft inside the small bronze half-dome medallion (y=158..207, |x-cx|<=16)
    for y in range(158, 207):
        left_m = dial[y, cx - 24 : cx - 18, :3].mean(axis=0)
        right_m = dial[y, cx + 18 : cx + 24, :3].mean(axis=0)
        for x in range(cx - 17, cx + 18):
            r, g, b, a = [int(v) for v in dial[y, x]]
            if a < 10:
                continue
            # Replace dark outline & bright shaft core cleanly with dome gradient
            if max(r, g, b) < 95 or (r > 180 and abs(x - cx) < 10):
                t = (x - (cx - 17)) / 34.0
                fill = left_m * (1.0 - t) + right_m * t
                dial[y, x, :3] = np.clip(fill, 0, 255).astype(np.uint8)
            elif abs(x - cx) < 14 and y < 203:
                t = (x - (cx - 17)) / 34.0
                fill = left_m * (1.0 - t) + right_m * t
                dial[y, x, :3] = np.clip(fill, 0, 255).astype(np.uint8)

    out_dir = OUT / "ui/m0_10"
    out_dir.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(dial)
    im.resize((64, 64), Image.Resampling.NEAREST).save(out_dir / "clock_dial_clean.png")
    im.resize((128, 128), Image.Resampling.NEAREST).save(out_dir / "clock_dial_clean_128.png")
    print("[M0-10] Saved clock_dial_clean.png (static needle removed)")
    return im


def build_carved_bars():
    ui5 = np.array(Image.open(ART / "ui/ui_05_hud_bars_compass_actions_loader.png").convert("RGBA"))
    out_dir = OUT / "ui/ui_05"
    out_dir.mkdir(parents=True, exist_ok=True)

    # Raw bar boxes from earlier exact connected component analysis:
    # HP: (66, 71, 385, 184), Stamina: (417, 71, 735, 184), Comfort: (767, 71, 1086, 184)
    specs = [
        ("hp", (66, 71, 385, 184), (175, 48, 42)),
        ("stamina", (417, 71, 735, 184), (242, 193, 78)),
        ("comfort", (767, 71, 1086, 184), (242, 140, 56)),
    ]
    previews = []
    for name, (x0, y0, x1, y1), _ in specs:
        bar = ui5[y0:y1, x0:x1].copy()
        bh, bw = bar.shape[:2]  # ~113 x 319

        # Tightly measure inner fill trough y bounds at x=190 (strictly inside wooden top & bottom rails!)
        col = bar[:, 190, :3].astype(np.float32)
        sat = col.max(axis=1) - col.min(axis=1)
        lum = col.mean(axis=1)
        fill_ys = np.where((sat > 85) & (lum > 70) & (np.arange(bh) >= 34) & (np.arange(bh) <= 80))[0]
        if len(fill_ys) == 0:
            fill_ys = np.where((sat > 60) & (lum > 65) & (np.arange(bh) >= 34) & (np.arange(bh) <= 80))[0]
        ty0, ty1 = int(fill_ys[0]) + 1, int(fill_ys[-1])
        # Verify strictly matching wood/trough inner cavity: shrink 2px vertically for clean bevel
        row_strip = bar[ty0 + 2 : ty1 - 2, :, :3].astype(np.float32)
        bg_col = bar[ty0 + 4 : ty1 - 4, 268:282, :3].mean(axis=(0, 1))
        grad_col = bar[ty0:ty1, 165, :4].copy()
        trough_x0 = 114
        trough_x1 = 291
        trough_h = ty1 - ty0

        # Build clean hollow-dark frame: fill entire trough region with authentic dark recessed wood trough color
        # keeping medallion & riveted brass wood border untouched!
        frame = bar.copy()
        # Gentle vertical recessed inner shadow gradient inside trough
        for ry in range(ty0, ty1):
            frac = (ry - ty0) / max(1, trough_h - 1)
            shade = 0.72 if frac < 0.2 else (1.0 if frac < 0.8 else 0.88)
            frame[ry, trough_x0:trough_x1, :3] = np.clip(bg_col * shade * 0.62, 0, 255).astype(np.uint8)
            frame[ry, trough_x0:trough_x1, 3] = 255

        # Keep exact aspect ratio ~319:113 -> 82 x 29 px (crisp on 480x270!)
        # Actually compute exact inner rect in output 82x29 pixels:
        out_w, out_h = 82, 29
        frame_s = Image.fromarray(frame).resize((out_w, out_h), Image.Resampling.NEAREST)
        frame_s.save(out_dir / f"bar_{name}_frame.png")

        # Build clean fill texture with subtle specular highlight & crisp pixel bevel matching trough pixel rect!
        px0 = int(round(trough_x0 * out_w / bw))
        px1 = int(round(trough_x1 * out_w / bw))
        py0 = int(round(ty0 * out_h / bh))
        py1 = int(round(ty1 * out_h / bh))
        fw = max(1, px1 - px0)
        fh = max(1, py1 - py0)
        fill_raw = np.repeat(grad_col[:, np.newaxis, :], fw, axis=1)
        fill_im = Image.fromarray(fill_raw).resize((fw, fh), Image.Resampling.NEAREST)
        # Add 1px subtle inner darkening on bottom row for tactile pixel bevel
        fa = np.array(fill_im)
        fa[-1, :, :3] = (fa[-1, :, :3].astype(np.float32) * 0.72).astype(np.uint8)
        fa[0, :, :3] = np.clip(fa[0, :, :3].astype(np.float32) * 1.15, 0, 255).astype(np.uint8)
        Image.fromarray(fa).save(out_dir / f"bar_{name}_fill.png")
        print(f"[UI-05 bar_{name}] raw trough x=[{trough_x0},{trough_x1}] y=[{ty0},{ty1}] -> out frame {out_w}x{out_h}, fill offset=({px0},{py0}) size={fw}x{fh}")
        previews.append((frame_s, Image.fromarray(fa), (px0, py0)))
    return previews


def make_seamless_tile_np(arr: np.ndarray, mode: str = "both") -> np.ndarray:
    """Create a mathematically seamless periodic pixel-art tile via half-shift cosine crossfade."""
    h, w = arr.shape[:2]
    src = arr.astype(np.float32)
    out = src.copy()
    if mode in ("h", "both"):
        # Shift horizontally by w/2 and crossfade smoothly across the middle seam using a cosine ramp
        shifted = np.roll(out, w // 2, axis=1)
        x = np.linspace(0.0, 1.0, w, endpoint=False)
        # 1.0 at x=0 (where shifted has original interior) -> 0.0 at x=0.5 (where out has original interior)
        mask = 0.5 + 0.5 * np.cos(2.0 * np.pi * x)
        # Sharpen slightly so wave detail stays crisp while edges guarantee exact wrap!
        mask = np.clip((mask - 0.15) / 0.70, 0.0, 1.0)
        out = out * (1.0 - mask[np.newaxis, :, np.newaxis]) + shifted * mask[np.newaxis, :, np.newaxis]
    if mode in ("v", "both"):
        shifted = np.roll(out, h // 2, axis=0)
        y = np.linspace(0.0, 1.0, h, endpoint=False)
        mask = 0.5 + 0.5 * np.cos(2.0 * np.pi * y)
        mask = np.clip((mask - 0.15) / 0.70, 0.0, 1.0)
        out = out * (1.0 - mask[:, np.newaxis, np.newaxis]) + shifted * mask[:, np.newaxis, np.newaxis]
    return np.clip(out, 0, 255).astype(np.uint8)


def build_seamless_water():
    src = Image.open(ART / "terrain/m0_01_ocean_tide_water_3x3.png").convert("RGBA")
    arr = np.array(src)
    # Use clean exact cell bounding boxes detected earlier
    row_ranges = [(16, 327), (356, 668), (697, 1008)]
    col_ranges = [(16, 327), (356, 668), (697, 1008)]
    out_dir = OUT / "terrain/m0_01_tiles"
    out_dir.mkdir(parents=True, exist_ok=True)

    atlas = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    for r, (y0, y1) in enumerate(row_ranges):
        for c, (x0, x1) in enumerate(col_ranges):
            cell = arr[y0:y1, x0:x1].copy()
            if r == 2:
                # Surf foam: flip vertically (sand on TOP, ocean foam on BOTTOM), make horizontally seamless ONLY!
                cell = np.flipud(cell)
                cell = make_seamless_tile_np(cell, mode="h")
            elif r == 1:
                # Shallow turquoise: flip vertically so sunlit caustics sit beneath surf and darker teal meets deep sapphire
                cell = np.flipud(cell)
                cell = make_seamless_tile_np(cell, mode="both")
            else:
                # Deep sapphire: seamlessly wrapped both horizontally and vertically
                cell = make_seamless_tile_np(cell, mode="both")
            tile = Image.fromarray(cell).resize((16, 16), Image.Resampling.NEAREST)
            # Enforce exact 1px border edge harmony for deep/shallow so zero grid lines appear anywhere!
            ta = np.array(tile)
            if r in (0, 1):
                avg_edge_lr = ((ta[:, 0, :3].astype(np.float32) + ta[:, -1, :3].astype(np.float32)) * 0.5).astype(np.uint8)
                ta[:, 0, :3] = avg_edge_lr
                ta[:, -1, :3] = avg_edge_lr
                avg_edge_tb = ((ta[0, :, :3].astype(np.float32) + ta[-1, :, :3].astype(np.float32)) * 0.5).astype(np.uint8)
                ta[0, :, :3] = avg_edge_tb
                ta[-1, :, :3] = avg_edge_tb
            else:
                avg_edge_lr = ((ta[:, 0, :3].astype(np.float32) + ta[:, -1, :3].astype(np.float32)) * 0.5).astype(np.uint8)
                ta[:, 0, :3] = avg_edge_lr
                ta[:, -1, :3] = avg_edge_lr
            tile = Image.fromarray(ta)
            tile.save(out_dir / f"r{r}_c{c}.png")
            atlas.paste(tile, (c * 16, r * 16))
    atlas.save(out_dir / "m0_01_seamless_atlas.png")
    print("[M0-01] Rebuilt mathematically seamless periodic water atlas (zero grid seams).")
    return atlas


def build_organic_dirt_borders():
    """Extend m0_02_atlas.png with 2 extra rows (rows 6 & 7) of organic scalloped grass-to-dirt border tiles
    crafted directly from M0-02's own meadow grass & dirt pixels (matching M0-02's pixel tuft aesthetic)."""
    m02 = Image.open(OUT / "terrain/m0_02_atlas.png").convert("RGBA")
    grass = np.array(Image.open(OUT / "terrain/m0_02_tiles/r3_c0.png").convert("RGBA"))
    # Build smooth natural solid dirt tile using median warm dirt RGB from r4_c7 center (no repeating dark dot!)
    rng = np.random.default_rng(77)
    raw_dirt = np.array(Image.open(OUT / "terrain/m0_02_tiles/r4_c7.png").convert("RGBA"))
    med_rgb = np.median(raw_dirt[4:12, 4:12, :3].reshape(-1, 3), axis=0)
    dirt = np.zeros((16, 16, 4), dtype=np.uint8)
    for y in range(16):
        for x in range(16):
            jitter = rng.choice([-6.0, -3.0, 0.0, 0.0, 0.0, 4.0])
            dirt[y, x, :3] = np.clip(med_rgb + jitter, 0, 255).astype(np.uint8)
            dirt[y, x, 3] = 255
    Image.fromarray(dirt).save(OUT / "terrain/m0_02_dirt_solid.png")
    # Also update slot (9,2) in m0_02_atlas.png with this smooth dirt tile!
    m02.paste(Image.fromarray(dirt), (9 * 16, 2 * 16))
    # Slight darker tuft edge accent matching M0-02 r4_c0 grass overhang
    tuft_edge = grass.copy().astype(np.float32)
    tuft_edge[:, :, :3] *= 0.72
    tuft_edge = np.clip(tuft_edge, 0, 255).astype(np.uint8)

    # Add dirt-grass border tiles into rows 6 (cols 0-8) — resize canvas if needed (192x112 = 12x7)
    # Wait: rows=6 currently (height 96). Expand to height 112 (7 rows, cols 0..7 = 8 borders + col 8 = pure dirt).
    new_h = 112
    atlas = Image.new("RGBA", (192, new_h), (0, 0, 0, 0))
    atlas.paste(m02.crop((0, 0, 192, 96)), (0, 0))

    # Build 16x16 scalloped grass masks (True = grass, False = dirt)
    # Top overhang depth pattern (organic grassy wave along edge)
    wave_a = np.array([4, 5, 4, 3, 4, 6, 5, 3, 4, 5, 6, 4, 3, 4, 5, 4])
    wave_b = np.array([5, 4, 3, 4, 5, 4, 6, 5, 3, 4, 5, 4, 4, 6, 4, 3])
    yy, xx = np.indices((16, 16))

    def compose(grass_mask: np.ndarray) -> Image.Image:
        out = dirt.copy()
        # Subtle 1px contact shadow right under grass pixels
        shadow_mask = np.zeros_like(grass_mask)
        shadow_mask[1:, :] |= grass_mask[:-1, :]
        shadow_mask &= ~grass_mask
        out[shadow_mask, :3] = (out[shadow_mask, :3].astype(np.float32) * 0.74).astype(np.uint8)
        # Apply grass where mask True; darken rim pixel slightly
        rim = grass_mask.copy()
        rim[:-1, :] &= ~grass_mask[1:, :]
        out[grass_mask] = grass[grass_mask]
        out[rim] = tuft_edge[rim]
        return Image.fromarray(out)

    # Row 6 cols 0..7:
    # (0,6): N edge (grass top)
    # (1,6): S edge (grass bottom)
    # (2,6): W edge (grass left)
    # (3,6): E edge (grass right)
    # (4,6): NW corner (grass top & left)
    # (5,6): NE corner (grass top & right)
    # (6,6): SW corner (grass bottom & left)
    # (7,6): SE corner (grass bottom & right)
    m_n = yy < wave_a[xx]
    m_s = (15 - yy) < wave_b[xx]
    m_w = xx < wave_a[yy]
    m_e = (15 - xx) < wave_b[yy]

    # Rounded organic corner masks (radial grass outside rounded dirt corner)
    def corner_mask(cy: float, cx: float) -> np.ndarray:
        dist = np.sqrt((yy - cy) ** 2 + (xx - cx) ** 2)
        wobble = np.sin(np.arctan2(yy - cy, xx - cx) * 6.0) * 0.75
        return (dist + wobble) > 12.2

    masks = [
        m_n,
        m_s,
        m_w,
        m_e,
        corner_mask(15.0, 15.0),  # NW outer corner
        corner_mask(15.0, 0.0),   # NE outer corner
        corner_mask(0.0, 15.0),   # SW outer corner
        corner_mask(0.0, 0.0),    # SE outer corner
    ]
    for col, mask in enumerate(masks):
        tile = compose(mask)
        atlas.paste(tile, (col * 16, 6 * 16))
    # (8,6): inner corner NW etc. — also add grass with gentle pebble path blend for campfire entrance
    # (8..11, 6): 4 subtle pebble/dirt-to-grass transition inner corners
    inner_nw = (yy < wave_a[xx]) & (xx < wave_a[yy])
    inner_ne = (yy < wave_a[xx]) & ((15 - xx) < wave_b[yy])
    inner_sw = ((15 - yy) < wave_b[xx]) & (xx < wave_a[yy])
    inner_se = ((15 - yy) < wave_b[xx]) & ((15 - xx) < wave_b[yy])
    for i, m in enumerate([inner_nw, inner_ne, inner_sw, inner_se]):
        atlas.paste(compose(m), ((8 + i) * 16, 6 * 16))

    atlas.save(OUT / "terrain/m0_02_atlas.png")
    print("[M0-02] Extended m0_02_atlas.png to 192x112 with 12 organic grass-to-dirt border tiles (row 6).")
    return [compose(m) for m in masks]


def main():
    SCRATCH.mkdir(parents=True, exist_ok=True)
    dial_im = build_clean_clock_dial()
    bars = build_carved_bars()
    water_atlas = build_seamless_water()
    borders = build_organic_dirt_borders()

    # Build verification contact sheet
    chk = Image.new("RGBA", (420, 260), (26, 36, 52, 255))
    chk.paste(dial_im.resize((120, 120), Image.Resampling.NEAREST), (8, 8))
    for i, (fr, fl, (px0, py0)) in enumerate(bars):
        by = 8 + i * 38
        chk.paste(fr, (140, by), fr)
        # Render at 70% fill to check trough framing!
        crop_fl = fl.crop((0, 0, int(fl.width * 0.72), fl.height))
        chk.paste(crop_fl, (140 + px0, by + py0), crop_fl)
    # Show tiled 3x3 deep, shallow, surf (verifying zero grid seams!)
    water_arr = Image.new("RGBA", (144, 48))
    for r in range(3):
        t = water_atlas.crop((0, r * 16, 16, (r + 1) * 16))
        for cx in range(9):
            water_arr.paste(t, (cx * 16, r * 16))
    chk.paste(water_arr, (140, 140))
    # Show dirt clearing mockup (3x2) using new borders!
    dirt = Image.open(OUT / "terrain/m0_02_dirt_solid.png").convert("RGBA")
    grid_mock = [
        [borders[4], borders[0], borders[5]],
        [borders[2], dirt, borders[3]],
        [borders[6], borders[1], borders[7]],
    ]
    for ry in range(3):
        for rx in range(3):
            chk.paste(grid_mock[ry][rx].resize((32, 32), Image.Resampling.NEAREST), (12 + rx * 32, 140 + ry * 32))
    chk.save(SCRATCH / "verify_polish_assets.png")
    print(f"Saved preview contact sheet -> {SCRATCH / 'verify_polish_assets.png'}")


if __name__ == "__main__":
    main()
