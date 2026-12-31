extends SceneTree

const BRAIN_SCRIPT = preload("res://scripts/npc_brain.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run_tests() -> void:
    var knight = BRAIN_SCRIPT.new("common_knight")
    var commander = BRAIN_SCRIPT.new("elite_commander")

    _check(knight.get_profile()["display_name"] == "Рядовой рыцарь", "ordinary knight profile loads")
    _check(commander.get_profile()["display_name"] == "Элитный командир", "elite commander profile loads")

    var knight_guard: Dictionary = knight.decide({})
    _check(knight_guard["action"] == "guard_post", "ordinary knight guards post when no order is active")

    var knight_follow: Dictionary = knight.decide({
        "commander_visible": true,
        "commander_distance": 8.0
    })
    _check(knight_follow["action"] == "follow_commander", "ordinary knight follows a distant commander")

    var knight_order: Dictionary = knight.decide({"order": "hold_position"})
    _check(knight_order["action"] == "follow_order", "ordinary knight prioritizes an explicit order")
    _check(not knight.call("_should_explore", "daily_routine", 0.0), "zero exploration rate keeps policy decisions deterministic")
    _check(knight.call("_should_explore", "daily_routine", 1.0), "full exploration rate reliably activates the exploration branch")

    var commander_patrol: Dictionary = commander.decide({})
    _check(commander_patrol["action"] == "patrol_home", "commander selects a patrol when the squad is stable")

    var commander_regroup: Dictionary = commander.decide({"squad_spread": true})
    _check(commander_regroup["action"] == "regroup_squad", "commander detects a spread-out squad")

    var commander_rally: Dictionary = commander.decide({"squad_morale": 0.2})
    _check(commander_rally["action"] == "rally_squad", "commander responds to low squad morale")

    var commander_return: Dictionary = commander.decide({"supplies_low": true})
    _check(commander_return["action"] == "return_to_camp", "commander selects camp return when supplies are low")

    var protected_family = BRAIN_SCRIPT.new("village_family", "protected_family_test")
    protected_family.gameplay_q["neighbor_needs_help|return_home"] = 10.0
    var urgent_family_decision: Dictionary = protected_family.decide({"event":"neighbor_needs_help", "neighbor_needs_help":true})
    _check(urgent_family_decision["action"] == "help_neighbor", "learned preferences cannot suppress an urgent neighbor-help event")
    var protected_weather: Dictionary = protected_family.decide({"event":"weather_bad", "weather_bad":true})
    _check(protected_weather["action"] == "seek_shelter", "learned preferences cannot override an urgent weather-shelter response")
    var protected_commander = BRAIN_SCRIPT.new("elite_commander", "protected_commander_test")
    protected_commander.gameplay_q["commander_m1.0_s0_f1|patrol_home"] = 10.0
    var protected_supplies: Dictionary = protected_commander.decide({"squad_morale":1.0, "squad_spread":false, "supplies_low":true})
    _check(protected_supplies["action"] == "return_to_camp", "learned preferences cannot override a critical supplies shortage")
    protected_commander.gameplay_q["commander_m0.2_s0_f0|patrol_home"] = 10.0
    var protected_morale: Dictionary = protected_commander.decide({"squad_morale":0.2, "squad_spread":false, "supplies_low":false})
    _check(protected_morale["action"] == "rally_squad", "learned preferences cannot override a low-morale squad rally")
    protected_commander.gameplay_q["commander_m1.0_s1_f0|patrol_home"] = 10.0
    var protected_formation: Dictionary = protected_commander.decide({"squad_morale":1.0, "squad_spread":true, "supplies_low":false})
    _check(protected_formation["action"] == "regroup_squad", "learned preferences cannot override squad cohesion recovery")

    for i in range(25):
        knight.remember("test", i)
    _check(knight.get_memory_snapshot().size() == 24, "ordinary knight memory respects its 24-entry capacity")
    for i in range(33):
        commander.remember("test", i)
    _check(commander.get_memory_snapshot().size() == 32, "elite commander memory respects its 32-entry capacity")

    knight.record_experience("successful_patrol", {"zone": "home"})
    _check(knight.experience_points == 1, "NPC records experience")
    _check(knight.skill_level > 1.0, "NPC skill level improves with experience")

    knight.set_morale(1.5)
    _check(is_equal_approx(knight.morale, 1.0), "morale is clamped to its valid range")

    var persistent_id := "ci_memory_roundtrip_test"
    var persistent_path: String = SAVE_CODEC._path_for(persistent_id)
    var persistent_brain = BRAIN_SCRIPT.new("village_family", persistent_id)
    persistent_brain.set_identity(persistent_id)
    persistent_brain.record_experience("helped_neighbor", {"zone": "village"})
    persistent_brain.gameplay_q["rain|seek_shelter"] = 0.75
    persistent_brain.hunger = 0.63
    persistent_brain.energy = 0.27
    persistent_brain.personality["bravery"] = 0.91
    persistent_brain.relationships["neighbor_01"] = 0.8
    persistent_brain.learned_policy["rain"] = "seek_shelter"
    persistent_brain.set_morale(0.72)
    persistent_brain.recent_decisions.append("help_neighbor")
    persistent_brain.save_memory()
    var restored_brain = BRAIN_SCRIPT.new("village_family", persistent_id)
    restored_brain.set_identity(persistent_id)
    _check(restored_brain.experience_points == 1, "NPC experience survives save/load")
    _check(restored_brain.memories.size() == 1, "NPC episodic memory survives save/load")
    _check(is_equal_approx(float(restored_brain.gameplay_q.get("rain|seek_shelter", 0.0)), 0.75), "NPC learned gameplay values survive save/load")
    _check(is_equal_approx(restored_brain.hunger, 0.63) and is_equal_approx(restored_brain.energy, 0.27), "NPC needs survive save/load")
    _check(is_equal_approx(float(restored_brain.personality.get("bravery", 0.0)), 0.91), "NPC personality survives save/load")
    _check(is_equal_approx(restored_brain.get_relationship("neighbor_01"), 0.8), "NPC relationships survive save/load")
    _check(str(restored_brain.learned_policy.get("rain", "")) == "seek_shelter", "NPC learned policy survives save/load")
    _check(is_equal_approx(restored_brain.morale, 0.72), "NPC morale survives save/load")
    _check(restored_brain.recent_decisions.has("help_neighbor"), "NPC recent decisions survive save/load")
    var unsafe_id := "../outside"
    var unsafe_brain = BRAIN_SCRIPT.new("village_family", unsafe_id)
    unsafe_brain.record_experience("safe_filename_test")
    var unsafe_path: String = SAVE_CODEC._path_for(unsafe_id)
    _check(unsafe_path.begins_with("user://npc_saves/") and not unsafe_path.contains("../"), "NPC IDs are encoded before becoming save paths")
    _check(FileAccess.file_exists(unsafe_path), "NPC with path-like identity saves inside the save directory")
    var unsafe_restored = BRAIN_SCRIPT.new("village_family", unsafe_id)
    unsafe_restored.set_identity(unsafe_id)
    _check(unsafe_restored.experience_points == 1, "encoded NPC save path restores the matching identity")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(unsafe_path))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(persistent_path))

    var legacy_id := "legacy_memory_migration_test"
    var legacy_brain = BRAIN_SCRIPT.new("village_family", legacy_id)
    var legacy_path: String = legacy_brain.call("_memory_file_path")
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://npc_memory"))
    var legacy_file := FileAccess.open(legacy_path, FileAccess.WRITE)
    _check(legacy_file != null, "legacy NPC memory fixture can be created")
    if legacy_file != null:
        legacy_file.store_string(JSON.stringify({
            "npc_id": legacy_id,
            "role": "village_family",
            "experience_points": 7,
            "skill_level": 1.014,
            "trust": 0.77,
            "memories": [{"key": "legacy_event", "value": {"day": 2}}],
            "needs": {"hunger": 0.44}
        }))
        legacy_file.close()
    var migrated_brain = BRAIN_SCRIPT.new("village_family", legacy_id)
    migrated_brain.set_identity(legacy_id)
    _check(migrated_brain.experience_points == 7, "legacy NPC experience migrates into the versioned save")
    _check(is_equal_approx(migrated_brain.hunger, 0.44), "legacy NPC needs migrate into the versioned save")
    _check(FileAccess.file_exists(SAVE_CODEC._path_for(legacy_id)), "legacy NPC memory is copied into the new save format")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_path))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for(legacy_id)))

    print("NPC BRAIN TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
