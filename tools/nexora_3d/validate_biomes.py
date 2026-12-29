#!/usr/bin/env python3
"""Validate data-driven NEXORA biome assembly presets."""
import json
from pathlib import Path

path=Path("tools/nexora_3d/biomes.json")
data=json.loads(path.read_text(encoding="utf-8"))
assert data.get("schema_version")==1
assert data.get("units")=="meters"
assert data.get("coordinate_system",{}).get("up")=="Z"
items=data.get("biomes",[])
ids=[b.get("id") for b in items]
assert len(items)>=4, "At least four biome presets are required"
assert len(ids)==len(set(ids)), "Biome IDs must be unique"
for biome in items:
    for key in ("terrain","vegetation","buildings","lighting","spawn_zones","navigation","landmarks"):
        assert biome.get(key), f"{biome.get('id')}: missing {key}"
    assert 0 <= biome["vegetation"]["density"] <= 1
    assert biome["terrain"]["slope_limit"] > 0
    assert len(biome["buildings"]) >= 2
    assert len(biome["spawn_zones"]) >= 1
    assert len(biome["landmarks"]) >= 1
    print(f"PASS biome {biome['id']}: {len(biome['buildings'])} building sets, vegetation={biome['vegetation']['density']}")
print(f"PASS {len(items)} biome presets")
