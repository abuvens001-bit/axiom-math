#!/usr/bin/env python3
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROFILE_DIR = ROOT / "data" / "npc_profiles"
REQUIRED = {"schema_version", "npc_id", "display_name", "profession", "biography", "personality", "skills", "needs", "goals", "relationships", "memories"}


def validate(path: Path) -> list[str]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [f"{path}: invalid JSON: {exc}"]
    errors = []
    if not isinstance(data, dict):
        return [f"{path}: root must be an object"]
    for key in sorted(REQUIRED - data.keys()):
        errors.append(f"{path}: missing {key}")
    if data.get("schema_version") != "nexora.npc.v1":
        errors.append(f"{path}: unsupported schema_version")
    for key in ("npc_id", "display_name", "profession"):
        if not isinstance(data.get(key), str) or not data[key].strip():
            errors.append(f"{path}: {key} must be a non-empty string")
    for group in ("personality", "skills", "needs"):
        values = data.get(group)
        if not isinstance(values, dict):
            errors.append(f"{path}: {group} must be an object")
        else:
            for name, value in values.items():
                if isinstance(value, bool) or not isinstance(value, (int, float)) or not 0 <= value <= 1:
                    errors.append(f"{path}: {group}.{name} must be within 0..1")
    if not isinstance(data.get("biography"), dict):
        errors.append(f"{path}: biography must be an object")
    if not isinstance(data.get("goals"), list) or not all(isinstance(x, str) for x in data.get("goals", [])):
        errors.append(f"{path}: goals must be a list of strings")
    if not isinstance(data.get("relationships"), dict):
        errors.append(f"{path}: relationships must be an object")
    if not isinstance(data.get("memories"), list) or not all(isinstance(x, dict) for x in data.get("memories", [])):
        errors.append(f"{path}: memories must be a list of objects")
    return errors


def main() -> int:
    profiles = sorted(PROFILE_DIR.glob("*.json"))
    if not profiles:
        print("FAIL: no NPC profiles found")
        return 1
    errors = [err for path in profiles for err in validate(path)]
    if errors:
        print("\n".join(errors))
        return 1
    print(f"PASS: {len(profiles)} NPC profile(s) validated")
    return 0


if __name__ == "__main__":
    sys.exit(main())
