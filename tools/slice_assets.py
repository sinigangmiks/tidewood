#!/usr/bin/env python3
"""
Tidewood Asset Slicer v2 (Alpha-Gap + Shared-Scale + Foot-Pivot Lock)
Reads assets/art/asset_manifest.json and outputs nearest-neighbor sliced PNGs
into assets/art_sliced/ while leaving raw Nano Banana masters untouched.
"""
import json
import shutil
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "assets" / "art" / "asset_manifest.json"
OUT_ROOT = ROOT / "assets" / "art_sliced"


def find_1d_bands(mask_1d: np.ndarray, min_span: int = 8, merge_gap: int = 6):
    bands = []
    in_b = False
    start = 0
    for i, val in enumerate(mask_1d):
        if val and not in_b:
            start = i
            in_b = True
        elif not val and in_b:
            bands.append([start, i])
            in_b = False
    if in_b:
        bands.append([start, len(mask_1d)])

    merged = []
    for b in bands:
        if merged and (b[0] - merged[-1][1]) <= merge_gap:
            merged[-1][1] = b[1]
        else:
            merged.append(b)
    return [tuple(b) for b in merged if (b[1] - b[0]) >= min_span]


def detect_alpha_rows(img: Image.Image, expected_rows: int = 0, alpha_thresh: int = 18, merge_gap: int = 14):
    arr = np.array(img.convert("RGBA"))
    a = arr[:, :, 3] > alpha_thresh
    row_bands = find_1d_bands(a.any(axis=1), min_span=12, merge_gap=8)
    if expected_rows > 0 and len(row_bands) != expected_rows:
        h = img.height
        step = h / expected_rows
        row_bands = [(int(round(r * step)), int(round((r + 1) * step))) for r in range(expected_rows)]

    rows_boxes = []
    for y0, y1 in row_bands:
        sub = a[y0:y1, :]
        col_bands = find_1d_bands(sub.any(axis=0), min_span=10, merge_gap=merge_gap)
        row_items = []
        for x0, x1 in col_bands:
            cell_a = a[y0:y1, x0:x1]
            ys = np.where(cell_a.any(axis=1))[0]
            xs = np.where(cell_a.any(axis=0))[0]
            if len(ys) and len(xs):
                row_items.append((x0 + int(xs[0]), y0 + int(ys[0]), x0 + int(xs[-1]) + 1, y0 + int(ys[-1]) + 1))
        rows_boxes.append(row_items)
    return rows_boxes


def render_cell(cropped: Image.Image, target_w: int, target_h: int, scale: float, pivot: str) -> Image.Image:
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    nw = max(1, min(target_w, int(round(cropped.width * scale))))
    nh = max(1, min(target_h, int(round(cropped.height * scale))))
    resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    ox = (target_w - nw) // 2
    oy = (target_h - nh) if pivot == "bottom_center" else (target_h - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def main():
    with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
        manifest = json.load(f)

    only_ids = None
    for arg in sys.argv[1:]:
        if arg.startswith("--only="):
            only_ids = {s.strip().upper() for s in arg.split("=", 1)[1].split(",") if s.strip()}

    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    processed = 0
    for entry in manifest["assets"]:
        if only_ids is not None and entry["id"].upper() not in only_ids:
            continue
        src = ROOT / entry["path"]
        if not src.exists():
            print(f"[MISSING] {entry['id']}: {entry['path']}")
            continue

        slug = entry["id"].lower().replace("-", "_")
        out_dir = OUT_ROOT / entry["category"] / slug
        out_dir.mkdir(parents=True, exist_ok=True)
        mode = entry.get("slice_mode", "raw")

        if mode == "raw":
            shutil.copy2(src, out_dir / src.name)
            processed += 1
            print(f"[RAW COPY] {entry['id']}")
            continue

        img = Image.open(src).convert("RGBA")

        if mode == "grid":
            rows, cols = entry["grid"]
            tw, th = entry["target_cell_px"]
            pivot = entry.get("pivot", "center")
            preserve_layout = bool(entry.get("preserve_cell_layout", False))
            cw, ch = img.width / cols, img.height / rows
            if preserve_layout:
                # Repacked zero-bleed sheets already have mass-centered X and locked foot baselines
                # inside each fixed cell. Scale the full cell directly so wide VFX never bounce!
                sheet = Image.new("RGBA", (cols * tw, rows * th), (0, 0, 0, 0))
                for r in range(rows):
                    for c in range(cols):
                        cell = img.crop((int(round(c * cw)), int(round(r * ch)), int(round((c + 1) * cw)), int(round((r + 1) * ch))))
                        frame = cell.resize((tw, th), Image.Resampling.NEAREST)
                        frame.save(out_dir / f"r{r}_c{c}.png")
                        sheet.paste(frame, (c * tw, r * th), frame)
                sheet.save(out_dir / f"{slug}_sheet.png")
                processed += 1
                print(f"[GRID-LOCKED {rows}x{cols} -> {tw}x{th}] {entry['id']}")
                continue

            crops = []
            for r in range(rows):
                row_c = []
                for c in range(cols):
                    cell = img.crop((int(round(c * cw)), int(round(r * ch)), int(round((c + 1) * cw)), int(round((r + 1) * ch))))
                    bbox = cell.getbbox()
                    row_c.append(cell.crop(bbox) if bbox else Image.new("RGBA", (1, 1), (0, 0, 0, 0)))
                crops.append(row_c)

            shared_scale = None
            if entry.get("scale_mode") == "shared_sheet":
                max_w = max(c.width for row in crops for c in row)
                max_h = max(c.height for row in crops for c in row)
                shared_scale = min(tw / max(1, max_w), th / max(1, max_h))

            sheet = Image.new("RGBA", (cols * tw, rows * th), (0, 0, 0, 0))
            for r in range(rows):
                for c in range(cols):
                    cr = crops[r][c]
                    sc = shared_scale if shared_scale else min(tw / max(1, cr.width), th / max(1, cr.height))
                    frame = render_cell(cr, tw, th, sc, pivot)
                    frame.save(out_dir / f"r{r}_c{c}.png")
                    sheet.paste(frame, (c * tw, r * th), frame)
            sheet.save(out_dir / f"{slug}_sheet.png")
            processed += 1
            print(f"[GRID {rows}x{cols} -> {tw}x{th}] {entry['id']}")

        elif mode == "alpha_rows":
            tw, th = entry["target_cell_px"]
            pivot = entry.get("pivot", "bottom_center")
            scale_mode = entry.get("scale_mode", "shared_row")
            rows_boxes = detect_alpha_rows(img, expected_rows=entry.get("expected_rows", 0), merge_gap=entry.get("merge_gap", 14))
            max_cols = max((len(r) for r in rows_boxes), default=1)

            global_scale = None
            if scale_mode == "shared_sheet":
                all_boxes = [b for r in rows_boxes for b in r]
                if all_boxes:
                    mw = max(b[2] - b[0] for b in all_boxes)
                    mh = max(b[3] - b[1] for b in all_boxes)
                    global_scale = min(tw / max(1, mw), th / max(1, mh))

            sheet = Image.new("RGBA", (max_cols * tw, len(rows_boxes) * th), (0, 0, 0, 0))
            counts = []
            for r, row in enumerate(rows_boxes):
                counts.append(len(row))
                row_scale = global_scale
                if scale_mode == "shared_row" and row:
                    mw = max(b[2] - b[0] for b in row)
                    mh = max(b[3] - b[1] for b in row)
                    row_scale = min(tw / max(1, mw), th / max(1, mh))
                for c, box in enumerate(row):
                    cr = img.crop(box)
                    sc = row_scale if row_scale else min(tw / max(1, cr.width), th / max(1, cr.height))
                    frame = render_cell(cr, tw, th, sc, pivot)
                    frame.save(out_dir / f"r{r}_c{c}.png")
                    sheet.paste(frame, (c * tw, r * th), frame)
            sheet.save(out_dir / f"{slug}_sheet.png")
            processed += 1
            print(f"[ALPHA {counts} -> {tw}x{th} ({scale_mode})] {entry['id']}")

        elif mode == "scale_full":
            tw, th = entry["target_cell_px"]
            resized = img.resize((tw, th), Image.Resampling.NEAREST)
            resized.save(out_dir / f"{slug}.png")
            processed += 1
            print(f"[SCALE -> {tw}x{th}] {entry['id']}")

    print(f"Done. Processed {processed}/{len(manifest['assets'])} assets into {OUT_ROOT}")


if __name__ == "__main__":
    main()
