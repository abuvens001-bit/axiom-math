extends RefCounted
class_name CardinalWorldObserver
# Read-only adapter for existing NEXORA simulation objects. It never mutates them.
const ECONOMY = preload("res://scripts/economy.gd")

func capture(world: Node) -> Dictionary:
    if not is_instance_valid(world):
        return {"valid": false, "reason": "World node is unavailable."}
    var buildings: Array = _array_property(world, "buildings")
    var units: Array = _array_property(world, "units")
    var military = _property(world, "military")
    var realm = _property(world, "realm")
    var research = _property(world, "research")
    var stock := {
        "gold": int(_property(world, "gold", 0)),
        "wood": int(_property(world, "wood", 0)),
        "food": int(_property(world, "food", 0)),
        "stone": int(_property(world, "stone", 0))
    }
    var counts := {"watchtower": 0, "wall": 0, "gate": 0, "fort": 0, "barracks": 0, "school": 0}
    var building_positions: Array[Vector3] = []
    for building in buildings:
        if not is_instance_valid(building):
            continue
        var kind := ECONOMY.kind_of(building)
        building_positions.append(building.position)
        if counts.has(kind):
            counts[kind] += 1
    var soldiers: Array = []
    if is_instance_valid(military) and military.has_method("soldiers"):
        soldiers = military.call("soldiers", 0)
    var military_power := 0.0
    for soldier in soldiers:
        if is_instance_valid(soldier):
            military_power += maxf(0.0, float(_property(soldier, "health", 0.0))) / 100.0
            military_power += clampf(float(_property(soldier, "morale", 0.5)), 0.0, 1.0) * 0.25
    var defence_power := float(counts["watchtower"]) * 1.5 + float(counts["wall"]) * 0.25 + float(counts["gate"]) * 0.5 + float(counts["fort"]) * 2.5
    var residents := maxi(5, int(_property(world, "newcomers", 0)) + 5)
    var daily_food_need := maxi(1, int(ceil(float(residents) * 0.5)))
    var food_days := float(stock["food"]) / float(daily_food_need)
    var states: Array = []
    if is_instance_valid(realm):
        var raw_states: Variant = _property(realm, "states", [])
        if raw_states is Array:
            states = raw_states.duplicate(true)
    var research_done: Array = []
    if is_instance_valid(research):
        var raw_done: Variant = _property(research, "done", [])
        if raw_done is Array:
            research_done = raw_done.duplicate()
    var stability := 0.65
    if food_days < 3.0:
        stability -= 0.25
    if residents <= 5:
        stability -= 0.05
    var active_players := 1
    if world.get_tree() != null and world.get_tree().get_multiplayer() != null:
        active_players += world.get_tree().get_multiplayer().get_peers().size()
    return {
        "valid": true,
        "world_tick": int(_property(realm, "ticks", 0)),
        "world_time_minutes": float(_property(world, "village_time_minutes", 360.0)),
        "population": residents,
        "active_players": active_players,
        "buildings": buildings.size(),
        "building_positions": building_positions,
        "soldiers": soldiers.size(),
        "military_power": military_power,
        "defence_power": defence_power,
        "defence_counts": counts,
        "stock": stock,
        "food_days": food_days,
        "stability": clampf(stability, 0.0, 1.0),
        "recent_losses_ratio": 0.0,
        "active_major_threats": int(world.get_meta("cardinal_active_major_threats", 0)),
        "rival_states": states,
        "research_done": research_done,
        "world_position": Vector3.ZERO,
        "telemetry_quality": "partial"
    }

func _property(object: Object, property_name: String, fallback: Variant = null) -> Variant:
    if not is_instance_valid(object):
        return fallback
    for info in object.get_property_list():
        if str(info.get("name", "")) == property_name:
            var value: Variant = object.get(property_name)
            return fallback if value == null else value
    return fallback

func _array_property(object: Object, property_name: String) -> Array:
    var value: Variant = _property(object, property_name, [])
    return value if value is Array else []
