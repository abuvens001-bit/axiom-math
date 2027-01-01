extends RefCounted
class_name CardinalEntityDesigner
# Designs NPC creation requests; spawned NPCs retain the existing independent NpcBrain.
const Brain = preload("res://scripts/npc_brain.gd")
const ALLOWED_ROLES := ["village_family", "common_knight", "elite_commander"]

func design(role: String, seed_value: int, position: Vector3, context: String = "world_population") -> Dictionary:
    if role not in ALLOWED_ROLES or not Brain.PROFILES.has(role):
        return {"valid": false, "reason": "NPC role is not supported by the existing NEXORA brain system."}
    if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
        return {"valid": false, "reason": "Spawn position contains invalid coordinates."}
    var identity_seed := absi(seed_value)
    var unique_id := "cardinal_npc_%s_%d" % [role, identity_seed % 100000000]
    var family_role := "villager"
    if role == "elite_commander":
        family_role = "commander"
    elif role == "common_knight":
        family_role = "guard"
    return {
        "valid": true,
        "npc_id": unique_id,
        "role": role,
        "family_role": family_role,
        "position": position,
        "context": context,
        "personality_seed": identity_seed,
        "autonomous_brain": true,
        "cardinal_mind_control": false,
        "factory_status": "request_only"
    }
