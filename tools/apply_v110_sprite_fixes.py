#!/usr/bin/env python3
"""
Apply Tidewood v1.1.0 zero-bleed repacked hero/survivor sheets, verify internal
cut lines have zero non-transparent pixels, update asset_manifest.json, and
synthesize wall_solid_no_window.png from m2_13/r0_c0.png if missing.
"""
import json
import shutil
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC_MANIFEST = ROOT / "tidewood_v110_sprite_fixes/assets/art/v110_sprite_fix_manifest.json"
DST_MANIFEST = ROOT / "assets/art/v110_sprite_fix_manifest.json"
AM_PATH = ROOT / "assets/art/asset_manifest.json"

TARGET_CELL_MAP = {
    "h0_01_witch_hero_5x8.png": [42, 39],
    "h0_02_fox_spy_hero_5x8.png": [44, 39],
    "h0_03_red_panda_assassin_5x8.png": [43, 39],
    "m0_20_survivor_movement_smooth_4x6.png": [36, 40],
    "m0_22_survivor_work_craft_4x6.png": [42, 40],
    "m0_23_survivor_camp_weather_pets_4x6.png": [40, 40],
    "m0_24_survivor_relic_legendary_4x6.png": [48, 38],
}


def make_solid_wall_if_missing() -> None:
    out_path = ROOT / "assets/art_sliced/base/m2_13/wall_solid_no_window.png"
    if out_path.exists():
        print(f"[OK] Existing {out_path.name} found ({out_path.stat().st_size} bytes)")
        return
    # Build a crisp solid wood plank cabin wall matching m2_13/r0_c0.png trim & plank palette
    src_wall = Image.open(ROOT / "assets/art_sliced/base/m2_13/r0_c0.png").convert("RGBA")
    arr = np.array(src_wall).copy()
    # Find tight bounding box of the wall graphic in r0_c0.png
    ys = np.where((arr[:, :, 3] > 200).any(axis=1))[0]
    xs = np.where((arr[:, :, 3] > 200).any(axis=0))[0]
    y0, y1 = int(ys[0]), int(ys[-1]) + 1
    x0, x1 = int(xs[0]), int(xs[-1]) + 1
    wall = arr[y0:y1, x0:x1].copy()
    h, w, _ = wall.shape
    # Replace central window area (rows ~22%..78%, cols ~20%..80%) using adjacent horizontal plank strips
    wy0, wy1 = int(h * 0.22), int(h * 0.80)
    wx0, wx1 = int(w * 0.20), int(w * 0.80)
    # Sample clean left plank strip (cols 14%..20%) and mirror/tile smoothly across the window gap
    lx0, lx1 = int(w * 0.11), int(w * 0.18)
    for y in range(wy0, wy1):
        # Blend vertical plank colors from left & right timber sections on the same row
        left_band = wall[y, lx0:lx1, :3].astype(np.float32)
        right_band = wall[y, int(w * 0.82):int(w * 0.89), :3].astype(np.float32)
        avg_l = left_band.mean(axis=0)
        avg_r = right_band.mean(axis=0)
        for x in range(wx0, wx1):
            t = (x - wx0) / max(1, (wx1 - wx0 - 1))
            base = avg_l * (1.0 - t) + avg_r * t
            # Add gentle horizontal wood-grain variation matching adjacent rows
            grain = ((x * 13 + y * 29) % 7 - 3) * 1.6
            col = np.clip(base + grain, 0, 255).astype(np.uint8)
            # Keep dark horizontal plank seam lines where left side has dark seams
            if left_band.mean() < 92:
                col = np.clip(base * 0.90, 0, 255).astype(np.uint8)
            wall[y, x, :3] = col
            wall[y, x, 3] = 255
    Image.fromarray(wall).save(out_path)
    print(f"[SYNTH] Created solid wood wall fallback -> {out_path} ({wall.shape[1]}x{wall.shape[0]})")


def main() -> None:
    shutil.copy2(SRC_MANIFEST, DST_MANIFEST)
    meta = json.loads(DST_MANIFEST.read_text(encoding="utf-8"))
    am = json.loads(AM_PATH.read_text(encoding="utf-8"))

    by_dest = {}
    for s in meta["sheets"]:
        src = ROOT / "tidewood_v110_sprite_fixes" / s["dest"]
        dst = ROOT / s["dest"]
        shutil.copy2(src, dst)
        im = Image.open(dst).convert("RGBA")
        rows, cols = s["grid"]
        cw, ch = s["cell_px"]
        arr = np.array(im)
        a = arr[:, :, 3]
        h_bleed = sum(int((a[r * ch, :] > 18).sum() + (a[r * ch - 1, :] > 18).sum()) for r in range(1, rows))
        v_bleed = sum(int((a[:, c * cw] > 18).sum() + (a[:, c * cw - 1] > 18).sum()) for c in range(1, cols))
        print(f"[CHECK] {s['file']}: size={im.size} exp=({cols*cw},{rows*ch}) cell=({cw},{ch}) h_bleed={h_bleed} v_bleed={v_bleed}")
        by_dest[s["dest"]] = (s, im.size)

    updated_ids = []
    for entry in am["assets"]:
        p = entry.get("path", "")
        if p in by_dest:
            s, sz = by_dest[p]
            entry["slice_mode"] = "grid"
            entry["grid"] = s["grid"]
            entry["raw_resolution"] = [sz[0], sz[1]]
            entry["target_cell_px"] = TARGET_CELL_MAP[s["file"]]
            entry["pivot"] = "bottom_center"
            entry["scale_mode"] = "shared_sheet"
            entry["preserve_cell_layout"] = True
            updated_ids.append(entry["id"])

    AM_PATH.write_text(json.dumps(am, indent=2) + "\n", encoding="utf-8")
    print(f"[MANIFEST] Updated {len(updated_ids)} entries: {updated_ids}")
    make_solid_wall_if_missing()


if __name__ == "__main__":
    main()
