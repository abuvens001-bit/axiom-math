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
    _check(int(result.get("total_episodes", 0)) == 40000, "trainer completes 20,000 episodes for each of two NPC roles")

    var roles: Dictionary = result.get("roles", {})
    for role in ["common_knight", "elite_commander"]:
        var training: Dictionary = roles.get(role, {})
        _check(int(training.get("episodes", 0)) == 20000, role + " receives at least 20,000 training episodes")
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

    print("NPC TRAINING VALIDATION: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
