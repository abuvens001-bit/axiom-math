extends SceneTree
const Director = preload("res://scripts/cardinal/cardinal_event_director.gd")
const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
    var memory = Memory.new()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20270102
    for arc_id in ["relief","refugees","ruins","neighbours","drought","bandits","darkness"]:
        var first: Dictionary = Director.choose(arc_id, memory, rng)
        var second: Dictionary = Director.choose(arc_id, memory, rng)
        _check(not first.is_empty() and not second.is_empty(), arc_id + " has variants")
        _check(first.has("id") and first.has("description") and first.has("title"), arc_id + " variant schema")
        _check(first.get("id","") != second.get("id",""), arc_id + " avoids immediate repetition")
        Director.remember_outcome(first, "won", memory)
    _check(memory.recall("", "event_variant", 20).size() > 0, "variant history stored")
    _check(memory.recall("", "event_variant_outcome", 20).size() == 7, "outcomes learned")
    var restored = Memory.new()
    restored.import_state(memory.export_state())
    _check(restored.recall("", "event_variant_outcome", 20).size() == 7, "learning survives save/load")
    print("CARDINAL EVENT DIRECTOR TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition: print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)
