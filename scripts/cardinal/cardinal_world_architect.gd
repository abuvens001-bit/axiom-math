extends RefCounted
class_name CardinalWorldArchitect
# Creates safe location blueprints using the existing NEXORA world layout constraints.
const Layout = preload("res://scripts/world_layout.gd")
const WORLD_HALF_SIZE := 128.0
const MAX_ATTEMPTS := 32

func propose_location(snapshot: Dictionary, seed_value: int, kind: String = "ruin") -> Dictionary:
    var allowed := ["ruin", "dungeon", "watchtower", "outpost", "village", "city"]
    if kind not in allowed:
        return {"valid": false, "reason": "Location type is not supported."}
    var rng := RandomNumberGenerator.new()
    rng.seed = absi(seed_value)
    var occupied: Array = snapshot.get("building_positions", [])
    var centre := Vector2.ZERO
    for attempt in range(MAX_ATTEMPTS):
        var angle := rng.randf_range(0.0, TAU)
        var distance := rng.randf_range(42.0, 108.0)
        var candidate := centre + Vector2.from_angle(angle) * distance
        if not _valid_site(candidate, occupied, kind):
            continue
        return {
            "valid": true,
            "id": "cardinal_location_%s_%d" % [kind, absi(seed_value) % 100000],
            "kind": kind,
            "position": candidate,
            "footprint_radius": 30.0 if kind == "city" else (12.0 if kind in ["village", "outpost"] else 7.0),
            "building_slots": rng.randi_range(24, 36) if kind == "city" else (rng.randi_range(8, 14) if kind == "village" else 0),
            "districts": ["residential", "market", "craft", "defence"] if kind == "city" else [],
            "theme_seed": rng.randi(),
            "building_style": _style_for(kind, rng),
            "access": {"requires_path": true, "avoid_river_crossing": true, "must_be_reachable": true},
            "validation": {"inside_world": true, "clear_of_river": true, "clear_of_roads": true, "clear_of_existing_buildings": true},
            "execution_status": "blueprint_only"
        }
    return {"valid": false, "reason": "No safe site found within bounded search."}

func validate_location(spec: Dictionary, snapshot: Dictionary) -> Dictionary:
    if not bool(spec.get("valid", false)):
        return {"approved": false, "reason": "Location blueprint is invalid."}
    var position: Variant = spec.get("position", Vector2.ZERO)
    if not position is Vector2:
        return {"approved": false, "reason": "Location coordinates are invalid."}
    if absf(position.x) > WORLD_HALF_SIZE or absf(position.y) > WORLD_HALF_SIZE:
        return {"approved": false, "reason": "Location is outside the world boundary."}
    if not _valid_site(position, snapshot.get("building_positions", []), str(spec.get("kind", "ruin"))):
        return {"approved": false, "reason": "Location conflicts with terrain or existing structures."}
    return {"approved": true, "reason": "Site passed layout validation; runtime generation is still required."}

func _valid_site(point: Vector2, occupied: Array, kind: String) -> bool:
    if absf(point.x) > WORLD_HALF_SIZE - 14.0 or absf(point.y) > WORLD_HALF_SIZE - 14.0:
        return false
    if Layout.river_distance(point) < (14.0 if kind == "city" else (10.0 if kind in ["village", "outpost"] else 7.0)):
        return false
    var road_clearance := Layout.road_distance(point)
    if kind == "city":
        if road_clearance < 4.0 or road_clearance > 28.0:
            return false
    elif road_clearance < (5.0 if kind == "village" else 3.0):
        return false
    for item in occupied:
        var other := Vector2.ZERO
        if item is Vector2:
            other = item
        elif item is Vector3:
            other = Vector2(item.x, item.z)
        else:
            continue
        if point.distance_to(other) < (38.0 if kind == "city" else (18.0 if kind == "village" else 10.0)):
            return false
    return true

func _style_for(kind: String, rng: RandomNumberGenerator) -> String:
    var styles := {
        "ruin": ["overgrown_stone", "burned_keep", "buried_temple"],
        "dungeon": ["sealed_catacomb", "deep_mine", "ancient_vault"],
        "watchtower": ["border_watch", "hill_beacon", "forest_guard"],
        "outpost": ["frontier_camp", "river_trade_post", "ridge_fort"],
        "village": ["timber_hamlet", "stone_settlement", "forest_village"],
        "city": ["walled_medieval_city", "riverless_hill_city", "stone_capital"]
    }
    var choices: Array = styles[kind]
    return str(choices[rng.randi_range(0, choices.size() - 1)])
