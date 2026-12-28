"""Generate crisp, color-matched Dual-Grid (16-state Marching Squares) terrain
atlas for Tidewood v1.2.0 directly from m0_02_clean_atlas.png swatches.

Outputs:
  assets/art_sliced/terrain/v120_dual_grid.png (256 x 80, 16 cols x 5 rows of 16x16 tiles)
    Row 0 (0..15): Grass over Sand (rounded scalloped overhang + 1px dark rim & soft shadow)
    Row 1 (0..15): Dirt over Grass (organic earth clearing & trails, zero ladder rungs)
    Row 2 (0..15): Wet Sand / Damp Shore Rim (subtle rounded damp sand curve)
    Row 3 (0..15): Recessed Riverbank (earthy/mossy vertical wall where grass sits above water)
    Row 4 (utility):
      0 = Subtle calm meadow wildflower decal (transparent edges, zero square seam)
      1 = Subtle calm meadow clover/fern tuft
      2 = Raised wooden bridge deck — left rail + shadow
      3 = Raised wooden bridge deck — right rail + shadow
      4 = Raised wooden bridge deck — center planks
      5 = Bridge pier drop shadow on water
      6 = Stepping-stone river ford
      7 = Soft cliff-base drop shadow strip
      8 = Mossy stone skirt for Lighthouse / tower grounding
"""
import math
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_PATH = os.path.join(ROOT, "assets", "art_sliced", "terrain", "m0_02_clean_atlas.png")
OUT_PATH = os.path.join(ROOT, "assets", "art_sliced", "terrain", "v120_dual_grid.png")

TILE = 16


def hash2(x: int, y: int, seed: int = 1337) -> float:
    h = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
    return (h & 0xFFFF) / 65535.0


def clamp_byte(v: float) -> int:
    return max(0, min(255, int(round(v))))


def tint(rgb, mul=(1.0, 1.0, 1.0), add=(0, 0, 0)):
    return (
        clamp_byte(rgb[0] * mul[0] + add[0]),
        clamp_byte(rgb[1] * mul[1] + add[1]),
        clamp_byte(rgb[2] * mul[2] + add[2]),
    )


def sample_patch(src: Image.Image, tile_x: int, tile_y: int) -> Image.Image:
    box = (tile_x * TILE, tile_y * TILE, (tile_x + 1) * TILE, (tile_y + 1) * TILE)
    return src.crop(box).convert("RGBA")


def tile_grass_color(patches, x: int, y: int):
    # Blend calmly across m0_02 meadow tiles (9,1), (10,1), (11,1) with zero harsh specks
    px = patches[0].getpixel((x % TILE, y % TILE))
    p2 = patches[1].getpixel(((x + 7) % TILE, (y + 5) % TILE))
    r = px[0] * 0.62 + p2[0] * 0.38
    g = px[1] * 0.62 + p2[1] * 0.38
    b = px[2] * 0.62 + p2[2] * 0.38
    n = (hash2(x, y, 71) - 0.5) * 6.0
    # Slight softening toward PNW coastal olive-green
    return (clamp_byte(r + n * 0.7), clamp_byte(g + n), clamp_byte(b + n * 0.6))


def tile_dirt_color(dirt_patch: Image.Image, x: int, y: int):
    px = dirt_patch.getpixel((x % TILE, y % TILE))
    n = (hash2(x, y, 103) - 0.5) * 8.0
    pebble = hash2(x, y, 211)
    if pebble > 0.96:
        return tint(px, (1.14, 1.12, 1.06))
    return (clamp_byte(px[0] + n), clamp_byte(px[1] + n * 0.85), clamp_byte(px[2] + n * 0.7))


def dual_grid_field(mask: int, x: int, y: int, seed: int) -> float:
    """Crisp analytic signed-distance corner field for mask bits: TL=1, TR=2, BR=4, BL=8.
    Produces silky-smooth Stardew-style rounded arcs & clean edges with zero noisy holes."""
    if mask == 0:
        return 0.0
    if mask == 15:
        return 1.0
    u = (x + 0.5) / TILE
    v = (y + 0.5) / TILE
    # Radius 0.50 EXACTLY matches straight edge midpoint v=0.50 / u=0.50 so ALL 16 tiles join with zero seam!
    r = 0.50
    ir = 0.50
    # Interior-only wave (zero at tile edges u=0,1 or v=0,1 -> guaranteed seam-free joins!)
    wob = math.sin(u * math.pi) * math.sin(v * math.pi) * 0.045

    # Handle pure bilinear field smoothly for straight edges & crisp SDF for corners/saddles
    if mask in (1, 2, 4, 8):
        d = (
            math.hypot(u, v) if mask == 1 else
            math.hypot(1.0 - u, v) if mask == 2 else
            math.hypot(1.0 - u, 1.0 - v) if mask == 4 else
            math.hypot(u, 1.0 - v)
        )
        return 0.5 + (r + wob - d)
    if mask in (7, 11, 13, 14):
        miss = 15 ^ mask
        d = (
            math.hypot(u, v) if miss == 1 else
            math.hypot(1.0 - u, v) if miss == 2 else
            math.hypot(1.0 - u, 1.0 - v) if miss == 4 else
            math.hypot(u, 1.0 - v)
        )
        return 0.5 + (d - (ir - wob))
    if mask == 3:
        return 0.5 + ((0.5 + wob) - v)
    if mask == 12:
        return 0.5 + (v - (0.5 - wob))
    if mask == 9:
        return 0.5 + ((0.5 + wob) - u)
    if mask == 6:
        return 0.5 + (u - (0.5 - wob))
    # Saddles 5 (TL+BR) and 10 (TR+BL): two crisp separate rounded corner tabs
    if mask == 5:
        d = min(math.hypot(u, v), math.hypot(1.0 - u, 1.0 - v))
        return 0.5 + (0.50 + wob - d)
    if mask == 10:
        d = min(math.hypot(1.0 - u, v), math.hypot(u, 1.0 - v))
        return 0.5 + (0.50 + wob - d)
    return 0.0


def build_grass_over_sand(atlas: Image.Image, grass_patches):
    for mask in range(16):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        if mask == 0:
            atlas.paste(tile, (mask * TILE, 0))
            continue
        fields = [[dual_grid_field(mask, x, y, 17) for x in range(TILE)] for y in range(TILE)]
        for y in range(TILE):
            for x in range(TILE):
                f = fields[y][x]
                if f >= 0.50:
                    rgb = tile_grass_color(grass_patches, x + (mask * 3), y + (mask * 5))
                    # Check neighbor below / beside for natural grass overhang rim
                    below_out = (y + 1 < TILE and fields[y + 1][x] < 0.50)
                    side_out = (
                        (x > 0 and fields[y][x - 1] < 0.50)
                        or (x + 1 < TILE and fields[y][x + 1] < 0.50)
                    )
                    top_out = (y > 0 and fields[y - 1][x] < 0.50)
                    if below_out:
                        rgb = tint(rgb, (0.64, 0.72, 0.62))
                    elif side_out:
                        rgb = tint(rgb, (0.76, 0.84, 0.72))
                    elif top_out:
                        rgb = tint(rgb, (1.08, 1.07, 0.96))
                    tile.putpixel((x, y), (*rgb, 255))
                elif y > 0 and fields[y - 1][x] >= 0.50:
                    # Subtle 1px drop shadow cast by grass lip onto beach sand!
                    tile.putpixel((x, y), (66, 52, 34, 88))
                elif y > 1 and fields[y - 2][x] >= 0.50:
                    tile.putpixel((x, y), (66, 52, 34, 38))
        atlas.paste(tile, (mask * TILE, 0))


def build_dirt_over_grass(atlas: Image.Image, dirt_patch: Image.Image):
    for mask in range(16):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        if mask == 0:
            atlas.paste(tile, (mask * TILE, TILE))
            continue
        fields = [[dual_grid_field(mask, x, y, 43) for x in range(TILE)] for y in range(TILE)]
        for y in range(TILE):
            for x in range(TILE):
                f = fields[y][x]
                if f >= 0.49:
                    rgb = tile_dirt_color(dirt_patch, x + mask * 5, y + mask * 3)
                    # Soft mossy rim near edge for organic earth-to-grass blending
                    if f < 0.57:
                        rgb = tint(rgb, (0.86, 0.90, 0.78))
                        alpha = 235
                    else:
                        alpha = 255
                    tile.putpixel((x, y), (*rgb, alpha))
                elif f >= 0.42:
                    # Subtle grass shade rim hugging trail border
                    tile.putpixel((x, y), (38, 62, 34, 72))
        atlas.paste(tile, (mask * TILE, TILE))


def build_wet_sand_rim(atlas: Image.Image):
    base_wet = (166, 130, 88)
    for mask in range(16):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        if mask == 0:
            atlas.paste(tile, (mask * TILE, 2 * TILE))
            continue
        fields = [[dual_grid_field(mask, x, y, 91) for x in range(TILE)] for y in range(TILE)]
        for y in range(TILE):
            for x in range(TILE):
                f = fields[y][x]
                if f >= 0.46:
                    n = (hash2(x + mask * 7, y, 255) - 0.5) * 10.0
                    alpha = clamp_byte(min(1.0, (f - 0.46) / 0.14) * 195.0)
                    rgb = (clamp_byte(base_wet[0] + n), clamp_byte(base_wet[1] + n * 0.85), clamp_byte(base_wet[2] + n * 0.65))
                    tile.putpixel((x, y), (*rgb, alpha))
        atlas.paste(tile, (mask * TILE, 2 * TILE))


def build_river_banks(atlas: Image.Image, grass_patches, dirt_patch: Image.Image):
    # Mask bits: TL=1, TR=2, BR=4, BL=8 where 1 = LAND/GRASS, 0 = RIVER WATER!
    # So water sits visibly BELOW grass along the north bank (TL/TR=1, BL/BR=0)
    # showing a 5px vertical earthy/mossy clifflet wall + dark waterline shadow!
    for mask in range(16):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        if mask == 0:
            atlas.paste(tile, (mask * TILE, 3 * TILE))
            continue
        fields = [[dual_grid_field(mask, x, y, 131) for x in range(TILE)] for y in range(TILE)]
        for y in range(TILE):
            for x in range(TILE):
                f = fields[y][x]
                if f >= 0.52:
                    rgb = tile_grass_color(grass_patches, x + mask * 3, y + mask * 2)
                    below_water = (y + 1 < TILE and fields[y + 1][x] < 0.52)
                    if below_water:
                        # Crisp grassy overhang lip above recessed bank wall
                        rgb = tint(rgb, (0.70, 0.80, 0.60))
                    elif (x > 0 and fields[y][x - 1] < 0.52) or (x + 1 < TILE and fields[y][x + 1] < 0.52):
                        rgb = tint(rgb, (0.72, 0.78, 0.62))
                    tile.putpixel((x, y), (*rgb, 255))
                else:
                    # Check how many pixels below the upper grass lip we are -> vertical recessed bank wall!
                    bank_dist = 0
                    for k in range(1, 7):
                        if y - k >= 0 and fields[y - k][x] >= 0.52:
                            bank_dist = k
                            break
                    if bank_dist > 0 and bank_dist <= 5:
                        d_rgb = tile_dirt_color(dirt_patch, x + mask, y)
                        if bank_dist == 1:
                            # Shadow directly beneath overhanging grass
                            rgb = tint(d_rgb, (0.48, 0.45, 0.36))
                        elif bank_dist <= 4:
                            # Exposed earthy bank strata + mossy pebbles
                            moss = hash2(x, y, 333)
                            rgb = (68, 92, 54) if moss > 0.78 else tint(d_rgb, (0.76 - bank_dist * 0.05, 0.68 - bank_dist * 0.05, 0.58 - bank_dist * 0.04))
                        else:
                            # Wet dark waterline rim!
                            rgb = tint(d_rgb, (0.38, 0.42, 0.44))
                        tile.putpixel((x, y), (*rgb, 255))
                    elif bank_dist == 6:
                        # Soft water shadow cast by bank onto river surface
                        tile.putpixel((x, y), (14, 34, 46, 110))
                    elif (y > 0 and fields[y - 1][x] < 0.52) and (y + 1 < TILE and fields[y + 1][x] >= 0.52):
                        # Thin rim right along south shore bank
                        tile.putpixel((x, y), (46, 60, 38, 128))
        atlas.paste(tile, (mask * TILE, 3 * TILE))


def build_utility_row(atlas: Image.Image, grass_patches):
    row_y = 4 * TILE

    # 0: Subtle calm meadow wildflower decal (transparent background -> ZERO square edge!)
    t0 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for cx, cy, col in [(4, 5, (238, 232, 188)), (11, 8, (232, 206, 122)), (6, 12, (236, 224, 198))]:
        t0.putpixel((cx, cy + 1), (52, 92, 46, 210))
        t0.putpixel((cx - 1, cy + 1), (62, 106, 52, 180))
        t0.putpixel((cx, cy), (*col, 245))
        t0.putpixel((cx + 1, cy), (*tint(col, (0.92, 0.92, 0.88)), 215))
    atlas.paste(t0, (0 * TILE, row_y))

    # 1: Subtle clover/fern tuft decal
    t1 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for cx, cy in [(4, 6), (10, 10), (7, 13)]:
        t1.putpixel((cx, cy), (46, 86, 44, 215))
        t1.putpixel((cx - 1, cy - 1), (78, 124, 62, 205))
        t1.putpixel((cx + 1, cy - 1), (68, 114, 56, 205))
        t1.putpixel((cx, cy - 2), (96, 144, 72, 185))
    atlas.paste(t1, (1 * TILE, row_y))

    # 2, 3, 4: Raised wooden bridge deck (Left rail, Right rail, Center planks)
    def paint_plank(im: Image.Image, left_rail: bool, right_rail: bool):
        for y in range(TILE):
            plank_seam = (y % 4 == 0)
            for x in range(TILE):
                wood_n = (hash2(x, y, 501) - 0.5) * 14.0
                if plank_seam:
                    rgb = (68, 42, 28)
                else:
                    tone = 128 + ((y // 4) % 2) * 12
                    rgb = (clamp_byte(tone + wood_n), clamp_byte(tone * 0.68 + wood_n * 0.7), clamp_byte(tone * 0.44 + wood_n * 0.5))
                if left_rail and x <= 2:
                    if x == 0:
                        rgb = (44, 26, 18)
                    elif y in (1, 2, 13, 14):
                        rgb = (164, 112, 68)
                    elif x == 1:
                        rgb = (138, 90, 52)
                    else:
                        rgb = (84, 50, 30)
                elif right_rail and x >= TILE - 3:
                    if x == TILE - 1:
                        rgb = (44, 26, 18)
                    elif y in (1, 2, 13, 14):
                        rgb = (164, 112, 68)
                    elif x == TILE - 2:
                        rgb = (138, 90, 52)
                    else:
                        rgb = (84, 50, 30)
                elif (left_rail and x == 3) or (right_rail and x == TILE - 4):
                    rgb = tint(rgb, (0.72, 0.70, 0.68))
                im.putpixel((x, y), (*rgb, 255))

    t2 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    paint_plank(t2, True, False)
    atlas.paste(t2, (2 * TILE, row_y))

    t3 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    paint_plank(t3, False, True)
    atlas.paste(t3, (3 * TILE, row_y))

    t4 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    paint_plank(t4, False, False)
    atlas.paste(t4, (4 * TILE, row_y))

    # 5: Bridge drop-shadow strip on river water beneath south edge of bridge
    t5 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for y in range(TILE):
        if y < 6:
            alpha = clamp_byte((1.0 - y / 6.0) * 140.0)
            for x in range(TILE):
                t5.putpixel((x, y), (12, 26, 38, alpha))
    atlas.paste(t5, (5 * TILE, row_y))

    # 6: Stepping-stone river ford (3 mossy oval flat stones)
    t6 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    d6 = ImageDraw.Draw(t6)
    for box in [(1, 2, 7, 7), (8, 5, 14, 10), (3, 9, 10, 14)]:
        d6.ellipse(box, fill=(92, 98, 106, 255), outline=(44, 50, 58, 255))
        d6.ellipse((box[0] + 1, box[1] + 1, box[2] - 2, box[3] - 3), fill=(138, 144, 148, 255))
        d6.point((box[0] + 2, box[1] + 2), fill=(176, 182, 180, 255))
    atlas.paste(t6, (6 * TILE, row_y))

    # 7: Soft cliff-base drop-shadow gradient strip (16x16)
    t7 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for y in range(TILE):
        if y < 10:
            a = clamp_byte((1.0 - y / 10.0) * 96.0)
            for x in range(TILE):
                t7.putpixel((x, y), (14, 20, 32, a))
    atlas.paste(t7, (7 * TILE, row_y))

    # 8: Mossy stone base skirt (soft grounding ring for Lighthouse / Watchtower)
    t8 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    for y in range(TILE):
        for x in range(TILE):
            dx = (x - 7.5) / 7.5
            dy = (y - 7.5) / 6.2
            dist = math.sqrt(dx * dx + dy * dy)
            if dist <= 1.0:
                a = clamp_byte((1.0 - dist * dist) * 210.0)
                n = (hash2(x, y, 777) - 0.5) * 18.0
                if dist < 0.62:
                    rgb = (clamp_byte(74 + n), clamp_byte(92 + n), clamp_byte(68 + n * 0.7))
                else:
                    rgb = (clamp_byte(56 + n), clamp_byte(86 + n), clamp_byte(48 + n * 0.7))
                t8.putpixel((x, y), (*rgb, a))
    atlas.paste(t8, (8 * TILE, row_y))

    # 9: Pure slate lower cliff rock strata (zero grassy lip -> seamless 2-tile-tall bluff!)
    t9 = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 255))
    for y in range(TILE):
        # Match actual slate rock face bottom row shading from m0_02_clean_atlas (66..118 cool slate)
        strata = 8.0 if (y in (3, 9, 10)) else -10.0 if (y in (4, 11, 15)) else 0.0
        for x in range(TILE):
            col_seam = -16.0 if (x % 5 == 0 and (y // 5) % 2 == 0) or (x % 6 == 2 and (y // 5) % 2 == 1) else 0.0
            n = (hash2(x, y, 909) - 0.5) * 18.0
            base = 96.0 - y * 1.5 + strata + col_seam + n
            t9.putpixel((x, y), (clamp_byte(base * 0.90), clamp_byte(base * 0.95), clamp_byte(base * 1.02), 255))
    atlas.paste(t9, (9 * TILE, row_y))


def main():
    if not os.path.exists(SRC_PATH):
        raise FileNotFoundError(SRC_PATH)
    src = Image.open(SRC_PATH).convert("RGBA")
    grass_patches = [sample_patch(src, 9, 1), sample_patch(src, 10, 1)]
    dirt_patch = sample_patch(src, 9, 2)

    atlas = Image.new("RGBA", (16 * TILE, 5 * TILE), (0, 0, 0, 0))
    build_grass_over_sand(atlas, grass_patches)
    build_dirt_over_grass(atlas, dirt_patch)
    build_wet_sand_rim(atlas)
    build_river_banks(atlas, grass_patches, dirt_patch)
    build_utility_row(atlas, grass_patches)
    atlas.save(OUT_PATH)
    print("WROTE_V120_DUAL_GRID", OUT_PATH, atlas.size)


if __name__ == "__main__":
    main()
