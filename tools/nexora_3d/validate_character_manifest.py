#!/usr/bin/env python3
"""Validate stable character IDs and replaceable visual asset references."""
import json
from pathlib import Path

root = Path(".")
manifest_path = root / "tools/nexora_3d/characters/character_manifest.json"
data = json.loads(manifest_path.read_text(encoding="utf-8"))
assert data.get("schema_version") == 1
policy = data["compatibility_policy"]
assert policy["stable_character_id"] is True
assert len(policy["required_bones"]) >= 10
entries = data["characters"]
ids = [entry["character_id"] for entry in entries]
assert len(ids) == len(set(ids)), "Duplicate stable character_id"
for entry in entries:
    asset = root / entry["asset"]
    assert asset.is_file(), f'{entry["character_id"]}: missing asset {asset}'
    assert entry["rig_profile"], f'{entry["character_id"]}: missing rig_profile'
    assert entry["asset_version"] >= 1
    assert entry["upgrade_policy"] == "replace_visual_keep_identity"
    assert entry["visual_tier"] in {"blockout", "standard", "high", "hero"}
    print(f'PASS {entry["character_id"]}: {entry["asset"]} ({entry["visual_tier"]})')
print(f"PASS manifest: {len(entries)} stable character IDs")
