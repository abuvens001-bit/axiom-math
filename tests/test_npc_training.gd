extends SceneTree

const BRAIN = preload("res://scripts/npc_brain.gd")
const EPISODES := 1000000

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run_gameplay_validation")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run_gameplay_validation() -> void:
    var family_a = BRAIN.new("village_family", "test_family_a")
    var family_b = BRAIN.new("village_family", "test_family_b")
    var knight = BRAIN.new("common_knight", "test_knight")
    family_a.set_identity("test_family_a")
    family_b.set_identity("test_family_b")
    knight.set_identity("test_knight")

    _check(family_a.decide({"weather_bad": true})["action"] == "seek_shelter", "family NPC reacts to unexpected weather")
    _check(family_a.decide({"neighbor_needs_help": true})["action"] == "help_neighbor", "family NPC can help a neighbor")
    _check(family_a.decide({"family_separated": true})["action"] == "regroup_family", "family NPC responds to separation")
    _check(family_a.decide({"supplies_low": true})["action"] == "gather_food", "family NPC responds to low supplies")
    _check(knight.decide({"commander_visible": true, "commander_distance": 8.0})["action"] == "follow_commander", "knight retains role-specific behavior")

    var initial_q := float(family_a.gameplay_q.get("family_routine|help_neighbor", 0.0))
    for episode in range(EPISODES):
        family_a.observe_gameplay("family_routine", "help_neighbor", 1.0, "neighbor_safe", false)
    var learned_q := float(family_a.gameplay_q.get("family_routine|help_neighbor", 0.0))
    _check(learned_q > initial_q, "one million simulated gameplay feedback episodes update the NPC policy")
    _check(family_a.choose_gameplay_action("family_routine", ["return_home", "help_neighbor"], "return_home") == "help_neighbor", "learned experience changes the NPC's next action")
    _check(family_a.experience_points == EPISODES, "one million simulated gameplay experiences are counted")

    family_a.remember("player_preference", "helped_neighbor")
    family_a.save_memory()
    var restored = BRAIN.new("village_family", "test_family_a")
    restored.load_memory()
    _check(restored.experience_points == EPISODES, "individual NPC experience survives save and reload")
    _check(restored.gameplay_q.has("family_routine|help_neighbor"), "learned gameplay values survive save and reload")
    _check(family_b.experience_points == 0, "another NPC has a separate independent memory")

    var reply := family_a.respond_to_player("Привет, помоги мне")
    _check(not reply.is_empty(), "NPC produces an in-game chat response")
    _check(family_a.chat_history.size() == 1, "NPC stores its own dialogue history")

    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    var report := FileAccess.open("res://build/npc_training_report.json", FileAccess.WRITE)
    if report != null:
        report.store_string(JSON.stringify({"checks": checks, "failures": failures, "gameplay_episodes": EPISODES, "learned_q": learned_q}, "\t"))
        report.close()
    _check(report != null, "gameplay learning report is written")
    var parsed_report = JSON.parse_string(FileAccess.get_file_as_string("res://build/npc_training_report.json"))
    _check(parsed_report is Dictionary and int(parsed_report.get("gameplay_episodes", 0)) == EPISODES, "training report is valid JSON and records the episode count")
    print("SIMULATED GAMEPLAY LEARNING VALIDATION: %d checks, %d failures, %d gameplay episodes" % [checks, failures, EPISODES])
    quit(1 if failures > 0 else 0)
