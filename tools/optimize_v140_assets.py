"""Optimize tidewood_v140_complete_pack sliced PNGs into crisp 480x270-matched
mobile textures inside assets/art_sliced/v140/ (cuts 18.68 MB -> ~2 MB!).
Leaves tidewood_v140_complete_pack/ and assets/art/ completely untouched.
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tidewood_v140_complete_pack", "assets", "art_sliced", "v140")
DST = os.path.join(ROOT, "assets", "art_sliced", "v140")

# Max pixel dimension per semantic folder (matched to 480x270 viewport & crisp Android Nearest scaling)
MAX_DIM = {
    "terrain_ground": 48,
    "round_paths": 80,
    "cliffs_trees": 84,
    "diag_cliffs_wf": 80,
    "modular_buildings_25d": 84,
    "camp_structures": 64,
    "building_fx_overlays": 56,
    "smart_hud": 160,
    "hud_glyphs": 36,
    "relics": 40,
    "anim_melee_enemies": 48,
    "anim_ranged_enemies": 48,
    "anim_wildlife": 44,
    "anim_vfx_bursts": 64,
    "enemies_projectiles": 44,
    "vfx_static": 64,
}


def main():
    total_before = 0
    total_after = 0
    count = 0
    for folder, max_px in MAX_DIM.items():
        sdir = os.path.join(SRC, folder)
        ddir = os.path.join(DST, folder)
        if not os.path.isdir(sdir):
            continue
        os.makedirs(ddir, exist_ok=True)
        for fn in sorted(os.listdir(sdir)):
            if not fn.endswith(".png"):
                continue
            sp = os.path.join(sdir, fn)
            dp = os.path.join(ddir, fn)
            total_before += os.path.getsize(sp)
            im = Image.open(sp).convert("RGBA")
            w, h = im.size
            cap = max_px
            if folder == "smart_hud":
                if "fill" in fn or "pip" in fn:
                    cap = max(w, h)  # Keep exact thin fills/pips crisp
                elif "dial" in fn or "btn" in fn or "ring" in fn or "socket" in fn:
                    cap = 64
                elif "ribbon" in fn:
                    cap = 152
            if max(w, h) > cap:
                sc = cap / float(max(w, h))
                nw = max(1, int(round(w * sc)))
                nh = max(1, int(round(h * sc)))
                im = im.resize((nw, nh), Image.Resampling.LANCZOS)
            # Light palette-preserving quantize NOT applied to semi-alpha VFX; use zlib max compress
            im.save(dp, "PNG", optimize=True, compress_level=9)
            total_after += os.path.getsize(dp)
            count += 1
    print(f"OPTIMIZED_V140 count={count} before={total_before/1048576:.2f}MB after={total_after/1048576:.2f}MB")


if __name__ == "__main__":
    main()
