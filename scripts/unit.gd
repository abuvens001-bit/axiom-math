extends CharacterBody3D

const BRAIN_SCRIPT = preload("res://scripts/npc_brain.gd")

var destination := Vector3.ZERO
var has_destination := false
var selected := false
var speed := 4.0
var body_mesh: MeshInstance3D
var selection_ring: MeshInstance3D
var brain
var npc_role := "common_knight"
var npc_id := "npc"
var commander: Node3D
var home_position := Vector3.ZERO
var family_home_position := Vector3.ZERO
var family_role := "villager"
var pending_learning_state := ""
var pending_learning_action := ""
var think_clock := 0.0
var patrol_index := 0
var patrol_offsets := [Vector3(5, 0, 0), Vector3(5, 0, 5), Vector3(0, 0, 5), Vector3.ZERO]

func _ready() -> void:
    add_to_group("units")
    brain = BRAIN_SCRIPT.new(npc_role)
    home_position = global_position

    var collider := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.48
    shape.height = 1.5
    collider.shape = shape
    collider.position.y = 0.8
    add_child(collider)

    body_mesh = MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.5
    body_mesh.mesh = capsule
    body_mesh.position.y = 0.8
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.24, 0.34, 0.72)
    body_mesh.material_override = mat
    add_child(body_mesh)

    selection_ring = MeshInstance3D.new()
    var ring := TorusMesh.new()
    ring.inner_radius = 0.55
    ring.outer_radius = 0.68
    selection_ring.mesh = ring
    selection_ring.position.y = 0.08
    var ring_mat := StandardMaterial3D.new()
    ring_mat.albedo_color = Color(0.95, 0.82, 0.18)
    ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    selection_ring.material_override = ring_mat
    selection_ring.visible = false
    add_child(selection_ring)

func configure_npc(role: String, leader: Node3D = null, training_result: Dictionary = {}, unique_id: String = "npc", kinship_role: String = "villager") -> void:
    npc_role = role
    npc_id = unique_id
    family_role = kinship_role
    commander = leader
    brain = BRAIN_SCRIPT.new(npc_role, npc_id)
    brain.set_identity(npc_id)
    if role == "elite_commander":
        speed = 3.6
        if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
            (body_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.72, 0.52, 0.18)
    else:
        speed = 4.0
        if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
            (body_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.24, 0.34, 0.72)

func _physics_process(delta: float) -> void:
    think_clock += delta
    if think_clock >= 1.5 and not has_destination:
        think_clock = 0.0
        _think()

    if has_destination:
        var target := Vector3(destination.x, global_position.y, destination.z)
        var offset := target - global_position
        if offset.length() > 0.15:
            velocity = offset.normalized() * speed
            move_and_slide()
            rotation.y = atan2(-offset.x, -offset.z)
        else:
            velocity = Vector3.ZERO
            has_destination = false
            if brain != null:
                if not pending_learning_action.is_empty():
                    brain.observe_gameplay(pending_learning_state, pending_learning_action, 1.0, pending_learning_state)
                    pending_learning_state = ""
                    pending_learning_action = ""
                else:
                    brain.observe_gameplay("moving_to_destination", "reached_destination", 1.0, "destination_reached")
    else:
        velocity = Vector3.ZERO

func _think() -> void:
    if brain == null:
        return
    var context := {}
    if npc_role == "village_family":
        var village_world := get_tree().get_first_node_in_group("village_world")
        if village_world != null:
            context = village_world.call("get_village_context")
        var family_state := str(context.get("event", "daily_routine"))
        var family_decision: Dictionary = brain.decide(context)
        var family_action := str(family_decision["action"])
        var learned_action: String = brain.choose_gameplay_action(
            family_state,
            ["return_home", "help_neighbor", "seek_shelter", "regroup_family", "gather_food"],
            family_action
        )
        if family_state == "daily_routine" and float(brain.gameplay_q.get(family_state + "|" + learned_action, 0.0)) > 0.05:
            family_action = learned_action
        var family_targets := {
            "return_home": home_position,
            "help_neighbor": home_position + Vector3(3.0, 0.0, 1.0),
            "seek_shelter": home_position + Vector3(-2.0, 0.0, -2.0),
            "regroup_family": family_home_position if family_home_position != Vector3.ZERO else home_position,
            "gather_food": home_position + Vector3(2.0, 0.0, -3.0)
        }
        var target: Vector3 = family_targets.get(family_action, home_position)
        pending_learning_state = family_state
        pending_learning_action = family_action
        _set_ai_destination(target)
        return
    if npc_role == "elite_commander":
        context["squad_morale"] = brain.morale
        context["squad_spread"] = _squad_is_spread()
        context["supplies_low"] = false
        var decision: Dictionary = brain.decide(context)
        match decision["action"]:
            "regroup_squad", "rally_squad":
                _issue_guard_order()
            "return_to_camp":
                _set_ai_destination(home_position)
            _:
                _patrol_next_point()
    else:
        if commander != null and is_instance_valid(commander):
            context["commander_visible"] = true
            context["commander_distance"] = global_position.distance_to(commander.global_position)
        var decision: Dictionary = brain.decide(context)
        if decision["action"] == "follow_commander" and commander != null and is_instance_valid(commander):
            var follow_point := commander.global_position + Vector3(2.0, 0.0, 2.0)
            _set_ai_destination(follow_point)

func _squad_is_spread() -> bool:
    for unit in get_tree().get_nodes_in_group("units"):
        if unit == self or not is_instance_valid(unit):
            continue
        if unit.get("commander") == self and global_position.distance_to(unit.global_position) > 9.0:
            return true
    return false

func _issue_guard_order() -> void:
    for unit in get_tree().get_nodes_in_group("units"):
        if unit != self and is_instance_valid(unit) and unit.get("commander") == self:
            unit.set_destination(global_position + Vector3(2.0, 0.0, 2.0))

func _patrol_next_point() -> void:
    var offset: Vector3 = patrol_offsets[patrol_index]
    patrol_index = (patrol_index + 1) % patrol_offsets.size()
    _set_ai_destination(home_position + offset)
    brain.record_experience("patrol_selected", {"waypoint": patrol_index})

func _set_ai_destination(point: Vector3) -> void:
    destination = point
    has_destination = true

func set_destination(point: Vector3) -> void:
    pending_learning_state = ""
    pending_learning_action = ""
    destination = point
    has_destination = true
    if brain != null:
        brain.remember("last_order", {"type": "move", "position": point})

func set_selected(value: bool) -> void:
    selected = value
    selection_ring.visible = value
