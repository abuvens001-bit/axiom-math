extends RefCounted
class_name PlacementService

static func validate(candidate: Vector3, existing: Array, units: Array, height_at: Callable, world_limit: float = 34.0) -> Dictionary:
    if absf(candidate.x) > world_limit or absf(candidate.z) > world_limit:
        return {"valid": false, "reason": "out_of_bounds"}
    var center_height: float = height_at.call(candidate.x, candidate.z)
    var samples := [Vector2(candidate.x - 2.0, candidate.z), Vector2(candidate.x + 2.0, candidate.z), Vector2(candidate.x, candidate.z - 2.0), Vector2(candidate.x, candidate.z + 2.0)]
    for sample in samples:
        if absf(height_at.call(sample.x, sample.y) - center_height) > 0.42:
            return {"valid": false, "reason": "slope"}
    for building in existing:
        if is_instance_valid(building) and Vector2(building.position.x, building.position.z).distance_to(Vector2(candidate.x, candidate.z)) < 4.8:
            return {"valid": false, "reason": "overlap"}
    for unit in units:
        if is_instance_valid(unit) and Vector2(unit.position.x, unit.position.z).distance_to(Vector2(candidate.x, candidate.z)) < 2.8:
            return {"valid": false, "reason": "unit_nearby"}
    return {"valid": true, "reason": "ok"}
