#!/usr/bin/env python3
"""Validate the incremental 3D generator improvement registry."""
import json
from pathlib import Path

p = Path("tools/nexora_3d/improvement_registry.json")
data = json.loads(p.read_text(encoding="utf-8"))
assert data["schema_version"] == 1
assert data["strategy"] == "incremental_generator_improvement"
assert len(data["pipelines"]) >= 3
pipeline_ids = [x["id"] for x in data["pipelines"]]
assert len(pipeline_ids) == len(set(pipeline_ids)), "Duplicate pipeline ID"
required_scores = set(data["feedback_record_schema"]["score_dimensions"])
for record in data["feedback_records"]:
    missing = set(data["feedback_record_schema"]["required"]) - set(record)
    assert not missing, f'Feedback record missing fields: {sorted(missing)}'
    assert set(record["scores"]) == required_scores, "Feedback score dimensions mismatch"
    assert all(isinstance(v, int) and 1 <= v <= 5 for v in record["scores"].values())
for pipeline in data["pipelines"]:
    assert pipeline["family"] and pipeline["current_stage"] and pipeline["next_upgrade"]
    assert pipeline["regression_set"], f'{pipeline["id"]}: empty regression set'
print(f'PASS improvement registry: {len(data["pipelines"])} pipelines, {len(data["feedback_records"])} reviewed feedback records')
