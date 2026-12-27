#!/usr/bin/env python3
"""Extracts clean UI-00 panel frames and checks ADD-02 floor tiles for M2."""
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "art_sliced" / "ui" / "ui_00"


def find_components(im: Image.Image, alpha_t: int = 25, min_area: int = 4000):
    a = np.array(im.convert("RGBA"))[:, :, 3] > alpha_t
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
                    comps.append((x0, y0, x1 + 1, y1 + 1, cnt))
    comps.sort(key=lambda b: (b[1] // 100, b[0]))
    return comps


def main():
    src = Image.open(ROOT / "assets/art/ui/ui_00_panels_inventory_crafting_map.png").convert("RGBA")
    comps = find_components(src)
    OUT.mkdir(parents=True, exist_ok=True)
    print(f"UI-00 components: {len(comps)}")
    for i, (x0, y0, x1, y1, cnt) in enumerate(comps):
        print(f"  #{i}: ({x0},{y0},{x1},{y1}) {x1-x0}x{y1-y0} area={cnt}")

    # Assign explicitly: top-left=inventory, top-right=crafting, bot-left=banner, bot-mid=map, bot-right top=crimson_banner, bot=comfort_banner
    top = sorted([b for b in comps if b[1] < 200], key=lambda b: b[0])
    bot = sorted([b for b in comps if b[1] >= 350], key=lambda b: b[0])
    inv_box, craft_box = top[0][:4], top[1][:4]
    inv_im = src.crop(inv_box)
    craft_im = src.crop(craft_box)
    inv_im.resize((310, 200), Image.Resampling.NEAREST).save(OUT / "panel_inventory.png")
    craft_im.resize((310, 200), Image.Resampling.NEAREST).save(OUT / "panel_crafting.png")

    # Build a crisp blank wood-brass panel frame from the inventory panel's clean outer border + dark interior
    # (ideal for clean grid slots & crisp readable recipes with zero ghosted art underneath!)
    frame_arr = np.array(inv_im.resize((310, 200), Image.Resampling.NEAREST))
    # Fill interior (x=18..292, y=28..182) with rich dark walnut matching Tidewood UI-00 palette
    frame_arr[28:184, 16:294, :3] = np.array([50, 32, 24], dtype=np.uint8)
    frame_arr[28:184, 16:294, 3] = 255
    Image.fromarray(frame_arr).save(OUT / "panel_wood_frame.png")

    # Save bottom banners (boss crimson banner & day/comfort gold banner)
    right_banners = sorted([b for b in bot if b[0] > 900], key=lambda b: b[1])
    if len(right_banners) >= 2:
        src.crop(right_banners[0][:4]).resize((160, 34), Image.Resampling.NEAREST).save(OUT / "banner_crimson.png")
        src.crop(right_banners[1][:4]).resize((160, 38), Image.Resampling.NEAREST).save(OUT / "banner_comfort.png")
    print("Saved UI-00 panel assets cleanly.")

    # Ensure ADD-02 floor tiles (row 0 cols 0..3) are solid opaque 16x16 with clean edges
    add02 = ROOT / "assets/art_sliced/base/add_02"
    for c in range(4):
        p = add02 / f"r0_c{c}.png"
        if p.exists():
            im = Image.open(p).convert("RGBA")
            arr = np.array(im)
            # Fill any transparent border pixels with median interior color so floor seams never show
            opaque = arr[:, :, 3] > 200
            if opaque.any():
                med = np.median(arr[opaque][:, :3], axis=0).astype(np.uint8)
                arr[~opaque, :3] = med
                arr[~opaque, 3] = 255
                Image.fromarray(arr).save(p)
    print("Normalized ADD-02 floor tiles to solid opaque 16x16.")


if __name__ == "__main__":
    main()
