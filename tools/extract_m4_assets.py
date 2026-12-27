#!/usr/bin/env python3
"""
Extracts full-bleed 16x16 terrain atlases for M4-07 (rivers/trails/transitions)
and M5-02 (deep redwood/caves/marsh/bridges), plus clean M4-01 Waystone, lantern,
wisp orb, and unshaded glow masks without modifying raw assets/art/ masters.
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent


def build_tight_atlas(src_path: Path, out_atlas: Path, rows: int = 4, cols: int = 4, tile_px: int = 16) -> None:
    img = Image.open(src_path).convert("RGBA")
    cw = img.width / cols
    ch = img.height / rows
    atlas = Image.new("RGBA", (cols * tile_px, rows * tile_px), (0, 0, 0, 0))
    for r in range(rows):
        for c in range(cols):
            cell = img.crop((
                int(round(c * cw)),
                int(round(r * ch)),
                int(round((c + 1) * cw)),
                int(round((r + 1) * ch)),
            ))
            arr = np.array(cell)
            mask = arr[:, :, 3] > 20
            # Trim transparent padding cleanly; shrink slightly inside if any stray pixel sits on border
            ys = np.where(mask.any(axis=1))[0]
            xs = np.where(mask.any(axis=0))[0]
            if len(ys) and len(xs):
                x0, x1 = int(xs[0]), int(xs[-1]) + 1
                y0, y1 = int(ys[0]), int(ys[-1]) + 1
                tight = cell.crop((x0, y0, x1, y1))
            else:
                tight = cell
            # For full-bleed tiles (not bridges r3 c0/c1), fill nearest-neighbor directly to tile_px x tile_px
            if src_path.name.startswith("m5_02") and r == 3 and c in (0, 1):
                # Preserve wooden bridge transparency centered in cell
                sc = min(tile_px / max(1, tight.width), tile_px / max(1, tight.height))
                nw = max(1, int(round(tight.width * sc)))
                nh = max(1, int(round(tight.height * sc)))
                resized = tight.resize((nw, nh), Image.Resampling.NEAREST)
                tile = Image.new("RGBA", (tile_px, tile_px), (0, 0, 0, 0))
                tile.paste(resized, ((tile_px - nw) // 2, (tile_px - nh) // 2), resized)
            else:
                tile = tight.resize((tile_px, tile_px), Image.Resampling.NEAREST)
            atlas.paste(tile, (c * tile_px, r * tile_px))
    out_atlas.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_atlas)
    print(f"Saved {out_atlas} ({atlas.size})")


def extract_m4_01() -> None:
    src = ROOT / "assets/art/characters/m4_01_wisp_waystones_lanterns.png"
    out_dir = ROOT / "assets/art_sliced/characters/m4_01"
    out_dir.mkdir(parents=True, exist_ok=True)
    im = Image.open(src).convert("RGBA")
    arr = np.array(im)

    def crop_clean(box, size):
        sub = im.crop(box)
        sub_a = np.array(sub)[:, :, 3] > 20
        ys = np.where(sub_a.any(axis=1))[0]
        xs = np.where(sub_a.any(axis=0))[0]
        if len(ys) and len(xs):
            sub = sub.crop((int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1))
        sc = min(size[0] / max(1, sub.width), size[1] / max(1, sub.height))
        nw = max(1, int(round(sub.width * sc)))
        nh = max(1, int(round(sub.height * sc)))
        rs = sub.resize((nw, nh), Image.Resampling.NEAREST)
        canvas = Image.new("RGBA", size, (0, 0, 0, 0))
        canvas.paste(rs, ((size[0] - nw) // 2, size[1] - nh), rs)
        return canvas

    # Wisp pendant/orb (top right), Waystone (bottom left), Signal lantern (bottom center),
    # Rune glow emit (bottom right-left), Fire glow emit (bottom right-right)
    w, h = im.size
    crop_clean((int(w * 0.68), int(h * 0.05), int(w * 0.98), int(h * 0.45)), (32, 32)).save(out_dir / "wisp_orb.png")
    crop_clean((int(w * 0.05), int(h * 0.45), int(w * 0.34), int(h * 0.96)), (36, 48)).save(out_dir / "waystone.png")
    crop_clean((int(w * 0.36), int(h * 0.42), int(w * 0.64), int(h * 0.96)), (28, 48)).save(out_dir / "signal_lantern.png")
    crop_clean((int(w * 0.65), int(h * 0.56), int(w * 0.83), int(h * 0.88)), (24, 24)).save(out_dir / "waystone_emit.png")
    crop_clean((int(w * 0.84), int(h * 0.56), int(w * 0.99), int(h * 0.88)), (24, 24)).save(out_dir / "lantern_emit.png")
    print("Extracted clean M4-01 sprites into", out_dir)


def main() -> None:
    build_tight_atlas(
        ROOT / "assets/art/terrain/m4_07_inland_rivers_trails_transitions_4x4.png",
        ROOT / "assets/art_sliced/terrain/m4_07_atlas.png",
    )
    build_tight_atlas(
        ROOT / "assets/art/terrain/m5_02_biomes_caves_bridges_4x4.png",
        ROOT / "assets/art_sliced/terrain/m5_02_atlas.png",
    )
    extract_m4_01()


if __name__ == "__main__":
    main()
