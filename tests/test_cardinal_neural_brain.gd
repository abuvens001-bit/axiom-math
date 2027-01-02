extends SceneTree

const Brain = preload("res://scripts/cardinal/cardinal_neural_brain.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var brain = Brain.new()
    brain.load_weights("user://cardinal_neural_test_missing.json")
    assert(brain.ready, "brain must initialize safely without a trained checkpoint")
    var seen := {"food_days": 2.0, "soldiers": 25, "tier": "guarded",
        "under_attack": false, "sites": 3, "boss_allowed": true,
        "recent_losses": 0.1, "boss_alive": false}
    var state: Array = brain.features(seen)
    var scores: Dictionary = brain.scores(seen)
    assert(scores.size() == 7, "all seven event actions must be scored")
    for action in brain.ACTION_IDS:
        assert(float(scores[action]) > 0.0, "scores must stay positive")
    var before: int = int(brain.trained_episodes)
    brain.learn(state, "relief", 1.0)
    assert(brain.trained_episodes == before + 1, "real outcome must update training counter")
    assert(FileAccess.file_exists("user://cardinal_brain.json"), "online weights must persist")
    var restored = Brain.new()
    assert(restored.load_weights(), "saved weights must reload")
    assert(restored.trained_episodes == brain.trained_episodes, "training counter must survive reload")
    print("CARDINAL_NEURAL_BRAIN_OK episodes=", restored.trained_episodes)
    quit(0)
