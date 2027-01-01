extends RefCounted
class_name CardinalWorldAdmin
# Narrow administrative dispatcher. Only concrete, tested adapters may mutate the world.
const Gate = preload("res://scripts/cardinal/cardinal_action_gate.gd")
const Safety = preload("res://scripts/cardinal/cardinal_safety_core.gd")
const EntityFactory = preload("res://scripts/cardinal/cardinal_entity_factory.gd")
const SettlementFactory = preload("res://scripts/cardinal/cardinal_settlement_factory.gd")

var entity_factory = EntityFactory.new()
var settlement_factory = SettlementFactory.new()
var safety_core = Safety.new()

func execute(world: Node3D, action: Dictionary, snapshot: Dictionary, policy: Dictionary) -> Dictionary:
    if not is_instance_valid(world):
        return _deny("World is unavailable.")
    var gate_result: Dictionary = Gate.validate(action, snapshot, policy)
    if not bool(gate_result.get("approved", false)):
        return _deny(str(gate_result.get("reason", "Action gate rejected the request.")))
    var safety_result: Dictionary = safety_core.preflight(action, snapshot, gate_result)
    if not bool(safety_result.get("approved", false)):
        return _deny(str(safety_result.get("reason", "Safety core rejected the request.")))
    var kind := str(action.get("type", ""))
    var raw_specification: Variant = action.get("specification", {})
    if not raw_specification is Dictionary:
        return _deny("Action specification must be a structured dictionary.")
    var specification: Dictionary = raw_specification
    match kind:
        "spawn_npc":
            return entity_factory.spawn_npc(world, specification, gate_result, safety_result)
        "create_location":
            return settlement_factory.create_settlement(world, specification, gate_result, safety_result)
        "start_event":
            return {"approved": false, "status": "adapter_pending", "reason": "Live event effects are not connected yet."}
        "spawn_boss":
            return {"approved": false, "status": "adapter_pending", "reason": "Boss scene and combat factory are not connected yet."}
        "modify_terrain":
            return {"approved": false, "status": "adapter_pending", "reason": "Live terrain mutation and rollback adapter are not connected yet."}
        _:
            return _deny("Administrative action is not allow-listed.")

func rollback_action(world: Node3D, action_type: String, entity_id: String) -> Dictionary:
    if not is_instance_valid(world):
        return _deny("World is unavailable.")
    if action_type == "spawn_npc":
        return {"approved": entity_factory.rollback_spawn(world, entity_id), "action": action_type, "entity_id": entity_id}
    if action_type == "create_location":
        var removed := settlement_factory.rollback_settlement(world, entity_id)
        return {"approved": removed > 0, "action": action_type, "entity_id": entity_id, "buildings_removed": removed}
    return _deny("No rollback adapter is available for this action type.")

func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
