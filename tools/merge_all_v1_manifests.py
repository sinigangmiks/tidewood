#!/usr/bin/env python3
"""One-shot merger for v1.0.0: merges expansion_manifest_v4.json and expansion_manifest_v5.json
(in order) into assets/art/asset_manifest.json, and verifies SFX, BGM, and Seamless Tech Kit files."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASE_PATH = ROOT / "assets" / "art" / "asset_manifest.json"
base = json.loads(BASE_PATH.read_text(encoding="utf-8"))
by_id = {item["id"]: i for i, item in enumerate(base.get("assets", []))}

for name in ("expansion_manifest_v4.json", "expansion_manifest_v5.json"):
    p = ROOT / "assets" / "art" / name
    if not p.exists():
        print(f"WARNING: {p} not found (extract corresponding ZIP first).")
        continue
    exp = json.loads(p.read_text(encoding="utf-8"))
    added = updated = 0
    for item in exp.get("assets", []):
        clean_item = {k: v for k, v in item.items() if k != "replaces_id"}
        if clean_item["id"] in by_id:
            base["assets"][by_id[clean_item["id"]]] = clean_item
            updated += 1
        else:
            base["assets"].append(clean_item)
            by_id[clean_item["id"]] = len(base["assets"]) - 1
            added += 1
    print(f"Merged {name}: +{added} added, {updated} updated.")

base["total_assets"] = len(base["assets"])
BASE_PATH.write_text(json.dumps(base, indent=2) + "\n", encoding="utf-8")
print(f"Total manifest visual assets: {base['total_assets']}")

for rel in ("audio/audio_manifest.json", "audio/bgm_manifest.json", "assets/runtime/seamless_tech_manifest.json"):
    status = "OK" if (ROOT / rel).exists() else "MISSING"
    print(f"  [{status}] {rel}")
