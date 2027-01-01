extends RefCounted
class_name CardinalEntityFactory
# Narrow adapter to the existing NpcFactory. Requires two independent approvals.
const NpcFactory = preload("res://scripts/npc_factory.gd")
const Brain = preload("res://scripts/npc_brain.gd")
const WORLD_HALF_SIZE := 128.0

func spawn_npc(world: Node3D, spec: Dictionary, gate_result: Dictionary, safety_result: Dictionary) -> Dictionary:
    if not is_instance_valid(world):
        return _deny("A valid world node is required.")
    if not bool(gate_result.get("approved", false)) or not bool(safety_result.get("approved", false)):
        return _deny("Both action-gate and safety-core approvals are required.")
    if not bool(spec.get("valid", false)):
        return _deny("NPC specification is invalid.")
    var role := str(spec.get("role", ""))
    var npc_id := str(spec.get("npc_id", ""))
    var position: Variant = spec.get("position", Vector3.ZERO)
    if not Brain.PROFILES.has(role) or npc_id.is_empty() or not position is Vector3:
        return _deny("NPC identity, role or position is invalid.")
    if absf(position.x) > WORLD_HALF_SIZE or absf(position.z) > WORLD_HALF_SIZE:
        return _deny("NPC spawn position is outside the world boundary.")
    if not world.has_method("_open_spot") or not world.has_method("_height_at") or not _has_property(world, "units"):
        return _deny("World does not expose the validated spawn-location and unit-registration adapters.")
    var existing_units: Variant = world.get("units")
    if not existing_units is Array:
        return _deny("World unit registry is not an array.")
    var open_position: Vector3 = world.call("_open_spot", Vector2(position.x, position.z))
    open_position.y = float(world.call("_height_at", open_position.x, open_position.z))
    var profile := {
        "role": role,
        "npc_id": npc_id,
        "position": open_position,
        "family_role": str(spec.get("family_role", "villager"))
    }
    var npc = NpcFactory.spawn(world, profile)
    if npc == null:
        return _deny("Existing NpcFactory rejected the creation request.")
    var units: Variant = world.get("units")
    if not units.has(npc):
        units.append(npc)
        world.set("units", units)
    return {"approved": true, "npc_id": npc_id, "node": npc, "mind_control": false}

func rollback_spawn(world: Node3D, npc_id: String) -> bool:
    if not is_instance_valid(world) or npc_id.is_empty():
        return false
    var units: Variant = world.get("units") if _has_property(world, "units") else []
    if not units is Array:
        return false
    for npc in units.duplicate():
        if is_instance_valid(npc) and str(npc.get("npc_id")) == npc_id:
            units.erase(npc)
            world.set("units", units)
            if npc.get_parent() == world:
                world.remove_child(npc)
            npc.queue_free()
            return true
    return false

func _has_property(object: Object, property_name: String) -> bool:
    for info in object.get_property_list():
        if str(info.get("name", "")) == property_name:
            return true
    return false

func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
