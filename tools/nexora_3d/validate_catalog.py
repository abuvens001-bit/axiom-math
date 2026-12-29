#!/usr/bin/env python3
"""Validate the NEXORA EMPIRES asset-family production registry."""
import json
from pathlib import Path

path = Path("tools/nexora_3d/asset_catalog.json")
catalog = json.loads(path.read_text(encoding="utf-8"))
assert catalog["schema_version"] == 1
assert catalog["shared_standards"]["unit"] == "meter"
assert catalog["shared_standards"]["preferred_format"] == "glb"
families = catalog["families"]
ids = [family["id"] for family in families]
assert len(ids) == len(set(ids)), "Duplicate asset family id"
required_families = {"buildings", "units", "bosses", "vegetation", "terrain", "locations", "animation"}
assert required_families.issubset(set(ids)), f"Missing families: {required_families - set(ids)}"
for family in families:
    for key in ("id", "priority", "scope", "generator", "required", "status"):
        assert key in family, f"{family.get('id', '<unknown>')}: missing {key}"
    assert family["scope"], f"{family['id']}: empty scope"
    assert family["required"], f"{family['id']}: no quality requirements"
print(f"PASS asset catalog: {len(families)} families, {sum(len(x['scope']) for x in families)} asset scopes")
