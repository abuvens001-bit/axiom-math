extends RefCounted
class_name CardinalActionGate
# Validates proposed admin actions. It never executes them.
const MAX_SPAWNS_PER_PLAN := 24
const MAX_LOCATION_RADIUS := 12000.0
const ALLOWED_TYPES := ["start_event", "spawn_boss", "spawn_npc", "create_location", "modify_terrain"]

static func validate(action: Dictionary, snapshot: Dictionary, policy: Dictionary) -> Dictionary:
    var kind := str(action.get("type", ""))
    if not ALLOWED_TYPES.has(kind):
        return _deny("Action type is not permitted.")
    if bool(action.get("controls_npc_mind", false)) or bool(action.get("changes_state_governance", false)):
        return _deny("CARDINAL cannot control NPC minds or govern states.")
    if kind == "spawn_boss" and not bool(policy.get("allow_major_threat", false)):
        return _deny("Current world readiness does not permit a major threat.")
    var count := int(action.get("count", 1))
    if count < 1 or count > MAX_SPAWNS_PER_PLAN:
        return _deny("Spawn count is outside the safe limit.")
    if action.has("position"):
        var position: Variant = action["position"]
        if not (position is Vector3) or Vector2(position.x, position.z).length() > MAX_LOCATION_RADIUS:
            return _deny("Position is invalid or outside the managed world.")
    if kind == "modify_terrain":
        var radius := float(action.get("radius", 0.0))
        if radius <= 0.0 or radius > 80.0:
            return _deny("Terrain edits must be local and bounded.")
    if kind == "create_location" and float(action.get("radius", 0.0)) > 250.0:
        return _deny("Generated locations exceed the allowed footprint.")
    return {"approved": true, "reason": "Validated; execution requires the world adapter."}

static func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
