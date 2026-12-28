"""Build Tidewood v1.4.0 Painterly Dual-Grid Terrain Atlas (assets/art_sliced/terrain/v140_dual_grid.png).
Samples directly from assets/art_sliced/v140/terrain_ground/ painterly tiles:
  - Rich sunlit olive-emerald meadows (grass_sunlit_base + grass_dappled_blades + grass_clover)
  - Warm packed coastal earth trails (dirt_packed_trail + dirt_pebble_sunlit)
  - Creamy beach sand (sand_dry_cream) & damp wet shoreline (sand_wet_shore)
  - Pine needle forest floor, highland moss stone, marsh peat moss & camp cobblestone
Outputs 256 x 96 (16 cols x 6 rows of 16x16 seam-free Marching Squares tiles):
  Row 0 (0..15): Grass over Sand (painterly sunlit olive-emerald overhang + 1px drop shadow)
  Row 1 (0..15): Dirt over Grass (warm sunlit earth clearing & trails, organic rim)
  Row 2 (0..15): Wet Sand / Damp Shore Rim
  Row 3 (0..15): Recessed Riverbank (earthy/mossy vertical wall below overhanging grass)
  Row 4 (utility): 0=wildflowers, 1=clover, 2=br_left, 3=br_right, 4=br_mid, 5=br_shadow, 6=ford, 7=cliff_shadow, 8=mossy_skirt, 9=lower_cliff_slate
  Row 5 (0..15): Pine-Needle / Woodland Moss over Grass (organic northern forest border!)
"""
import math
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TG = os.path.join(ROOT, "assets", "art_sliced", "v140", "terrain_ground")
OUT_PATH = os.path.join(ROOT, "assets", "art_sliced", "terrain", "v140_dual_grid.png")
TILE = 16


def hash2(x: int, y: int, seed: int = 1337) -> float:
    h = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
    return (h & 0xFFFF) / 65535.0


def clamp_b(v: float) -> int:
    return max(0, min(255, int(round(v))))


def tint(rgb, mul=(1.0, 1.0, 1.0)):
    return (clamp_b(rgb[0] * mul[0]), clamp_b(rgb[1] * mul[1]), clamp_b(rgb[2] * mul[2]))


def load_swatch(name: str, sz: int = 32, flatten: float = 0.72) -> Image.Image:
    im = Image.open(os.path.join(TG, name)).convert("RGBA")
    w, h = im.size
    m_x, m_y = int(w * 0.14), int(h * 0.14)
    im = im.crop((m_x, m_y, w - m_x, h - m_y)).resize((sz, sz), Image.Resampling.LANCZOS)
    # Remove low-frequency edge vignette/gradient so 16x16 tiles have ZERO plaid grid seams!
    px = im.load()
    rs = [px[x, y][0] for y in range(sz) for x in range(sz)]
    gs = [px[x, y][1] for y in range(sz) for x in range(sz)]
    bs = [px[x, y][2] for y in range(sz) for x in range(sz)]
    mr, mg, mb = sum(rs) / len(rs), sum(gs) / len(gs), sum(bs) / len(bs)
    out = Image.new("RGBA", (sz, sz), (0, 0, 0, 255))
    opx = out.load()
    for y in range(sz):
        for x in range(sz):
            r, g, b, _a = px[x, y]
            # Keep crisp pixel micro-texture centered around mean RGB (eliminates square seams completely!)
            dr = (r - mr) * (1.0 - flatten)
            dg = (g - mg) * (1.0 - flatten)
            db = (b - mb) * (1.0 - flatten)
            opx[x, y] = (clamp_b(mr + dr), clamp_b(mg + dg), clamp_b(mb + db), 255)
    return out


def sample_wrap(im: Image.Image, x: int, y: int):
    w, h = im.size
    return im.getpixel((x % w, y % h))[:3]


def dual_grid_field(mask: int, x: int, y: int) -> float:
    if mask == 0:
        return 0.0
    if mask == 15:
        return 1.0
    u = (x + 0.5) / TILE
    v = (y + 0.5) / TILE
    wob = math.sin(u * math.pi) * math.sin(v * math.pi) * 0.042
    if mask in (1, 2, 4, 8):
        d = math.hypot(u, v) if mask == 1 else math.hypot(1 - u, v) if mask == 2 else math.hypot(1 - u, 1 - v) if mask == 4 else math.hypot(u, 1 - v)
        return 0.5 + (0.50 + wob - d)
    if mask in (7, 11, 13, 14):
        miss = 15 ^ mask
        d = math.hypot(u, v) if miss == 1 else math.hypot(1 - u, v) if miss == 2 else math.hypot(1 - u, 1 - v) if miss == 4 else math.hypot(u, 1 - v)
        return 0.5 + (d - (0.50 - wob))
    if mask == 3:
        return 0.5 + ((0.5 + wob) - v)
    if mask == 12:
        return 0.5 + (v - (0.5 - wob))
    if mask == 9:
        return 0.5 + ((0.5 + wob) - u)
    if mask == 6:
        return 0.5 + (u - (0.5 - wob))
    if mask == 5:
        return 0.5 + (0.50 + wob - min(math.hypot(u, v), math.hypot(1 - u, 1 - v)))
    if mask == 10:
        return 0.5 + (0.50 + wob - min(math.hypot(1 - u, v), math.hypot(u, 1 - v)))
    return 0.0


def build_layer_row(atlas: Image.Image, row_idx: int, sample_fn, rim_dark, rim_shadow_col=None, edge_soft_alpha=False):
    ry = row_idx * TILE
    for mask in range(16):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        if mask == 0:
            atlas.paste(tile, (mask * TILE, ry))
            continue
        fields = [[dual_grid_field(mask, x, y) for x in range(TILE)] for y in range(TILE)]
        for y in range(TILE):
            for x in range(TILE):
                f = fields[y][x]
                if f >= 0.50:
                    rgb = sample_fn(x, y)
                    below_out = (y + 1 < TILE and fields[y + 1][x] < 0.50)
                    side_out = ((x > 0 and fields[y][x - 1] < 0.50) or (x + 1 < TILE and fields[y][x + 1] < 0.50))
                    top_out = (y > 0 and fields[y - 1][x] < 0.50)
                    if below_out:
                        rgb = tint(rgb, rim_dark)
                    elif side_out:
                        rgb = tint(rgb, (min(1.0, rim_dark[0] + 0.14), min(1.0, rim_dark[1] + 0.14), min(1.0, rim_dark[2] + 0.12)))
                    elif top_out:
                        rgb = tint(rgb, (1.06, 1.05, 0.96))
                    alpha = clamp_b(min(1.0, (f - 0.48) / 0.10) * 245.0) if (edge_soft_alpha and f < 0.58) else 255
                    tile.putpixel((x, y), (*rgb, alpha))
                elif rim_shadow_col is not None:
                    if y > 0 and fields[y - 1][x] >= 0.50:
                        tile.putpixel((x, y), (*rim_shadow_col, 92))
                    elif y > 1 and fields[y - 2][x] >= 0.50:
                        tile.putpixel((x, y), (*rim_shadow_col, 40))
        atlas.paste(tile, (mask * TILE, ry))


def build_river_banks(atlas: Image.Image, grass_fn, dirt_fn):
    ry = 3 * TILE
    for mask in range(16):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        if mask == 0:
            atlas.paste(tile, (mask * TILE, ry))
            continue
        fields = [[dual_grid_field(mask, x, y) for x in range(TILE)] for y in range(TILE)]
        for y in range(TILE):
            for x in range(TILE):
                f = fields[y][x]
                if f >= 0.52:
                    rgb = grass_fn(x + mask * 3, y + mask * 2)
                    if y + 1 < TILE and fields[y + 1][x] < 0.52:
                        rgb = tint(rgb, (0.72, 0.80, 0.62))
                    tile.putpixel((x, y), (*rgb, 255))
                else:
                    bank_dist = 0
                    for k in range(1, 7):
                        if y - k >= 0 and fields[y - k][x] >= 0.52:
                            bank_dist = k
                            break
                    if 0 < bank_dist <= 5:
                        drgb = dirt_fn(x + mask, y)
                        if bank_dist == 1:
                            rgb = tint(drgb, (0.50, 0.46, 0.36))
                        elif bank_dist <= 4:
                            rgb = (78, 108, 62) if hash2(x, y, 333) > 0.76 else tint(drgb, (0.78 - bank_dist * 0.05, 0.70 - bank_dist * 0.05, 0.60 - bank_dist * 0.04))
                        else:
                            rgb = tint(drgb, (0.40, 0.44, 0.46))
                        tile.putpixel((x, y), (*rgb, 255))
                    elif bank_dist == 6:
                        tile.putpixel((x, y), (14, 34, 46, 108))
        atlas.paste(tile, (mask * TILE, ry))


def main():
    g_sun = load_swatch("grass_sunlit_base.png", 32)
    g_dap = load_swatch("grass_dappled_blades.png", 32)
    g_pine = load_swatch("forest_pine_needles.png", 32)
    d_pack = load_swatch("dirt_packed_trail.png", 32)
    s_wet = load_swatch("sand_wet_shore.png", 32)
    m_stone = load_swatch("highland_moss_stone.png", 32)

    def grass_fn(x, y):
        c1 = sample_wrap(g_sun, x, y)
        c2 = sample_wrap(g_dap, x + 7, y + 5)
        n = (hash2(x, y, 71) - 0.5) * 4.5
        return (clamp_b(c1[0] * 0.68 + c2[0] * 0.32 + n * 0.7), clamp_b(c1[1] * 0.68 + c2[1] * 0.32 + n), clamp_b(c1[2] * 0.68 + c2[2] * 0.32 + n * 0.5))

    def dirt_fn(x, y):
        c = sample_wrap(d_pack, x, y)
        n = (hash2(x, y, 103) - 0.5) * 6.0
        return (clamp_b(c[0] + n), clamp_b(c[1] + n * 0.85), clamp_b(c[2] + n * 0.7))

    def pine_fn(x, y):
        c1 = sample_wrap(g_pine, x, y)
        c2 = sample_wrap(g_sun, x + 3, y + 9)
        # Soft woodland mossy olive-brown so forest floor blends harmonically with grass!
        return (clamp_b(c1[0] * 0.44 + c2[0] * 0.56), clamp_b(c1[1] * 0.44 + c2[1] * 0.56), clamp_b(c1[2] * 0.44 + c2[2] * 0.56))

    def wet_fn(x, y):
        return sample_wrap(s_wet, x, y)

    atlas = Image.new("RGBA", (16 * TILE, 6 * TILE), (0, 0, 0, 0))
    build_layer_row(atlas, 0, grass_fn, (0.68, 0.76, 0.62), (76, 62, 42), False)
    build_layer_row(atlas, 1, dirt_fn, (0.86, 0.88, 0.78), None, True)
    build_layer_row(atlas, 2, wet_fn, (0.94, 0.94, 0.92), None, True)
    build_river_banks(atlas, grass_fn, dirt_fn)
    build_layer_row(atlas, 5, pine_fn, (0.76, 0.80, 0.68), None, True)

    # Row 4: utility pieces (flowers, clover, raised bridge, ford, cliff drop shadow, mossy skirt, painterly lower cliff)
    ry = 4 * TILE
    t0 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for cx, cy, col in [(4, 5, (246, 238, 198)), (11, 8, (240, 214, 130)), (6, 12, (242, 230, 206))]:
        t0.putpixel((cx, cy + 1), (78, 118, 56, 215))
        t0.putpixel((cx, cy), (*col, 245))
        t0.putpixel((cx + 1, cy), (*tint(col, (0.92, 0.92, 0.88)), 215))
    atlas.paste(t0, (0 * TILE, ry))

    t1 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for cx, cy in [(4, 6), (10, 10), (7, 13)]:
        t1.putpixel((cx, cy), (64, 108, 48, 220))
        t1.putpixel((cx - 1, cy - 1), (98, 146, 70, 210))
        t1.putpixel((cx + 1, cy - 1), (86, 134, 62, 210))
    atlas.paste(t1, (1 * TILE, ry))

    def paint_plank(im, left_r, right_r):
        for y in range(TILE):
            seam = (y % 4 == 0)
            for x in range(TILE):
                wn = (hash2(x, y, 501) - 0.5) * 14.0
                if seam:
                    rgb = (72, 46, 30)
                else:
                    tone = 140 + ((y // 4) % 2) * 12
                    rgb = (clamp_b(tone + wn), clamp_b(tone * 0.72 + wn * 0.7), clamp_b(tone * 0.46 + wn * 0.5))
                if (left_r and x <= 2) or (right_r and x >= TILE - 3):
                    edge = (x == 0 if left_r else x == TILE - 1)
                    rgb = (52, 32, 22) if edge else ((176, 122, 74) if y in (1, 2, 13, 14) else (138, 92, 54))
                im.putpixel((x, y), (*rgb, 255))

    for col_i, (lr, rr) in [(2, (True, False)), (3, (False, True)), (4, (False, False))]:
        ti = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        paint_plank(ti, lr, rr)
        atlas.paste(ti, (col_i * TILE, ry))

    t5 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for y in range(6):
        a = clamp_b((1.0 - y / 6.0) * 135.0)
        for x in range(TILE):
            t5.putpixel((x, y), (14, 28, 40, a))
    atlas.paste(t5, (5 * TILE, ry))

    t6 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    d6 = ImageDraw.Draw(t6)
    for box in [(1, 2, 7, 7), (8, 5, 14, 10), (3, 9, 10, 14)]:
        d6.ellipse(box, fill=(116, 118, 112, 255), outline=(56, 58, 54, 255))
        d6.ellipse((box[0] + 1, box[1] + 1, box[2] - 2, box[3] - 3), fill=(158, 158, 148, 255))
    atlas.paste(t6, (6 * TILE, ry))

    t7 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for y in range(10):
        a = clamp_b((1.0 - y / 10.0) * 92.0)
        for x in range(TILE):
            t7.putpixel((x, y), (18, 24, 30, a))
    atlas.paste(t7, (7 * TILE, ry))

    t8 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for y in range(TILE):
        for x in range(TILE):
            dist = math.hypot((x - 7.5) / 7.5, (y - 7.5) / 6.2)
            if dist <= 1.0:
                ms = sample_wrap(m_stone, x, y)
                a = clamp_b((1.0 - dist * dist) * 205.0)
                t8.putpixel((x, y), (*ms, a))
    atlas.paste(t8, (8 * TILE, ry))

    t9 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 255))
    for y in range(TILE):
        strata = 8.0 if y in (3, 9, 10) else -10.0 if y in (4, 11, 15) else 0.0
        for x in range(TILE):
            ms = sample_wrap(m_stone, x, y)
            col_s = -14.0 if (x % 5 == 0 and (y // 5) % 2 == 0) else 0.0
            n = (hash2(x, y, 909) - 0.5) * 14.0
            base = 0.88 - y * 0.012
            t9.putpixel((x, y), (clamp_b(ms[0] * base + strata + col_s + n), clamp_b(ms[1] * base + strata + col_s + n), clamp_b(ms[2] * base * 1.04 + strata + col_s + n), 255))
    atlas.paste(t9, (9 * TILE, ry))

    atlas.save(OUT_PATH, "PNG", optimize=True)
    print("WROTE_V140_DUAL_GRID", OUT_PATH, atlas.size, os.path.getsize(OUT_PATH))


if __name__ == "__main__":
    main()
