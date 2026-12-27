#!/usr/bin/env python3
"""Safely merges assets/art/expansion_manifest_v3.json into assets/art/asset_manifest.json,
updating replaced IDs (M4-05, M1-08) in place and appending new v3 assets."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASE_PATH = ROOT / "assets" / "art" / "asset_manifest.json"
EXP_PATH = ROOT / "assets" / "art" / "expansion_manifest_v3.json"

base = json.loads(BASE_PATH.read_text(encoding="utf-8"))
exp = json.loads(EXP_PATH.read_text(encoding="utf-8"))

by_id = {item["id"]: i for i, item in enumerate(base.get("assets", []))}
added = 0
updated = 0

for item in exp.get("assets", []):
    clean_item = {k: v for k, v in item.items() if k != "replaces_id"}
    if clean_item["id"] in by_id:
        base["assets"][by_id[clean_item["id"]]] = clean_item
        updated += 1
    else:
        base["assets"].append(clean_item)
        by_id[clean_item["id"]] = len(base["assets"]) - 1
        added += 1

base["total_assets"] = len(base["assets"])
BASE_PATH.write_text(json.dumps(base, indent=2) + "\n", encoding="utf-8")
print(f"Merged Pack v3: {added} added, {updated} updated. Total manifest assets: {base['total_assets']}")
