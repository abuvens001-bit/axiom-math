extends CharacterBody3D

const BRAIN_SCRIPT = preload("res://scripts/npc_brain.gd")
const HUMANOID_BODY_PATH := "res://assets/3d/base/man_base_character_rigged.glb"

var destination := Vector3.ZERO
var has_destination := false
var selected := false
var speed := 4.0
var body_mesh: MeshInstance3D
var character_body: Node3D
var character_animation_player: AnimationPlayer
var walk_animation := ""
var selection_ring: MeshInstance3D
var brain
var npc_role := "common_knight"
var npc_id := "npc"
var commander: Node3D
var home_position := Vector3.ZERO
var family_home_position := Vector3.ZERO
var family_role := "villager"
var current_activity := "idle"
var current_activity_action := ""
var current_poi_id := ""
var current_schedule_key := ""
var activity_elapsed_seconds := 0.0
var pending_learning_state := ""
var pending_learning_action := ""
var think_clock := 0.0
var patrol_index := 0
var patrol_offsets := [Vector3(5, 0, 0), Vector3(5, 0, 5), Vector3(0, 0, 5), Vector3.ZERO]
const NAV_RAY_LENGTH := 2.6
const NAV_SIDE_ANGLE := 1.2
const NAV_REWARD_INTERVAL := 0.5
var navigation_stuck_clock := 0.0
var navigation_reward_clock := 0.0
var last_goal_distance := INF
var last_navigation_state := "clear"
var last_navigation_action := "forward"
var last_progress_position := Vector3.ZERO
var runtime_save_clock := 0.0
var dialogue_label: Label3D
var dialogue_remaining := 0.0
var conversation_pause_remaining := 0.0
const DIALOGUE_DURATION := 4.2
const RUNTIME_SAVE_INTERVAL := 2.5
# House doorways are about 0.9 m clear, so the body must be narrower than that.
const BODY_RADIUS := 0.3

func _ready() -> void:
    add_to_group("units")
    brain = BRAIN_SCRIPT.new(npc_role)
    home_position = global_position
    up_direction = Vector3.UP
    floor_max_angle = deg_to_rad(48.0)
    floor_snap_length = 0.3
    last_progress_position = global_position

    var collider := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = BODY_RADIUS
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
    _attach_humanoid_body()
    dialogue_label = Label3D.new()
    dialogue_label.name = "DialogueBubble"
    dialogue_label.position = Vector3(0.0, 2.35, 0.0)
    dialogue_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    dialogue_label.no_depth_test = true
    dialogue_label.font_size = 30
    dialogue_label.outline_size = 8
    dialogue_label.pixel_size = 0.004
    dialogue_label.width = 440.0
    dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue_label.modulate = Color(1.0, 0.97, 0.82, 1.0)
    dialogue_label.visible = false
    add_child(dialogue_label)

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


func face_towards(target: Vector3) -> void:
    var flat_target := Vector3(target.x, global_position.y, target.z)
    if global_position.distance_squared_to(flat_target) <= 0.0001:
        return
    look_at(flat_target, Vector3.UP)

func pause_for_conversation(duration: float) -> void:
    conversation_pause_remaining = maxf(conversation_pause_remaining, maxf(duration, 0.0))

func end_conversation_pause() -> void:
    conversation_pause_remaining = 0.0

func show_dialogue_line(line: String) -> void:
    if dialogue_label == null or line.strip_edges().is_empty():
        return
    dialogue_label.text = line
    dialogue_label.visible = true
    dialogue_remaining = DIALOGUE_DURATION

func _attach_humanoid_body() -> void:
    # The same rigged humanoid body is shared by NPC archetypes; each keeps its own brain and memory.
    if not ResourceLoader.exists(HUMANOID_BODY_PATH):
        return
    var packed := load(HUMANOID_BODY_PATH) as PackedScene
    if packed == null:
        push_warning("Rigged humanoid body could not be loaded: " + HUMANOID_BODY_PATH)
        return
    var instance := packed.instantiate()
    if not instance is Node3D:
        instance.queue_free()
        push_warning("Rigged humanoid root must be Node3D.")
        return
    character_body = instance as Node3D
    character_body.name = "HumanoidVisual"
    _remove_empty_mesh_nodes(character_body)
    var bounds := _get_model_bounds(character_body)
    if bounds.size.y <= 0.001:
        character_body.queue_free()
        character_body = null
        push_warning("Rigged humanoid has no measurable mesh bounds; keeping capsule fallback.")
        return

    # Skinned GLBs must keep their authored armature scale. Mesh AABBs describe
    # undeformed vertex data and can be much smaller than the final skeletal pose.
    var has_skinned_mesh := false
    for node in character_body.find_children("*", "MeshInstance3D", true, false):
        if (node as MeshInstance3D).skin != null:
            has_skinned_mesh = true
            break
    if has_skinned_mesh:
        character_body.scale = Vector3.ONE
        character_body.position = Vector3.ZERO
    else:
        var target_height := 1.85
        var factor := target_height / bounds.size.y
        character_body.scale = Vector3.ONE * factor
        character_body.position = Vector3(0.0, -bounds.position.y * factor, 0.0)
    add_child(character_body)
    body_mesh.visible = false
    var players := character_body.find_children("*", "AnimationPlayer", true, false)
    if not players.is_empty():
        character_animation_player = players[0] as AnimationPlayer
        for clip in character_animation_player.get_animation_list():
            if clip.to_lower().contains("walk"):
                walk_animation = clip
                break


func _remove_empty_mesh_nodes(root: Node3D) -> void:
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            var parent := mesh_instance.get_parent()
            if parent != null:
                parent.remove_child(mesh_instance)
            mesh_instance.free()

func _get_model_bounds(root: Node3D) -> AABB:
    var result := AABB()
    var found := false
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var relative_transform := _relative_transform(root, mesh_instance)
        var transformed := relative_transform * mesh_instance.mesh.get_aabb()
        if not found:
            result = transformed
            found = true
        else:
            result = result.merge(transformed)
    return result

func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
    var chain: Array[Node3D] = []
    var current: Node = node
    while current != null and current != root:
        if current is Node3D:
            chain.append(current as Node3D)
        current = current.get_parent()
    var relative := Transform3D.IDENTITY
    for index in range(chain.size() - 1, -1, -1):
        relative = relative * chain[index].transform
    return relative


func _update_body_animation(moving: bool) -> void:
    if character_animation_player == null or walk_animation.is_empty():
        return
    if moving:
        if character_animation_player.current_animation != walk_animation:
            character_animation_player.play(walk_animation)
    elif character_animation_player.is_playing():
        character_animation_player.stop()
        character_animation_player.seek(0.0, true)


func configure_npc(role: String, leader: Node3D = null, training_result: Dictionary = {}, unique_id: String = "npc", kinship_role: String = "villager") -> void:
    npc_role = role
    npc_id = unique_id
    family_role = kinship_role
    commander = leader
    brain = BRAIN_SCRIPT.new(npc_role, npc_id)
    brain.set_identity(npc_id)
    _restore_runtime_state(brain.get_runtime_state())
    if role == "elite_commander":
        speed = 3.6
        if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
            (body_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.72, 0.52, 0.18)
    else:
        speed = 4.0
        if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
            (body_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.24, 0.34, 0.72)

func _physics_process(delta: float) -> void:
    if dialogue_remaining > 0.0:
        dialogue_remaining = maxf(0.0, dialogue_remaining - delta)
        if dialogue_remaining <= 0.0 and dialogue_label != null:
            dialogue_label.visible = false
    if brain != null:
        brain.advance_needs(delta, has_destination)
    runtime_save_clock += delta
    if runtime_save_clock >= RUNTIME_SAVE_INTERVAL:
        runtime_save_clock = 0.0
        _save_runtime_state()
    if conversation_pause_remaining > 0.0:
        conversation_pause_remaining = maxf(0.0, conversation_pause_remaining - delta)
        velocity.x = 0.0
        velocity.z = 0.0
        if not is_on_floor():
            velocity.y -= 9.8 * delta
        elif velocity.y < 0.0:
            velocity.y = 0.0
        move_and_slide()
        _update_body_animation(false)
        return
    think_clock += delta
    if think_clock >= 1.5:
        think_clock = 0.0
        _think()

    if not is_on_floor():
        velocity.y -= 9.8 * delta
    elif velocity.y < 0.0:
        velocity.y = 0.0

    if not has_destination:
        velocity.x = move_toward(velocity.x, 0.0, speed * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, speed * 5.0 * delta)
        move_and_slide()
        _update_body_animation(Vector2(velocity.x, velocity.z).length() > 0.15)
        _tick_daily_activity(delta)
        return

    var to_goal := Vector3(destination.x - global_position.x, 0.0, destination.z - global_position.z)
    var goal_distance := to_goal.length()
    if goal_distance <= 0.22:
        velocity.x = 0.0
        velocity.z = 0.0
        move_and_slide()
        _update_body_animation(false)
        has_destination = false
        navigation_stuck_clock = 0.0
        navigation_reward_clock = 0.0
        if brain != null:
            brain.observe_gameplay(last_navigation_state, last_navigation_action, 2.0, "goal_reached", false)
            if not pending_learning_state.is_empty() and not pending_learning_action.is_empty():
                brain.observe_gameplay(pending_learning_state, pending_learning_action, 2.0, "goal_reached", false)
            brain.save_memory()
        pending_learning_state = ""
        pending_learning_action = ""
        return

    var desired_direction := to_goal.normalized()
    var perception := _sense_navigation(desired_direction)
    var forward_blocked := bool(perception["forward"])
    var left_blocked := bool(perception["left"])
    var right_blocked := bool(perception["right"])
    var move_direction := desired_direction
    var action := "forward"

    if forward_blocked:
        var left_clearance := not left_blocked
        var right_clearance := not right_blocked
        var choose_left := left_clearance and (not right_clearance or _learned_side_score("avoid_left") >= _learned_side_score("avoid_right"))
        var side_direction := desired_direction.rotated(Vector3.UP, -NAV_SIDE_ANGLE if choose_left else NAV_SIDE_ANGLE)
        move_direction = (desired_direction * 0.30 + side_direction * 1.0).normalized()
        action = "avoid_left" if choose_left else "avoid_right"
        if left_blocked and right_blocked:
            move_direction = side_direction
            action = "probe_left" if choose_left else "probe_right"

    last_navigation_state = "%s_f%d_l%d_r%d" % [
        "grounded" if is_on_floor() else "airborne",
        int(forward_blocked), int(left_blocked), int(right_blocked)
    ]
    last_navigation_action = action

    var previous_distance := goal_distance
    velocity.x = move_direction.x * speed
    velocity.z = move_direction.z * speed
    move_and_slide()

    var actual_motion := Vector3(velocity.x, 0.0, velocity.z)
    if actual_motion.length() > 0.08:
        rotation.y = atan2(-actual_motion.x, -actual_motion.z)
    _update_body_animation(actual_motion.length() > 0.15)

    var new_goal_distance := Vector2(destination.x - global_position.x, destination.z - global_position.z).length()
    var progress := previous_distance - new_goal_distance
    navigation_stuck_clock = 0.0 if progress > 0.015 else navigation_stuck_clock + delta
    navigation_reward_clock += delta
    if navigation_reward_clock >= NAV_REWARD_INTERVAL:
        navigation_reward_clock = 0.0
        var reward := clampf(progress * 0.35, -0.35, 0.35) - (0.12 if is_on_wall() else 0.0)
        if navigation_stuck_clock >= 1.2:
            reward -= 0.6
        if brain != null:
            brain.observe_gameplay(last_navigation_state, last_navigation_action, reward, last_navigation_state, false)
    last_goal_distance = new_goal_distance
    last_progress_position = global_position



func _tick_daily_activity(delta: float) -> void:
    if current_activity.is_empty() or current_activity == "idle" or current_activity_action.is_empty():
        return
    activity_elapsed_seconds += delta
    # Activities resolve periodically while the NPC is physically at its assigned POI.
    if activity_elapsed_seconds < 12.0:
        return
    activity_elapsed_seconds = 0.0
    var village_world := get_tree().get_first_node_in_group("village_world")
    if village_world != null and village_world.has_method("perform_npc_activity"):
        village_world.call("perform_npc_activity", self, current_activity_action)
        if village_world.has_method("resolve_npc_social_encounter"):
            village_world.call("resolve_npc_social_encounter", self)

func _sense_navigation(desired_direction: Vector3) -> Dictionary:
    var result := {"forward": false, "left": false, "right": false}
    if get_world_3d() == null:
        return result
    var space := get_world_3d().direct_space_state
    var origin := global_position + Vector3.UP * 0.8
    var directions := {
        "forward": desired_direction,
        "left": desired_direction.rotated(Vector3.UP, -NAV_SIDE_ANGLE),
        "right": desired_direction.rotated(Vector3.UP, NAV_SIDE_ANGLE)
    }
    for key in directions:
        var direction: Vector3 = directions[key]
        var query := PhysicsRayQueryParameters3D.create(
            origin,
            origin + direction * NAV_RAY_LENGTH,
            collision_mask
        )
        query.exclude = [get_rid()]
        query.collide_with_areas = false
        var hit := space.intersect_ray(query)
        result[key] = not hit.is_empty()
    return result


func _learned_side_score(action: String) -> float:
    if brain == null:
        return 0.0
    var state_prefix := "grounded_f1"
    var best := 0.0
    for key in brain.gameplay_q:
        if str(key).begins_with(state_prefix) and str(key).ends_with("|" + action):
            best = maxf(best, float(brain.gameplay_q[key]))
    return best

func _think() -> void:
    if brain == null:
        return
    var village_world := get_tree().get_first_node_in_group("village_world")
    if village_world != null and village_world.has_method("get_npc_schedule"):
        var schedule: Dictionary = village_world.call("get_npc_schedule", self)
        var is_mandatory := bool(schedule.get("mandatory", false))
        if is_mandatory:
            var schedule_key := "%s|%s|%s" % [str(schedule.get("activity", "")), str(schedule.get("poi_id", "")), str(schedule.get("action", ""))]
            if schedule_key == current_schedule_key:
                return
            current_schedule_key = schedule_key
            # A mandatory routine supersedes any unfinished optional learning goal.
            pending_learning_state = ""
            pending_learning_action = ""
            current_activity = str(schedule.get("activity", ""))
            current_activity_action = str(schedule.get("action", ""))
            current_poi_id = str(schedule.get("poi_id", ""))
            activity_elapsed_seconds = 0.0
            brain.remember("daily_obligation", {
                "activity": current_activity,
                "action": current_activity_action,
                "poi_id": current_poi_id,
                "hour": int(schedule.get("hour", 0)),
                "minute": int(schedule.get("minute", 0))
            })
            var target: Vector3 = schedule.get("target", Vector3.ZERO)
            if target != Vector3.ZERO and Vector2(target.x - global_position.x, target.z - global_position.z).length() > 1.1:
                _set_ai_destination(target)
            else:
                has_destination = false
                velocity.x = 0.0
                velocity.z = 0.0
            return
        # Outside mandatory windows, clear an expired obligation once, then
        # preserve the autonomous goal until the NPC reaches it.
        if not current_schedule_key.is_empty():
            pending_learning_state = ""
            pending_learning_action = ""
            has_destination = false
            velocity.x = 0.0
            velocity.z = 0.0
        elif has_destination:
            return
        current_schedule_key = ""
        current_activity = "free_roam"
        current_activity_action = ""
        current_poi_id = ""
        activity_elapsed_seconds = 0.0
        # Urgent world events and squad safety outrank leisure choices.
        if npc_role == "village_family" and village_world.has_method("get_village_context"):
            var event_context: Dictionary = village_world.call("get_village_context")
            var event_decision: Dictionary = brain.decide(event_context, 0.06)
            var event_action := str(event_decision.get("action", "return_home"))
            if event_action != "return_home":
                var event_targets := {
                    "help_neighbor": home_position + Vector3(3.0, 0.0, 1.0),
                    "seek_shelter": home_position + Vector3(-2.0, 0.0, -2.0),
                    "regroup_family": family_home_position if family_home_position != Vector3.ZERO else home_position,
                    "gather_food": home_position + Vector3(2.0, 0.0, -3.0)
                }
                _set_ai_destination(event_targets.get(event_action, home_position))
                pending_learning_state = str(event_decision.get("state", ""))
                pending_learning_action = event_action
                brain.remember("urgent_autonomous_response", {"action": event_action})
                return
        elif npc_role == "elite_commander":
            var urgent_context: Dictionary = {}
            if village_world.has_method("get_village_context"):
                urgent_context = village_world.call("get_village_context")
            urgent_context["squad_morale"] = brain.morale
            urgent_context["squad_spread"] = _squad_is_spread()
            var supplies_low := bool(urgent_context.get("supplies_low", false))
            if brain.morale < 0.35 or _squad_is_spread() or supplies_low:
                var urgent_decision: Dictionary = brain.decide(urgent_context)
                var urgent_action := str(urgent_decision.get("action", ""))
                if urgent_action == "return_to_camp":
                    _set_ai_destination(home_position)
                    pending_learning_state = str(urgent_decision.get("state", ""))
                    pending_learning_action = urgent_action
                    brain.remember("urgent_autonomous_response", {"action": urgent_action, "reason": urgent_decision.get("reason", "")})
                    return
                if urgent_action in ["rally_squad", "regroup_squad"]:
                    var urgent_state := str(urgent_decision.get("state", ""))
                    if not urgent_state.is_empty():
                        brain.observe_gameplay(urgent_state, urgent_action, 1.0, "squad_order_issued", false)
                        brain.save_memory()
                    _issue_guard_order()
                    return
        elif commander != null and is_instance_valid(commander) and global_position.distance_to(commander.global_position) > 5.0:
            var follow_context := {"commander_visible":true, "commander_distance":global_position.distance_to(commander.global_position)}
            var follow_decision: Dictionary = brain.decide(follow_context, 0.06)
            # Squad cohesion is a hard safety constraint; learned preferences cannot leave a distant knight behind.
            var follow_action := "follow_commander"
            var follow_point := commander.global_position + Vector3(2.0, 0.0, 2.0)
            _set_ai_destination(follow_point)
            pending_learning_state = str(follow_decision.get("state", ""))
            pending_learning_action = follow_action
            return

        if village_world.has_method("get_npc_autonomous_goal"):
            var autonomous_goal: Dictionary = village_world.call("get_npc_autonomous_goal", self)
            var autonomous_target: Vector3 = autonomous_goal.get("target", Vector3.ZERO)
            current_activity = str(autonomous_goal.get("activity", "free_roam"))
            current_activity_action = str(autonomous_goal.get("action", ""))
            current_poi_id = str(autonomous_goal.get("poi_id", ""))
            if autonomous_target != Vector3.ZERO:
                brain.remember("autonomous_choice", {
                    "activity": current_activity,
                    "action": current_activity_action,
                    "poi_id": current_poi_id
                })
                _set_ai_destination(autonomous_target)
                return
    var context := {}
    if npc_role == "village_family":
        if village_world != null:
            context = village_world.call("get_village_context")
        var family_decision: Dictionary = brain.decide(context, 0.06)
        var family_state := str(family_decision.get("state", context.get("event", "daily_routine")))
        var family_action := str(family_decision["action"])
        var family_targets := {
            "return_home": home_position,
            "help_neighbor": home_position + Vector3(3.0, 0.0, 1.0),
            "seek_shelter": home_position + Vector3(-2.0, 0.0, -2.0),
            "regroup_family": family_home_position if family_home_position != Vector3.ZERO else home_position,
            "gather_food": home_position + Vector3(2.0, 0.0, -3.0)
        }
        var target: Vector3 = family_targets.get(family_action, home_position)
        _set_ai_destination(target)
        pending_learning_state = family_state
        pending_learning_action = family_action
        return
    if npc_role == "elite_commander":
        if village_world != null and village_world.has_method("get_village_context"):
            context = village_world.call("get_village_context")
        context["squad_morale"] = brain.morale
        context["squad_spread"] = _squad_is_spread()
        var decision: Dictionary = brain.decide(context, 0.06)
        var commander_action := str(decision.get("action", "patrol_home"))
        pending_learning_state = str(decision.get("state", ""))
        pending_learning_action = commander_action
        match commander_action:
            "regroup_squad", "rally_squad":
                if not pending_learning_state.is_empty():
                    brain.observe_gameplay(pending_learning_state, commander_action, 1.0, "squad_order_issued", false)
                    brain.save_memory()
                pending_learning_state = ""
                pending_learning_action = ""
                _issue_guard_order()
            "return_to_camp":
                _set_ai_destination(home_position)
                pending_learning_state = str(decision.get("state", ""))
                pending_learning_action = commander_action
            _:
                _patrol_next_point()
                pending_learning_state = str(decision.get("state", ""))
                pending_learning_action = commander_action
    else:
        if commander != null and is_instance_valid(commander):
            context["commander_visible"] = true
            context["commander_distance"] = global_position.distance_to(commander.global_position)
        var decision: Dictionary = brain.decide(context)
        var knight_action := str(decision.get("action", "guard_post"))
        pending_learning_state = str(decision.get("state", ""))
        pending_learning_action = knight_action
        if knight_action == "follow_commander" and commander != null and is_instance_valid(commander):
            var follow_point := commander.global_position + Vector3(2.0, 0.0, 2.0)
            _set_ai_destination(follow_point)
            pending_learning_state = str(decision.get("state", ""))
            pending_learning_action = knight_action
        elif not pending_learning_state.is_empty():
            brain.observe_gameplay(pending_learning_state, knight_action, 0.5, "guard_post", false)
            brain.save_memory()
            pending_learning_state = ""
            pending_learning_action = ""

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
    last_goal_distance = Vector2(destination.x - global_position.x, destination.z - global_position.z).length()
    navigation_stuck_clock = 0.0
    navigation_reward_clock = 0.0

func set_destination(point: Vector3) -> void:
    pending_learning_state = ""
    pending_learning_action = ""
    destination = point
    has_destination = true
    last_goal_distance = Vector2(destination.x - global_position.x, destination.z - global_position.z).length()
    navigation_stuck_clock = 0.0
    navigation_reward_clock = 0.0
    if brain != null:
        brain.remember("last_order", {"type": "move", "position": point})

func set_selected(value: bool) -> void:
    selected = value
    selection_ring.visible = value


func _vector_to_save(value: Vector3) -> Array:
    return [value.x, value.y, value.z]

func _vector_from_save(value: Variant, fallback: Vector3) -> Vector3:
    if not value is Array or value.size() < 3:
        return fallback
    var x := float(value[0])
    var y := float(value[1])
    var z := float(value[2])
    if not is_finite(x) or not is_finite(y) or not is_finite(z):
        return fallback
    return Vector3(x, y, z)

func export_runtime_state() -> Dictionary:
    return {
        "position": _vector_to_save(global_position),
        "rotation_y": rotation.y,
        "velocity": _vector_to_save(velocity),
        "destination": _vector_to_save(destination),
        "has_destination": has_destination,
        "home_position": _vector_to_save(home_position),
        "family_home_position": _vector_to_save(family_home_position),
        "family_role": family_role,
        "commander_id": str(commander.get("npc_id")) if commander != null and is_instance_valid(commander) else "",
        "current_activity": current_activity,
        "current_activity_action": current_activity_action,
        "current_poi_id": current_poi_id,
        "current_schedule_key": current_schedule_key,
        "activity_elapsed_seconds": activity_elapsed_seconds,
        "pending_learning_state": pending_learning_state,
        "pending_learning_action": pending_learning_action,
        "think_clock": think_clock,
        "patrol_index": patrol_index,
        "navigation_stuck_clock": navigation_stuck_clock,
        "navigation_reward_clock": navigation_reward_clock,
        "last_goal_distance": last_goal_distance if is_finite(last_goal_distance) else -1.0,
        "last_navigation_state": last_navigation_state,
        "last_navigation_action": last_navigation_action,
        "last_progress_position": _vector_to_save(last_progress_position)
    }

func _restore_runtime_state(saved: Dictionary) -> void:
    if saved.is_empty():
        return
    global_position = _vector_from_save(saved.get("position", []), global_position)
    var saved_rotation := float(saved.get("rotation_y", rotation.y))
    if is_finite(saved_rotation):
        rotation.y = saved_rotation
    velocity = _vector_from_save(saved.get("velocity", []), Vector3.ZERO)
    destination = _vector_from_save(saved.get("destination", []), global_position)
    has_destination = bool(saved.get("has_destination", false))
    home_position = _vector_from_save(saved.get("home_position", []), home_position)
    family_home_position = _vector_from_save(saved.get("family_home_position", []), family_home_position)
    family_role = str(saved.get("family_role", family_role))
    current_activity = str(saved.get("current_activity", current_activity))
    current_activity_action = str(saved.get("current_activity_action", current_activity_action))
    current_poi_id = str(saved.get("current_poi_id", current_poi_id))
    current_schedule_key = str(saved.get("current_schedule_key", current_schedule_key))
    activity_elapsed_seconds = maxf(0.0, float(saved.get("activity_elapsed_seconds", 0.0)))
    pending_learning_state = str(saved.get("pending_learning_state", ""))
    pending_learning_action = str(saved.get("pending_learning_action", ""))
    think_clock = clampf(float(saved.get("think_clock", 0.0)), 0.0, 1.5)
    patrol_index = posmod(int(saved.get("patrol_index", 0)), patrol_offsets.size())
    navigation_stuck_clock = maxf(0.0, float(saved.get("navigation_stuck_clock", 0.0)))
    navigation_reward_clock = clampf(float(saved.get("navigation_reward_clock", 0.0)), 0.0, NAV_REWARD_INTERVAL)
    var restored_distance := float(saved.get("last_goal_distance", -1.0))
    last_goal_distance = restored_distance if is_finite(restored_distance) and restored_distance >= 0.0 else INF
    last_navigation_state = str(saved.get("last_navigation_state", "clear"))
    last_navigation_action = str(saved.get("last_navigation_action", "forward"))
    last_progress_position = _vector_from_save(saved.get("last_progress_position", []), global_position)
    if commander == null:
        var leader_id := str(saved.get("commander_id", ""))
        if not leader_id.is_empty():
            for candidate in get_tree().get_nodes_in_group("units"):
                if candidate != self and str(candidate.get("npc_id")) == leader_id:
                    commander = candidate as Node3D
                    break

func _save_runtime_state(force: bool = false) -> void:
    if brain == null:
        return
    if not force and DisplayServer.get_name() == "headless":
        return
    brain.set_runtime_state(export_runtime_state())
    brain.save_memory()

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
        _save_runtime_state(true)
