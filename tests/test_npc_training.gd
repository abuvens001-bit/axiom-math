extends SceneTree

const TRAINER = preload("res://scripts/npc_training.gd")
const BRAIN = preload("res://scripts/npc_brain.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run_training_validation")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run_training_validation() -> void:
    var result: Dictionary = TRAINER.train_all(20000)
    _check(int(result.get("total_episodes", 0)) == 300000, "trainer completes 20,000 episodes for each scenario across three NPC roles")

    var report_dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    _check(report_dir_error == OK, "training report directory is ready")
    var report_file := FileAccess.open("res://build/npc_training_report.json", FileAccess.WRITE)
    _check(report_file != null, "training report file can be created")
    if report_file != null:
        report_file.store_string(JSON.stringify(result, "\t"))
        report_file.close()

    var roles: Dictionary = result.get("roles", {})
    for role in ["common_knight", "elite_commander", "village_family"]:
        var training: Dictionary = roles.get(role, {})
        _check(int(training.get("episodes", 0)) == 100000, role + " receives 20,000 episodes in each of five scenarios")
        _check(int(training.get("episodes_per_scenario", 0)) == 20000, role + " receives at least 20,000 repetitions per scenario")
        _check(float(training.get("evaluation_accuracy", 0.0)) >= 0.99, role + " learned policy passes scenario evaluation")
        _check(training.get("policy", {}) is Dictionary and not training.get("policy", {}).is_empty(), role + " produces a usable policy")

    var knight_training: Dictionary = roles["common_knight"]
    var knight = BRAIN.new("common_knight")
    knight.set_learned_policy(knight_training["policy"])
    _check(knight.decide({"order": "regroup"})["action"] == "follow_order", "trained knight policy is used for an order scenario")
    _check(knight.decide({"commander_visible": true, "commander_distance": 8.0})["action"] == "follow_commander", "trained knight policy is used for a follow scenario")

    var commander_training: Dictionary = roles["elite_commander"]
    var commander = BRAIN.new("elite_commander")
    commander.set_learned_policy(commander_training["policy"])
    _check(commander.decide({"squad_spread": true})["action"] == "regroup_squad", "trained commander policy is used for a regroup scenario")
    _check(commander.decide({"squad_morale": 0.2})["action"] == "rally_squad", "trained commander policy is used for a morale scenario")

    var family_training: Dictionary = roles["village_family"]
    var family = BRAIN.new("village_family")
    family.set_learned_policy(family_training["policy"])
    _check(family.decide({"weather_bad": true})["action"] == "seek_shelter", "trained family policy is used for a shelter scenario")
    _check(family.decide({"neighbor_needs_help": true})["action"] == "help_neighbor", "trained family policy is used for a helping-neighbor scenario")

    print("NPC TRAINING VALIDATION: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
