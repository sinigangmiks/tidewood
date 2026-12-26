#!/usr/bin/env python3
"""Safely merges assets/art/expansion_manifest_v1.json into assets/art/asset_manifest.json."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASE_PATH = ROOT / "assets" / "art" / "asset_manifest.json"
EXP_PATH = ROOT / "assets" / "art" / "expansion_manifest_v1.json"

base = json.loads(BASE_PATH.read_text(encoding="utf-8"))
exp = json.loads(EXP_PATH.read_text(encoding="utf-8"))

existing_ids = {item["id"] for item in base.get("assets", [])}
added = 0
for item in exp.get("assets", []):
    if item["id"] not in existing_ids:
        base["assets"].append(item)
        existing_ids.add(item["id"])
        added += 1

base["total_assets"] = len(base["assets"])
BASE_PATH.write_text(json.dumps(base, indent=2) + "\n", encoding="utf-8")
print(f"Merged {added} new expansion assets. Total manifest assets: {base['total_assets']}")
