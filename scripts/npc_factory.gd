extends RefCounted
class_name NpcFactory

const UNIT_SCRIPT = preload("res://scripts/unit.gd")
const BRAIN_SCRIPT = preload("res://scripts/npc_brain.gd")

# Creates every role through the same embodied Unit implementation.
# Profile keys: role, npc_id, position; optional: leader, family_role.
static func spawn(parent: Node3D, profile: Dictionary) -> CharacterBody3D:
    if parent == null or not is_instance_valid(parent):
        push_warning("NpcFactory: a valid parent Node3D is required.")
        return null

    var role := str(profile.get("role", "")).strip_edges()
    if role.is_empty() or not BRAIN_SCRIPT.PROFILES.has(role):
        push_warning("NpcFactory: unknown NPC role '%s'." % role)
        return null

    var unique_id := str(profile.get("npc_id", "")).strip_edges()
    if unique_id.is_empty():
        push_warning("NpcFactory: npc_id must not be empty.")
        return null

    var spawn_position: Variant = profile.get("position")
    if not spawn_position is Vector3:
        push_warning("NpcFactory: position must be a Vector3.")
        return null

    var leader_value: Variant = profile.get("leader")
    if leader_value != null and not leader_value is Node3D:
        push_warning("NpcFactory: leader must be a Node3D or null.")
        return null

    for child in parent.get_children():
        if child.is_in_group("units") and str(child.get("npc_id")) == unique_id:
            push_warning("NpcFactory: duplicate NPC id '%s'." % unique_id)
            return null

    var npc := UNIT_SCRIPT.new() as CharacterBody3D
    if npc == null:
        push_error("NpcFactory: Unit scene script did not create a CharacterBody3D.")
        return null

    npc.position = spawn_position
    parent.add_child(npc)
    npc.call(
        "configure_npc",
        role,
        leader_value,
        {},
        unique_id,
        str(profile.get("family_role", "villager"))
    )
    return npc
