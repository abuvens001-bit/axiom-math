extends RefCounted
class_name CardinalTerrainPlanner
# Bounded terrain-change blueprints; never edits live terrain directly.
const Layout = preload("res://scripts/world_layout.gd")
const WORLD_HALF_SIZE := 128.0
const MAX_RADIUS := 80.0
const MAX_HEIGHT_DELTA := 3.0
const ALLOWED_MODES := ["restore_forest", "clear_corruption", "raise_ridge", "lower_berm", "create_meadow", "restore_wetland"]

func propose_change(mode: String, centre: Vector2, radius: float, seed_value: int) -> Dictionary:
    if mode not in ALLOWED_MODES:
        return {"valid": false, "reason": "Terrain operation is not allow-listed."}
    if not is_finite(centre.x) or not is_finite(centre.y) or not is_finite(radius):
        return {"valid": false, "reason": "Terrain parameters must be finite."}
    if radius <= 0.0 or radius > MAX_RADIUS:
        return {"valid": false, "reason": "Terrain footprint is outside the permitted range."}
    if absf(centre.x) + radius > WORLD_HALF_SIZE or absf(centre.y) + radius > WORLD_HALF_SIZE:
        return {"valid": false, "reason": "Terrain edit would cross the world boundary."}
    if Layout.river_distance(centre) < radius + 5.0:
        return {"valid": false, "reason": "Terrain edit would interfere with a river corridor."}
    if Layout.road_distance(centre) < radius + 3.0:
        return {"valid": false, "reason": "Terrain edit would interfere with a road or settlement access."}
    var rng := RandomNumberGenerator.new()
    rng.seed = absi(seed_value)
    var height_delta := 0.0
    if mode == "raise_ridge":
        height_delta = rng.randf_range(0.5, MAX_HEIGHT_DELTA)
    elif mode == "lower_berm":
        height_delta = -rng.randf_range(0.5, MAX_HEIGHT_DELTA)
    return {
        "valid": true,
        "id": "cardinal_terrain_%s_%d" % [mode, absi(seed_value) % 100000],
        "mode": mode,
        "centre": centre,
        "radius": radius,
        "height_delta": snappedf(height_delta, 0.1),
        "seed": rng.randi(),
        "preserve_roads": true,
        "preserve_rivers": true,
        "preserve_building_foundations": true,
        "reversible": true,
        "execution_status": "blueprint_only"
    }

func validate_change(spec: Dictionary) -> Dictionary:
    if not bool(spec.get("valid", false)):
        return {"approved": false, "reason": "Terrain blueprint is invalid."}
    var centre: Variant = spec.get("centre", Vector2.ZERO)
    if not centre is Vector2:
        return {"approved": false, "reason": "Terrain centre is invalid."}
    var radius := float(spec.get("radius", 0.0))
    var height_delta := float(spec.get("height_delta", 0.0))
    if radius <= 0.0 or radius > MAX_RADIUS or absf(height_delta) > MAX_HEIGHT_DELTA:
        return {"approved": false, "reason": "Terrain change exceeds hard limits."}
    if not bool(spec.get("preserve_roads", false)) or not bool(spec.get("preserve_rivers", false)) or not bool(spec.get("reversible", false)):
        return {"approved": false, "reason": "Required preservation or rollback flags are missing."}
    return {"approved": true, "reason": "Bounded reversible terrain blueprint passed preflight."}
