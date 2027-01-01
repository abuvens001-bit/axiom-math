extends SceneTree

const UNIT_SCRIPT = preload("res://scripts/unit.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for("runtime_commander")))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for("runtime_knight")))
    var leader = UNIT_SCRIPT.new()
    root.add_child(leader)
    leader.configure_npc("elite_commander", null, {}, "runtime_commander", "commander")
    leader.global_position = Vector3(8.0, 1.5, -4.0)
    leader.rotation.y = 0.75
    leader.home_position = Vector3(2.0, 0.0, 3.0)
    leader.current_activity = "patrol"
    leader.current_activity_action = "patrol_and_command"
    leader.patrol_index = 3
    leader._save_runtime_state(true)

    var knight = UNIT_SCRIPT.new()
    root.add_child(knight)
    knight.configure_npc("common_knight", leader, {}, "runtime_knight", "guard")
    knight.global_position = Vector3(-6.0, 0.0, 11.0)
    knight.rotation.y = -0.4
    knight.velocity = Vector3(1.2, 0.0, -0.8)
    knight.destination = Vector3(15.0, 0.0, 9.0)
    knight.has_destination = true
    knight.home_position = Vector3(-2.0, 0.0, 4.0)
    knight.family_home_position = Vector3(-3.0, 0.0, 5.0)
    knight.current_activity = "work"
    knight.current_activity_action = "train_and_guard"
    knight.current_poi_id = "work_training_yard"
    knight.current_schedule_key = "work|work_training_yard|train_and_guard"
    knight.activity_elapsed_seconds = 8.5
    knight.pending_learning_state = "patrol"
    knight.pending_learning_action = "avoid_left"
    knight.think_clock = 0.8
    knight.patrol_index = 2
    knight.navigation_stuck_clock = 0.3
    knight.navigation_reward_clock = 0.2
    knight.last_navigation_state = "grounded_f1_l0_r1"
    knight.last_navigation_action = "avoid_right"
    knight.brain.hunger = 0.73
    knight.brain.experience_points = 19
    knight.brain.update_relationship("runtime_commander", 0.25)
    knight._save_runtime_state(true)

    leader.queue_free()
    knight.queue_free()
    await process_frame

    var restored_leader = UNIT_SCRIPT.new()
    root.add_child(restored_leader)
    restored_leader.configure_npc("elite_commander", null, {}, "runtime_commander", "commander")

    var restored_knight = UNIT_SCRIPT.new()
    root.add_child(restored_knight)
    restored_knight.configure_npc("common_knight", restored_leader, {}, "runtime_knight", "guard")

    _check(restored_leader.global_position.is_equal_approx(Vector3(8.0, 1.5, -4.0)), "commander world position restores")
    _check(is_equal_approx(restored_leader.rotation.y, 0.75), "commander facing direction restores")
    _check(restored_leader.current_activity == "patrol" and restored_leader.patrol_index == 3, "commander activity and patrol progress restore")
    _check(restored_knight.global_position.is_equal_approx(Vector3(-6.0, 0.0, 11.0)), "NPC world position restores")
    _check(is_equal_approx(restored_knight.rotation.y, -0.4), "NPC facing direction restores")
    _check(restored_knight.velocity.is_equal_approx(Vector3(1.2, 0.0, -0.8)), "NPC movement velocity restores")
    _check(restored_knight.destination.is_equal_approx(Vector3(15.0, 0.0, 9.0)) and restored_knight.has_destination, "active movement target restores")
    _check(restored_knight.home_position.is_equal_approx(Vector3(-2.0, 0.0, 4.0)), "NPC home location restores")
    _check(restored_knight.family_home_position.is_equal_approx(Vector3(-3.0, 0.0, 5.0)), "NPC family home location restores")
    _check(restored_knight.current_activity == "work" and restored_knight.current_activity_action == "train_and_guard", "current activity and action restore")
    _check(restored_knight.current_poi_id == "work_training_yard" and restored_knight.current_schedule_key == "work|work_training_yard|train_and_guard", "current POI and schedule obligation restore")
    _check(is_equal_approx(restored_knight.activity_elapsed_seconds, 8.5), "activity progress timer restores")
    _check(restored_knight.pending_learning_state == "patrol" and restored_knight.pending_learning_action == "avoid_left", "pending learning transition restores")
    _check(restored_knight.commander == restored_leader, "commander relationship reconnects to restored NPC")
    _check(is_equal_approx(restored_knight.brain.hunger, 0.73) and restored_knight.brain.experience_points == 19, "brain needs and experience remain connected to embodied save")
    _check(is_equal_approx(restored_knight.brain.get_relationship("runtime_commander"), 0.25), "social relationship survives alongside physical state")

    restored_leader.queue_free()
    restored_knight.queue_free()
    await process_frame
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for("runtime_commander")))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for("runtime_knight")))
    print("NPC RUNTIME PERSISTENCE TEST: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
