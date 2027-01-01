extends RefCounted
class_name CardinalSettlementFactory
# Uses existing Building and world-placement systems to instantiate a validated settlement.
const BuildingScript = preload("res://scripts/building.gd")
const Economy = preload("res://scripts/economy.gd")
const Layout = preload("res://scripts/world_layout.gd")
const MAX_BUILDINGS_PER_SETTLEMENT := 18
const MIN_BUILDINGS_PER_SETTLEMENT := 6
const CITY_PLAN := ["house", "house", "market", "warehouse", "school", "barracks", "watchtower", "church", "fort", "house", "market", "warehouse", "watchtower", "house", "school", "house", "fort", "market"]
const VILLAGE_PLAN := ["house", "house", "farm", "market", "warehouse", "watchtower", "house", "school", "sawmill", "house"]

func create_settlement(world: Node3D, blueprint: Dictionary, gate_result: Dictionary, safety_result: Dictionary) -> Dictionary:
    if not is_instance_valid(world):
        return _deny("A valid world node is required.")
    if not bool(gate_result.get("approved", false)) or not bool(safety_result.get("approved", false)):
        return _deny("Both action-gate and safety-core approvals are required.")
    if not bool(blueprint.get("valid", false)):
        return _deny("Settlement blueprint is invalid.")
    var settlement_kind := str(blueprint.get("kind", ""))
    if settlement_kind not in ["city", "village", "outpost"]:
        return _deny("Settlement type is not supported.")
    for method_name in ["placement_problem", "_height_at", "_terrain_at", "_add_player_building", "_assign_households", "_update_hud", "_save_world_state"]:
        if not world.has_method(method_name):
            return _deny("World is missing required building adapter: " + method_name)
    var centre: Variant = blueprint.get("position", Vector2.ZERO)
    if not centre is Vector2:
        return _deny("Settlement centre is invalid.")
    var count := clampi(int(blueprint.get("building_slots", 8)), MIN_BUILDINGS_PER_SETTLEMENT, MAX_BUILDINGS_PER_SETTLEMENT)
    var plan: Array = CITY_PLAN if settlement_kind == "city" else VILLAGE_PLAN
    var placements: Array[Dictionary] = []
    var planned_points: Array[Vector2] = []
    var seed_value := int(blueprint.get("theme_seed", 1))
    for i in range(count):
        var kind := str(plan[i % plan.size()])
        var ring := 7.0 + float(i / 8) * 7.0
        var angle := float(i) * 2.399963229728653
        var spot := centre + Vector2.from_angle(angle) * ring
        var point := Vector3(spot.x, 0.0, spot.y)
        var problem := str(world.call("placement_problem", point, kind))
        if not problem.is_empty():
            continue
        var overlaps := planned_points.any(func(other): return other.distance_to(spot) < 6.0)
        if overlaps:
            continue
        planned_points.append(spot)
        placements.append({"kind": kind, "position": spot, "seed": seed_value + i})
    if placements.size() < MIN_BUILDINGS_PER_SETTLEMENT:
        return _deny("Too few safe building sites were found; no buildings were created.")
    var created: Array[Node3D] = []
    for item in placements:
        var kind := str(item["kind"])
        var info: Dictionary = Economy.KINDS[kind]
        var spot: Vector2 = item["position"]
        var height := float(world.call("_height_at", spot.x, spot.y))
        for dx in [-2.0, 2.0]:
            for dz in [-2.0, 2.0]:
                height = maxf(height, float(world.call("_height_at", spot.x + dx, spot.y + dz)))
        var building = BuildingScript.new()
        if building == null:
            for made in created:
                if is_instance_valid(made):
                    world.remove_child(made)
                    made.queue_free()
            return _deny("Building factory failed; partial settlement was rolled back.")
        building.building_name = str(info["building"])
        building.model_id = str(info.get("model", ""))
        building.terrain_type = str(world.call("_terrain_at", Vector3(spot.x, height, spot.y)))
        building.variant_seed = int(item["seed"])
        building.position = Vector3(spot.x, height, spot.y)
        building.rotation.y = Layout.facing_point(spot)
        if building.model_id.is_empty():
            building.rotation.y += PI
        building.set_meta("player_built", true)
        building.set_meta("cardinal_created", true)
        building.set_meta("cardinal_settlement_id", str(blueprint.get("id", "cardinal_settlement")))
        building.set_meta("kind", kind)
        world.call("_add_player_building", building)
        created.append(building)
    world.call("_assign_households")
    world.call("_update_hud")
    world.call("_save_world_state")
    return {"approved": true, "settlement_kind": settlement_kind, "buildings_created": created.size(),
        "building_nodes": created, "persistent": true}

func rollback_settlement(world: Node3D, settlement_id: String) -> int:
    if not is_instance_valid(world) or settlement_id.is_empty():
        return 0
    var buildings: Variant = world.get("buildings")
    if not buildings is Array:
        return 0
    var removed := 0
    for building in buildings.duplicate():
        if is_instance_valid(building) and bool(building.get_meta("cardinal_created", false)) and str(building.get_meta("cardinal_settlement_id", "")) == settlement_id:
            buildings.erase(building)
            if building.get_parent() == world:
                world.remove_child(building)
            building.queue_free()
            removed += 1
    world.set("buildings", buildings)
    world.call("_assign_households")
    world.call("_update_hud")
    world.call("_save_world_state")
    return removed

func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
